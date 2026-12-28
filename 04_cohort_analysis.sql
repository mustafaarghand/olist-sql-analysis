-- 04_cohort_analysis.sql
-- Cohort retention analysis: group customers by the month of their first
-- purchase and track whether (and when) they come back.
-- Run the CREATE VIEW first, then each query on its own.

-- STEP 0. A reusable view with one row per order, labeled with the
-- customer's order number and their cohort (first-purchase month).
-- Canceled/unavailable orders are excluded since they never became real purchases.
CREATE OR REPLACE VIEW customer_orders AS
SELECT c.customer_unique_id,
       o.order_id,
       o.order_purchase_timestamp,
       DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
       ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                          ORDER BY o.order_purchase_timestamp)  AS order_number,
       MIN(DATE_TRUNC('month', o.order_purchase_timestamp)::date)
           OVER (PARTITION BY c.customer_unique_id)            AS cohort_month
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status NOT IN ('canceled', 'unavailable');


-- C1. How many new customers joined each month (cohort sizes)?
SELECT cohort_month,
       COUNT(*) AS new_customers
FROM customer_orders
WHERE order_number = 1
GROUP BY cohort_month
ORDER BY cohort_month;


-- C2. Retention matrix: % of each 2017 cohort that ordered again
-- 1, 2, 3, 6, and 12 months after their first purchase month.
WITH activity AS (
    SELECT customer_unique_id,
           cohort_month,
           ((EXTRACT(YEAR  FROM order_month) - EXTRACT(YEAR  FROM cohort_month)) * 12
          +  EXTRACT(MONTH FROM order_month) - EXTRACT(MONTH FROM cohort_month))::int AS month_number
    FROM customer_orders
),
cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_unique_id) AS customers
    FROM activity
    GROUP BY cohort_month
)
SELECT a.cohort_month,
       s.customers AS cohort_size,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) FILTER (WHERE month_number = 1)  / s.customers, 2) AS m1_pct,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) FILTER (WHERE month_number = 2)  / s.customers, 2) AS m2_pct,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) FILTER (WHERE month_number = 3)  / s.customers, 2) AS m3_pct,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) FILTER (WHERE month_number = 6)  / s.customers, 2) AS m6_pct,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) FILTER (WHERE month_number = 12) / s.customers, 2) AS m12_pct
FROM activity a
JOIN cohort_size s ON s.cohort_month = a.cohort_month
WHERE a.cohort_month BETWEEN '2017-01-01' AND '2017-12-01'
GROUP BY a.cohort_month, s.customers
ORDER BY a.cohort_month;


-- C3. For customers who did return: how long until their second order?
-- LAG() looks back at the customer's previous order.
WITH with_prev AS (
    SELECT customer_unique_id,
           order_number,
           order_purchase_timestamp,
           LAG(order_purchase_timestamp) OVER (PARTITION BY customer_unique_id
                                               ORDER BY order_purchase_timestamp) AS prev_order_ts
    FROM customer_orders
)
SELECT COUNT(*) AS customers_with_second_order,
       ROUND(AVG(EXTRACT(EPOCH FROM (order_purchase_timestamp - prev_order_ts)) / 86400), 1) AS avg_days,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (
                 ORDER BY EXTRACT(EPOCH FROM (order_purchase_timestamp - prev_order_ts)) / 86400
             ))::numeric, 1) AS median_days,
       ROUND(100.0 * AVG(CASE WHEN order_purchase_timestamp - prev_order_ts < INTERVAL '1 day'
                              THEN 1 ELSE 0 END), 1) AS pct_within_1_day
FROM with_prev
WHERE order_number = 2;


-- C4. Does the review score of a customer's FIRST order predict whether they return?
-- Only cohorts up to Feb 2018, so every customer had at least ~6 months to come back.
WITH customer_summary AS (
    SELECT customer_unique_id,
           MAX(order_number) > 1 AS returned
    FROM customer_orders
    GROUP BY customer_unique_id
),
first_orders AS (
    SELECT customer_unique_id, order_id
    FROM customer_orders
    WHERE order_number = 1
      AND cohort_month <= '2018-02-01'
),
review_per_order AS (
    SELECT order_id, ROUND(AVG(review_score)) AS review_score
    FROM order_reviews
    GROUP BY order_id
)
SELECT r.review_score AS first_order_review,
       COUNT(*)       AS customers,
       ROUND(100.0 * AVG(CASE WHEN cs.returned THEN 1 ELSE 0 END), 2) AS pct_returned
FROM first_orders f
JOIN customer_summary cs ON cs.customer_unique_id = f.customer_unique_id
JOIN review_per_order r  ON r.order_id = f.order_id
GROUP BY r.review_score
ORDER BY r.review_score;


-- C5. Are customers whose first order arrived LATE less likely to return?
WITH customer_summary AS (
    SELECT customer_unique_id,
           MAX(order_number) > 1 AS returned
    FROM customer_orders
    GROUP BY customer_unique_id
),
first_orders AS (
    SELECT co.customer_unique_id,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 'late' ELSE 'on_time' END AS first_delivery
    FROM customer_orders co
    JOIN orders o ON o.order_id = co.order_id
    WHERE co.order_number = 1
      AND co.cohort_month <= '2018-02-01'
      AND o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT f.first_delivery,
       COUNT(*) AS customers,
       ROUND(100.0 * AVG(CASE WHEN cs.returned THEN 1 ELSE 0 END), 2) AS pct_returned
FROM first_orders f
JOIN customer_summary cs ON cs.customer_unique_id = f.customer_unique_id
GROUP BY f.first_delivery;
