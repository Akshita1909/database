-- ============================================================
-- Q11. CONVERSION FUNNEL — VIEW -> CART -> PURCHASE
-- Business question: "Where do we lose customers in the buying
-- funnel, and does it vary by category?" Drives UX/pricing fixes.
-- Skills: conditional aggregation, CTEs, ratio math
-- ============================================================

WITH funnel AS (
    SELECT
        cat.category_name,
        SUM(CASE WHEN ce.event_type = 'view'        THEN 1 ELSE 0 END) AS views,
        SUM(CASE WHEN ce.event_type = 'add_to_cart'  THEN 1 ELSE 0 END) AS add_to_carts,
        SUM(CASE WHEN ce.event_type = 'purchase'     THEN 1 ELSE 0 END) AS purchases
    FROM customer_events ce
    JOIN products p    ON p.product_id = ce.product_id
    JOIN categories cat ON cat.category_id = p.category_id
    GROUP BY cat.category_name
)
SELECT
    category_name,
    views,
    add_to_carts,
    purchases,
    ROUND(100.0 * add_to_carts / views, 2)        AS view_to_cart_pct,
    ROUND(100.0 * purchases / add_to_carts, 2)    AS cart_to_purchase_pct,
    ROUND(100.0 * purchases / views, 2)           AS overall_conversion_pct
FROM funnel
ORDER BY overall_conversion_pct DESC;
