-- 03_exploration.sql
-- First round of exploratory questions. Run each query on its own and
-- write down what you find; the findings go in your README.

-- Q1. What date range does the data cover?
SELECT MIN(order_purchase_timestamp) AS first_order,
       MAX(order_purchase_timestamp) AS last_order
FROM orders;

-- Q2. How are orders distributed across statuses?
SELECT order_status,
       COUNT(*) AS num_orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY order_status
ORDER BY num_orders DESC;

-- Q3. How did order volume and revenue change month to month?
SELECT DATE_TRUNC('month', o.order_purchase_timestamp)::date AS month,
       COUNT(DISTINCT o.order_id)                            AS num_orders,
       ROUND(SUM(oi.price), 2)                               AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY 1
ORDER BY 1;

-- Q4. Which 10 product categories bring in the most revenue?
SELECT COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category,
       COUNT(DISTINCT oi.order_id) AS num_orders,
       ROUND(SUM(oi.price), 2)     AS revenue,
       ROUND(AVG(oi.price), 2)     AS avg_item_price
FROM order_items oi
JOIN products p              ON p.product_id = oi.product_id
LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
GROUP BY 1
ORDER BY revenue DESC
LIMIT 10;

-- Q5. Which states have the most customers and spend the most per order?
WITH order_totals AS (
    SELECT order_id, SUM(price + freight_value) AS order_total
    FROM order_items
    GROUP BY order_id
)
SELECT c.customer_state,
       COUNT(DISTINCT c.customer_unique_id) AS num_customers,
       ROUND(AVG(ot.order_total), 2)        AS avg_order_value
FROM orders o
JOIN customers c     ON c.customer_id = o.customer_id
JOIN order_totals ot ON ot.order_id = o.order_id
GROUP BY c.customer_state
ORDER BY num_customers DESC;

-- Q6. Do late deliveries lead to worse reviews?  (the headline question)
WITH delivered AS (
    SELECT order_id,
           CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                THEN 'late' ELSE 'on_time' END AS delivery_status
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
)
SELECT d.delivery_status,
       COUNT(*)                                                    AS num_reviews,
       ROUND(AVG(r.review_score), 2)                               AS avg_score,
       ROUND(100.0 * AVG(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END), 1) AS pct_negative
FROM delivered d
JOIN order_reviews r ON r.order_id = d.order_id
GROUP BY d.delivery_status;

-- Q7. How many customers ever came back for a second order?
WITH orders_per_customer AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS num_orders
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
)
SELECT COUNT(*)                                               AS total_customers,
       SUM(CASE WHEN num_orders > 1 THEN 1 ELSE 0 END)        AS repeat_customers,
       ROUND(100.0 * AVG(CASE WHEN num_orders > 1 THEN 1 ELSE 0 END), 2) AS pct_repeat
FROM orders_per_customer;
