SELECT
    COUNT(*) AS total_events,
    COUNT(*) - COUNT(event_id) AS missing_event_ids,
    COUNT(event_id) - COUNT(DISTINCT event_id) AS duplicate_event_ids,
    COUNT(*) - COUNT(workspace_id) AS missing_workspace_ids,
    COUNT(*) - COUNT(user_id) AS missing_user_ids,
    COUNT(*) - COUNT(event) AS missing_events,
    COUNT(*) - COUNT(at) AS missing_timestamps
FROM raw.product_events;

SELECT event, COUNT(*) AS total
FROM raw.product_events
GROUP BY event
ORDER BY total DESC;