CREATE TABLE intermediate.plans_clean AS
SELECT *
FROM raw.plans;

--datatype--
ALTER TABLE intermediate.plans_clean
ALTER COLUMN usd_per_credit TYPE NUMERIC(10,4)
USING NULLIF(TRIM(usd_per_credit::text), '')::numeric(10,4);