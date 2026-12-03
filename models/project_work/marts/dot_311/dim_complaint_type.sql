-- Complaint type dimension for DOT 311 service requests.
-- Grain: one row per distinct (complaint_type, descriptor) combination.

WITH stg_311 AS (
    SELECT * FROM {{ ref('stg_nyc_311_dot') }}
),

distinct_complaint_types AS (
    SELECT DISTINCT
        complaint_type,
        descriptor
    FROM stg_311
    WHERE complaint_type IS NOT NULL
),

enriched AS (
    SELECT
        complaint_type,
        descriptor,
        -- Derived category based on keywords in complaint_type and descriptor
        -- Includes streetlight and street sign categories aligned with project research questions
        CASE
            WHEN LOWER(complaint_type) LIKE '%street light%' OR LOWER(descriptor) LIKE '%light%' THEN 'streetlight'
            WHEN LOWER(complaint_type) LIKE '%street sign%' OR LOWER(descriptor) LIKE '%sign%' THEN 'street_sign'
            WHEN LOWER(descriptor) LIKE '%sidewalk%' THEN 'sidewalk'
            WHEN LOWER(descriptor) LIKE '%street%' THEN 'street'
            WHEN LOWER(descriptor) LIKE '%bike%' THEN 'bike'
            WHEN LOWER(descriptor) LIKE '%highway%' THEN 'highway'
            ELSE 'other'
        END AS issue_category
    FROM distinct_complaint_types
),

dim_complaint_type AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([
            'complaint_type', 'descriptor'
        ]) }} AS complaint_type_key,
        complaint_type,
        descriptor,
        issue_category
    FROM enriched
)

SELECT * FROM dim_complaint_type