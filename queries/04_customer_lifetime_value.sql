-- ============================================================
-- Q4. CUSTOMER LIFETIME VALUE (CLV)
-- Business question: "What is each customer worth over time,
-- and how fast do they reach key value milestones?"
-- Skills: window functions (running SUM), ROW_NUMBER, CTEs
-- ============================================================

WITH order_revenue AS (
    SELECT
        o.customer_id,
        o.order_id,
        o.order_date,
        ROUND(SUM(oi.quantity * oi.unit_price), 2) AS order_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status != 'Cancelled'
    GROUP BY o.customer_id, o.order_id, o.order_date
),
running_clv AS (
    SELECT
        customer_id,
        order_id,
        order_date,
        order_revenue,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date) AS order_sequence,
        SUM(order_revenue) OVER (
            PARTITION BY customer_id ORDER BY order_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_clv
    FROM order_revenue
)
SELECT
    c.customer_id,
    c.customer_segment,
    r.order_sequence,
    r.order_date,
    r.order_revenue,
    r.cumulative_clv
FROM running_clv r
JOIN customers c ON c.customer_id = r.customer_id
ORDER BY r.customer_id, r.order_sequence
LIMIT 200;   -- preview; drop LIMIT for full export

-- Top 20 customers by total lifetime value
-- (uncomment to run instead of the query above)
-- SELECT customer_id, MAX(cumulative_clv) AS lifetime_value
-- FROM running_clv GROUP BY customer_id ORDER BY lifetime_value DESC LIMIT 20;
