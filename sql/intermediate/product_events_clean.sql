CREATE TABLE intermediate.product_events_clean AS
SELECT *
FROM raw.product_events;

--timestamp(converted to utc time)--
ALTER TABLE intermediate.product_events_clean
ALTER COLUMN "at" TYPE TIMESTAMPTZ
USING NULLIF(TRIM("at"::text), '')::timestamptz;

select *
from intermediate.product_events_clean
limit 10;