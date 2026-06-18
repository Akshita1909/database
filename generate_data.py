"""
generate_data.py
Builds a realistic, Amazon-style e-commerce dataset in SQLite.

Design choices that make the data interesting to query (not just random noise):
  - Order volume has seasonality: Prime Day (July) and Black Friday/Cyber Monday
    (late Nov) spikes, plus a December holiday lift and a YoY growth trend.
  - ~12% of sellers are flagged "low_quality" under the hood (not exposed as a
    column) and driven into worse review scores + higher return rates, so a
    return-rate / seller-scorecard query actually surfaces a root cause.
  - Customers have a simulated active window (signup -> churn point), so
    cohort retention curves decay realistically instead of looking flat.
  - Product popularity follows a Zipf-like distribution (a few bestsellers
    drive most volume), like real catalogs.

Run:
    python3 generate_data.py
Output:
    data/commerce.db
"""

import sqlite3
import random
import datetime
from faker import Faker

random.seed(42)
fake = Faker()
Faker.seed(42)

DB_PATH = "data/commerce.db"

N_CUSTOMERS = 8000
N_SELLERS = 300
N_PRODUCTS = 2000
N_ORDERS = 60000
N_WAREHOUSES = 5

START_DATE = datetime.date(2024, 6, 1)
END_DATE = datetime.date(2026, 6, 1)
TOTAL_DAYS = (END_DATE - START_DATE).days

COUNTRIES = ["US", "US", "US", "US", "UK", "CA", "DE", "IN", "AU", "FR"]  # weighted toward US

# ------------------------------------------------------------------
# DB setup
# ------------------------------------------------------------------
conn = sqlite3.connect(DB_PATH)
cur = conn.cursor()
cur.executescript(open("schema.sql").read())
conn.commit()


def day_weight(d: datetime.date) -> float:
    """Seasonality + YoY growth multiplier for a given calendar day."""
    w = 1.0
    # YoY growth: later dates get more volume
    years_in = (d - START_DATE).days / 365.0
    w *= (1.0 + 0.35 * years_in)
    # Prime Day bump (mid July, ~4 days)
    if d.month == 7 and 9 <= d.day <= 12:
        w *= 4.5
    # Black Friday / Cyber Monday (last week of Nov)
    if d.month == 11 and d.day >= 24:
        w *= 6.0
    # December holiday lift
    if d.month == 12 and d.day <= 24:
        w *= 2.2
    # Slight weekday lift (weekend shopping)
    if d.weekday() >= 5:
        w *= 1.15
    return w


all_days = [START_DATE + datetime.timedelta(days=i) for i in range(TOTAL_DAYS)]
day_weights = [day_weight(d) for d in all_days]

# ------------------------------------------------------------------
# Warehouses
# ------------------------------------------------------------------
warehouses = [
    (1, "US-EAST-1", "US"),
    (2, "US-WEST-2", "US"),
    (3, "EU-CENTRAL-1", "DE"),
    (4, "IN-NORTH-1", "IN"),
    (5, "APAC-SOUTHEAST-1", "AU"),
]
cur.executemany("INSERT INTO warehouses VALUES (?,?,?)", warehouses)

# ------------------------------------------------------------------
# Categories (2-level hierarchy)
# ------------------------------------------------------------------
category_tree = {
    "Electronics": ["Mobile Phones", "Laptops", "Headphones", "Cameras"],
    "Home & Kitchen": ["Cookware", "Furniture", "Home Decor", "Appliances"],
    "Fashion": ["Men's Clothing", "Women's Clothing", "Footwear", "Accessories"],
    "Books": ["Fiction", "Non-Fiction", "Children's Books"],
    "Grocery": ["Snacks", "Beverages", "Pantry Staples"],
    "Beauty": ["Skincare", "Haircare", "Makeup"],
    "Sports & Outdoors": ["Fitness Equipment", "Camping Gear", "Cycling"],
    "Toys & Games": ["Action Figures", "Board Games", "Puzzles"],
}

categories = []
cat_id = 1
parent_ids = {}
for parent_name, children in category_tree.items():
    categories.append((cat_id, parent_name, None))
    parent_ids[parent_name] = cat_id
    cat_id += 1

