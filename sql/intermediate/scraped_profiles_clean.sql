--lets clean scraped_profiles so it matches crm_contacts--
CREATE TABLE intermediate.scraped_profiles_clean AS
SELECT *
FROM raw.scraped_profiles;

--timestamps--
ALTER TABLE intermediate.scraped_profiles_clean
ALTER COLUMN scraped_at TYPE TIMESTAMPTZ
USING NULLIF(TRIM(scraped_at::text), '')::timestamptz;

--add new columns-split name into first and last names--
ALTER TABLE intermediate.scraped_profiles_clean
ADD COLUMN first_name TEXT,
ADD COLUMN last_name TEXT;

UPDATE intermediate.scraped_profiles_clean
SET
    first_name = SPLIT_PART(TRIM(name), ' ', 1),
    last_name = SPLIT_PART(TRIM(name), ' ', 2);

--clean linkedin url--
UPDATE intermediate.scraped_profiles_clean
SET profile_url = LOWER(
    RTRIM(
        SPLIT_PART(REPLACE(profile_url, 'www.', ''), '?', 1),
        '/'
    )
);

--add columns- split headline to name, company--
ALTER TABLE intermediate.scraped_profiles_clean
ADD COLUMN title TEXT,
ADD COLUMN company TEXT;

UPDATE intermediate.scraped_profiles_clean
SET
    title = TRIM((REGEXP_SPLIT_TO_ARRAY(headline, ' at | @ | \| '))[1]),
    company = TRIM((REGEXP_SPLIT_TO_ARRAY(headline, ' at | @ | \| '))[2]);

--clean abbreviations--
UPDATE intermediate.scraped_profiles_clean
SET title = CASE
    WHEN title = 'SWE' THEN 'Software Engineer'
    WHEN title = 'Data Eng.' THEN 'Data Engineer'
    WHEN title = 'Mktg Manager' THEN 'Marketing Manager'
    WHEN title = 'AE' THEN 'Account Executive'
    WHEN title = 'EM' THEN 'Engineering Manager'
    ELSE title
END
WHERE title IN ('SWE', 'Data Eng.', 'Mktg Manager', 'AE', 'EM');

--clean location--
UPDATE intermediate.scraped_profiles_clean
SET location = CASE
    WHEN REPLACE(location, ' Area', '') = 'Bangalore'
        THEN 'Bengaluru'
    WHEN REPLACE(location, ' Area', '') IN ('dubai', 'Dubai, UAE')
        THEN 'Dubai'
    WHEN REPLACE(location, ' Area', '') = 'London, UK'
        THEN 'London'
    WHEN REPLACE(location, ' Area', '') = 'Berlin, Germany'
        THEN 'Berlin'
    WHEN REPLACE(location, ' Area', '') = 'München'
        THEN 'Munich'
    ELSE REPLACE(location, ' Area', '')
END;

select * from intermediate.scraped_profiles_clean
limit 100;