SELECT
    run_id,
    created_at,
    started_at,
    finished_at,
    requeue_count,
    started_at::timestamptz - created_at::timestamptz
        AS queue_time
FROM raw.enrich_runs
WHERE started_at::timestamptz < created_at::timestamptz
ORDER BY queue_time;


--124 missing timestamps
SELECT
    run_id,
    created_at,
    started_at,
    finished_at,
    heartbeat_at,
    requeue_count
FROM raw.enrich_runs
WHERE NULLIF(TRIM(finished_at), '') IS NULL;