leaf_categories = []  # (id, name, parent_id)
for parent_name, children in category_tree.items():
    pid = parent_ids[parent_name]
    for child_name in children:
        categories.append((cat_id, child_name, pid))
        leaf_categories.append((cat_id, child_name, pid))
        cat_id += 1

cur.executemany("INSERT INTO categories VALUES (?,?,?)", categories)

# ------------------------------------------------------------------
# Sellers (~12% flagged low quality internally)
# ------------------------------------------------------------------
sellers = []
seller_quality = {}  # seller_id -> bool (low_quality)
for sid in range(1, N_SELLERS + 1):
    low_q = random.random() < 0.12
    seller_quality[sid] = low_q
    rating = round(random.uniform(2.2, 3.4) if low_q else random.uniform(3.8, 5.0), 2)
    signup = fake.date_between(start_date=datetime.date(2019, 1, 1), end_date=START_DATE)
    sellers.append((sid, fake.company(), random.choice(COUNTRIES), signup.isoformat(), rating))
cur.executemany("INSERT INTO sellers VALUES (?,?,?,?,?)", sellers)

# ------------------------------------------------------------------
# Customers (simulated active window for churn/cohort realism)
# ------------------------------------------------------------------
customers = []
customer_active_window = {}  # customer_id -> (active_start, active_end)
segments = ["Prime"] * 45 + ["Consumer"] * 40 + ["Business"] * 15
for cid in range(1, N_CUSTOMERS + 1):
    signup = fake.date_between(start_date=datetime.date(2021, 1, 1), end_date=END_DATE)
    signup = max(signup, datetime.date(2021, 1, 1))
    email = fake.unique.email()
    fn, ln = fake.first_name(), fake.last_name()
    seg = random.choice(segments)
    customers.append((cid, fn, ln, email, random.choice(COUNTRIES), signup.isoformat(), seg))

    active_start = max(signup, START_DATE)
    # ~30% of customers churn before the dataset window ends
    if random.random() < 0.30:
        churn_offset = random.randint(30, 500)
        active_end = min(END_DATE, active_start + datetime.timedelta(days=churn_offset))
    else:
        active_end = END_DATE
    customer_active_window[cid] = (active_start, active_end)

cur.executemany("INSERT INTO customers VALUES (?,?,?,?,?,?,?)", customers)

# ------------------------------------------------------------------
# Products (Zipf-like popularity weight stored for sampling, not in DB)
# ------------------------------------------------------------------
PRICE_RANGES = {
    "Mobile Phones": (150, 1200), "Laptops": (300, 2200), "Headphones": (15, 350), "Cameras": (80, 1800),
    "Cookware": (10, 220), "Furniture": (40, 900), "Home Decor": (8, 180), "Appliances": (25, 650),
    "Men's Clothing": (10, 120), "Women's Clothing": (10, 140), "Footwear": (15, 200), "Accessories": (5, 90),
    "Fiction": (6, 25), "Non-Fiction": (8, 35), "Children's Books": (5, 20),
    "Snacks": (2, 15), "Beverages": (2, 20), "Pantry Staples": (3, 25),
    "Skincare": (8, 80), "Haircare": (6, 60), "Makeup": (5, 70),
    "Fitness Equipment": (10, 400), "Camping Gear": (15, 350), "Cycling": (20, 900),
    "Action Figures": (8, 60), "Board Games": (10, 70), "Puzzles": (5, 30),
}
ADJ = ["Premium", "Essential", "Pro", "Classic", "UltraLight", "Compact", "Deluxe", "Everyday", "Advanced", "Eco"]

products = []
product_category = {}
product_seller = {}
product_price = {}
for pid in range(1, N_PRODUCTS + 1):
    cat_id_, cat_name, _ = random.choice(leaf_categories)
    lo, hi = PRICE_RANGES[cat_name]
    price = round(random.uniform(lo, hi), 2)
    cost = round(price * random.uniform(0.45, 0.70), 2)
    seller_id = random.randint(1, N_SELLERS)
    launch = fake.date_between(start_date=datetime.date(2020, 1, 1), end_date=END_DATE)
    name = f"{random.choice(ADJ)} {cat_name} {fake.word().capitalize()} {random.randint(100,999)}"
    products.append((pid, name, cat_id_, seller_id, price, cost, launch.isoformat()))
    product_category[pid] = cat_id_
    product_seller[pid] = seller_id
    product_price[pid] = price

