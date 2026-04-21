-- =============================================================
-- 04_analysis_queries.sql
-- Core Analysis: KPIs, Trends, Heatmap, Segmentation
-- Uses CTEs + Window Functions + Analytical Functions
-- =============================================================


-- ───────────────────────────────────────────────────────────────
-- QUERY 1: KPI Dashboard Metrics
-- ───────────────────────────────────────────────────────────────
WITH daily_counts AS (
  SELECT watch_date, COUNT(*) AS videos_watched
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY watch_date
),
peak_hour AS (
  SELECT watch_hour, COUNT(*) AS cnt
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY watch_hour
  ORDER BY cnt DESC LIMIT 1
),
top_category AS (
  SELECT content_category, COUNT(*) AS cnt
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY content_category
  ORDER BY cnt DESC LIMIT 1
),
binge_stats AS (
  SELECT AVG(binge_score) AS avg_binge_score, MAX(binge_score) AS max_binge_score
  FROM `yt-analytics-491011.yt_analytics.session_summary`
)

SELECT
  (SELECT COUNT(*)   FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`)         AS total_videos_watched,
  (SELECT COUNT(DISTINCT DATE(watched_at)) FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`) AS total_active_days,
  (SELECT ROUND(AVG(videos_watched), 1) FROM daily_counts)                         AS avg_daily_videos,
  (SELECT MAX(videos_watched) FROM daily_counts)                                    AS peak_day_videos,
  (SELECT watch_hour FROM peak_hour)                                                AS peak_hour_of_day,
  (SELECT content_category FROM top_category)                                       AS most_watched_category,
  (SELECT ROUND(avg_binge_score, 2) FROM binge_stats)                              AS avg_binge_score,
  (SELECT MAX(binge_score) FROM binge_stats)                                        AS max_binge_score,
  (SELECT COUNT(DISTINCT session_id) FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`) AS total_sessions;


-- ───────────────────────────────────────────────────────────────
-- QUERY 2: Most Watched Videos (Top 20)
-- ───────────────────────────────────────────────────────────────
SELECT
  clean_title                        AS video_title,
  content_category,
  COUNT(*)                           AS watch_count,
  ROUND(COUNT(*) * 100.0 /
    SUM(COUNT(*)) OVER (), 2)        AS pct_of_total
FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
GROUP BY clean_title, content_category
ORDER BY watch_count DESC
LIMIT 20;


-- ───────────────────────────────────────────────────────────────
-- QUERY 3: Monthly Trend Analysis (with MoM growth)
-- ───────────────────────────────────────────────────────────────
WITH monthly AS (
  SELECT
    watch_year,
    watch_month,
    month_name,
    FORMAT_DATE('%Y-%m', watch_date)              AS year_month,
    COUNT(*)                                       AS videos_watched,
    COUNT(DISTINCT watch_date)                     AS active_days,
    COUNT(DISTINCT session_id)                     AS sessions
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY watch_year, watch_month, month_name, year_month
)

SELECT
  *,
  ROUND(videos_watched / NULLIF(active_days, 0), 1)   AS avg_per_active_day,
  LAG(videos_watched) OVER (ORDER BY year_month)       AS prev_month_count,
  ROUND(
    (videos_watched - LAG(videos_watched) OVER (ORDER BY year_month))
    * 100.0 / NULLIF(LAG(videos_watched) OVER (ORDER BY year_month), 0),
  1)                                                    AS mom_growth_pct
FROM monthly
ORDER BY year_month;


-- ───────────────────────────────────────────────────────────────
-- QUERY 4: Hourly Activity Distribution (for line chart)
-- ───────────────────────────────────────────────────────────────
SELECT
  dt.hour_label,
  dt.time_of_day,
  dt.hour_bucket,
  COUNT(f.video_id)                              AS total_watches,
  ROUND(COUNT(f.video_id) * 100.0 /
    SUM(COUNT(f.video_id)) OVER (), 2)           AS pct_share,
  ROUND(AVG(COUNT(f.video_id)) OVER (
    ORDER BY f.watch_hour
    ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
  ), 0)                                          AS rolling_3hr_avg
FROM `yt-analytics-491011.yt_analytics.fact_watch_activity` f
JOIN `yt-analytics-491011.yt_analytics.dim_time` dt
  ON f.watch_hour = dt.time_key
GROUP BY dt.hour_label, dt.time_of_day, dt.hour_bucket, f.watch_hour
ORDER BY f.watch_hour;


-- ───────────────────────────────────────────────────────────────
-- QUERY 5: Day-of-Week Analysis
-- ───────────────────────────────────────────────────────────────
SELECT
  day_of_week_num,
  day_of_week_name,
  COUNT(*)                                       AS total_watches,
  COUNT(DISTINCT watch_date)                     AS total_days_sampled,
  ROUND(COUNT(*) / COUNT(DISTINCT watch_date), 1) AS avg_per_day,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_share
FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
GROUP BY day_of_week_num, day_of_week_name
ORDER BY day_of_week_num;


-- ───────────────────────────────────────────────────────────────
-- QUERY 6: Day × Hour Heatmap (Power BI matrix source)
-- ───────────────────────────────────────────────────────────────
SELECT
  day_of_week_name,
  day_of_week_num,
  watch_hour,
  COUNT(*)                                       AS watch_count,
  -- Normalised score for heatmap colour scale (0–100)
  ROUND(
    COUNT(*) * 100.0 /
    MAX(COUNT(*)) OVER (),
  1)                                             AS intensity_score
FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
GROUP BY day_of_week_name, day_of_week_num, watch_hour
ORDER BY day_of_week_num, watch_hour;


-- ───────────────────────────────────────────────────────────────
-- QUERY 7: Content Category Breakdown
-- ───────────────────────────────────────────────────────────────
SELECT
  content_category,
  COUNT(*)                                       AS video_count,
  COUNT(DISTINCT watch_date)                     AS active_days,
  COUNT(DISTINCT session_id)                     AS sessions,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_of_total,
  ROUND(AVG(binge_score), 1)                    AS avg_binge_score_in_cat
FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
GROUP BY content_category
ORDER BY video_count DESC;


-- ───────────────────────────────────────────────────────────────
-- QUERY 8: Behavioral Segmentation (Light / Moderate / Heavy user)
-- Based on daily viewing volume per period
-- ───────────────────────────────────────────────────────────────
WITH daily AS (
  SELECT watch_date, COUNT(*) AS daily_count
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY watch_date
),
labelled AS (
  SELECT
    watch_date,
    daily_count,
    CASE
      WHEN daily_count <= 3  THEN 'Light (1–3 videos)'
      WHEN daily_count <= 10 THEN 'Moderate (4–10 videos)'
      WHEN daily_count <= 20 THEN 'Heavy (11–20 videos)'
      ELSE 'Binge Day (21+)'
    END AS user_segment
  FROM daily
)

SELECT
  user_segment,
  COUNT(*)                                       AS day_count,
  SUM(daily_count)                               AS total_videos,
  ROUND(AVG(daily_count), 1)                    AS avg_daily_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_of_days
FROM labelled
GROUP BY user_segment
ORDER BY MIN(daily_count);


-- ───────────────────────────────────────────────────────────────
-- QUERY 9: Session-Level Insights
-- ───────────────────────────────────────────────────────────────
SELECT
  binge_category,
  COUNT(*)                                       AS session_count,
  ROUND(AVG(binge_score), 1)                   AS avg_videos_per_session,
  ROUND(AVG(session_duration_mins), 0)          AS avg_duration_mins,
  MAX(binge_score)                               AS max_videos_in_session,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_of_sessions
FROM `yt-analytics-491011.yt_analytics.session_summary`
GROUP BY binge_category
ORDER BY avg_videos_per_session DESC;


-- ───────────────────────────────────────────────────────────────
-- QUERY 10: 7-Day Rolling Average (Trend smoothing)
-- ───────────────────────────────────────────────────────────────
WITH daily AS (
  SELECT watch_date, COUNT(*) AS daily_count
  FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`
  GROUP BY watch_date
)

SELECT
  watch_date,
  daily_count,
  ROUND(AVG(daily_count) OVER (
    ORDER BY watch_date
    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
  ), 1)                                          AS rolling_7d_avg,
  ROUND(AVG(daily_count) OVER (
    ORDER BY watch_date
    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
  ), 1)                                          AS rolling_30d_avg,
  -- Cumulative total
  SUM(daily_count) OVER (ORDER BY watch_date)   AS cumulative_total
FROM daily
ORDER BY watch_date;
