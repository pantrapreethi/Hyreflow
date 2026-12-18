CREATE TABLE intermediate.workspaces_clean AS
SELECT *
FROM raw.workspaces;

--timestamp--
ALTER TABLE intermediate.workspaces_clean
ALTER COLUMN created_at TYPE TIMESTAMPTZ
USING NULLIF(TRIM(created_at::text), '')::timestamptz;

--byok to boolean, null--
ALTER TABLE intermediate.workspaces_clean
ALTER COLUMN byok TYPE BOOLEAN
USING (
    CASE
        WHEN LOWER(TRIM(byok::text)) IN ('true', '1', 'yes')
            THEN TRUE
        WHEN LOWER(TRIM(byok::text)) IN ('false', '0', 'no')
            THEN FALSE
        ELSE NULL
    END
);

--validate--
SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE byok IS TRUE) AS byok_true,
    COUNT(*) FILTER (WHERE byok IS FALSE) AS byok_false,
    COUNT(*) FILTER (WHERE byok IS NULL) AS byok_null
FROM intermediate.workspaces_clean;