cur.executemany("INSERT INTO products VALUES (?,?,?,?,?,?,?)", products)

# Zipf popularity weights over product IDs (a few bestsellers dominate)
product_ids = list(range(1, N_PRODUCTS + 1))
random.shuffle(product_ids)
zipf_weights = [1.0 / (rank + 1) ** 1.05 for rank in range(N_PRODUCTS)]
product_popularity = dict(zip(product_ids, zipf_weights))
pop_products = list(product_popularity.keys())
pop_weights = list(product_popularity.values())

# ------------------------------------------------------------------
# Inventory
# ------------------------------------------------------------------
inventory_rows = []
for pid in range(1, N_PRODUCTS + 1):
    n_wh = random.randint(1, 3)
    for wh in random.sample(range(1, N_WAREHOUSES + 1), n_wh):
        stock = random.randint(0, 500)
        reorder = random.randint(20, 80)
        restock = fake.date_between(start_date=datetime.date(2026, 1, 1), end_date=END_DATE)
        inventory_rows.append((pid, wh, stock, reorder, restock.isoformat()))
cur.executemany("INSERT INTO inventory VALUES (?,?,?,?,?)", inventory_rows)

# ------------------------------------------------------------------
# Orders + Order Items
# ------------------------------------------------------------------
PAYMENT_METHODS = ["Credit Card"] * 50 + ["Debit Card"] * 20 + ["Amazon Pay"] * 15 + ["COD"] * 10 + ["Gift Card"] * 5
STATUS_WEIGHTS = ["Delivered"] * 90 + ["Cancelled"] * 5 + ["Processing"] * 2 + ["Returned"] * 3

order_rows = []
item_rows = []
order_item_id = 1
customer_ids = list(range(1, N_CUSTOMERS + 1))

for oid in range(1, N_ORDERS + 1):
    order_day = random.choices(all_days, weights=day_weights, k=1)[0]

    # pick a customer who is "active" on that day
    cid = random.choice(customer_ids)
    a_start, a_end = customer_active_window[cid]
    tries = 0
    while not (a_start <= order_day <= a_end) and tries < 5:
        cid = random.choice(customer_ids)
        a_start, a_end = customer_active_window[cid]
        tries += 1
    order_ts = datetime.datetime.combine(order_day, datetime.time(random.randint(0, 23), random.randint(0, 59)))

    status = random.choice(STATUS_WEIGHTS)
    payment = random.choice(PAYMENT_METHODS)
    cust_country = customers[cid - 1][4]
    order_rows.append((oid, cid, order_ts.isoformat(sep=" "), status, payment, cust_country))

    n_items = random.choices([1, 2, 3, 4, 5], weights=[40, 30, 15, 10, 5])[0]
    chosen_products = random.choices(pop_products, weights=pop_weights, k=n_items)
    is_sale_period = day_weight(order_day) > 2.0
    for pid in chosen_products:
        qty = random.choices([1, 2, 3], weights=[70, 22, 8])[0]
        base_price = product_price[pid]
        discount = round(random.uniform(0.10, 0.35), 2) if (is_sale_period and random.random() < 0.6) else 0.0
        unit_price = round(base_price * (1 - discount), 2)
        item_rows.append((order_item_id, oid, pid, qty, unit_price, discount))
        order_item_id += 1

cur.executemany("INSERT INTO orders VALUES (?,?,?,?,?,?)", order_rows)
cur.executemany("INSERT INTO order_items VALUES (?,?,?,?,?,?)", item_rows)
conn.commit()

# ------------------------------------------------------------------
# Returns (rate driven by seller quality + category)
# ------------------------------------------------------------------
HIGH_RETURN_CATEGORIES = {"Men's Clothing", "Women's Clothing", "Footwear"}
cat_name_by_id = {c[0]: c[1] for c in categories}

return_rows = []
return_id = 1
REASONS = ["Defective", "Not as described", "Wrong item shipped", "Changed mind", "Damaged in transit"]

