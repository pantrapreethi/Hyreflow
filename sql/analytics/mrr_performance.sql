--subcription and invoice datasets--
DROP VIEW IF EXISTS analytics.mrr_performance;

CREATE or replace VIEW analytics.mrr_performance AS
WITH months AS (
    SELECT generate_series(
        '2026-06-01'::date,
        '2026-11-01'::date,
        INTERVAL '1 month'
    )::date AS month
),
subscription_prices AS (
    SELECT
        workspace_id,
        started_at,
        ended_at,
        end_reason,
        CASE
            WHEN billing_period = 'annual' THEN price_usd / 12
            WHEN billing_period = 'monthly' THEN price_usd
        END AS monthly_price
    FROM intermediate.subscriptions_clean
),
subscriptions AS (
    SELECT
        m.month,
         SUM(CASE
            WHEN s.ended_at IS NULL
              OR s.ended_at >= m.month + INTERVAL '1 month'
            THEN s.monthly_price
            ELSE 0
        END) AS total_mrr, --here subcription ended date is more than current month so adds subcription rate--
        SUM(CASE
            WHEN s.end_reason = 'cancelled'
             AND s.ended_at >= m.month
             AND s.ended_at < m.month + INTERVAL '1 month'
            THEN s.monthly_price
            ELSE 0
        END) AS cancellation_mrr --cancellation is less than current date mean customer ended subscription--
        FROM months m
    LEFT JOIN subscription_prices s
        ON s.started_at < m.month + INTERVAL '1 month'
    GROUP BY m.month
),-- Calculate refunds and failed payments--
invoices AS (
    SELECT
        DATE_TRUNC('month', issued_at)::date AS month,
         SUM(CASE
            WHEN status = 'refunded' THEN ABS(amount)
            ELSE 0
        END) AS refunds,
        SUM(CASE
            WHEN status = 'failed' THEN amount
            ELSE 0
        END) AS failed_payments
     FROM intermediate.invoices_clean
    WHERE currency = 'USD'
    GROUP BY 1
)
SELECT
    s.month,
    ROUND(s.total_mrr, 2) AS total_mrr,
    ROUND(s.cancellation_mrr, 2) AS cancellation_mrr,
    COALESCE(i.refunds, 0) AS refunds,
    COALESCE(i.failed_payments, 0) AS failed_payments
FROM subscriptions s
LEFT JOIN invoices i
    ON s.month = i.month
ORDER BY s.month;

select *
from analytics.mrr_performance;