--check duplicate run ids--
SELECT run_id, COUNT(*) AS occurrences
FROM raw.enrich_runs
GROUP BY run_id
HAVING COUNT(*) > 1;

--check missing timestamps--
SELECT
    COUNT(*) AS total_runs,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(created_at), '') IS NULL
    ) AS missing_created_at,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(started_at), '') IS NULL
    ) AS missing_started_at,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(finished_at), '') IS NULL
    ) AS missing_finished_at
FROM raw.enrich_runs;

--check invalid timestamps--
SELECT
    COUNT(*) FILTER (
        WHERE NOT pg_input_is_valid(NULLIF(TRIM(created_at), ''), 'timestamptz')
    ) AS invalid_created_at,

    COUNT(*) FILTER (
        WHERE NOT pg_input_is_valid(NULLIF(TRIM(started_at), ''), 'timestamptz')
    ) AS invalid_started_at,

    COUNT(*) FILTER (
        WHERE NOT pg_input_is_valid(NULLIF(TRIM(finished_at), ''), 'timestamptz')
    ) AS invalid_finished_at

FROM raw.enrich_runs;

--check incorrect timestamp order--
SELECT
    COUNT(*) FILTER (
        WHERE started_at::timestamptz < created_at::timestamptz
    ) AS started_before_created,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(finished_at), '')::timestamptz
              < started_at::timestamptz
    ) AS finished_before_started
FROM raw.enrich_runs
WHERE NULLIF(TRIM(started_at), '') IS NOT NULL
  AND NULLIF(TRIM(created_at), '') IS NOT NULL;

--check enrichment retires--
SELECT
    requeue_count,
    COUNT(*) AS total_runs
FROM raw.enrich_runs
GROUP BY requeue_count
ORDER BY requeue_count;


--invalid workforce refrences--
SELECT COUNT(*) AS affected_rows
FROM raw.enrich_runs r
LEFT JOIN raw.workspaces w
    ON r.workspace_id = w.workspace_id
WHERE w.workspace_id IS NULL;

--negative retry counts--
SELECT *
FROM raw.enrich_runs
WHERE requeue_count::integer < 0;


--check source and status--
SELECT status, COUNT(*) AS total
FROM raw.enrich_runs
GROUP BY status;

SELECT source, COUNT(*) AS total
FROM raw.enrich_runs
GROUP BY source;