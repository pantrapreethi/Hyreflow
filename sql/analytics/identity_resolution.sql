CREATE SCHEMA IF NOT EXISTS analytics;

-- STEP 2: Combine CRM, vendor and scraped profiles
-- Standardize column names across all three sources

CREATE OR REPLACE VIEW analytics.people_combined AS
SELECT
    'crm' AS source,
    id AS record_id,
    first_name,
    last_name,
    email AS email_1,
    NULL::TEXT AS email_2,
    phone,
    company,
    title,
    city AS location,
    NULL::TEXT AS linkedin_url,
    updated_at
FROM intermediate.crm_contacts_clean
UNION ALL
SELECT
    'vendor',
    id,
    first_name,
    last_name,
    email_1,
    email_2,
    NULL::TEXT,
    company,
    title,
    location,
    linkedin_url,
    updated_at
FROM intermediate.vendor_people_clean
UNION ALL
SELECT
    'scraped',
    id,
    first_name,
    last_name,
    NULL::TEXT,
    NULL::TEXT,
    NULL::TEXT,
    company,
    title,
    location,
    profile_url,
    scraped_at
FROM intermediate.scraped_profiles_clean;

select *
from analytics.people_combined;

-- STEP 3: Create standardized matching keys
-- Remove capitalization differences and name accents
CREATE OR REPLACE VIEW analytics.people_matching_keys AS
SELECT
    *,
    TRANSLATE(
        LOWER(TRIM(first_name || ' ' || last_name)),
        'éëü', 'eeu'
    ) AS name_key,
    LOWER(TRIM(company)) AS company_key,
    LOWER(TRIM(location)) AS location_key,
    LOWER(TRIM(email_1)) AS email_key_1,
    LOWER(TRIM(email_2)) AS email_key_2,
    LOWER(TRIM(linkedin_url)) AS linkedin_key
FROM analytics.people_combined;

select *
from analytics.people_combined;

-- STEP 4: Identify exact matches using LinkedIn and email
-- Check both primary and secondary email addresses

CREATE OR REPLACE VIEW analytics.person_matches AS
SELECT
    a.source AS source_1,
    a.record_id AS record_id_1,
    b.source AS source_2,
    b.record_id AS record_id_2,
    CASE
        WHEN a.linkedin_key = b.linkedin_key THEN 'linkedin'
        ELSE 'email'
    END AS match_type
FROM analytics.people_matching_keys a
JOIN analytics.people_matching_keys b
    ON (
        a.linkedin_key = b.linkedin_key
        OR a.email_key_1 IN (b.email_key_1, b.email_key_2)
        OR a.email_key_2 IN (b.email_key_1, b.email_key_2)
    )
WHERE (a.source, a.record_id) < (b.source, b.record_id);

-- STEP 5: Group directly and indirectly matched records
-- Recursive CTE connects CRM, vendor and scraped identities
-- Preserve unmatched records as individual groups

CREATE OR REPLACE VIEW analytics.person_groups AS
WITH RECURSIVE connections AS (

    SELECT
        record_id,
        record_id AS group_id
    FROM analytics.people_matching_keys

    UNION

    SELECT
        CASE
            WHEN c.record_id = m.record_id_1
                THEN m.record_id_2
            ELSE m.record_id_1
        END,
        c.group_id
    FROM connections c
    JOIN analytics.person_matches m
        ON c.record_id = m.record_id_1
        OR c.record_id = m.record_id_2
)
SELECT
    record_id,
    MIN(group_id) AS group_id
FROM connections
GROUP BY record_id;

-- attributes when email or LinkedIn matches are unavailable
-- Require matching name, company, location and job title

CREATE OR REPLACE VIEW analytics.additional_matches AS
WITH candidates AS (
    SELECT
        p.name_key,
        p.company_key,
        p.location_key,
        g.group_id,
        p.title,
        MAX(p.linkedin_key) OVER (
            PARTITION BY g.group_id
        ) AS linkedin
    FROM analytics.people_matching_keys p
    JOIN analytics.person_groups g
        ON p.record_id = g.record_id
)
SELECT
    MIN(group_id) AS group_1,
    MAX(group_id) AS group_2
FROM candidates
WHERE company_key IS NOT NULL
  AND location_key IS NOT NULL
  AND name_key IS NOT NULL
