CREATE TABLE intermediate.users_clean AS
SELECT *
FROM raw.users;

--change datatype--
ALTER TABLE intermediate.users_clean
ALTER COLUMN created_at TYPE TIMESTAMPTZ
USING NULLIF(TRIM(created_at::text), '')::timestamptz;