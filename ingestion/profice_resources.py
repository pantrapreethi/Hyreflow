import csv
import json
from pathlib import Path
from collections import Counter

# Locate the raw data directory relative to this script
PROJECT_ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = PROJECT_ROOT / "raw"


def profile_csv(path):
    """Inspect CSV structure and count source records."""
    with path.open(encoding="utf-8-sig", newline="") as file:
        reader = csv.reader(file)
        columns = next(reader, [])

        row_count = 0
        invalid_rows = 0

        for row in reader:
            row_count += 1

            if len(row) != len(columns):
                invalid_rows += 1

    return {
        "format": "CSV",
        "rows": row_count,
        "columns": columns,
        "invalid_rows": invalid_rows,
    }


def profile_jsonl(path):
    """Inspect JSONL records and discover field names."""
    fields = Counter()
    row_count = 0
    invalid_rows = 0

    with path.open(encoding="utf-8-sig") as file:
        for line in file:
            if not line.strip():
                continue

            row_count += 1

            try:
                record = json.loads(line)

                if isinstance(record, dict):
                    fields.update(record.keys())
                else:
                    invalid_rows += 1

            except json.JSONDecodeError:
                invalid_rows += 1

    return {
        "format": "JSONL",
        "rows": row_count,
        "columns": sorted(fields),
        "invalid_rows": invalid_rows,
    }


def main():
    if not RAW_DIR.is_dir():
        raise FileNotFoundError(f"Directory not found: {RAW_DIR}")

    datasets = {}

    for path in sorted(RAW_DIR.rglob("*")):
        if not path.is_file():
            continue

        relative_path = path.relative_to(RAW_DIR)

        if path.suffix.lower() == ".csv":
            result = profile_csv(path)

        elif path.suffix.lower() == ".jsonl":
            result = profile_jsonl(path)

        else:
            continue

        # Combine daily provider files into one logical dataset
        if relative_path.parts[0] == "provider_calls":
            name = "provider_calls/*.jsonl"
        else:
            name = relative_path.as_posix()

        if name not in datasets:
            datasets[name] = {
                "format": result["format"],
                "files": 0,
                "rows": 0,
                "columns": set(),
                "invalid_rows": 0,
            }

        dataset = datasets[name]

        dataset["files"] += 1
        dataset["rows"] += result["rows"]
        dataset["columns"].update(result["columns"])
        dataset["invalid_rows"] += result["invalid_rows"]

    if not datasets:
        raise RuntimeError("No CSV or JSONL source files found.")

    print("\nSOURCE DATA PROFILE")
    print("=" * 70)

    for name, dataset in datasets.items():
        print(f"\nDataset: {name}")
        print(f"Format: {dataset['format']}")
        print(f"Files: {dataset['files']}")
        print(f"Rows: {dataset['rows']:,}")
        print(f"Invalid rows: {dataset['invalid_rows']:,}")
        print(f"Columns: {', '.join(sorted(dataset['columns']))}")
        print("-" * 70)

    print(f"\nTotal logical datasets: {len(datasets)}")
    print(f"Total files: {sum(d['files'] for d in datasets.values()):,}")
    print(f"Total records: {sum(d['rows'] for d in datasets.values()):,}")


if __name__ == "__main__":
    main()