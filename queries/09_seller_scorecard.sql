-- ============================================================
-- Q9. SELLER PERFORMANCE SCORECARD
-- Business question: "Rank sellers on a balanced scorecard
-- (revenue, return rate, review quality) to decide who gets
-- featured placement vs. a quality warning." Mirrors how
-- marketplaces actually govern third-party sellers.
-- Skills: multiple CTEs, LEFT JOIN aggregation, composite scoring
-- ============================================================

WITH seller_revenue AS (
    SELECT
        p.seller_id,
        ROUND(SUM(oi.quantity * oi.unit_price), 2) AS total_revenue,
        COUNT(DISTINCT oi.order_item_id)            AS items_sold
    FROM order_items oi
    JOIN orders o   ON o.order_id = oi.order_id AND o.order_status != 'Cancelled'
    JOIN products p ON p.product_id = oi.product_id
    GROUP BY p.seller_id
),
seller_returns AS (
    SELECT
        p.seller_id,
        COUNT(r.return_id) AS total_returns
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN returns r ON r.order_item_id = oi.order_item_id
    GROUP BY p.seller_id
),
seller_reviews AS (
    SELECT
        p.seller_id,
        ROUND(AVG(rv.rating), 2) AS avg_rating,
        COUNT(rv.review_id)      AS review_count
    FROM reviews rv
    JOIN products p ON p.product_id = rv.product_id
    GROUP BY p.seller_id
)
SELECT
    s.seller_id,
    s.seller_name,
    s.country,
    sr.total_revenue,
    sr.items_sold,
    ROUND(100.0 * COALESCE(srt.total_returns, 0) / sr.items_sold, 2) AS return_rate_pct,
    COALESCE(sv.avg_rating, 0)   AS avg_review_rating,
    COALESCE(sv.review_count, 0) AS review_count,
    -- composite score: normalize revenue rank, penalize returns, reward rating
    RANK() OVER (ORDER BY sr.total_revenue DESC) AS revenue_rank,
    CASE
        WHEN ROUND(100.0 * COALESCE(srt.total_returns,0) / sr.items_sold, 2) > 10
             OR COALESCE(sv.avg_rating, 5) < 3.2
        THEN 'Quality Warning'
        ELSE 'Healthy'
    END AS seller_status
FROM sellers s
JOIN seller_revenue sr ON sr.seller_id = s.seller_id
LEFT JOIN seller_returns srt ON srt.seller_id = s.seller_id
LEFT JOIN seller_reviews sv  ON sv.seller_id  = s.seller_id
ORDER BY sr.total_revenue DESC
LIMIT 30;
