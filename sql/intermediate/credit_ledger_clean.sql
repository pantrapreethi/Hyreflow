CREATE TABLE intermediate.credit_ledger_clean AS
SELECT *
FROM raw.credit_ledger;

--fix datatypes--
ALTER TABLE intermediate.credit_ledger_clean
ALTER COLUMN "at" TYPE TIMESTAMPTZ
    USING NULLIF(TRIM("at"::text), '')::timestamptz,
    ALTER COLUMN credits TYPE INTEGER
    USING NULLIF(TRIM(credits::text), '')::integer;

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) - COUNT(DISTINCT entry_id) AS duplicate_entries,
    COUNT(*) FILTER (WHERE credits < 0) AS negative_credits,
    COUNT(*) FILTER (WHERE credits IS NULL) AS null_credits,
    COUNT(*) FILTER (WHERE "at" IS NULL) AS null_timestamps
FROM intermediate.credit_ledger_clean;