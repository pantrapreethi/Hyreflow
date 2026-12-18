--mrr performnace, customerprofitability, subcription---
CREATE OR REPLACE VIEW analytics.investor_growth AS
-- MRR, ARR and monthly growth
WITH revenue AS (
    SELECT
        month,
        total_mrr AS mrr,
        total_mrr * 12 AS arr,

        ROUND(
            100.0 * (total_mrr - LAG(total_mrr) OVER (ORDER BY month))
            / NULLIF(LAG(total_mrr) OVER (ORDER BY month), 0),
            2
        ) AS mrr_growth_pct

    FROM analytics.mrr_performance
),-- Monthly gross margin
profitability AS (
    SELECT
        month,

        ROUND(
            100.0 * SUM(gross_profit)
            / NULLIF(SUM(total_revenue), 0), 2
        ) AS gross_margin_pct

    FROM analytics.customer_profitability
    WHERE gross_profit IS NOT NULL
    GROUP BY month
),-- Active paying customers at month-end
customers AS (
    SELECT
        m.month,
        COUNT(DISTINCT s.workspace_id) AS active_paying_customers

    FROM analytics.mrr_performance m
    LEFT JOIN intermediate.subscriptions_clean s
        ON s.started_at < m.month + INTERVAL '1 month'
        AND (s.ended_at IS NULL
             OR s.ended_at >= m.month + INTERVAL '1 month')
        AND s.price_usd > 0

    GROUP BY m.month
)-- Final investor dashboard
SELECT
    r.month,
    r.mrr,
    r.arr,
    r.mrr_growth_pct,
    c.active_paying_customers,
    p.gross_margin_pct
FROM revenue r
LEFT JOIN customers c
    ON r.month = c.month
LEFT JOIN profitability p
    ON r.month = p.month

ORDER BY r.month;

select *
from analytics.investor_growth;