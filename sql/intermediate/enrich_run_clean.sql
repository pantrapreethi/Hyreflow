CREATE TABLE intermediate.enrich_run_clean AS
SELECT *
FROM raw.enrich_runs;

--make created time as starting time for 117 records--
UPDATE intermediate.enrich_run_clean
SET started_at = created_at
WHERE started_at::timestamptz < created_at::timestamptz;

--convert to timestampz--
ALTER TABLE intermediate.enrich_run_clean
ALTER COLUMN created_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(created_at::text), '')::timestamptz,
ALTER COLUMN started_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(started_at::text), '')::timestamptz,
ALTER COLUMN finished_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(finished_at::text), '')::timestamptz,
ALTER COLUMN heartbeat_at TYPE TIMESTAMPTZ
    USING NULLIF(TRIM(heartbeat_at::text), '')::timestamptz;

--change datatypes--
ALTER TABLE intermediate.enrich_run_clean
ALTER COLUMN attempt TYPE INTEGER
    USING NULLIF(TRIM(attempt::text), '')::integer,
ALTER COLUMN requeue_count TYPE INTEGER
    USING NULLIF(TRIM(requeue_count::text), '')::integer,
ALTER COLUMN row_count TYPE INTEGER
    USING NULLIF(TRIM(row_count::text), '')::integer,
ALTER COLUMN request_json TYPE JSONB
    USING NULLIF(TRIM(request_json::text), '')::jsonb;

--case sensitive status column--
UPDATE intermediate.enrich_run_clean
SET status = CASE
    WHEN LOWER(TRIM(status)) IN ('succeeded', 'success')
        THEN 'succeeded'
    WHEN LOWER(TRIM(status)) IN ('failed', 'error')
        THEN 'failed'
    WHEN LOWER(TRIM(status)) IN ('cancelled', 'canceled')
        THEN 'cancelled'
    WHEN LOWER(TRIM(status)) = 'running'
        THEN 'running'
    ELSE status
END;

--validate--
SELECT
    status,
    COUNT(*) AS total_runs,
    COUNT(*) FILTER (WHERE started_at < created_at)
        AS negative_queue_times,
    COUNT(*) FILTER (WHERE finished_at < started_at)
        AS negative_execution_times
FROM intermediate.enrich_run_clean
GROUP BY status
ORDER BY total_runs DESC;

select *
from intermediate.enrich_run_clean;