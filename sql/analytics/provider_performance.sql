--enrich_clean and provider_calls_clean data is used--
DROP VIEW IF EXISTS analytics.provider_performance;

CREATE or replace VIEW analytics.provider_performance AS
WITH provider_runs AS (
    SELECT
        DATE_TRUNC('month', called_at)::date AS month,
        provider,
        run_id,
        SUM(latency_ms) AS total_latency_ms,
        COUNT(*) AS total_calls
    FROM intermediate.provider_calls_clean
    WHERE latency_ms >= 0
      AND called_at IS NOT NULL
    GROUP BY 1, 2, 3
)
SELECT
    p.month,
    p.provider,

    ROUND(SUM(p.total_latency_ms) / SUM(p.total_calls), 2)
        AS avg_latency_ms,

    ROUND(AVG(EXTRACT(EPOCH FROM
        (e.started_at - e.created_at))), 2)
        AS avg_queue_seconds,

    ROUND(AVG(EXTRACT(EPOCH FROM
        (e.finished_at - e.started_at))), 2)
        AS avg_execution_seconds,

    ROUND(AVG(EXTRACT(EPOCH FROM
        (e.finished_at - e.created_at))), 2)
        AS avg_total_waiting_seconds,

    SUM(e.requeue_count) AS total_requeues,

    SUM(GREATEST(e.attempt - 1, 0)) AS total_retries,

    COUNT(*) FILTER (WHERE e.finished_at IS NULL)
        AS unfinished_requests,

    SUM(p.total_calls) AS total_calls
FROM provider_runs p
JOIN intermediate.enrich_run_clean e
    ON p.run_id = e.run_id
GROUP BY p.month, p.provider
ORDER BY p.month, p.provider;

select *
from analytics.provider_performance;