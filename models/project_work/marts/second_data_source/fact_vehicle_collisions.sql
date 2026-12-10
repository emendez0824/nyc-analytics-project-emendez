-- Fact table for NYPD motor vehicle collisions.
-- Grain: one row per unique motor vehicle collision.

WITH stg_crashes AS (
    SELECT * FROM {{ ref('stg_nyc_vehicle_crashes') }}
),

dim_date AS (
    SELECT date_key, full_date
    FROM {{ ref('dim_date') }}
    WHERE date_key != '-1'
),

dim_time_of_day AS (
    SELECT time_key, crash_time
    FROM {{ ref('dim_time_of_day') }}
    WHERE time_key != '-1'
),

dim_location AS (
    SELECT location_key, borough, zip
    FROM {{ ref('dim_location') }}
    WHERE location_key != '-1'
),

dim_crash_factor AS (
    SELECT crash_factor_key, primary_contributing_factor
    FROM {{ ref('dim_crash_factor') }}
    WHERE crash_factor_key != '-1'
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.collision_id']) }} AS collision_key,
    s.collision_id,

    -- Foreign keys (Kimball convention: default to '-1' when unmatched/NULL)
    COALESCE(d.date_key, '-1') AS crash_date_key,
    COALESCE(t.time_key, '-1') AS crash_time_key,
    COALESCE(l.location_key, '-1') AS location_key,
    COALESCE(cf.crash_factor_key, '-1') AS crash_factor_key,

    -- Measures
    1 AS crash_count,
    COALESCE(s.number_of_persons_injured, 0) AS persons_injured,
    COALESCE(s.number_of_persons_killed, 0) AS persons_killed,
    COALESCE(s.number_of_pedestrians_injured, 0) AS pedestrians_injured,
    COALESCE(s.number_of_pedestrians_killed, 0) AS pedestrians_killed,
    COALESCE(s.number_of_cyclist_injured, 0) AS cyclist_injured,
    COALESCE(s.number_of_cyclist_killed, 0) AS cyclist_killed,
    COALESCE(s.number_of_motorist_injured, 0) AS motorist_injured,
    COALESCE(s.number_of_motorist_killed, 0) AS motorist_killed

FROM stg_crashes s
LEFT JOIN dim_date d
    ON s.crash_date = d.full_date
LEFT JOIN dim_time_of_day t
    ON TRIM(CAST(s.crash_time AS STRING)) = t.crash_time
LEFT JOIN dim_location l
    ON COALESCE(s.borough, '__NULL__') = COALESCE(l.borough, '__NULL__')
   AND COALESCE(s.zip, '__NULL__') = COALESCE(l.zip, '__NULL__')
LEFT JOIN dim_crash_factor cf
    ON TRIM(CAST(s.contributing_factor_vehicle_1 AS STRING)) = cf.primary_contributing_factor