-- ============================================================
-- Q8. MARKET BASKET ANALYSIS — "Frequently Bought Together"
-- Business question: "Which product pairs co-occur most often
-- in the same order?" Powers cross-sell/bundle recommendations.
-- Skills: self-join on order_items, dedup pairing logic, CTEs
-- ============================================================

WITH order_pairs AS (
    SELECT
        a.order_id,
        a.product_id AS product_a,
        b.product_id AS product_b
    FROM order_items a
    JOIN order_items b
        ON a.order_id = b.order_id
        AND a.product_id < b.product_id   -- avoid (A,B)/(B,A) duplicates and self-pairs
)
SELECT
    pa.product_name AS product_a,
    pb.product_name AS product_b,
    COUNT(*)        AS times_bought_together
FROM order_pairs op
JOIN products pa ON pa.product_id = op.product_a
JOIN products pb ON pb.product_id = op.product_b
GROUP BY op.product_a, op.product_b
HAVING COUNT(*) >= 3
ORDER BY times_bought_together DESC
LIMIT 25;
