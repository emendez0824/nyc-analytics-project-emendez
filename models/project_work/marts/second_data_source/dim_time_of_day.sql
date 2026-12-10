-- Time of day dimension for NYPD motor vehicle collisions.
-- Grain: one row per distinct crash_time value.

WITH stg_crashes AS (
    SELECT * FROM {{ ref('stg_nyc_vehicle_crashes') }}
),

distinct_times AS (
    SELECT DISTINCT
        TRIM(CAST(crash_time AS STRING)) AS crash_time
    FROM stg_crashes
    WHERE crash_time IS NOT NULL
      AND TRIM(CAST(crash_time AS STRING)) != ''
),

parsed_times AS (
    SELECT
        crash_time,
        SAFE_CAST(SPLIT(crash_time, ':')[SAFE_OFFSET(0)] AS INT64) AS hour_24
    FROM distinct_times
),

time_dimension AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['crash_time']) }} AS time_key,
        crash_time,
        hour_24,
        CASE
            WHEN hour_24 IS NULL THEN CAST(NULL AS BOOLEAN)
            WHEN hour_24 >= 18 OR hour_24 < 6 THEN TRUE
            ELSE FALSE
        END AS is_nighttime_flag
    FROM parsed_times
),

-- Null placeholder row to handle NULL values (Kimball convention)
null_placeholder AS (
    SELECT
        '-1' AS time_key,
        CAST(NULL AS STRING) AS crash_time,
        CAST(NULL AS INT64) AS hour_24,
        CAST(NULL AS BOOLEAN) AS is_nighttime_flag
)

SELECT * FROM time_dimension
UNION ALL
SELECT * FROM null_placeholder