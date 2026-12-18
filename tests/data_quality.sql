-- Inspect source table structure

SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'raw'
ORDER BY table_name, ordinal_position;

-- Duplicate workspace IDs

SELECT workspace_id, COUNT(*) AS occurrences
FROM raw.workspaces
GROUP BY workspace_id
HAVING COUNT(*) > 1;


-- Duplicate user IDs

SELECT user_id, COUNT(*) AS occurrences
FROM raw.users
GROUP BY user_id
HAVING COUNT(*) > 1;


-- Duplicate credit ledger entries

SELECT entry_id, COUNT(*) AS occurrences
FROM raw.credit_ledger
GROUP BY entry_id
HAVING COUNT(*) > 1;


-- Duplicate product events

SELECT event_id, COUNT(*) AS occurrences
FROM raw.product_events
GROUP BY event_id
HAVING COUNT(*) > 1;


-- Duplicate invoices

SELECT invoice_id, COUNT(*) AS occurrences
FROM raw.invoices
GROUP BY invoice_id
HAVING COUNT(*) > 1;


-- Duplicate subscriptions

SELECT subscription_id, COUNT(*) AS occurrences
FROM raw.subscriptions
GROUP BY subscription_id
HAVING COUNT(*) > 1;

-- Missing primary identifiers

SELECT
    'workspaces' AS table_name,
    COUNT(*) AS affected_rows
FROM raw.workspaces
WHERE NULLIF(TRIM(workspace_id), '') IS NULL

UNION ALL

SELECT
    'users',
    COUNT(*)
FROM raw.users
WHERE NULLIF(TRIM(user_id), '') IS NULL

UNION ALL

SELECT
    'credit_ledger',
    COUNT(*)
FROM raw.credit_ledger
WHERE NULLIF(TRIM(entry_id), '') IS NULL

UNION ALL

SELECT
    'invoices',
    COUNT(*)
FROM raw.invoices
WHERE NULLIF(TRIM(invoice_id), '') IS NULL;

-- Users without a matching workspace

SELECT COUNT(*) AS affected_rows
FROM raw.users u
WHERE NOT EXISTS (
    SELECT 1
    FROM raw.workspaces w
    WHERE w.workspace_id = u.workspace_id
);


-- Subscriptions without a matching workspace

SELECT COUNT(*) AS affected_rows
FROM raw.subscriptions s
WHERE NOT EXISTS (
    SELECT 1
    FROM raw.workspaces w
    WHERE w.workspace_id = s.workspace_id
);


-- Invoices without a matching subscription

SELECT COUNT(*) AS affected_rows
FROM raw.invoices i
WHERE NOT EXISTS (
    SELECT 1
    FROM raw.subscriptions s
    WHERE s.subscription_id = i.subscription_id
);