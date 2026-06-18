-- ============================================================
-- Q3. RFM SEGMENTATION (Recency, Frequency, Monetary)
-- Business question: "Who are our best customers, and who is
-- about to churn?" Drives targeted retention/marketing spend.
-- Skills: CTEs, NTILE window function, CASE-based scoring
-- ============================================================

WITH rfm_base AS (
    SELECT
        c.customer_id,
        c.customer_segment,
        CAST((julianday('2026-06-01') - julianday(MAX(o.order_date))) AS INT) AS recency_days,
        COUNT(DISTINCT o.order_id)                                            AS frequency,
        ROUND(SUM(oi.quantity * oi.unit_price), 2)                            AS monetary
    FROM customers c
    JOIN orders o      ON o.customer_id = c.customer_id AND o.order_status != 'Cancelled'
    JOIN order_items oi ON oi.order_id = o.order_id
    GROUP BY c.customer_id, c.customer_segment
),
rfm_scored AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,   -- lower recency_days = more recent = higher score
        NTILE(5) OVER (ORDER BY frequency ASC)     AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
    FROM rfm_base
)
SELECT
    customer_id,
    customer_segment,
    recency_days,
    frequency,
    monetary,
    r_score, f_score, m_score,
    (r_score + f_score + m_score) AS rfm_total,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champion'
        WHEN f_score >= 4 AND m_score >= 4                  THEN 'Loyal High-Value'
        WHEN r_score <= 2 AND f_score >= 3                  THEN 'At Risk'
        WHEN r_score <= 2 AND f_score <= 2                  THEN 'Lost'
        WHEN r_score >= 4 AND f_score <= 2                  THEN 'New / Promising'
        ELSE 'Standard'
    END AS rfm_segment
FROM rfm_scored
ORDER BY rfm_total DESC;
