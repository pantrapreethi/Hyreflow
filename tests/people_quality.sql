
--check count--
SELECT 'vendor' AS source, COUNT(*) AS total_records
FROM raw.vendor_people

UNION ALL

SELECT 'crm', COUNT(*)
FROM raw.crm_contacts

UNION ALL

SELECT 'scraped', COUNT(*)
FROM raw.scraped_profiles;

--check available fields--
SELECT DISTINCT jsonb_object_keys(payload) AS column_name
FROM raw.vendor_people
ORDER BY column_name;
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'raw'
AND table_name IN ('crm_contacts', 'scraped_profiles')
ORDER BY table_name, ordinal_position;

--check duplicates--

SELECT 'vendor' AS source, payload->>'id' AS id, COUNT(*) AS occurrences
FROM raw.vendor_people
GROUP BY 2
HAVING COUNT(*) > 1
UNION ALL

SELECT 'crm', id, COUNT(*)
FROM raw.crm_contacts
GROUP BY id
HAVING COUNT(*) > 1

UNION ALL

SELECT 'scraped', id, COUNT(*)
FROM raw.scraped_profiles
GROUP BY id
HAVING COUNT(*) > 1;


--check crm attributes--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(first_name), '') IS NULL) AS missing_first_name,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(last_name), '') IS NULL) AS missing_last_name,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(email), '') IS NULL) AS missing_email,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(phone), '') IS NULL) AS missing_phone,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(company), '') IS NULL) AS missing_company,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(title), '') IS NULL) AS missing_title,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(city), '') IS NULL) AS missing_city
FROM raw.crm_contacts;

--count -,n/a,N/A in crm---
SELECT
    COUNT(*) FILTER (WHERE phone = 'n/a') AS phone_lower_na,
    COUNT(*) FILTER (WHERE phone = 'N/A') AS phone_upper_na,
    COUNT(*) FILTER (WHERE phone = '-') AS phone_dash,

    COUNT(*) FILTER (WHERE company = 'n/a') AS company_lower_na,
    COUNT(*) FILTER (WHERE company = 'N/A') AS company_upper_na,
    COUNT(*) FILTER (WHERE company = '-') AS company_dash,

    COUNT(*) FILTER (WHERE city = 'n/a') AS city_lower_na,
    COUNT(*) FILTER (WHERE city = '-') AS city_dash

FROM raw.crm_contacts;

--check the 61 missing names--
SELECT id, first_name, last_name
FROM raw.crm_contacts
WHERE NULLIF(TRIM(first_name), '') IS NULL
AND TRIM(last_name) LIKE '% %';


--crm email , city case sensitive--
SELECT
    COUNT(email) AS total_emails,
    COUNT(*) FILTER (
        WHERE TRIM(email) !~*
        '^[^@\s]+@[^@\s]+\.[^@\s]+$'
    ) AS invalid_emails,
    COUNT(*) FILTER (
        WHERE email <> LOWER(email)
    ) AS uppercase_emails,
    COUNT(*) FILTER (
        WHERE email <> TRIM(email)
    ) AS whitespace_emails
FROM raw.crm_contacts
WHERE NULLIF(TRIM(email), '') IS NOT NULL;

SELECT
    city,
    LOWER(TRIM(city)) AS normalized_city,
    COUNT(*) AS affected_rows
FROM raw.crm_contacts
GROUP BY 1, 2
ORDER BY 2;

--check vendor email structure--
SELECT
    payload->'emails' AS emails,
    jsonb_typeof(payload->'emails') AS data_type
FROM raw.vendor_people
LIMIT 10;


--missing and duplicate ids--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(payload->>'record_id'), '') IS NULL
    ) AS missing_ids,
    COUNT(NULLIF(TRIM(payload->>'record_id'), ''))
        - COUNT(DISTINCT NULLIF(TRIM(payload->>'record_id'), ''))
        AS duplicate_ids
FROM raw.vendor_people;

--common seperator in headline--
SELECT
    REGEXP_REPLACE(
        LOWER(TRIM(headline)),
        '\s+at\s+|\s*@\s*|\s*\|\s*',
        ' at ',
        'g'
    ) AS normalized_headline,
    COUNT(*) FILTER (WHERE headline ~* '\s+at\s+') AS at_count,
    COUNT(*) FILTER (WHERE headline LIKE '%@%') AS symbol_count,
    COUNT(*) FILTER (WHERE headline LIKE '%|%') AS pipe_count,
    COUNT(*) AS total_count
FROM raw.scraped_profiles
GROUP BY 1
HAVING COUNT(DISTINCT headline) > 1
ORDER BY total_count DESC;

