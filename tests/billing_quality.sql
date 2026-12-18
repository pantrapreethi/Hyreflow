--check billing periods--
SELECT billing_period, COUNT(*) AS total
FROM raw.subscriptions
GROUP BY billing_period;

--check invalid subcription dates--
SELECT COUNT(*) AS affected_rows
FROM raw.subscriptions
WHERE NULLIF(TRIM(ended_at), '')::timestamptz
      < started_at::timestamptz;

--check subscrition prices--
SELECT *
FROM raw.subscriptions
WHERE price_usd::numeric < 0
   OR NULLIF(TRIM(price_usd), '') IS NULL;

--invoice status and currency--
SELECT status, currency, COUNT(*) AS total
FROM raw.invoices
GROUP BY status, currency;

--check invalid invoice periods--
SELECT COUNT(*) AS affected_rows
FROM raw.invoices
WHERE period_end::timestamptz < period_start::timestamptz;