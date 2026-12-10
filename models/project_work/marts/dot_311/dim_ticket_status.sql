-- Ticket status dimension for DOT 311 service requests.
-- Grain: one row per distinct ticket status.

WITH stg_311 AS (
    SELECT * FROM {{ ref('stg_nyc_311_dot') }}
),

distinct_statuses AS (
    SELECT DISTINCT
        status AS status_name
    FROM stg_311
    WHERE status IS NOT NULL
),

ticket_status_dimension AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(['status_name']) }} AS ticket_status_key,
        status_name,
        LOWER(TRIM(status_name)) = 'closed' AS is_closed
    FROM distinct_statuses
),

-- Null placeholder row to handle NULL values (Kimball convention)
null_placeholder AS (
    SELECT
        '-1' AS ticket_status_key,
        CAST(NULL AS STRING) AS status_name,
        CAST(NULL AS BOOLEAN) AS is_closed
)

SELECT * FROM ticket_status_dimension
UNION ALL
SELECT * FROM null_placeholder