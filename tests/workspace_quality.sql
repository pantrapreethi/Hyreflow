--check workspace ids--
SELECT
    COUNT(*) AS total_workspaces,
    COUNT(*) - COUNT(workspace_id) AS missing_ids,
    COUNT(workspace_id) - COUNT(DISTINCT workspace_id) AS duplicate_ids
FROM raw.workspaces;

--check for user ids--
SELECT
    COUNT(*) AS total_users,
    COUNT(*) - COUNT(user_id) AS missing_ids,
    COUNT(user_id) - COUNT(DISTINCT user_id) AS duplicate_ids,
    COUNT(*) - COUNT(workspace_id) AS missing_workspace_ids
FROM raw.users;

--user without workspaceid--

SELECT COUNT(*) AS orphan_users
FROM raw.users u
LEFT JOIN raw.workspaces w
    ON u.workspace_id = w.workspace_id
WHERE w.workspace_id IS NULL;