-- =============================================================
-- 03_feature_engineering.sql
-- Session Detection · Binge Score · Content Category
-- All logic implemented in BigQuery SQL
-- =============================================================

-- ---------------------------------------------------------------
-- STEP 1: Session Detection
-- A new session starts when the gap between consecutive watches
-- exceeds 30 minutes (configurable via the threshold CTE).
-- ---------------------------------------------------------------
CREATE OR REPLACE TABLE `your_project.yt_analytics.watch_sessions` AS

WITH params AS (
  SELECT 30 AS session_gap_minutes   -- Tune this threshold as needed
),

lagged AS (
  SELECT
    *,
    LAG(watched_at) OVER (ORDER BY watched_at)          AS prev_watched_at,
    TIMESTAMP_DIFF(
      watched_at,
      LAG(watched_at) OVER (ORDER BY watched_at),
      MINUTE
    )                                                    AS mins_since_prev
  FROM `your_project.yt_analytics.cleaned_watch_history`
),

session_flags AS (
  SELECT
    *,
    -- Flag the start of a new session
    CASE
      WHEN mins_since_prev IS NULL
        OR mins_since_prev > (SELECT session_gap_minutes FROM params)
      THEN 1
      ELSE 0
    END AS is_new_session
  FROM lagged
),

session_ids AS (
  SELECT
    *,
    -- Cumulative sum of session-start flags = session ID
    SUM(is_new_session) OVER (ORDER BY watched_at ROWS UNBOUNDED PRECEDING) AS session_id
  FROM session_flags
)

SELECT
  video_title,
  video_url,
  video_id,
  watched_at,
  watch_date,
  watch_year,
  watch_month,
  month_name,
  watch_week,
  day_of_week_num,
  day_of_week_name,
  watch_hour,
  watch_minute,
  time_of_day,
  is_weekend,
  clean_title,
  title_length,
  session_id,
  mins_since_prev,
  is_new_session
FROM session_ids;


-- ---------------------------------------------------------------
-- STEP 2: Session Summary Table (Binge Score)
-- Binge Score = number of videos watched in a session
-- Heavy binge = 5+ videos in one session
-- ---------------------------------------------------------------
CREATE OR REPLACE TABLE `your_project.yt_analytics.session_summary` AS

SELECT
  session_id,
  MIN(watched_at)                              AS session_start,
  MAX(watched_at)                              AS session_end,
  TIMESTAMP_DIFF(MAX(watched_at), MIN(watched_at), MINUTE) AS session_duration_mins,
  COUNT(*)                                     AS videos_in_session,
  COUNT(*)                                     AS binge_score,          -- Alias for clarity
  CASE
    WHEN COUNT(*) >= 10 THEN 'Heavy Binge'
    WHEN COUNT(*) BETWEEN 5 AND 9 THEN 'Moderate Binge'
    WHEN COUNT(*) BETWEEN 2 AND 4 THEN 'Light Binge'
    ELSE 'Single View'
  END                                          AS binge_category,
  STRING_AGG(clean_title, ' | ' ORDER BY watched_at LIMIT 5) AS first_5_titles
FROM `your_project.yt_analytics.watch_sessions`
GROUP BY session_id;


-- ---------------------------------------------------------------
-- STEP 3: Content Category using Keyword Matching (SQL NLP)
-- Uses REGEXP_CONTAINS for flexible multi-keyword matching
-- ---------------------------------------------------------------
CREATE OR REPLACE TABLE `your_project.yt_analytics.fact_watch_activity` AS

SELECT
  ws.*,

  -- ── Content Category ─────────────────────────────────────
  CASE
    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(python|sql|javascript|typescript|react|node|django|flask|pandas|numpy|machine learning|deep learning|neural|tensorflow|pytorch|llm|gpt|ai|artificial intelligence|data science|data analyst|etl|bigquery|dbt|spark|kafka|airflow|docker|kubernetes|api|github|coding|programming|developer|software engineer|tutorial|course|bootcamp)\b')
      THEN 'Tech & Programming'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(finance|investing|stock|market|crypto|bitcoin|ethereum|trading|portfolio|mutual fund|sip|nifty|sensex|equity|dividend|economy|gdp|rbi|budget|tax|nse|bse|inflation|interest rate)\b')
      THEN 'Finance & Investing'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(cricket|football|soccer|ipl|bcci|fifa|nba|f1|formula|tennis|sport|match|highlight|goal|wicket|over|batting|bowling|t20|odi|test match|live|score)\b')
      THEN 'Sports'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(movie|film|trailer|review|cinema|bollywood|hollywood|netflix|series|episode|season|anime|web series|ott|imdb|actor|actress|director|oscar|awards|release)\b')
      THEN 'Entertainment & Media'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(music|song|rap|hip hop|beats|album|playlist|cover|live performance|concert|remix|classical|bollywood music|lofi|acoustic|guitar|piano|singer|lyrics)\b')
      THEN 'Music'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(news|politics|government|modi|rahul|bjp|congress|election|parliament|policy|law|sc|supreme court|current affairs|debate|interview|journalist|world affairs|war|conflict|geopolitics)\b')
      THEN 'News & Politics'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(health|fitness|workout|gym|yoga|diet|nutrition|meditation|mental health|weight loss|cardio|exercise|running|bodybuilding|protein|calories|wellness)\b')
      THEN 'Health & Fitness'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(travel|vlog|trip|tour|explore|destination|hotel|flight|backpack|adventure|trek|hiking|places|abroad|europe|usa|japan|india travel|road trip)\b')
      THEN 'Travel & Vlog'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(cooking|recipe|food|chef|restaurant|kitchen|baking|taste|biryani|curry|snack|meal|breakfast|lunch|dinner|street food|mukbang)\b')
      THEN 'Food & Cooking'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(comedy|funny|laugh|prank|meme|standup|roast|sketch|skit|lol|humor)\b')
      THEN 'Comedy'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(gaming|game|playthrough|gameplay|minecraft|gta|valorant|pubg|esports|stream|twitch|ps5|xbox|review|unboxing|tech review|gadget|phone|iphone|samsung)\b')
      THEN 'Gaming & Tech Reviews'

    WHEN REGEXP_CONTAINS(LOWER(ws.clean_title), r'\b(lecture|exam|study|education|ncert|upsc|jee|neet|class|school|college|university|mba|cat|chapter|topic|learn|explanation|concept|book)\b')
      THEN 'Education'

    ELSE 'Other / Uncategorised'
  END                                          AS content_category,

  -- Join session binge score
  ss.binge_score,
  ss.binge_category,
  ss.session_duration_mins

FROM `your_project.yt_analytics.watch_sessions` ws
LEFT JOIN `your_project.yt_analytics.session_summary` ss
  ON ws.session_id = ss.session_id;
