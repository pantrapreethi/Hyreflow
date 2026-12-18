 --Create cleaned provider calls table--
-- Handle both JSON formats caused by schema drift
-- Remove identical duplicate payloads--
DROP TABLE IF EXISTS intermediate.provider_calls_clean;

CREATE TABLE intermediate.provider_calls_clean AS
SELECT DISTINCT ON (payload) payload, _source_file, _source_row,
    COALESCE(
        payload ->> 'call_id',
        payload ->> 'id'
    ) AS call_id,
     COALESCE(
        payload ->> 'run_id',
        payload ->> 'run'
    ) AS run_id,
    COALESCE(
        payload ->> 'workspace_id',
        payload ->> 'ws'
    ) AS workspace_id,
    LOWER(TRIM(payload ->> 'provider')) AS provider,payload ->> 'field' AS field,
    COALESCE(
        (payload ->> 'called_at')::timestamptz,
        TO_TIMESTAMP((payload ->> 'ts')::bigint / 1000.0)
    ) AS called_at,
    COALESCE(
        payload ->> 'latency_ms',
        payload ->> 'latency'
    )::integer AS latency_ms,
    COALESCE(
        payload ->> 'http_status',
        payload ->> 'status'
    )::integer AS status_code,
    COALESCE(
        payload ->> 'outcome',
        payload ->> 'result'
    ) AS result,
     COALESCE(
        payload ->> 'key_type',
        payload ->> 'key'
    ) AS key_type,
    COALESCE(
        payload ->> 'credits_charged',
        payload ->> 'credits'
    )::integer AS credits,
    COALESCE(
        (payload ->> 'vendor_cost_cents')::numeric / 100,
        (payload ->> 'cost_usd')::numeric
    )::numeric(12,6) AS cost_usd
FROM raw.provider_calls
ORDER BY payload, _source_file, _source_row;


ALTER TABLE intermediate.provider_calls_clean
ADD PRIMARY KEY (call_id);

-- STEP 3: Final validation

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT call_id) AS unique_calls,
    COUNT(*) - COUNT(DISTINCT call_id) AS duplicate_calls,
    COUNT(DISTINCT _source_file) AS total_files,
    COUNT(*) FILTER (WHERE call_id IS NULL) AS missing_call_ids,
    COUNT(*) FILTER (WHERE called_at IS NULL) AS missing_timestamps,
    COUNT(*) FILTER (WHERE cost_usd IS NULL) AS missing_costs
FROM intermediate.provider_calls_clean;

select *
from intermediate.provider_calls_clean
limit 10;