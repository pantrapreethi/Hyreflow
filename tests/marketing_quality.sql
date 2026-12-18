--check duplicate workspace--
SELECT workspace_id, COUNT(*) AS occurrences
FROM raw.signup_attribution
GROUP BY workspace_id
HAVING COUNT(*) > 1;

--check resources--
SELECT first_utm_source, COUNT(*) AS total
FROM raw.signup_attribution
GROUP BY first_utm_source
ORDER BY total DESC;

--check advertising platforms and currencies--
SELECT platform, currency, COUNT(*) AS total
FROM raw.ad_spend
GROUP BY platform, currency;


--investigate--
SELECT
    first_utm_source,
    LOWER(TRIM(first_utm_source)) AS normalized_source,
    COUNT(*) AS affected_rows
FROM raw.signup_attribution
GROUP BY 1, 2
ORDER BY 2;

--check negative spends and clicks--
SELECT *
FROM raw.ad_spend
WHERE spend::numeric < 0
   OR clicks::numeric < 0;

--missing spend and clicks--
SELECT
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(spend), '') IS NULL
    ) AS missing_spend,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(clicks), '') IS NULL
    ) AS missing_clicks
FROM raw.ad_spend;

--checking missing values--
SELECT
    COUNT(*) FILTER (
        WHERE workspace_id IS NULL
        OR LOWER(TRIM(first_utm_medium)) IN ('', 'null', 'none', 'nan')
    ) AS missing_utm_meidum,

    COUNT(*) FILTER (
        WHERE signup_at IS NULL
        OR LOWER(TRIM(last_utm_medium)) IN ('', 'null', 'none', 'nan')
    ) AS missing_last_utm_medium,

    COUNT(*) FILTER (
        WHERE first_utm_source IS NULL
        OR LOWER(TRIM(first_utm_source)) IN ('', 'null', 'none', 'nan')
    ) AS missing_first_source,

    COUNT(*) FILTER (
        WHERE last_utm_source IS NULL
        OR LOWER(TRIM(last_utm_source)) IN ('', 'null', 'none', 'nan')
    ) AS missing_last_source,

     COUNT(*) FILTER (
        WHERE first_utm_source IS NULL
        OR LOWER(TRIM(first_utm_campaign)) IN ('', 'null', 'none', 'nan')
    ) AS missing_first_campaign,

    COUNT(*) FILTER (
        WHERE last_utm_source IS NULL
        OR LOWER(TRIM(last_utm_source)) IN ('', 'null', 'none', 'nan')
    ) AS missing_last_campaign


FROM raw.signup_attribution;