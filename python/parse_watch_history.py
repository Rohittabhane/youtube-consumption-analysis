import csv
import re
import glob
from datetime import datetime
from bs4 import BeautifulSoup


def clean_text(text):
    return text.replace("\xa0", " ").strip()


def is_ad(title):
    ad_keywords = [
        "pepsi", "cornetto", "sale", "offer", "promo",
        "sponsored", "advert", "ad", "flipkart",
        "amazon", "zomato", "swiggy"
    ]
    t = title.lower()

    if any(k in t for k in ad_keywords):
        return True

    # Short titles are often ads
    if len(title.split()) <= 3:
        return True

    return False


def parse_file(file_path):
    with open(file_path, "r", encoding="utf-8") as f:
        soup = BeautifulSoup(f, "lxml")

    records = []

    blocks = soup.find_all("div")

    for block in blocks:
        text = block.get_text(separator="\n")
        lines = [clean_text(ln) for ln in text.split("\n") if ln.strip()]

        norm = [ln.lower() for ln in lines]

        if not any("watched" in ln for ln in norm):
            continue

        # Extract video link
        link = block.find("a", href=re.compile(r"(youtube\.com/watch|youtu\.be)"))
        if not link:
            continue

        title = link.get_text(strip=True)
        url = link.get("href", "")

        if is_ad(title):
            continue

        # Extract video_id
        vid_match = re.search(r"v=([a-zA-Z0-9_-]{11})", url)
        video_id = vid_match.group(1) if vid_match else ""

        # Extract timestamp
        timestamp_iso = None
        raw_ts = None

        for i in range(len(lines)):
            combined = " ".join(lines[i:i+3])

            ts_match = re.search(
                r"([A-Za-z]{3,9}\s+\d{1,2},\s*\d{4}.*?\d{1,2}:\d{2}(:\d{2})?\s*(AM|PM)?)",
                combined
            )

            if ts_match:
                raw_ts = ts_match.group(1)

                cleaned = re.sub(r"GMT[+-]\d{2}:\d{2}", "", raw_ts).strip()

                for fmt in (
                    "%b %d, %Y, %I:%M:%S %p",
                    "%b %d, %Y, %I:%M %p",
                    "%B %d, %Y, %I:%M:%S %p",
                    "%B %d, %Y, %I:%M %p",
                ):
                    try:
                        dt = datetime.strptime(cleaned, fmt)
                        timestamp_iso = dt.strftime("%Y-%m-%d %H:%M:%S")
                        break
                    except:
                        continue

            if timestamp_iso:
                break

        if title and timestamp_iso:
            records.append({
                "video_title": title,
                "video_url": url,
                "video_id": video_id,
                "watched_at": timestamp_iso,
                "raw_timestamp": raw_ts or "",
                "source_file": file_path
            })

    return records


def parse_all(input_folder, output_file):
    all_records = []

    files = glob.glob(f"{input_folder}/*.html")

    print(f"Found {len(files)} HTML files")

    for file in files:
        print(f"Processing: {file}")
        records = parse_file(file)
        all_records.extend(records)

    # Sort by date
    all_records.sort(key=lambda x: x["watched_at"])

    # Write CSV
    with open(output_file, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(
            f,
            fieldnames=[
                "video_title",
                "video_url",
                "video_id",
                "watched_at",
                "raw_timestamp",
                "source_file"
            ]
        )
        writer.writeheader()
        writer.writerows(all_records)

    print(f"\n✅ Total records: {len(all_records)}")
    print(f"📁 Saved to: {output_file}")


# RUN
if __name__ == "__main__":
    input_folder = r"C:\Users\ASUS\Desktop\yt-watch-analytics\data"
    output_file = r"C:\Users\ASUS\Desktop\yt-watch-analytics\data\watch_history.csv"

    parse_all(input_folder, output_file)