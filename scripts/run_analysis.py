"""Run sql/analysis.sql against the DuckDB database and save each result to results/<name>.csv.

Usage:
    python scripts/run_analysis.py ger.duckdb
"""
import re
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent


def main(db_path: str) -> None:
    con = duckdb.connect(db_path)
    sql = (ROOT / "sql" / "analysis.sql").read_text(encoding="utf-8")
    out = ROOT / "results"
    out.mkdir(exist_ok=True)

    for stmt in filter(str.strip, sql.split(";")):
        name = re.search(r"--\s*name:\s*(\w+)", stmt)
        if not name:
            con.execute(stmt)  # setup statements, e.g. the "lines" view
            continue
        df = con.execute(stmt).fetchdf()
        df.to_csv(out / f"{name.group(1)}.csv", index=False)
        print(f"\n== {name.group(1)}\n{df.to_string(index=False)}")
    con.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: python scripts/run_analysis.py <database.duckdb>")
    main(sys.argv[1])
