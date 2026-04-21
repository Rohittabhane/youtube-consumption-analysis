-- =============================================================
-- 01_create_raw_table.sql
-- Load raw CSV into BigQuery and define schema
-- Run AFTER uploading watch_history.csv to a GCS bucket
-- =============================================================

-- Step 1: Create dataset
CREATE SCHEMA IF NOT EXISTS `your_project.yt_analytics`
OPTIONS(location = 'US');

-- Step 2: Create raw staging table (loaded from CSV via bq load or GCS)
CREATE OR REPLACE TABLE `your_project.yt_analytics.raw_watch_history`
(
  video_title    STRING,
  video_url      STRING,
  video_id       STRING,
  watched_at     TIMESTAMP,   -- BigQuery auto-parses "YYYY-MM-DD HH:MM:SS"
  raw_timestamp  STRING       -- Keep original for auditing
)
OPTIONS(
  description = 'Raw YouTube watch history loaded from Google Takeout HTML export'
);

-- ---------------------------------------------------------------
-- Load via bq CLI (run in your terminal, not BigQuery console):
-- ---------------------------------------------------------------
-- bq load \
--   --source_format=CSV \
--   --skip_leading_rows=1 \
--   --allow_quoted_newlines \
--   your_project:yt_analytics.raw_watch_history \
--   gs://your-bucket/watch_history.csv \
--   video_title:STRING,video_url:STRING,video_id:STRING,watched_at:TIMESTAMP,raw_timestamp:STRING

-- Step 3: Quick sanity check after load
SELECT
  COUNT(*)                                      AS total_rows,
  COUNTIF(watched_at IS NULL)                   AS null_timestamps,
  COUNTIF(video_title IS NULL OR video_title='') AS null_titles,
  MIN(watched_at)                               AS earliest_watch,
  MAX(watched_at)                               AS latest_watch
FROM `your_project.yt_analytics.raw_watch_history`;
