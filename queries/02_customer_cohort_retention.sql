-- ============================================================
-- Q2. CUSTOMER COHORT RETENTION
-- Business question: "Of customers who first purchased in month
-- X, what share are still buying N months later?" Classic
-- retention-curve question asked in Amazon/retail DA interviews.
-- Skills: CTEs, window functions, self-join via month arithmetic
-- ============================================================

WITH first_purchase AS (
    SELECT
        customer_id,
        MIN(strftime('%Y-%m', order_date)) AS cohort_month
    FROM orders
    WHERE order_status != 'Cancelled'
    GROUP BY customer_id
),
activity AS (
    SELECT DISTINCT
        o.customer_id,
        strftime('%Y-%m', o.order_date) AS active_month
    FROM orders o
    WHERE o.order_status != 'Cancelled'
),
cohort_activity AS (
    SELECT
        f.cohort_month,
        a.active_month,
        -- months since first purchase
        (CAST(strftime('%Y', a.active_month || '-01') AS INT) - CAST(strftime('%Y', f.cohort_month || '-01') AS INT)) * 12
        + (CAST(strftime('%m', a.active_month || '-01') AS INT) - CAST(strftime('%m', f.cohort_month || '-01') AS INT)) AS month_number,
        a.customer_id
    FROM activity a
    JOIN first_purchase f ON f.customer_id = a.customer_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_customers
    FROM first_purchase
    GROUP BY cohort_month
)
SELECT
    ca.cohort_month,
    cs.cohort_customers,
    ca.month_number,
    COUNT(DISTINCT ca.customer_id)                                   AS active_customers,
    ROUND(100.0 * COUNT(DISTINCT ca.customer_id) / cs.cohort_customers, 1) AS retention_pct
FROM cohort_activity ca
JOIN cohort_size cs ON cs.cohort_month = ca.cohort_month
WHERE ca.month_number BETWEEN 0 AND 6   -- first 6 months of cohort life
GROUP BY ca.cohort_month, ca.month_number, cs.cohort_customers
ORDER BY ca.cohort_month, ca.month_number;
