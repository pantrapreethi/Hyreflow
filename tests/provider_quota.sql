--check for duplicates--
SELECT workspace_id, effective_from, COUNT(*) AS records
FROM raw.workspace_plan_history
GROUP BY workspace_id, effective_from
HAVING COUNT(*) > 1;

SELECT
    LOWER(TRIM(provider)) AS provider,
    month,
    COUNT(*) AS records
FROM raw.provider_quotas
GROUP BY LOWER(TRIM(provider)), month
HAVING COUNT(*) > 1;


--check invalid--
SELECT h.plan, COUNT(*) AS records
FROM raw.workspace_plan_history h
LEFT JOIN raw.plans p
    ON h.plan = p.plan
WHERE p.plan IS NULL
GROUP BY h.plan;