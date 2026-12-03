-- Clean and standardize NYPD motor vehicle collisions data
-- One row per unique collision

WITH source AS (
    SELECT * FROM {{ source('raw', 'source_nypd_collisions') }}
),

cleaned AS (
    SELECT
        -- Keep all other columns from source except the ones we are cleaning or casting below
        * EXCEPT (
            collision_id,
            crash_date,
            zip_code,
            borough,
            latitude,
            longitude,
            number_of_cyclist_injured,
            number_of_cyclist_killed,
            number_of_motorist_injured,
            number_of_motorist_killed
        ),

        -- Identifier
        CAST(collision_id AS STRING) AS collision_id,

        -- Date: cast timestamp to DATE for conformed dim_date
        CAST(crash_date AS DATE) AS crash_date,

        -- Location: rename zip_code to zip and apply the same normalization as stg_nyc_311_dot
        CASE
            WHEN UPPER(TRIM(CAST(zip_code AS STRING))) IN ('N/A', 'NA') THEN NULL
            WHEN UPPER(TRIM(CAST(zip_code AS STRING))) = 'ANONYMOUS' THEN 'Anonymous'
            WHEN LENGTH(CAST(zip_code AS STRING)) = 5 THEN CAST(zip_code AS STRING)
            WHEN LENGTH(CAST(zip_code AS STRING)) = 9 THEN CAST(zip_code AS STRING)
            WHEN LENGTH(CAST(zip_code AS STRING)) = 10
                AND REGEXP_CONTAINS(CAST(zip_code AS STRING), r'^\d{5}-\d{4}')
                THEN CAST(zip_code AS STRING)
            ELSE NULL
        END AS zip,

        -- Location: standardize borough to match stg_nyc_311_dot
        CASE
            WHEN UPPER(TRIM(borough)) IN ('MANHATTAN', 'NEW YORK COUNTY') THEN 'Manhattan'
            WHEN UPPER(TRIM(borough)) IN ('BRONX', 'THE BRONX') THEN 'Bronx'
            WHEN UPPER(TRIM(borough)) IN ('BROOKLYN', 'KINGS COUNTY') THEN 'Brooklyn'
            WHEN UPPER(TRIM(borough)) IN ('QUEENS', 'QUEEN', 'QUEENS COUNTY') THEN 'Queens'
            WHEN UPPER(TRIM(borough)) IN ('STATEN ISLAND', 'RICHMOND COUNTY') THEN 'Staten Island'
            ELSE 'UNKNOWN or CITYWIDE'
        END AS borough,

        -- Cast numeric fields that were ingested as STRING by Socrata
        SAFE_CAST(latitude AS DECIMAL) AS latitude,
        SAFE_CAST(longitude AS DECIMAL) AS longitude,
        SAFE_CAST(number_of_cyclist_injured AS INT64) AS number_of_cyclist_injured,
        SAFE_CAST(number_of_cyclist_killed AS INT64) AS number_of_cyclist_killed,
        SAFE_CAST(number_of_motorist_injured AS INT64) AS number_of_motorist_injured,
        SAFE_CAST(number_of_motorist_killed AS INT64) AS number_of_motorist_killed,

        -- Metadata
        CURRENT_TIMESTAMP() AS stg_loaded_at

    FROM source

    -- Filter out rows missing primary ID or crash date
    WHERE collision_id IS NOT NULL
        AND crash_date IS NOT NULL

    -- Deduplicate on collision_id
    QUALIFY ROW_NUMBER() OVER (PARTITION BY collision_id ORDER BY crash_date DESC) = 1
)

SELECT * FROM cleaned