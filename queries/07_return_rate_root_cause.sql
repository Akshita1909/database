-- ============================================================
-- Q7. RETURN RATE — ROOT CAUSE BY SELLER & CATEGORY
-- Business question: "Where is return volume concentrated, and
-- is it a category problem or a specific-seller problem?"
-- This is the kind of root-cause question Amazon DA/BA roles ask
-- directly: isolate the driver, not just report the symptom.
-- Skills: CTEs, LEFT JOIN for rate calculation, multi-level grouping
-- ============================================================

WITH item_level AS (
    SELECT
        oi.order_item_id,
        oi.product_id,
        p.seller_id,
        s.seller_name,
        cat.category_name,
        CASE WHEN r.return_id IS NOT NULL THEN 1 ELSE 0 END AS is_returned
    FROM order_items oi
    JOIN orders o       ON o.order_id = oi.order_id AND o.order_status != 'Cancelled'
    JOIN products p     ON p.product_id = oi.product_id
    JOIN sellers s       ON s.seller_id = p.seller_id
    JOIN categories cat  ON cat.category_id = p.category_id
    LEFT JOIN returns r  ON r.order_item_id = oi.order_item_id
)
-- 7a. Return rate by category (all categories, worst first)
SELECT 1 AS sort_group, 'By Category' AS view, category_name AS dimension,
       COUNT(*) AS items_sold, SUM(is_returned) AS items_returned,
       ROUND(100.0 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM item_level
GROUP BY category_name

UNION ALL

-- 7b. Worst 10 sellers by return rate (min 50 items sold, to avoid small-sample noise)
SELECT 2 AS sort_group, 'By Seller (worst 10)' AS view, seller_name AS dimension,
       items_sold, items_returned, return_rate_pct
FROM (
    SELECT seller_name,
           COUNT(*) AS items_sold,
           SUM(is_returned) AS items_returned,
           ROUND(100.0 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
    FROM item_level
    GROUP BY seller_id, seller_name
    HAVING COUNT(*) >= 50
    ORDER BY return_rate_pct DESC
    LIMIT 10
)

ORDER BY sort_group, return_rate_pct DESC;
