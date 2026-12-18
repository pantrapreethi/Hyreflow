CREATE TABLE intermediate.signup_attribution_clean AS
SELECT *
FROM raw.signup_attribution;

--covert signup into timestamp--
ALTER TABLE intermediate.signup_attribution_clean
ALTER COLUMN signup_at TYPE TIMESTAMPTZ
USING NULLIF(TRIM(signup_at::text), '')::timestamptz;

--empty string to null--
UPDATE intermediate.signup_attribution_clean
SET
    first_utm_source   = NULLIF(TRIM(first_utm_source), ''),
    first_utm_medium   = NULLIF(TRIM(first_utm_medium), ''),
    first_utm_campaign = NULLIF(TRIM(first_utm_campaign), ''),
    first_referrer     = NULLIF(TRIM(first_referrer), ''),
    last_utm_source    = NULLIF(TRIM(last_utm_source), ''),
    last_utm_medium    = NULLIF(TRIM(last_utm_medium), ''),
    last_utm_campaign  = NULLIF(TRIM(last_utm_campaign), '');

--clean utm source--
UPDATE intermediate.signup_attribution_clean
SET
    first_utm_source = CASE LOWER(first_utm_source)
        WHEN 'adwords' THEN 'google'
        WHEN 'lnkd' THEN 'linkedin'
        WHEN 'fb' THEN 'facebook'
        ELSE LOWER(first_utm_source)
    END,

    last_utm_source = CASE LOWER(last_utm_source)
        WHEN 'adwords' THEN 'google'
        WHEN 'lnkd' THEN 'linkedin'
        WHEN 'fb' THEN 'facebook'
        ELSE LOWER(last_utm_source)
    END;

--clean utm medium--
UPDATE intermediate.signup_attribution_clean
SET
    first_utm_medium = LOWER(REPLACE(first_utm_medium, '-', '_')),
    last_utm_medium  = LOWER(REPLACE(last_utm_medium, '-', '_'));

--clean utm campaign (matches with adspend)--
UPDATE intermediate.signup_attribution_clean
SET
    first_utm_campaign = LOWER(REPLACE(first_utm_campaign, '-', '_')),
    last_utm_campaign  = LOWER(REPLACE(last_utm_campaign, '-', '_'));

--validate
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE first_utm_source IS NULL) AS missing_first_source,
    COUNT(*) FILTER (WHERE last_utm_source IS NULL) AS missing_last_source,
    COUNT(*) FILTER (WHERE first_referrer IS NULL) AS missing_referrers
FROM intermediate.signup_attribution_clean;