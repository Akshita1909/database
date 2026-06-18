-- ============================================================
-- Q12. CATEGORY HIERARCHY REVENUE ROLLUP (Recursive CTE)
-- Business question: "Show revenue rolled up from subcategory to
-- parent department, in one query, regardless of tree depth."
-- Skills: recursive CTE, hierarchical aggregation
-- ============================================================

WITH RECURSIVE category_path AS (
    -- anchor: top-level departments
    SELECT
        category_id,
        category_name,
        parent_category_id,
        category_id AS top_level_id,
        category_name AS top_level_name
    FROM categories
    WHERE parent_category_id IS NULL

    UNION ALL

    -- recursive: attach children to their top-level ancestor
    SELECT
        c.category_id,
        c.category_name,
        c.parent_category_id,
        cp.top_level_id,
        cp.top_level_name
    FROM categories c
    JOIN category_path cp ON c.parent_category_id = cp.category_id
),
category_revenue AS (
    SELECT
        p.category_id,
        ROUND(SUM(oi.quantity * oi.unit_price), 2) AS revenue
    FROM order_items oi
    JOIN orders o   ON o.order_id = oi.order_id AND o.order_status != 'Cancelled'
    JOIN products p ON p.product_id = oi.product_id
    GROUP BY p.category_id
)
SELECT
    cp.top_level_name                          AS department,
    cp.category_name                           AS subcategory,
    COALESCE(cr.revenue, 0)                    AS subcategory_revenue,
    SUM(COALESCE(cr.revenue, 0)) OVER (PARTITION BY cp.top_level_name) AS department_total_revenue
FROM category_path cp
LEFT JOIN category_revenue cr ON cr.category_id = cp.category_id
WHERE cp.category_id != cp.top_level_id   -- leaf rows only; department_total via window fn above
ORDER BY department_total_revenue DESC, subcategory_revenue DESC;
