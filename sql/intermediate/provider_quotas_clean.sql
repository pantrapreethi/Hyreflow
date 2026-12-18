CREATE TABLE intermediate.provider_quotas_clean AS
SELECT *
FROM raw.provider_quotas;

--change datatypes--
ALTER TABLE intermediate.provider_quotas_clean
ALTER COLUMN "month" TYPE DATE
    USING (TRIM("month"::text) || '-01')::date,
ALTER COLUMN monthly_quota_calls TYPE INTEGER
    USING NULLIF(TRIM(monthly_quota_calls::text), '')::integer;