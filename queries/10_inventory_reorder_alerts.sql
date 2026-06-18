-- ============================================================
-- Q10. INVENTORY HEALTH — DAYS OF SUPPLY & REORDER ALERTS
-- Business question: "Which products are about to stock out,
-- given recent sales velocity?" Core supply-chain analytics.
-- Skills: CTEs, window functions for trailing sales rate, joins
-- ============================================================

WITH recent_sales AS (
    -- average daily units sold per product over the trailing 30 days of data
    SELECT
        oi.product_id,
        SUM(oi.quantity) / 30.0 AS avg_daily_units
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    WHERE o.order_status != 'Cancelled'
      AND o.order_date >= '2026-05-01'
    GROUP BY oi.product_id
)
SELECT
    p.product_id,
    p.product_name,
    w.warehouse_name,
    i.stock_quantity,
    i.reorder_threshold,
    ROUND(COALESCE(rs.avg_daily_units, 0), 2)                                  AS avg_daily_units_sold,
    ROUND(i.stock_quantity / NULLIF(rs.avg_daily_units, 0), 1)                 AS days_of_supply,
    CASE
        WHEN i.stock_quantity <= i.reorder_threshold THEN 'REORDER NOW'
        WHEN i.stock_quantity / NULLIF(rs.avg_daily_units, 0) <= 14 THEN 'REORDER SOON (<2 wks supply)'
        ELSE 'OK'
    END AS stock_status
FROM inventory i
JOIN products p   ON p.product_id = i.product_id
JOIN warehouses w ON w.warehouse_id = i.warehouse_id
LEFT JOIN recent_sales rs ON rs.product_id = i.product_id
WHERE i.stock_quantity <= i.reorder_threshold
   OR i.stock_quantity / NULLIF(rs.avg_daily_units, 0) <= 14
ORDER BY days_of_supply ASC
LIMIT 30;
