-- Global Electronics Retailer: the 4 business questions (DuckDB).
-- Revenue = quantity * list price (unit_price, USD). The dataset has no discounts,
-- so revenue and AOV are list-price estimates, not money actually received.
-- Online = store_key 0 (the only lines with a delivery_date). In-store = store_key > 0.
-- Each query starts with "-- name: <file>", and scripts/run_analysis.py saves it to results/<file>.csv.
-- Note: do not put semicolons inside comments, the runner splits statements on them.

CREATE OR REPLACE VIEW lines AS
SELECT s.order_number, s.line_item, s.order_date, s.delivery_date, s.customer_key, s.store_key,
       s.product_key, s.quantity, p.category, p.subcategory,
       s.quantity * p.unit_price                 AS revenue_usd,
       s.quantity * (p.unit_price - p.unit_cost) AS profit_usd,
       CASE WHEN s.store_key = 0 THEN 'Online' ELSE 'In-store' END AS channel
FROM sales s JOIN products p USING (product_key);

-- name: q1a_categories
-- Q1a. What does the company sell?
SELECT category,
       COUNT(DISTINCT product_key)                                    AS products_sold,
       SUM(quantity)                                                  AS units,
       ROUND(SUM(revenue_usd))                                        AS revenue,
       ROUND(100 * SUM(revenue_usd) / SUM(SUM(revenue_usd)) OVER (), 1) AS pct_revenue,
       ROUND(100 * SUM(profit_usd) / SUM(revenue_usd), 1)             AS margin_pct
FROM lines GROUP BY category ORDER BY revenue DESC;

-- name: q1b_catalog_by_category
-- Q1b. Size of the product catalog per category (all products, sold or not)
SELECT category, COUNT(*) AS products_in_catalog
FROM products GROUP BY category ORDER BY products_in_catalog DESC;

-- name: q1c_customers_by_country
-- Q1c. Where are customers?
SELECT c.continent, c.country,
       COUNT(DISTINCT l.customer_key) AS buyers,
       ROUND(100 * COUNT(DISTINCT l.customer_key) / SUM(COUNT(DISTINCT l.customer_key)) OVER (), 1) AS pct_buyers,
       ROUND(SUM(l.revenue_usd))      AS revenue
FROM lines l JOIN customers c USING (customer_key)
GROUP BY c.continent, c.country ORDER BY revenue DESC;

-- name: q1d_registered_customers_by_country
-- Q1d. Registered customers by country (the customers table, buyers or not)
SELECT country, COUNT(*) AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_customers
FROM customers GROUP BY country ORDER BY customers DESC;

-- name: q2a_monthly
-- Q2a. Orders and revenue by month, with the number of days that had any orders (data-gap check)
SELECT DATE_TRUNC('month', order_date)  AS month,
       COUNT(DISTINCT order_number)     AS orders,
       ROUND(SUM(revenue_usd))          AS revenue,
       COUNT(DISTINCT order_date)       AS active_days
FROM lines GROUP BY 1 ORDER BY 1;

-- name: q2b_seasonality
-- Q2b. Average month-of-year profile over the full years 2016-2019
WITH m AS (
  SELECT YEAR(order_date) AS y, MONTH(order_date) AS mo,
         COUNT(DISTINCT order_number) AS orders, SUM(revenue_usd) AS rev,
         COUNT(DISTINCT order_date) AS active_days
  FROM lines GROUP BY 1, 2)
SELECT mo AS month_of_year, ROUND(AVG(orders)) AS avg_orders, ROUND(AVG(rev)) AS avg_revenue,
       ROUND(AVG(active_days), 1) AS avg_active_days
FROM m WHERE y BETWEEN 2016 AND 2019 GROUP BY mo ORDER BY mo;

-- name: q2c_yearly
-- Q2c. Yearly trend (2021 has only January-February)
SELECT YEAR(order_date) AS year, COUNT(DISTINCT order_number) AS orders, ROUND(SUM(revenue_usd)) AS revenue
FROM lines GROUP BY 1 ORDER BY 1;

-- name: q3_delivery_by_year
-- Q3. Delivery time in days (online orders only), overall and by year
SELECT CAST(YEAR(order_date) AS VARCHAR) AS year, COUNT(*) AS lines,
       ROUND(AVG(DATE_DIFF('day', order_date, delivery_date)), 2) AS avg_days
FROM lines WHERE delivery_date IS NOT NULL GROUP BY 1
UNION ALL
SELECT 'all', COUNT(*), ROUND(AVG(DATE_DIFF('day', order_date, delivery_date)), 2)
FROM lines WHERE delivery_date IS NOT NULL
ORDER BY year;

-- name: q4a_aov_by_channel
-- Q4a. Average order value, online vs in-store (an order = the sum of all its lines)
WITH o AS (
  SELECT order_number, ANY_VALUE(channel) AS channel, SUM(revenue_usd) AS order_value
  FROM lines GROUP BY order_number)
SELECT channel, COUNT(*) AS orders, ROUND(AVG(order_value), 2) AS aov,
       ROUND(MEDIAN(order_value), 2) AS median_order,
       ROUND(100 * SUM(order_value) / SUM(SUM(order_value)) OVER (), 1) AS pct_revenue
FROM o GROUP BY channel ORDER BY channel;

-- name: q4b_aov_by_year
-- Q4b. AOV by year and channel: is the gap stable?
WITH o AS (
  SELECT order_number, ANY_VALUE(channel) AS channel, YEAR(MIN(order_date)) AS year,
         SUM(revenue_usd) AS order_value
  FROM lines GROUP BY order_number)
SELECT year,
       ROUND(AVG(order_value) FILTER (WHERE channel = 'In-store'), 2) AS aov_in_store,
       ROUND(AVG(order_value) FILTER (WHERE channel = 'Online'), 2)   AS aov_online,
       ROUND(100 * (AVG(order_value) FILTER (WHERE channel = 'In-store')
                  / AVG(order_value) FILTER (WHERE channel = 'Online') - 1), 1) AS in_store_vs_online_pct
FROM o GROUP BY year ORDER BY year;
