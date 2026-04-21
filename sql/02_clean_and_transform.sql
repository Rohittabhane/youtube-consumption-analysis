-- =============================================================
-- 02_clean_and_transform.sql
-- Data Cleaning + Derived Fields (BigQuery SQL)
-- =============================================================

CREATE OR REPLACE TABLE `your_project.yt_analytics.cleaned_watch_history` AS

WITH base AS (
  SELECT
    -- Deduplicate: same video_id watched within same second
    ROW_NUMBER() OVER (
      PARTITION BY video_id, TIMESTAMP_TRUNC(watched_at, SECOND)
      ORDER BY watched_at
    )                                                            AS row_num,

    video_title,
    video_url,
    video_id,
    watched_at,

    -- ── Temporal Derivations ──────────────────────────────────
    DATE(watched_at)                                             AS watch_date,
    EXTRACT(YEAR   FROM watched_at)                             AS watch_year,
    EXTRACT(MONTH  FROM watched_at)                             AS watch_month,
    FORMAT_DATE('%B', DATE(watched_at))                          AS month_name,
    EXTRACT(WEEK   FROM watched_at)                             AS watch_week,
    EXTRACT(DAYOFWEEK FROM watched_at)                          AS day_of_week_num,  -- 1=Sun
    FORMAT_DATE('%A', DATE(watched_at))                          AS day_of_week_name,
    EXTRACT(HOUR   FROM watched_at)                             AS watch_hour,
    EXTRACT(MINUTE FROM watched_at)                             AS watch_minute,

    -- ── Time-of-Day Category ─────────────────────────────────
    CASE
      WHEN EXTRACT(HOUR FROM watched_at) BETWEEN  5 AND 11 THEN 'Morning'
      WHEN EXTRACT(HOUR FROM watched_at) BETWEEN 12 AND 16 THEN 'Afternoon'
      WHEN EXTRACT(HOUR FROM watched_at) BETWEEN 17 AND 20 THEN 'Evening'
      ELSE 'Night'
    END                                                          AS time_of_day,

    -- ── Weekend Flag ─────────────────────────────────────────
    CASE
      WHEN EXTRACT(DAYOFWEEK FROM watched_at) IN (1, 7) THEN TRUE
      ELSE FALSE
    END                                                          AS is_weekend,

    -- ── Clean Title ──────────────────────────────────────────
    TRIM(
      REGEXP_REPLACE(
        REGEXP_REPLACE(video_title, r'[^\x20-\x7E]', ' '),  -- Remove non-ASCII
        r'\s{2,}', ' '                                        -- Collapse whitespace
      )
    )                                                            AS clean_title,

    -- ── Title Length as a proxy for content type ──────────────
    LENGTH(TRIM(video_title))                                   AS title_length

  FROM `your_project.yt_analytics.raw_watch_history`
  WHERE
    watched_at  IS NOT NULL
    AND video_title IS NOT NULL
    AND video_title != ''
    AND video_url LIKE '%youtube.com/watch%'
)

SELECT * EXCEPT(row_num)
FROM base
WHERE row_num = 1   -- Keep only first occurrence of exact duplicate
ORDER BY watched_at;

-- Quick check
SELECT COUNT(*) AS clean_row_count FROM `your_project.yt_analytics.cleaned_watch_history`;