delivered_order_ids = {o[0] for o in order_rows if o[3] in ("Delivered", "Returned")}
order_date_by_id = {o[0]: o[2] for o in order_rows}
order_customer_by_id = {o[0]: o[1] for o in order_rows}

for item in item_rows:
    order_item_id_, oid, pid, qty, unit_price, discount = item
    if oid not in delivered_order_ids:
        continue
    seller = product_seller[pid]
    cat_name = cat_name_by_id[product_category[pid]]
    base_rate = 0.15 if seller_quality[seller] else 0.035
    if cat_name in HIGH_RETURN_CATEGORIES:
        base_rate += 0.05
    if random.random() < base_rate:
        order_dt = datetime.datetime.fromisoformat(order_date_by_id[oid]).date()
        ret_date = order_dt + datetime.timedelta(days=random.randint(2, 25))
        if ret_date > END_DATE:
            ret_date = END_DATE
        reason = random.choices(REASONS, weights=[35, 30, 15, 5, 15])[0] if seller_quality[seller] \
            else random.choice(REASONS)
        return_rows.append((return_id, order_item_id_, ret_date.isoformat(), reason))
        return_id += 1

cur.executemany("INSERT INTO returns VALUES (?,?,?,?)", return_rows)

# ------------------------------------------------------------------
# Reviews (rating driven by seller quality)
# ------------------------------------------------------------------
review_rows = []
review_id = 1
for item in item_rows:
    order_item_id_, oid, pid, qty, unit_price, discount = item
    if oid not in delivered_order_ids:
        continue
    if random.random() < 0.30:
        cid = order_customer_by_id[oid]
        seller = product_seller[pid]
        if seller_quality[seller]:
            rating = random.choices([1, 2, 3, 4, 5], weights=[25, 30, 25, 15, 5])[0]
        else:
            rating = random.choices([1, 2, 3, 4, 5], weights=[3, 5, 12, 35, 45])[0]
        order_dt = datetime.datetime.fromisoformat(order_date_by_id[oid]).date()
        rev_date = min(END_DATE, order_dt + datetime.timedelta(days=random.randint(3, 30)))
        review_rows.append((review_id, pid, cid, rating, rev_date.isoformat(), True))
        review_id += 1

cur.executemany("INSERT INTO reviews VALUES (?,?,?,?,?,?)", review_rows)
conn.commit()

# ------------------------------------------------------------------
# Customer browsing events (synthetic funnel layer: view -> cart -> purchase)
# Note: approximates browsing behavior at the right proportions; it is not
# a literal 1:1 join to the orders table (kept simple on purpose).
# ------------------------------------------------------------------
event_rows = []
event_id = 1
N_SESSIONS = 130000

for _ in range(N_SESSIONS):
    cid = random.choice(customer_ids)
    a_start, a_end = customer_active_window[cid]
    session_day = random.choices(all_days, weights=day_weights, k=1)[0]
    if not (a_start <= session_day <= a_end):
        continue
    pid = random.choices(pop_products, weights=pop_weights, k=1)[0]
    cat_name = cat_name_by_id[product_category[pid]]
    ts = datetime.datetime.combine(session_day, datetime.time(random.randint(0, 23), random.randint(0, 59)))

    event_rows.append((event_id, cid, pid, "view", ts.isoformat(sep=" ")))
    event_id += 1

    if random.random() < 0.35:
        ts2 = ts + datetime.timedelta(minutes=random.randint(1, 30))
        event_rows.append((event_id, cid, pid, "add_to_cart", ts2.isoformat(sep=" ")))
        event_id += 1

        # fashion/footwear cart abandonment runs higher, electronics converts better
        conv_rate = 0.55 if cat_name in ("Mobile Phones", "Laptops") else 0.40
        if random.random() < conv_rate:
            ts3 = ts2 + datetime.timedelta(minutes=random.randint(1, 60))
            event_rows.append((event_id, cid, pid, "purchase", ts3.isoformat(sep=" ")))
            event_id += 1

cur.executemany("INSERT INTO customer_events VALUES (?,?,?,?,?)", event_rows)
conn.commit()

# ------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------
for t in ["customers", "sellers", "products", "orders", "order_items", "returns", "reviews", "customer_events", "inventory"]:
    n = cur.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
    print(f"{t:18s} {n:>8,} rows")

conn.close()
