CREATE TABLE intermediate.vendor_people_clean AS
SELECT *
FROM raw.vendor_people;

--check structure--
SELECT *
FROM intermediate.vendor_people_clean
LIMIT 5;

--extract from jasonb--
ALTER TABLE intermediate.vendor_people_clean
ADD COLUMN id TEXT,
ADD COLUMN full_name TEXT,
ADD COLUMN emails JSONB,
ADD COLUMN title TEXT,
ADD COLUMN company TEXT,
ADD COLUMN location TEXT,
ADD COLUMN linkedin_url TEXT,
ADD COLUMN updated_at TIMESTAMPTZ;

UPDATE intermediate.vendor_people_clean
SET
    id = payload ->> 'id',
    full_name = payload ->> 'full_name',
    emails = payload -> 'emails',
    title = payload -> 'job' ->> 'title',
    company = payload -> 'job' ->> 'company',
    location = payload ->> 'location',
    linkedin_url = payload ->> 'linkedin_url',
    updated_at = (payload ->> 'updated_at')::timestamptz;

--add columns-split name--
ALTER TABLE intermediate.vendor_people_clean
ADD COLUMN first_name TEXT,
ADD COLUMN last_name TEXT;

UPDATE intermediate.vendor_people_clean
SET
    first_name = SPLIT_PART(TRIM(full_name), ' ', 1),
    last_name = SPLIT_PART(TRIM(full_name), ' ', 2);

--extract emails(there are 2 emails in some)--
ALTER TABLE intermediate.vendor_people_clean
ADD COLUMN email_1 TEXT,
ADD COLUMN email_2 TEXT;

UPDATE intermediate.vendor_people_clean
SET
    email_1 = LOWER(TRIM(emails ->> 0)),
    email_2 = LOWER(TRIM(emails ->> 1));

--clean linkedin--
UPDATE intermediate.vendor_people_clean
SET linkedin_url = 'https://' ||
    RTRIM(
        SPLIT_PART(
            REGEXP_REPLACE(
                LOWER(TRIM(linkedin_url)),
                '^(https?://)?(www\.)?', ''
            ), '?', 1
        ), '/'
    )
WHERE linkedin_url IS NOT NULL;

--clean job titles--
UPDATE intermediate.vendor_people_clean
SET title = CASE LOWER(TRIM(title))
    WHEN 'swe' THEN 'Software Engineer'
    WHEN 'data eng.' THEN 'Data Engineer'
    WHEN 'mktg manager' THEN 'Marketing Manager'
    WHEN 'ae' THEN 'Account Executive'
    WHEN 'em' THEN 'Engineering Manager'
    ELSE title
END;

--clean location(239 nullrows)--
UPDATE intermediate.vendor_people_clean
SET location = CASE LOWER(TRIM(location))
    WHEN 'bangalore' THEN 'Bengaluru'
    WHEN 'bengaluru' THEN 'Bengaluru'
    WHEN 'dubai' THEN 'Dubai'
    WHEN 'dubai, uae' THEN 'Dubai'
    WHEN 'london, uk' THEN 'London'
    WHEN 'london' THEN 'London'
    WHEN 'berlin, germany' THEN 'Berlin'
    WHEN 'berlin' THEN 'Berlin'
    WHEN 'münchen' THEN 'Munich'
    WHEN 'munich' THEN 'Munich'
    WHEN 'abu dhabi' THEN 'Abu Dhabi'
    WHEN 'riyadh' THEN 'Riyadh'
    ELSE location
END;

--empty to null--
UPDATE intermediate.vendor_people_clean
SET
    first_name   = NULLIF(TRIM(first_name), ''),
    last_name    = NULLIF(TRIM(last_name), ''),
    email_1      = NULLIF(TRIM(email_1), ''),
    email_2      = NULLIF(TRIM(email_2), ''),
    title        = NULLIF(TRIM(title), ''),
    company      = NULLIF(TRIM(company), ''),
    location     = NULLIF(TRIM(location), ''),
    linkedin_url = NULLIF(TRIM(linkedin_url), '');

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(email_1) AS primary_emails,
    COUNT(email_2) AS secondary_emails,
    COUNT(*) FILTER (WHERE linkedin_url IS NULL) AS missing_linkedin,
    COUNT(*) FILTER (WHERE location IS NULL) AS missing_locations,
    COUNT(*) FILTER (WHERE updated_at IS NULL) AS missing_timestamps,
    COUNT(DISTINCT location) AS unique_locations
FROM intermediate.vendor_people_clean;
