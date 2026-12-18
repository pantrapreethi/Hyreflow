--check transaction type--
SELECT
    kind,
    COUNT(*) AS total_records
FROM raw.credit_ledger
GROUP BY kind;

--check credit values--
SELECT COUNT(*) AS affected_rows
FROM raw.credit_ledger
WHERE NULLIF(TRIM(credits), '') IS NULL;

--check invalid run--
SELECT COUNT(*) AS affected_rows
FROM raw.credit_ledger c
LEFT JOIN raw.enrich_runs r
    ON c.run_id = r.run_id
WHERE r.run_id IS NULL
  AND NULLIF(TRIM(c.run_id), '') IS NOT NULL;

  --workspace mismatches--
SELECT COUNT(*) AS affected_rows
FROM raw.credit_ledger c
JOIN raw.enrich_runs r
    ON c.run_id = r.run_id
WHERE c.workspace_id <> r.workspace_id;