import os
import csv
from pathlib import Path

import psycopg
from psycopg import sql
from dotenv import load_dotenv


# ======================================================
# STEP 1: Load environment variables and project paths
# ======================================================

ROOT = Path(__file__).resolve().parent

load_dotenv(ROOT / ".env")

RAW = ROOT / "raw"
INTERMEDIATE = ROOT / "sql" / "intermediate"
ANALYTICS = ROOT / "sql" / "analytics"


# ======================================================
# STEP 2: Establish PostgreSQL connection
# ======================================================

def connect_database():
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=os.environ["DB_PORT"],
        dbname=os.environ["DB_NAME"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"]
    )


# ======================================================
# STEP 3: Execute SQL files
# ======================================================

def execute_sql_file(conn, file_path):

    sql_query = file_path.read_text(encoding="utf-8-sig")

    with conn.cursor() as cursor:
        cursor.execute(sql_query)

    print(f"Executed: {file_path.name}")


# ======================================================
# STEP 4: Reset schemas for idempotent execution
# ======================================================

def reset_schemas(conn):

    with conn.cursor() as cursor:
        cursor.execute("""
            DROP SCHEMA IF EXISTS analytics CASCADE;
            DROP SCHEMA IF EXISTS intermediate CASCADE;
            DROP SCHEMA IF EXISTS raw CASCADE;

            CREATE SCHEMA raw;
            CREATE SCHEMA intermediate;
            CREATE SCHEMA analytics;
        """)

    print("Schemas recreated successfully!")


# ======================================================
# STEP 5: Ingest CSV files into raw schema
# Keep all columns as TEXT for initial ingestion
# ======================================================

def load_csv(conn, file_path):

    table_name = file_path.stem

    with file_path.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.reader(file)
        headers = next(reader)

        columns = sql.SQL(", ").join(
            sql.SQL("{} TEXT").format(sql.Identifier(column))
            for column in headers
        )

        table = sql.Identifier("raw", table_name)

        with conn.cursor() as cursor:

            # Create raw table using CSV headers
            cursor.execute(
                sql.SQL("CREATE TABLE {} ({})").format(
                    table, columns
                )
            )

            # Bulk load CSV records
            copy_query = sql.SQL(
                "COPY {} FROM STDIN WITH (FORMAT CSV)"
            ).format(table)

            with cursor.copy(copy_query) as copy:

                while chunk := file.read(1024 * 1024):
                    copy.write(chunk)

    print(f"Loaded: raw.{table_name}")


# ======================================================
# STEP 6: Ingest JSONL files into raw schema
# Preserve JSON payload and source information
# ======================================================

def load_jsonl(conn, table_name, files):

    table = sql.Identifier("raw", table_name)

    with conn.cursor() as cursor:

        cursor.execute(
            sql.SQL("""
                CREATE TABLE {} (
                    payload JSONB NOT NULL,
                    _source_file TEXT,
                    _source_row BIGINT
                )
            """).format(table)
        )

        copy_query = sql.SQL(
            "COPY {} FROM STDIN"
        ).format(table)

        with cursor.copy(copy_query) as copy:

            for file_path in files:

                source_file = file_path.relative_to(RAW).as_posix()

                with file_path.open(
                    "r", encoding="utf-8-sig"
                ) as file:

                    for row_number, line in enumerate(file, 1):

                        if line.strip():
                            copy.write_row(
                                (line, source_file, row_number)
                            )

    print(f"Loaded: raw.{table_name} ({len(files)} files)")


# ======================================================
# STEP 7: Validate final analytics tables
# ======================================================

