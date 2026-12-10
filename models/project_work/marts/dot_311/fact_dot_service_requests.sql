-- Fact table for DOT 311 service requests.
-- Grain: one row per unique 311 service request.

WITH stg_311 AS (
    SELECT * FROM {{ ref('stg_nyc_311_dot') }}
),

dim_date AS (
    SELECT date_key, full_date
    FROM {{ ref('dim_date') }}
    WHERE date_key != '-1'
),

dim_location AS (
    SELECT location_key, borough, zip
    FROM {{ ref('dim_location') }}
    WHERE location_key != '-1'
),

dim_complaint_type AS (
    SELECT complaint_type_key, complaint_type, descriptor
    FROM {{ ref('dim_complaint_type') }}
    WHERE complaint_type_key != '-1'
),

dim_ticket_status AS (
    SELECT ticket_status_key, status_name
    FROM {{ ref('dim_ticket_status') }}
    WHERE ticket_status_key != '-1'
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.request_id']) }} AS service_request_key,
    s.request_id,

    -- Foreign keys (Kimball convention: default to '-1' when unmatched/NULL)
    COALESCE(d_created.date_key, '-1') AS created_date_key,
    COALESCE(d_closed.date_key, '-1') AS closed_date_key,
    COALESCE(l.location_key, '-1') AS location_key,
    COALESCE(c.complaint_type_key, '-1') AS complaint_type_key,
    COALESCE(ts.ticket_status_key, '-1') AS ticket_status_key,

    -- Measures
    CASE
        WHEN s.closed_date IS NOT NULL AND s.closed_date >= s.created_date
            THEN ROUND(TIMESTAMP_DIFF(s.closed_date, s.created_date, MINUTE) / 60.0, 2)
        ELSE CAST(NULL AS FLOAT64)
    END AS resolution_hours,
    1 AS ticket_count

FROM stg_311 s
LEFT JOIN dim_date d_created
    ON DATE(s.created_date) = d_created.full_date
LEFT JOIN dim_date d_closed
    ON DATE(s.closed_date) = d_closed.full_date
LEFT JOIN dim_location l
    ON COALESCE(s.borough, '__NULL__') = COALESCE(l.borough, '__NULL__')
   AND COALESCE(s.zip, '__NULL__') = COALESCE(l.zip, '__NULL__')
LEFT JOIN dim_complaint_type c
    ON COALESCE(s.complaint_type, '__NULL__') = COALESCE(c.complaint_type, '__NULL__')
   AND COALESCE(s.descriptor, '__NULL__') = COALESCE(c.descriptor, '__NULL__')
LEFT JOIN dim_ticket_status ts
    ON s.status = ts.status_name