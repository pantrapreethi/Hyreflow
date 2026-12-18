drop view analytics.customer_profitability;
CREATE OR REPLACE VIEW analytics.customer_profitability AS
-- Reporting months
WITH months AS (
    SELECT generate_series(
        '2026-09-01'::date,
        '2026-11-01'::date,
        INTERVAL '1 month'
    ) AS month
),-- Calculate subscription revenue
subscriptions AS (
    SELECT
        m.month::date AS month,
        s.workspace_id,

        SUM(
            CASE
                WHEN s.billing_period = 'annual'
                    THEN s.price_usd / 12
                ELSE s.price_usd
            END
            * EXTRACT(EPOCH FROM (
                LEAST(s.ended_at, m.month + INTERVAL '1 month')
                - GREATEST(s.started_at, m.month)
            ))
            / EXTRACT(EPOCH FROM (
                m.month + INTERVAL '1 month' - m.month
            ))
        ) AS subscription_revenue

    FROM months m
    JOIN intermediate.subscriptions_clean s
        ON s.started_at < m.month + INTERVAL '1 month'
        AND (s.ended_at IS NULL OR s.ended_at > m.month)

    GROUP BY 1, 2
),-- Find original credit charge dates
charges AS (
    SELECT
        workspace_id,
        run_id,
        MIN("at") AS charged_at
    FROM intermediate.credit_ledger_clean
    WHERE kind = 'charge'
    GROUP BY 1, 2
),-- Calculate credit revenue after refunds
credits AS (
    SELECT
        DATE_TRUNC('month', c."at")::date AS month,
        c.workspace_id,

        SUM(
            CASE
                WHEN c.kind = 'charge' THEN c.credits
                WHEN c.kind = 'refund' THEN -ABS(c.credits)
            END * p.usd_per_credit
        ) AS credit_revenue,

        COUNT(*) FILTER (
            WHERE p.usd_per_credit IS NULL
               OR c.credits IS NULL
        ) AS missing_prices

    FROM intermediate.credit_ledger_clean c

    LEFT JOIN charges a
        ON c.workspace_id = a.workspace_id
        AND c.run_id = a.run_id

    LEFT JOIN LATERAL (
        SELECT plan
        FROM intermediate.workspace_plan_history_clean h
        WHERE h.workspace_id = c.workspace_id
          AND h.effective_from <=
              CASE WHEN c.kind = 'refund'
                   THEN a.charged_at
                   ELSE c."at"
              END
        ORDER BY h.effective_from DESC
        LIMIT 1
    ) h ON TRUE

    LEFT JOIN intermediate.plans_clean p
        ON h.plan = p.plan

    WHERE c.kind IN ('charge', 'refund')
      AND c."at" >= '2026-09-01'
      AND c."at" < '2026-12-01'

    GROUP BY 1, 2
),-- Calculate provider costs
costs AS (
    SELECT
        DATE_TRUNC('month', called_at)::date AS month,
        workspace_id,
        SUM(cost_usd) AS provider_cost,
        COUNT(*) FILTER (
            WHERE cost_usd IS NULL
        ) AS missing_costs

    FROM intermediate.provider_calls_clean

    WHERE key_type = 'managed'
      AND called_at >= '2026-09-01'
      AND called_at < '2026-12-01'

    GROUP BY 1, 2
),-- Combine revenue and costs
combined AS (
    SELECT
        month,
        workspace_id,

        COALESCE(subscription_revenue, 0)
            AS subscription_revenue,

        CASE WHEN COALESCE(missing_prices, 0) = 0
             THEN COALESCE(credit_revenue, 0)
        END AS credit_revenue,

        CASE WHEN COALESCE(missing_costs, 0) = 0
             THEN COALESCE(provider_cost, 0)
        END AS provider_cost

    FROM subscriptions
    FULL JOIN credits USING (month, workspace_id)
    FULL JOIN costs USING (month, workspace_id)
)-- Final profitability calculation
SELECT
    month,
    workspace_id,

    ROUND(subscription_revenue, 2) AS subscription_revenue,

    ROUND(credit_revenue, 2) AS credit_revenue,

    ROUND(subscription_revenue + credit_revenue, 2)
        AS total_revenue,

    ROUND(provider_cost, 2) AS provider_cost,

    ROUND(subscription_revenue + credit_revenue
        - provider_cost, 2) AS gross_profit,

    ROUND(100.0 * (subscription_revenue + credit_revenue
        - provider_cost)
        / NULLIF(subscription_revenue + credit_revenue, 0), 2)
        AS gross_margin_pct,

    CASE
        WHEN credit_revenue IS NULL
          OR provider_cost IS NULL THEN 'Review missing data'
        WHEN subscription_revenue + credit_revenue
            < provider_cost THEN 'Loss'
        WHEN subscription_revenue + credit_revenue
            > provider_cost THEN 'Profitable'
        ELSE 'Break-even'
    END AS status
FROM combined;

select *
from analytics.customer_profitability;