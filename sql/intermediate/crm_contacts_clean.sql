CREATE TABLE intermediate.crm_contacts_clean AS
SELECT *
FROM raw.crm_contacts;

--timestamp--
ALTER TABLE intermediate.crm_contacts_clean
ALTER COLUMN created_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(created_at::text), '')::timestamptz,
ALTER COLUMN updated_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(updated_at::text), '')::timestamptz;

--missing values to null--
UPDATE intermediate.crm_contacts_clean
SET
    first_name = CASE
        WHEN LOWER(TRIM(first_name)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(first_name) END,
    last_name = CASE
        WHEN LOWER(TRIM(last_name)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(last_name) END,
    email = CASE
        WHEN LOWER(TRIM(email)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(email) END,
    phone = CASE
        WHEN LOWER(TRIM(phone)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(phone) END,
    company = CASE
        WHEN LOWER(TRIM(company)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(company) END,
    title = CASE
        WHEN LOWER(TRIM(title)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(title) END,
    city = CASE
        WHEN LOWER(TRIM(city)) IN ('', 'n/a', 'null', '-')
        THEN NULL ELSE TRIM(city) 
        END;

--fix first name and last name(61rows)--
UPDATE intermediate.crm_contacts_clean
SET
    first_name = TRIM(SPLIT_PART(last_name, ',', 2)),
    last_name = INITCAP(TRIM(SPLIT_PART(last_name, ',', 1)))
WHERE first_name IS NULL
  AND last_name LIKE '%,%';

--standardize email--
UPDATE intermediate.crm_contacts_clean
SET email = LOWER(TRIM(email));

--clean phonenumbers(748 rows)--
UPDATE intermediate.crm_contacts_clean
SET phone = CASE
    WHEN LENGTH(REGEXP_REPLACE(phone, '[^0-9]', '', 'g')) = 11
        THEN '+' || REGEXP_REPLACE(phone, '[^0-9]', '', 'g')
    ELSE REGEXP_REPLACE(phone, '[^0-9]', '', 'g')
END
WHERE phone IS NOT NULL;

--clean title--
UPDATE intermediate.crm_contacts_clean
SET title = CASE
    WHEN title = 'SWE' THEN 'Software Engineer'
    WHEN title = 'Data Eng.' THEN 'Data Engineer'
    WHEN title = 'Mktg Manager' THEN 'Marketing Manager'
    WHEN title = 'AE' THEN 'Account Executive'
    WHEN title = 'EM' THEN 'Engineering Manager'
    ELSE title
END
WHERE title IN ('SWE', 'Data Eng.', 'Mktg Manager', 'AE', 'EM');

--clean city--
UPDATE intermediate.crm_contacts_clean
SET city = CASE
    WHEN city = 'Bangalore' THEN 'Bengaluru'
    WHEN city IN ('dubai', 'Dubai, UAE') THEN 'Dubai'
    WHEN city = 'London, UK' THEN 'London'
    WHEN city = 'Berlin, Germany' THEN 'Berlin'
    WHEN city = 'München' THEN 'Munich'
    ELSE city
END
WHERE city IN (
    'Bangalore', 'dubai', 'Dubai, UAE',
    'London, UK', 'Berlin, Germany', 'München'
);

--duplicate emails(62 rows)--
SELECT *
FROM intermediate.crm_contacts_clean
WHERE email IN (
    SELECT email
    FROM intermediate.crm_contacts_clean
    WHERE email IS NOT NULL
    GROUP BY email
    HAVING COUNT(*) > 1
)
ORDER BY email, updated_at DESC;

--31 records are duplicates--
SELECT
    email,
    COUNT(*) AS total_records,
    COUNT(DISTINCT first_name) AS first_names,
    COUNT(DISTINCT last_name) AS last_names,
    COUNT(DISTINCT phone) AS phones,
    COUNT(DISTINCT company) AS companies,
    COUNT(DISTINCT title) AS titles,
    COUNT(DISTINCT city) AS cities
FROM intermediate.crm_contacts_clean
WHERE email IS NOT NULL
GROUP BY email
HAVING COUNT(*) > 1
ORDER BY email;

--fill with information for duplicates with same data that has all data--
--this is important, we can just delete old data without updating--
UPDATE intermediate.crm_contacts_clean a
SET
    phone = COALESCE(a.phone, b.phone),
    company = COALESCE(a.company, b.company),
    title = COALESCE(a.title, b.title),
    city = COALESCE(a.city, b.city),
    created_at = LEAST(a.created_at, b.created_at)
FROM intermediate.crm_contacts_clean b
WHERE a.email = b.email
  AND a.id <> b.id
  AND a.email IN (
      SELECT email
      FROM intermediate.crm_contacts_clean
      GROUP BY email
      HAVING COUNT(*) = 2
         AND COUNT(DISTINCT phone) <= 1
         AND COUNT(DISTINCT title) <= 1
  );

--fix country codes for phn numbers(10 rows)--
--only added to duplicate records--
UPDATE intermediate.crm_contacts_clean a
SET phone = b.phone
FROM intermediate.crm_contacts_clean b
WHERE a.email = b.email
  AND a.id <> b.id
  AND LENGTH(a.phone) = 10
  AND b.phone = '+1' || a.phone;

select *
from intermediate.crm_contacts_clean
limit 10;

--delete older records(28 rows)--
DELETE FROM intermediate.crm_contacts_clean
WHERE id IN (
    SELECT id
    FROM (
        SELECT id,
               ROW_NUMBER() OVER (
                   PARTITION BY email
                   ORDER BY updated_at DESC, id DESC
               ) AS rn
        FROM intermediate.crm_contacts_clean
        WHERE email IN (
            SELECT email
            FROM intermediate.crm_contacts_clean
            GROUP BY email
            HAVING COUNT(*) = 2
               AND COUNT(DISTINCT phone) <= 1
               AND COUNT(DISTINCT title) <= 1
        )
    ) ranked
    WHERE rn = 2
);

--since 28 records are deleted, 3 are remaining lets check)--
SELECT id, first_name, last_name, email,
       phone, company, title, updated_at
FROM intermediate.crm_contacts_clean
WHERE email IN (
    SELECT email
    FROM intermediate.crm_contacts_clean
    GROUP BY email
    HAVING COUNT(*) > 1
)
ORDER BY email, updated_at DESC;

UPDATE intermediate.crm_contacts_clean a
SET
    phone = COALESCE(a.phone, b.phone),
    company = COALESCE(a.company, b.company),
    city = COALESCE(a.city, b.city),
    created_at = LEAST(a.created_at, b.created_at)
FROM intermediate.crm_contacts_clean b
WHERE a.email = b.email
  AND a.updated_at > b.updated_at
  AND b.id IN ('c_000440', 'c_000899', 'c_000903');

--delete older records(3 rows)--
DELETE FROM intermediate.crm_contacts_clean
WHERE id IN ('c_000440', 'c_000899', 'c_000903')
RETURNING id, email, title;

--duplicate phone numbers(565 rows)--
--not deleting these since they belong to different people/company)--
SELECT
    id, first_name, last_name, email,
    phone, company, title, city
FROM intermediate.crm_contacts_clean
WHERE RIGHT(phone, 10) IN (
    SELECT RIGHT(phone, 10)
    FROM intermediate.crm_contacts_clean
    WHERE phone IS NOT NULL
    GROUP BY RIGHT(phone, 10)
    HAVING COUNT(*) > 1
)
ORDER BY RIGHT(phone, 10);

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(email) - COUNT(DISTINCT email) AS duplicate_emails,
    COUNT(*) FILTER (WHERE email IS NULL) AS missing_emails,
    COUNT(*) FILTER (WHERE first_name IS NULL) AS missing_first_names,
    COUNT(*) FILTER (WHERE phone IS NULL) AS missing_phones,
    COUNT(*) FILTER (WHERE company IS NULL) AS missing_companies,
    COUNT(*) FILTER (WHERE title IS NULL) AS missing_titles,
    COUNT(*) FILTER (WHERE city IS NULL) AS missing_cities
FROM intermediate.crm_contacts_clean;
