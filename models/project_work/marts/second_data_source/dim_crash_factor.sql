-- Crash contributing factor dimension for NYPD motor vehicle collisions.
-- Grain: one row per distinct primary contributing factor.

WITH stg_crashes AS (
    SELECT * FROM {{ ref('stg_nyc_vehicle_crashes') }}
),

distinct_factors AS (
    SELECT DISTINCT
        TRIM(CAST(contributing_factor_vehicle_1 AS STRING)) AS primary_contributing_factor
    FROM stg_crashes
    WHERE contributing_factor_vehicle_1 IS NOT NULL
      AND TRIM(CAST(contributing_factor_vehicle_1 AS STRING)) != ''
),

crash_factor_dimension AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['primary_contributing_factor']) }} AS crash_factor_key,
        primary_contributing_factor,
        CASE
            WHEN LOWER(primary_contributing_factor) LIKE '%failure to yield%' THEN TRUE
            ELSE FALSE
        END AS is_failure_to_yield_flag
    FROM distinct_factors
),

-- Null placeholder row to handle NULL values (Kimball convention)
null_placeholder AS (
    SELECT
        '-1' AS crash_factor_key,
        CAST(NULL AS STRING) AS primary_contributing_factor,
        CAST(NULL AS BOOLEAN) AS is_failure_to_yield_flag
)

SELECT * FROM crash_factor_dimension
UNION ALL
SELECT * FROM null_placeholder