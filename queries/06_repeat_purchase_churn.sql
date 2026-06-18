-- ============================================================
-- Q6. REPEAT PURCHASE RATE & CHURN FLAG
-- Business question: "What share of customers buy more than
-- once, and who hasn't ordered in 90+ days (likely churned)?"
-- Skills: CTEs, conditional aggregation, date math
-- ============================================================

WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id)            AS total_orders,
        MAX(order_date)                     AS last_order_date,
        CAST(julianday('2026-06-01') - julianday(MAX(order_date)) AS INT) AS days_since_last_order
    FROM orders
    WHERE order_status != 'Cancelled'
    GROUP BY customer_id
)
SELECT
    CASE WHEN total_orders > 1 THEN 'Repeat Customer' ELSE 'One-Time Customer' END AS customer_type,
    CASE WHEN days_since_last_order > 90 THEN 'Churned (90+ days)' ELSE 'Active' END AS churn_status,
    COUNT(*)                                              AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)    AS pct_of_customers
FROM customer_orders
GROUP BY 1, 2
ORDER BY 1, 2;
