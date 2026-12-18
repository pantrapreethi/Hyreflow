--all available json field names--
SELECT DISTINCT jsonb_object_keys(payload) AS column_name
FROM raw.provider_calls
ORDER BY column_name;

--check duplicates--
SELECT payload, COUNT(*) AS occurrences
FROM raw.provider_calls
GROUP BY payload
HAVING COUNT(*) > 1;

--provider distribution--
SELECT
    payload->>'provider' AS provider,
    COUNT(*) AS total_calls
FROM raw.provider_calls
GROUP BY 1
ORDER BY 2 DESC;
--provider names--
SELECT COUNT(*) AS affected_rows
FROM raw.provider_calls
WHERE NULLIF(TRIM(payload->>'provider'), '') IS NULL;