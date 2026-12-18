CREATE TABLE intermediate.subscriptions_clean AS
SELECT *
FROM raw.subscriptions;

--change datatypes--
ALTER TABLE intermediate.subscriptions_clean
ALTER COLUMN started_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(started_at::text), '')::timestamptz,
ALTER COLUMN ended_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(ended_at::text), '')::timestamptz,
ALTER COLUMN price_usd TYPE NUMERIC(12,2)
    USING NULLIF(TRIM(price_usd::text), '')::numeric(12,2);

--handle empty values--
UPDATE intermediate.subscriptions_clean
SET end_reason = NULL
WHERE TRIM(end_reason) = '';

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(DISTINCT subscription_id) AS duplicate_ids,
    COUNT(*) FILTER (WHERE price_usd <= 0 OR price_usd IS NULL)
        AS invalid_prices,
    COUNT(*) FILTER (WHERE started_at IS NULL)
        AS missing_start_dates,
    COUNT(*) FILTER (WHERE ended_at IS NULL)
        AS ongoing_subscriptions
FROM intermediate.subscriptions_clean;

select *
from intermediate.subscriptions_clean;