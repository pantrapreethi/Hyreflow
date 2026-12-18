--how mnay unique, duplicate records--
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT payload) AS unique_records,
    COUNT(*) - COUNT(DISTINCT payload) AS duplicate_records
FROM raw.provider_calls;
--records of uppercase providers--
SELECT
    payload->>'provider' AS provider,
    COUNT(*) AS affected_rows
FROM raw.provider_calls
WHERE payload->>'provider' <> LOWER(TRIM(payload->>'provider'))
GROUP BY 1;