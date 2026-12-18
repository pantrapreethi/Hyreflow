CREATE TABLE intermediate.workspace_plan_history_clean AS
SELECT *
FROM raw.workspace_plan_history;

--timestamp--
ALTER TABLE intermediate.workspace_plan_history_clean
ALTER COLUMN effective_from TYPE TIMESTAMPTZ
USING (
    CASE
        WHEN effective_from::text LIKE '%Z'
            THEN effective_from::timestamptz
        ELSE effective_from::timestamp AT TIME ZONE 'UTC'
    END
);

select * from intermediate.workspace_plan_history_clean
limit 15;