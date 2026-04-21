-- =============================================================
-- 04_data_model_star_schema.sql
-- Star Schema: Fact + 3 Dimension Tables
-- =============================================================


-- ---------------------------------------------------------------
-- DIM 1: Date Dimension
-- Pre-built calendar table for all dates in the dataset
-- ---------------------------------------------------------------
CREATE OR REPLACE TABLE `yt-analytics-491011.yt_analytics.dim_date` AS

WITH date_spine AS (
  SELECT
    date_val
  FROM UNNEST(
    GENERATE_DATE_ARRAY(
      (SELECT MIN(watch_date) FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`),
      (SELECT MAX(watch_date) FROM `yt-analytics-491011.yt_analytics.fact_watch_activity`),
      INTERVAL 1 DAY
    )
  ) AS date_val
)

SELECT
  FORMAT_DATE('%Y%m%d', date_val)               AS date_key,     -- PK: '20240115'
  date_val                                       AS full_date,
  EXTRACT(YEAR  FROM date_val)                  AS year,
  EXTRACT(MONTH FROM date_val)                  AS month_num,
  FORMAT_DATE('%B', date_val)                    AS month_name,
  FORMAT_DATE('%b', date_val)                    AS month_abbr,
  EXTRACT(WEEK  FROM date_val)                  AS week_of_year,
  EXTRACT(DAY   FROM date_val)                  AS day_of_month,
  EXTRACT(DAYOFWEEK FROM date_val)              AS day_of_week_num,  -- 1=Sun
  FORMAT_DATE('%A', date_val)                    AS day_of_week_name,
  FORMAT_DATE('%a', date_val)                    AS day_of_week_abbr,
  CASE WHEN EXTRACT(DAYOFWEEK FROM date_val) IN (1,7) THEN TRUE ELSE FALSE END AS is_weekend,
  EXTRACT(QUARTER FROM date_val)                AS quarter_num,
  CONCAT('Q', EXTRACT(QUARTER FROM date_val))   AS quarter_label,
  FORMAT_DATE('%Y-Q%Q', date_val)               AS year_quarter,
  FORMAT_DATE('%Y-%m', date_val)                AS year_month
FROM date_spine;


-- ---------------------------------------------------------------
-- DIM 2: Time Dimension (hour-level granularity)
-- ---------------------------------------------------------------
CREATE OR REPLACE TABLE `yt-analytics-491011.yt_analytics.dim_time` AS

SELECT
  hour_val                                       AS time_key,   -- PK: 0..23
  LPAD(CAST(hour_val AS STRING), 2, '0')        AS hour_label, -- "00".."23"
  CASE
    WHEN hour_val BETWEEN  5 AND 11 THEN 'Morning'
    WHEN hour_val BETWEEN 12 AND 16 THEN 'Afternoon'
    WHEN hour_val BETWEEN 17 AND 20 THEN 'Evening'
    ELSE 'Night'
  END                                            AS time_of_day,
  CASE
    WHEN hour_val BETWEEN  5 AND 11 THEN 1
    WHEN hour_val BETWEEN 12 AND 16 THEN 2
    WHEN hour_val BETWEEN 17 AND 20 THEN 3
    ELSE 4
  END                                            AS time_of_day_sort,
  CASE
    WHEN hour_val BETWEEN  6 AND  8 THEN 'Early Morning'
    WHEN hour_val BETWEEN  9 AND 11 THEN 'Mid Morning'
    WHEN hour_val BETWEEN 12 AND 13 THEN 'Lunch'
    WHEN hour_val BETWEEN 14 AND 17 THEN 'Afternoon'
    WHEN hour_val BETWEEN 18 AND 20 THEN 'Prime Time'
    WHEN hour_val BETWEEN 21 AND 23 THEN 'Late Night'
    ELSE 'Midnight / Early Hours'
  END                                            AS hour_bucket
FROM UNNEST(GENERATE_ARRAY(0, 23)) AS hour_val;


-- ---------------------------------------------------------------
-- DIM 3: Content Category Dimension
-- ---------------------------------------------------------------
-- Fixed: BigQuery does not support VALUES() constructor in FROM clause
-- Solution: Use UNION ALL of SELECT statements instead

CREATE OR REPLACE TABLE `yt_analytics.dim_content_category` AS

SELECT ROW_NUMBER() OVER (ORDER BY category_name) AS category_key, category_name, description
FROM (
  SELECT 'Tech & Programming'    AS category_name, 'Coding tutorials, CS concepts, data science, ML/AI, tools'   AS description UNION ALL
  SELECT 'Finance & Investing',                     'Stocks, crypto, personal finance, markets, economy'          UNION ALL
  SELECT 'Sports',                                  'Cricket, football, F1, live matches, highlights'             UNION ALL
  SELECT 'Entertainment & Media',                   'Movies, series, trailers, reviews, OTT content'             UNION ALL
  SELECT 'Music',                                   'Songs, albums, live performances, covers, playlists'        UNION ALL
  SELECT 'News & Politics',                         'Current affairs, government, elections, world news'         UNION ALL
  SELECT 'Health & Fitness',                        'Workouts, yoga, diet, mental health, wellness'             UNION ALL
  SELECT 'Travel & Vlog',                           'Travel diaries, destinations, vlogs, adventure'            UNION ALL
  SELECT 'Food & Cooking',                          'Recipes, restaurant reviews, cooking tutorials'            UNION ALL
  SELECT 'Comedy',                                  'Stand-up, sketches, pranks, memes, funny videos'          UNION ALL
  SELECT 'Gaming & Tech Reviews',                   'Game playthroughs, gadget reviews, unboxing, tech news'   UNION ALL
  SELECT 'Education',                               'Lectures, exams, UPSC, JEE, academic content'            UNION ALL
  SELECT 'Other / Uncategorised',                   'Videos not matching any specific category'
);