def validate_results(conn):

    with conn.cursor() as cursor:

        cursor.execute("""
            SELECT
                (SELECT COUNT(*) FROM analytics.person),
                COUNT(*),
                COUNT(DISTINCT person_id),
                COUNT(*) FILTER (WHERE source = 'crm'),
                COUNT(*) FILTER (WHERE source = 'vendor'),
                COUNT(*) FILTER (WHERE source = 'scraped')
            FROM analytics.person_source_map;
        """)

        results = cursor.fetchone()

        print("\nFINAL VALIDATION")
        print("Unique people:", results[0])
        print("Total mapped records:", results[1])
        print("Mapped people:", results[2])
        print("CRM records:", results[3])
        print("Vendor records:", results[4])
        print("Scraped records:", results[5])

        # Validate source mapping against original records
        cursor.execute("""
            WITH original_records AS (
                SELECT 'crm' AS source, id AS record_id
                FROM raw.crm_contacts

                UNION ALL

                SELECT 'vendor', payload ->> 'id'
                FROM raw.vendor_people

                UNION ALL

                SELECT 'scraped', id
                FROM raw.scraped_profiles
            )
            SELECT COUNT(*)
            FROM original_records r
            FULL JOIN analytics.person_source_map m
                ON r.source = m.source
               AND r.record_id = m.record_id
            WHERE r.record_id IS NULL
               OR m.record_id IS NULL;
        """)

        missing_records = cursor.fetchone()[0]

        if missing_records != 0:
            raise ValueError("Source mapping validation failed.")

        if results[0] != results[2]:
            raise ValueError("Some people are missing mappings.")

        print("Source mapping validation passed!")


# ======================================================
# STEP 8: Main pipeline orchestration
# ======================================================

def main():

    # Identify source files
    csv_files = sorted(RAW.rglob("*.csv"))

    vendor_file = RAW / "people" / "vendor_people.jsonl"

    provider_files = sorted(
        (RAW / "provider_calls").glob("*.jsonl")
    )

    # Identify SQL scripts
    cleaning_files = sorted(
        INTERMEDIATE.glob("*_clean.sql")
    )

    identity_file = ANALYTICS / "identity_resolution.sql"

    print("CSV files:", len(csv_files))
    print("Provider files:", len(provider_files))
    print("Cleaning scripts:", len(cleaning_files))

    # Check required inputs before resetting schemas
    if len(csv_files) != 14:
        raise ValueError("Expected 14 CSV files.")

    if len(provider_files) != 91:
        raise ValueError("Expected 91 provider files.")

    if len(cleaning_files) != 16:
        raise ValueError("Expected 16 cleaning scripts.")

    if not vendor_file.is_file():
        raise FileNotFoundError("Vendor JSONL file missing.")

    if not identity_file.is_file():
        raise FileNotFoundError("Identity resolution SQL missing.")

    # Connect to PostgreSQL
    with connect_database() as conn:

        print("\nPostgreSQL connected successfully!")

        # Prevent rebuilding default system databases
        if conn.info.dbname in ("postgres", "template0", "template1"):
            raise ValueError("Use a dedicated project database.")

        # Standardize timezone
        with conn.cursor() as cursor:
            cursor.execute("SET LOCAL TIME ZONE 'UTC';")

        # Reset schemas
        print("\nSTEP 1: RESETTING SCHEMAS")
        reset_schemas(conn)

        # Load CSV files
        print("\nSTEP 2: INGESTING CSV FILES")

        for file_path in csv_files:
            load_csv(conn, file_path)

        # Load JSONL files
        print("\nSTEP 3: INGESTING JSONL FILES")

        load_jsonl(
            conn,
            "vendor_people",
            [vendor_file]
        )

        load_jsonl(
            conn,
            "provider_calls",
            provider_files
        )

        # Execute intermediate cleaning scripts
        print("\nSTEP 4: CLEANING DATA")

        execute_sql_file(
            conn,
            INTERMEDIATE / "schema.sql"
        )

        for file_path in cleaning_files:
            execute_sql_file(conn, file_path)

        # Execute identity resolution
        print("\nSTEP 5: IDENTITY RESOLUTION")

        execute_sql_file(conn, identity_file)

        # Validate final results
        print("\nSTEP 6: VALIDATING RESULTS")

        validate_results(conn)

    # Connection context commits only after success
    print("\nDATABASE REBUILD COMPLETED SUCCESSFULLY!")


# ======================================================
# STEP 9: Run the pipeline
# ======================================================

if __name__ == "__main__":
    main()