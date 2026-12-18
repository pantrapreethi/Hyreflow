--provider_calls, provider-quota--
CREATE OR REPLACE VIEW analytics.workspace_quota AS
WITH customer AS (
    SELECT date_trunc('month', called_at AT TIME ZONE 'UTC')::date AS month,
           provider, workspace_id, count(*) AS customer_calls
    FROM intermediate.provider_calls_clean
    WHERE key_type = 'managed' AND status_code = 200
      AND called_at >= TIMESTAMPTZ '2026-09-01 00:00 UTC'
      AND called_at < TIMESTAMPTZ '2026-12-01 00:00 UTC'
    GROUP BY 1,2,3
), usage AS (
    SELECT q.month, q.provider, c.workspace_id, coalesce(c.customer_calls,0) AS customer_calls,
           q.monthly_quota_calls AS monthly_quota,
           coalesce(sum(c.customer_calls) OVER (PARTITION BY q.month,q.provider),0) AS provider_calls,
           (q.month + interval '1 month')::date AS next_month
    FROM intermediate.provider_quotas_clean q
    LEFT JOIN customer c USING (month,provider)
    WHERE q.month BETWEEN DATE '2026-09-01' AND DATE '2026-11-01'
)
SELECT u.month,u.provider,u.workspace_id,u.customer_calls,
       round(u.customer_calls::numeric/(next_month-u.month),2) AS avg_daily_customer_calls,
       u.monthly_quota,u.provider_calls,
       round(provider_calls/(next_month-u.month),2) AS avg_daily_provider_calls,
       greatest(monthly_quota-provider_calls,0) AS remaining_calls,
       u.next_month,n.monthly_quota_calls AS next_month_quota,
       round(n.monthly_quota_calls::numeric*(next_month-u.month)/nullif(provider_calls,0),2) AS estimated_days_from_reset,
       CASE WHEN n.monthly_quota_calls IS NULL OR provider_calls=0 THEN 'No estimate'
            WHEN provider_calls*((next_month+interval '1 month')::date-next_month)
                 >= n.monthly_quota_calls::numeric*(next_month-u.month) THEN 'At risk'
            ELSE 'Within quota' END AS next_month_risk
FROM usage u
LEFT JOIN intermediate.provider_quotas_clean n
  ON n.provider=u.provider AND n.month=u.next_month;

SELECT * FROM analytics.workspace_quota ORDER BY month,provider,customer_calls DESC;

