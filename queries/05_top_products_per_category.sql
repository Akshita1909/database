-- ============================================================
-- Q5. TOP PRODUCTS PER CATEGORY (best-seller leaderboard)
-- Business question: "What are the top 3 revenue-driving
-- products in each category, e.g. for homepage merchandising?"
-- Skills: window functions (RANK partitioned by category), joins
-- ============================================================

WITH product_revenue AS (
    SELECT
        p.product_id,
        p.product_name,
        cat.category_name,
        ROUND(SUM(oi.quantity * oi.unit_price), 2) AS revenue,
        SUM(oi.quantity)                            AS units_sold
    FROM order_items oi
    JOIN orders o      ON o.order_id = oi.order_id AND o.order_status != 'Cancelled'
    JOIN products p    ON p.product_id = oi.product_id
    JOIN categories cat ON cat.category_id = p.category_id
    GROUP BY p.product_id, p.product_name, cat.category_name
),
ranked AS (
    SELECT
        *,
        RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS rank_in_category
    FROM product_revenue
)
SELECT category_name, rank_in_category, product_name, revenue, units_sold
FROM ranked
WHERE rank_in_category <= 3
ORDER BY category_name, rank_in_category;
