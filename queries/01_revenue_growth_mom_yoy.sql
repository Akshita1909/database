-- ============================================================
-- Q1. REVENUE GROWTH — Month-over-Month and Year-over-Year
-- Business question: "How is revenue trending, and how much of
-- it is seasonal vs. real growth?"
-- Skills: window functions (LAG), date truncation, CTEs
-- ============================================================

WITH monthly_revenue AS (
    SELECT
        strftime('%Y-%m', o.order_date)            AS month,
        ROUND(SUM(oi.quantity * oi.unit_price), 2)  AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status != 'Cancelled'
    GROUP BY 1
)
SELECT
    month,
    revenue,
    LAG(revenue, 1)  OVER (ORDER BY month) AS prev_month_revenue,
    ROUND(
        100.0 * (revenue - LAG(revenue, 1) OVER (ORDER BY month))
        / LAG(revenue, 1) OVER (ORDER BY month), 2
    ) AS mom_growth_pct,
    LAG(revenue, 12) OVER (ORDER BY month) AS revenue_same_month_last_year,
    ROUND(
        100.0 * (revenue - LAG(revenue, 12) OVER (ORDER BY month))
        / LAG(revenue, 12) OVER (ORDER BY month), 2
    ) AS yoy_growth_pct
FROM monthly_revenue
ORDER BY month;
