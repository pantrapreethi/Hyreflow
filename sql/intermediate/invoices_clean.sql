CREATE TABLE intermediate.invoices_clean AS
SELECT *
FROM raw.invoices;

--fix datatypes--
ALTER TABLE intermediate.invoices_clean
ALTER COLUMN issued_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(issued_at::text), '')::timestamptz,
ALTER COLUMN period_start TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(period_start::text), '')::timestamptz,
ALTER COLUMN period_end TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(period_end::text), '')::timestamptz,
ALTER COLUMN amount TYPE NUMERIC(12,2)
    USING NULLIF(TRIM(amount::text), '')::numeric(12,2);

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(DISTINCT invoice_id) AS duplicate_invoices,
    COUNT(*) FILTER (WHERE amount < 0) AS negative_amounts,
    COUNT(*) FILTER (WHERE amount IS NULL) AS null_amounts,
    COUNT(*) FILTER (WHERE period_start >= period_end)
        AS invalid_billing_periods,
    COUNT(*) FILTER (
        WHERE issued_at IS NULL
           OR period_start IS NULL
           OR period_end IS NULL
    ) AS null_timestamps
FROM intermediate.invoices_clean;

select count(status='paid')
from intermediate.invoices_clean;