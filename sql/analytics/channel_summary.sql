CREATE OR REPLACE VIEW analytics.channel_summary AS
WITH paying_customers AS (
    SELECT DISTINCT workspace_id
    FROM intermediate.invoices_clean
    WHERE status = 'paid'
      AND amount > 0
),-- Identify acquisition channels
signups AS (
    SELECT
        workspace_id,
        CASE
            WHEN first_utm_source = 'google' THEN 'google_ads'
            WHEN first_utm_source = 'linkedin' THEN 'linkedin_ads'
            WHEN first_utm_source IN ('facebook', 'instagram', 'meta')
                THEN 'meta_ads'
            ELSE COALESCE(first_utm_source, 'unattributed')
        END AS platform
    FROM intermediate.signup_attribution_clean
),-- Calculate signups and paying customers
customers AS (
    SELECT
        s.platform,
        COUNT(DISTINCT s.workspace_id) AS total_signups,
        COUNT(DISTINCT p.workspace_id) AS paying_customers
    FROM signups s
    LEFT JOIN paying_customers p
        ON s.workspace_id = p.workspace_id
    GROUP BY s.platform
),-- Calculate total ad spend
ad_spend AS (
    SELECT
        platform,
        SUM(spend_usd) AS total_ad_spend
    FROM intermediate.ad_spend_clean
    GROUP BY platform
)-- Final dashboard view
SELECT
    COALESCE(c.platform, a.platform) AS platform,
    COALESCE(c.total_signups, 0) AS total_signups,
    COALESCE(c.paying_customers, 0) AS paying_customers,
    a.total_ad_spend,
    ROUND(
        100.0 * c.paying_customers /
        NULLIF(c.total_signups, 0), 2
    ) AS conversion_rate
FROM customers c
FULL JOIN ad_spend a
    ON c.platform = a.platform;

select * 
from analytics.channel_summary;