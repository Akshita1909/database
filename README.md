# Amazon-Style E-Commerce SQL Analytics

A self-contained, marketplace-scale SQL project: a synthetic but realistic
Amazon-like dataset (customers, sellers, products, orders, returns, reviews,
inventory, clickstream events) plus 12 advanced analytical queries answering
the kind of business questions asked of Data/Business Analysts at Amazon and
other e-commerce companies — revenue growth, retention, RFM segmentation,
CLV, return-rate root cause, market basket analysis, seller scorecards,
inventory health, and funnel conversion.

The dataset isn't random noise. It has seasonality (Prime Day, Black
Friday/Cyber Monday, December holidays), YoY growth, customer churn, and a
subset of underperforming sellers driving disproportionate returns — so the
queries surface real findings, not flat numbers.

## Dataset at a glance

| Table | Rows | Notes |
|---|---|---|
| customers | 8,000 | Prime / Consumer / Business segments, simulated churn |
| sellers | 300 | ~12% are quietly lower-quality (drives the return-rate story) |
| products | 2,000 | 27 leaf categories under 8 departments, Zipf-distributed popularity |
| orders | 60,000 | June 2024 – June 2026, seasonal + YoY growth baked into volume |
| order_items | 125,999 | 1–5 items per order |
| returns | 5,435 | rate driven by seller quality + category |
| reviews | 35,188 | rating driven by seller quality |
| customer_events | 130,888 | view → add_to_cart → purchase funnel |
| inventory | 3,994 | products × warehouses |

**Top-line KPIs:** $33.0M total revenue · 60,000 orders · $579 AOV · 4.31% overall return rate · 14.6% view-to-purchase conversion.

## Entity-relationship diagram

```mermaid
erDiagram
    CUSTOMERS ||--o{ ORDERS : places
    CUSTOMERS ||--o{ REVIEWS : writes
    CUSTOMERS ||--o{ CUSTOMER_EVENTS : generates
    ORDERS ||--o{ ORDER_ITEMS : contains
    PRODUCTS ||--o{ ORDER_ITEMS : "sold as"
    PRODUCTS ||--o{ REVIEWS : receives
    PRODUCTS ||--o{ CUSTOMER_EVENTS : viewed_in
    PRODUCTS ||--o{ INVENTORY : stocked_as
    SELLERS ||--o{ PRODUCTS : lists
    CATEGORIES ||--o{ PRODUCTS : classifies
    CATEGORIES ||--o{ CATEGORIES : "parent of"
    WAREHOUSES ||--o{ INVENTORY : holds
    ORDER_ITEMS ||--o{ RETURNS : "may have"
```

Full DDL: [`schema.sql`](schema.sql) (Postgres-style; SQLite uses the identical file).

## Quickstart

```bash
pip install faker numpy
python3 generate_data.py          # builds data/commerce.db (~23 MB)
python3 run_all_queries.py        # runs all 12 queries, prints previews
```

To run an individual query:

```bash
python3 -c "
import sqlite3
conn = sqlite3.connect('data/commerce.db')
for row in conn.execute(open('queries/03_rfm_segmentation.sql').read()):
    print(row)
"
```

Or open `data/commerce.db` in any SQLite client (DB Browser for SQLite, VS
Code SQLite extension, TablePlus, etc.) and run the `.sql` files directly.

**Postgres users:** run `schema.sql` against an empty database, then adapt
`generate_data.py`'s `sqlite3.connect(...)` calls to `psycopg2`/`SQLAlchemy` —
the query files are standard ANSI SQL and need no changes.

## Query catalog

| # | File | Business question | SQL techniques |
|---|---|---|---|
| 1 | `01_revenue_growth_mom_yoy.sql` | How is revenue trending month over month and year over year? | `LAG()`, CTEs |
| 2 | `02_customer_cohort_retention.sql` | What share of each signup cohort is still buying N months later? | CTEs, month-bucket joins |
| 3 | `03_rfm_segmentation.sql` | Who are our best customers, and who's about to churn? | `NTILE()`, CASE scoring |
| 4 | `04_customer_lifetime_value.sql` | What's each customer worth, and how fast does it grow? | `ROW_NUMBER()`, running `SUM() OVER` |
| 5 | `05_top_products_per_category.sql` | What are the top 3 bestsellers in every category? | `RANK()` partitioned by category |
| 6 | `06_repeat_purchase_churn.sql` | What % of customers are repeat buyers vs. one-time vs. churned? | conditional aggregation |
| 7 | `07_return_rate_root_cause.sql` | Is high return volume a category problem or a seller problem? | `LEFT JOIN` rate calc, `UNION ALL` |
| 8 | `08_market_basket_analysis.sql` | Which products are frequently bought together? | self-join, dedup logic |
| 9 | `09_seller_scorecard.sql` | Rank sellers on revenue, return rate, and review quality | multi-CTE composite scoring |
| 10 | `10_inventory_reorder_alerts.sql` | Which SKUs are about to stock out given sales velocity? | trailing sales rate, `NULLIF` |
| 11 | `11_conversion_funnel.sql` | Where do customers drop off: view → cart → purchase? | conditional aggregation, ratios |
| 12 | `12_category_hierarchy_recursive.sql` | Roll up revenue from subcategory to department, any tree depth | recursive CTE |

## Key findings (from this run's data)

- **Returns are a seller problem, not just a category problem.** Category
  return rates sit in a tight 2.8%–10.9% band, but the worst individual
  sellers run 17–28% — roughly 3–6x their category's baseline. A handful of
  sellers account for a disproportionate share of total returns.
- **Retention isn't a smooth decline — seasonality distorts it.** Cohorts
  acquired mid-year show a *rebound* in months 5–6 because that window lands
  on Black Friday/December, pulling lapsed customers back. Cohort curves
  need to control for calendar effects, not just tenure.
- **Electronics converts ~2x better than the catalog average.** Mobile
  Phones and Laptops post 19–20% view-to-purchase conversion vs. ~10-15%
  for most other categories — high purchase intent once a shopper reaches
  product view.
- **A small set of sellers combine high revenue with quality risk.** The
  scorecard query (Q9) flags sellers for review even when they're top-20 by
  revenue, which is exactly the tension a marketplace ops team has to
  resolve (cut a top seller vs. protect customer trust).

## Why this project

This mirrors the kind of analysis Amazon-style Data Analyst / Business
Analyst roles run constantly: revenue and growth reporting, customer
segmentation and retention, root-cause diagnosis on returns/quality, seller
and inventory health, and funnel optimization — all from a single
relational schema using window functions, CTEs (including recursive), and
multi-table joins rather than ORM shortcuts.
