"""Load the Global Electronics Retailer CSV files into a DuckDB database and clean them.

Usage:
    python scripts/load_data.py data/raw ger.duckdb

What the cleaning does:
  * dates like 1/13/2016 (text) -> real DATE values;
  * prices like "$6.62 " (text) -> numbers 6.62;
  * Customers.csv is Latin-1 (e.g. "Düsseldorf"), it is re-encoded to UTF-8 before loading;
  * column names -> snake_case (Order Number -> order_number).
"""
import sys
import tempfile
from pathlib import Path

import duckdb


def main(raw_dir: str, db_path: str) -> None:
    raw = Path(raw_dir)
    con = duckdb.connect(db_path)

    # Customers.csv is not UTF-8: re-encode a copy before DuckDB reads it.
    tmp = Path(tempfile.mkdtemp()) / "Customers_utf8.csv"
    tmp.write_text((raw / "Customers.csv").read_bytes().decode("latin-1"), encoding="utf-8")

    def src(name: str) -> str:
        path = tmp if name == "Customers.csv" else raw / name
        return f"read_csv('{path.as_posix()}', header=true, all_varchar=true)"

    con.execute(f"""
        CREATE OR REPLACE TABLE sales AS
        SELECT CAST("Order Number" AS INTEGER)                    AS order_number,
               CAST("Line Item" AS INTEGER)                       AS line_item,
               CAST(strptime("Order Date", '%m/%d/%Y') AS DATE)   AS order_date,
               CAST(strptime(NULLIF("Delivery Date", ''), '%m/%d/%Y') AS DATE) AS delivery_date,
               CAST(CustomerKey AS INTEGER)                       AS customer_key,
               CAST(StoreKey AS INTEGER)                          AS store_key,
               CAST(ProductKey AS INTEGER)                        AS product_key,
               CAST(Quantity AS INTEGER)                          AS quantity,
               "Currency Code"                                    AS currency_code
        FROM {src('Sales.csv')}
    """)

    con.execute(f"""
        CREATE OR REPLACE TABLE products AS
        SELECT CAST(ProductKey AS INTEGER)                                         AS product_key,
               "Product Name"                                                      AS product_name,
               Brand                                                               AS brand,
               Color                                                               AS color,
               CAST(trim(replace(replace("Unit Cost USD", '$', ''), ',', '')) AS DOUBLE)  AS unit_cost,
               CAST(trim(replace(replace("Unit Price USD", '$', ''), ',', '')) AS DOUBLE) AS unit_price,
               SubcategoryKey                                                      AS subcategory_key,
               Subcategory                                                         AS subcategory,
               CategoryKey                                                         AS category_key,
               Category                                                            AS category
        FROM {src('Products.csv')}
    """)

    con.execute(f"""
        CREATE OR REPLACE TABLE customers AS
        SELECT CAST(CustomerKey AS INTEGER)                     AS customer_key,
               Gender                                           AS gender,
               Name                                             AS name,
               City                                             AS city,
               "State Code"                                     AS state_code,
               State                                            AS state,
               "Zip Code"                                       AS zip_code,
               Country                                          AS country,
               Continent                                        AS continent,
               CAST(strptime(Birthday, '%m/%d/%Y') AS DATE)     AS birthday
        FROM {src('Customers.csv')}
    """)

    con.execute(f"""
        CREATE OR REPLACE TABLE stores AS
        SELECT CAST(StoreKey AS INTEGER)                        AS store_key,
               Country                                          AS country,
               State                                            AS state,
               CAST(NULLIF("Square Meters", '') AS INTEGER)     AS square_meters,
               CAST(strptime("Open Date", '%m/%d/%Y') AS DATE)  AS open_date
        FROM {src('Stores.csv')}
    """)

    con.execute(f"""
        CREATE OR REPLACE TABLE exchange_rates AS
        SELECT CAST(strptime(Date, '%m/%d/%Y') AS DATE) AS date,
               Currency                                 AS currency,
               CAST(Exchange AS DOUBLE)                 AS exchange
        FROM {src('Exchange_Rates.csv')}
    """)

    # Quick data checks: row counts and keys that do not join.
    for t in ["sales", "products", "customers", "stores", "exchange_rates"]:
        print(f"{t:15} {con.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0]:>7} rows")
    orphans = con.execute("""
        SELECT COUNT(*) FILTER (WHERE p.product_key IS NULL),
               COUNT(*) FILTER (WHERE c.customer_key IS NULL)
        FROM sales s
        LEFT JOIN products p USING (product_key)
        LEFT JOIN customers c USING (customer_key)
    """).fetchone()
    print(f"sales lines without a product: {orphans[0]}, without a customer: {orphans[1]}")
    con.close()


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: python scripts/load_data.py <raw_csv_dir> <database.duckdb>")
    main(sys.argv[1], sys.argv[2])