GROUP BY name_key, company_key, location_key
HAVING COUNT(DISTINCT group_id) = 2
   AND COUNT(DISTINCT linkedin) <= 1
   AND COUNT(DISTINCT title) = 1
   AND COUNT(DISTINCT group_id)
       FILTER (WHERE title IS NOT NULL) = 2;

-- STEP 7: Assign final person IDs
-- Consolidate additional matched identity groups

CREATE OR REPLACE VIEW analytics.final_person_groups AS
SELECT
    g.record_id,
    COALESCE(a.group_1, g.group_id) AS person_id
FROM analytics.person_groups g
LEFT JOIN analytics.additional_matches a
    ON g.group_id = a.group_2;

-- STEP 8: Create final person table
-- One row per resolved person
-- Select the most recent non-NULL value for each attribute
-- Use record_id to resolve identical timestamps
-- Create one consolidated record per person

-- Create one consolidated record per unique person
-- Prioritize the latest available non-NULL values
ALTER TABLE analytics.person AS
WITH combined AS (
    SELECT
        g.person_id,
        p.*
    FROM analytics.final_person_groups g
    JOIN analytics.people_combined p
        ON g.record_id = p.record_id
)
SELECT DISTINCT
    person_id,
    FIRST_VALUE(first_name) OVER (
        w ORDER BY first_name IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS first_name,
    FIRST_VALUE(last_name) OVER (
        w ORDER BY last_name IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS last_name,
    FIRST_VALUE(email_1) OVER (
        w ORDER BY email_1 IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS email,
    FIRST_VALUE(phone) OVER (
        w ORDER BY phone IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS phone,
    FIRST_VALUE(company) OVER (
        w ORDER BY company IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS company,
    FIRST_VALUE(title) OVER (
        w ORDER BY title IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS title,
    FIRST_VALUE(location) OVER (
        w ORDER BY location IS NULL, updated_at DESC NULLS LAST, record_id
    ) AS location,
    MAX(linkedin_url) OVER w AS linkedin_url,
    MAX(updated_at) OVER w AS updated_at
FROM combined
WINDOW w AS (PARTITION BY person_id);


-- Enforce one unique record per person

ALTER TABLE analytics.person
ADD PRIMARY KEY (person_id);

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT person_id) AS unique_people
FROM analytics.person;

SELECT *
FROM analytics.person;

-- STEP 9: Create person_source_map
-- Map every original source record to its resolved person
-- Recover the 31 removed CRM IDs using normalized email
--map vendor, scrapped records--
CREATE TABLE analytics.person_source_map AS
SELECT
    p.source,
    p.record_id,
    g.person_id
FROM analytics.people_combined p
JOIN analytics.final_person_groups g
    ON p.record_id = g.record_id
WHERE p.source IN ('vendor', 'scraped')
UNION ALL
-- Map all original CRM records, including removed duplicates
SELECT
    'crm' AS source,
    r.id AS record_id,
    g.person_id
FROM raw.crm_contacts r
JOIN intermediate.crm_contacts_clean c
    ON LOWER(TRIM(r.email)) = c.email
JOIN analytics.final_person_groups g
    ON c.id = g.record_id;


-- Ensure every source record is mapped only once

ALTER TABLE analytics.person_source_map
ADD PRIMARY KEY (source, record_id);


-- Ensure every mapping references an existing person

ALTER TABLE analytics.person_source_map
ALTER COLUMN person_id SET NOT NULL,
ADD CONSTRAINT fk_person_id
FOREIGN KEY (person_id)
REFERENCES analytics.person(person_id);


-- Restrict source values to the three permitted sources

ALTER TABLE analytics.person_source_map
ADD CONSTRAINT valid_source
CHECK (source IN ('vendor', 'crm', 'scraped'));

SELECT *
FROM analytics.person_source_map
LIMIT 100;

SELECT
    (
        SELECT COUNT(*) FROM analytics.person) AS unique_people,
    COUNT(*) AS total_mapped_records,
    COUNT(DISTINCT person_id) AS mapped_people,
    COUNT(*) FILTER (WHERE source = 'crm') AS crm_records,
    COUNT(*) FILTER (WHERE source = 'vendor') AS vendor_records,
    COUNT(*) FILTER (WHERE source = 'scraped') AS scraped_records
FROM analytics.person_source_map;



