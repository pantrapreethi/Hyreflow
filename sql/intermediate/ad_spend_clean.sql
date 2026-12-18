CREATE TABLE intermediate.ad_spend_clean AS
SELECT *
FROM raw.ad_spend;

--datatype conversion--
ALTER TABLE intermediate.ad_spend_clean
ALTER COLUMN "date" TYPE DATE
    USING NULLIF(TRIM("date"::text), '')::date,
ALTER COLUMN spend TYPE NUMERIC(12,2)
    USING NULLIF(TRIM(spend::text), '')::numeric(12,2),
ALTER COLUMN clicks TYPE INTEGER
    USING NULLIF(TRIM(clicks::text), '')::integer;

--currency conversion into usd--
ALTER TABLE intermediate.ad_spend_clean
ADD COLUMN spend_usd NUMERIC(12,2);
UPDATE intermediate.ad_spend_clean
SET spend_usd = CASE
    WHEN currency = 'USD' THEN spend
    WHEN currency = 'AED' THEN ROUND(spend / 3.6725, 2)
    ELSE NULL
END;

--validate--    
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE "date" IS NULL) AS null_dates,
    COUNT(*) FILTER (WHERE spend < 0) AS negative_spend,
    COUNT(*) FILTER (WHERE spend_usd IS NULL) AS missing_conversions
FROM intermediate.ad_spend_clean;

select *
from intermediate.ad_spend_clean;