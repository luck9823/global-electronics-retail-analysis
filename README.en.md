# Global Electronics Retailer: sales analysis

A learning analytics project: sales data from a fictitious international electronics retailer is loaded into DuckDB, cleaned, and analysed with SQL to answer four business questions about products, customers, seasonality, delivery, and average order value.

## Business questions

1. What does the company sell, and where are its customers?
2. Are there seasonal patterns or trends in orders and revenue?
3. How long does delivery take on average, and has it changed?
4. Does average order value (AOV) differ between online and in-store sales?

## Key findings

- **Products:** 8 categories. Home Appliances has the largest catalog (661 products), Computers brings the most revenue (34.6%), followed by Home Appliances (19.4%). Margins are similar across categories, 55–61%.
- **Customers:** 8 countries, 45% of registered customers in the US. The US brings $29.9M of $55.8M revenue.
- **Seasonality:** December is the peak (829 orders on average vs 400–500 in a normal month). January and February are also strong.
- **Trend:** revenue grew from $6.9M (2016) to $18.3M (2019), and orders dropped sharply from May 2020.
- **Data gap:** from late March to late April every year there are almost no orders (5–7 active days in April instead of ~30). Low March and April figures are missing data, not a seasonal dip.
- **Delivery (online only):** 4.5 days on average, down from 7.3 days (2016) to about 4 days from 2019, flat after 2018.
- **AOV:** in-store $2,137.82 vs online $2,043.79, a $94 (4.6%) gap. Medians are almost equal ($1,152 vs $1,127), and online was higher in 2016, so the gap is small and not stable. Online is 20.5% of revenue.

**Caveat:** revenue and AOV use list prices (`unit_price`), because the data has no discounts or actual paid prices. They are estimates, but comparisons across channels and years still hold.

## Stack

Python + DuckDB (loading and cleaning), SQL (CTEs, joins, window functions, date functions), Google Colab (exploration), Excel (charts).

## Structure

```
scripts/load_data.py     load the 5 CSVs into DuckDB and clean them
scripts/run_analysis.py  run sql/analysis.sql and save results to results/
sql/analysis.sql         queries for all four questions
results/                 query results as CSV
data/README.md           where to get the raw data
```

## Data

Global Electronics Retailer dataset from Maven Analytics ([download zip](https://maven-datasets.s3.amazonaws.com/Global+Electronics+Retailer/Global+Electronics+Retailer.zip)) (source: Microsoft, Public Domain): 62,884 sales lines, January 2016 to February 2021. Cleaning: text dates parsed to DATE, `$` and spaces stripped from prices, Latin-1 `Customers.csv` re-encoded to UTF-8, snake_case column names, join keys checked. AOV is computed per order (sum of its lines first, then the average).

## How to run

```bash
pip install -r requirements.txt
# download and unzip the dataset into data/raw/ (see data/README.md)
python scripts/load_data.py data/raw ger.duckdb
python scripts/run_analysis.py ger.duckdb
```
