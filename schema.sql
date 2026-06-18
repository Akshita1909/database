-- ============================================================
-- AMAZON-STYLE E-COMMERCE ANALYTICS — SCHEMA
-- Compatible with PostgreSQL. SQLite uses a relaxed version of
-- the same DDL (see generate_data.py) since SQLite is type-loose.
-- ============================================================

CREATE TABLE warehouses (
    warehouse_id    INTEGER PRIMARY KEY,
    warehouse_name  VARCHAR(50)  NOT NULL,
    country         VARCHAR(50)  NOT NULL
);

CREATE TABLE categories (
    category_id         INTEGER PRIMARY KEY,
    category_name       VARCHAR(50) NOT NULL,
    parent_category_id  INTEGER REFERENCES categories(category_id)
);

CREATE TABLE sellers (
    seller_id       INTEGER PRIMARY KEY,
    seller_name     VARCHAR(100) NOT NULL,
    country         VARCHAR(50)  NOT NULL,
    signup_date     DATE         NOT NULL,
    seller_rating   DECIMAL(3,2)
);

CREATE TABLE customers (
    customer_id       INTEGER PRIMARY KEY,
    first_name        VARCHAR(50),
    last_name         VARCHAR(50),
    email             VARCHAR(100) UNIQUE,
    country           VARCHAR(50),
    signup_date       DATE NOT NULL,
    customer_segment  VARCHAR(20) CHECK (customer_segment IN ('Prime','Consumer','Business'))
);

CREATE TABLE products (
    product_id    INTEGER PRIMARY KEY,
    product_name  VARCHAR(150) NOT NULL,
    category_id   INTEGER REFERENCES categories(category_id),
    seller_id     INTEGER REFERENCES sellers(seller_id),
    price         DECIMAL(10,2) NOT NULL,
    cost          DECIMAL(10,2) NOT NULL,
    launch_date   DATE NOT NULL
);

CREATE TABLE inventory (
    product_id        INTEGER REFERENCES products(product_id),
    warehouse_id      INTEGER REFERENCES warehouses(warehouse_id),
    stock_quantity    INTEGER NOT NULL,
    reorder_threshold INTEGER NOT NULL,
    last_restock_date DATE,
    PRIMARY KEY (product_id, warehouse_id)
);

CREATE TABLE orders (
    order_id          INTEGER PRIMARY KEY,
    customer_id       INTEGER REFERENCES customers(customer_id),
    order_date        TIMESTAMP NOT NULL,
    order_status      VARCHAR(20) CHECK (order_status IN ('Delivered','Cancelled','Returned','Processing')),
    payment_method    VARCHAR(20),
    shipping_country  VARCHAR(50)
);

CREATE TABLE order_items (
    order_item_id  INTEGER PRIMARY KEY,
    order_id       INTEGER REFERENCES orders(order_id),
    product_id     INTEGER REFERENCES products(product_id),
    quantity       INTEGER NOT NULL,
    unit_price     DECIMAL(10,2) NOT NULL,
    discount_pct   DECIMAL(4,2) DEFAULT 0
);

CREATE TABLE returns (
    return_id       INTEGER PRIMARY KEY,
    order_item_id   INTEGER REFERENCES order_items(order_item_id),
    return_date     DATE NOT NULL,
    return_reason   VARCHAR(50)
);

CREATE TABLE reviews (
    review_id          INTEGER PRIMARY KEY,
    product_id         INTEGER REFERENCES products(product_id),
    customer_id        INTEGER REFERENCES customers(customer_id),
    rating             INTEGER CHECK (rating BETWEEN 1 AND 5),
    review_date        DATE NOT NULL,
    verified_purchase  BOOLEAN DEFAULT TRUE
);

-- Clickstream funnel: view -> add_to_cart -> purchase
CREATE TABLE customer_events (
    event_id        INTEGER PRIMARY KEY,
    customer_id     INTEGER REFERENCES customers(customer_id),
    product_id      INTEGER REFERENCES products(product_id),
    event_type      VARCHAR(20) CHECK (event_type IN ('view','add_to_cart','purchase')),
    event_timestamp TIMESTAMP NOT NULL
);

-- Helpful indexes for query performance at scale
CREATE INDEX idx_orders_customer   ON orders(customer_id);
CREATE INDEX idx_orders_date       ON orders(order_date);
CREATE INDEX idx_items_order       ON order_items(order_id);
CREATE INDEX idx_items_product     ON order_items(product_id);
CREATE INDEX idx_events_customer   ON customer_events(customer_id);
CREATE INDEX idx_events_product    ON customer_events(product_id);
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_seller   ON products(seller_id);
