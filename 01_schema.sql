-- =====================================================================
-- ONLINE FOOD DELIVERY DATABASE MANAGEMENT SYSTEM
-- File: 01_schema.sql
-- Purpose: Database + Table creation (DDL) with all constraints
-- Engine: MySQL 8.0+
-- =====================================================================

-- ---------------------------------------------------------------------
-- STEP 0: Create and select the database
-- ---------------------------------------------------------------------
DROP DATABASE IF EXISTS food_delivery_db;
CREATE DATABASE food_delivery_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE food_delivery_db;

-- =====================================================================
-- TABLE 1: customers
-- Stores end users who order food.
-- =====================================================================
CREATE TABLE customers (
    customer_id     INT AUTO_INCREMENT PRIMARY KEY,
    full_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(100) NOT NULL UNIQUE,
    phone           VARCHAR(15)  NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    gender          ENUM('Male','Female','Other') DEFAULT 'Other',
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================================
-- TABLE 2: customer_addresses
-- One customer can have many addresses (1:M).
-- =====================================================================
CREATE TABLE customer_addresses (
    address_id      INT AUTO_INCREMENT PRIMARY KEY,
    customer_id     INT NOT NULL,
    address_line    VARCHAR(200) NOT NULL,
    city            VARCHAR(50)  NOT NULL,
    state           VARCHAR(50)  NOT NULL,
    pincode         VARCHAR(10)  NOT NULL,
    is_default      BOOLEAN DEFAULT FALSE,
    CONSTRAINT fk_address_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE CASCADE
);

-- =====================================================================
-- TABLE 3: restaurants
-- =====================================================================
CREATE TABLE restaurants (
    restaurant_id   INT AUTO_INCREMENT PRIMARY KEY,
    name            VARCHAR(100) NOT NULL,
    email           VARCHAR(100) NOT NULL UNIQUE,
    phone           VARCHAR(15)  NOT NULL UNIQUE,
    city            VARCHAR(50)  NOT NULL,
    cuisine_type    VARCHAR(50)  NOT NULL,
    avg_rating      DECIMAL(2,1) DEFAULT 0.0 CHECK (avg_rating BETWEEN 0 AND 5),
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================================
-- TABLE 4: categories
-- Food categories: Starters, Main Course, Desserts, Beverages, etc.
-- =====================================================================
CREATE TABLE categories (
    category_id     INT AUTO_INCREMENT PRIMARY KEY,
    category_name   VARCHAR(50) NOT NULL UNIQUE,
    description     VARCHAR(255)
);

-- =====================================================================
-- TABLE 5: menu_items
-- Each restaurant has many menu items; each item belongs to a category.
-- =====================================================================
CREATE TABLE menu_items (
    item_id         INT AUTO_INCREMENT PRIMARY KEY,
    restaurant_id   INT NOT NULL,
    category_id     INT NOT NULL,
    item_name       VARCHAR(100) NOT NULL,
    price           DECIMAL(8,2) NOT NULL CHECK (price > 0),
    is_veg          BOOLEAN DEFAULT TRUE,
    is_available    BOOLEAN DEFAULT TRUE,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_item_restaurant
        FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_item_category
        FOREIGN KEY (category_id) REFERENCES categories(category_id)
        ON DELETE RESTRICT
);

-- =====================================================================
-- TABLE 6: delivery_partners
-- =====================================================================
CREATE TABLE delivery_partners (
    partner_id      INT AUTO_INCREMENT PRIMARY KEY,
    full_name       VARCHAR(100) NOT NULL,
    phone           VARCHAR(15) NOT NULL UNIQUE,
    vehicle_type    ENUM('Bike','Scooter','Bicycle','Car') DEFAULT 'Bike',
    city            VARCHAR(50) NOT NULL,
    avg_rating      DECIMAL(2,1) DEFAULT 0.0 CHECK (avg_rating BETWEEN 0 AND 5),
    is_active       BOOLEAN DEFAULT TRUE,
    joined_at       DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================================
-- TABLE 7: coupons
-- =====================================================================
CREATE TABLE coupons (
    coupon_id           INT AUTO_INCREMENT PRIMARY KEY,
    coupon_code         VARCHAR(20) NOT NULL UNIQUE,
    discount_percent     DECIMAL(5,2) NOT NULL CHECK (discount_percent BETWEEN 0 AND 100),
    min_order_value     DECIMAL(8,2) DEFAULT 0,
    max_discount_amount DECIMAL(8,2) DEFAULT 100,
    valid_from          DATE NOT NULL,
    valid_to            DATE NOT NULL,
    usage_limit         INT DEFAULT 100,
    is_active           BOOLEAN DEFAULT TRUE,
    CHECK (valid_to >= valid_from)
);

-- =====================================================================
-- TABLE 8: orders
-- The central fact table linking customers, restaurants, address,
-- delivery partner and coupon.
-- =====================================================================
CREATE TABLE orders (
    order_id            INT AUTO_INCREMENT PRIMARY KEY,
    customer_id         INT NOT NULL,
    restaurant_id       INT NOT NULL,
    address_id          INT NOT NULL,
    delivery_partner_id INT NULL,
    coupon_id           INT NULL,
    order_status        ENUM('Placed','Preparing','Out for Delivery','Delivered','Cancelled')
                            DEFAULT 'Placed',
    order_date          DATETIME DEFAULT CURRENT_TIMESTAMP,
    total_amount        DECIMAL(10,2) NOT NULL CHECK (total_amount >= 0),
    discount_amount     DECIMAL(10,2) DEFAULT 0 CHECK (discount_amount >= 0),
    final_amount        DECIMAL(10,2) NOT NULL CHECK (final_amount >= 0),
    CONSTRAINT fk_order_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    CONSTRAINT fk_order_restaurant
        FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id),
    CONSTRAINT fk_order_address
        FOREIGN KEY (address_id) REFERENCES customer_addresses(address_id),
    CONSTRAINT fk_order_partner
        FOREIGN KEY (delivery_partner_id) REFERENCES delivery_partners(partner_id)
        ON DELETE SET NULL,
    CONSTRAINT fk_order_coupon
        FOREIGN KEY (coupon_id) REFERENCES coupons(coupon_id)
        ON DELETE SET NULL
);

-- =====================================================================
-- TABLE 9: order_items
-- Line items of every order (M:M bridge between orders and menu_items).
-- =====================================================================
CREATE TABLE order_items (
    order_item_id   INT AUTO_INCREMENT PRIMARY KEY,
    order_id        INT NOT NULL,
    item_id         INT NOT NULL,
    quantity        INT NOT NULL CHECK (quantity > 0),
    price_at_order  DECIMAL(8,2) NOT NULL CHECK (price_at_order > 0),
    subtotal        DECIMAL(10,2) GENERATED ALWAYS AS (quantity * price_at_order) STORED,
    CONSTRAINT fk_oi_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_oi_item
        FOREIGN KEY (item_id) REFERENCES menu_items(item_id)
);

-- =====================================================================
-- TABLE 10: payments
-- One-to-one with orders.
-- =====================================================================
CREATE TABLE payments (
    payment_id      INT AUTO_INCREMENT PRIMARY KEY,
    order_id        INT NOT NULL UNIQUE,
    payment_method  ENUM('Credit Card','Debit Card','UPI','Net Banking','Cash on Delivery')
                        NOT NULL,
    payment_status  ENUM('Pending','Success','Failed','Refunded') DEFAULT 'Pending',
    amount          DECIMAL(10,2) NOT NULL CHECK (amount >= 0),
    transaction_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_payment_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
        ON DELETE CASCADE
);

-- =====================================================================
-- TABLE 11: ratings
-- Customer rates a delivered order (restaurant + food experience).
-- =====================================================================
CREATE TABLE ratings (
    rating_id       INT AUTO_INCREMENT PRIMARY KEY,
    order_id        INT NOT NULL UNIQUE,
    customer_id     INT NOT NULL,
    restaurant_id   INT NOT NULL,
    rating          TINYINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text     VARCHAR(500),
    rating_date     DATETIME DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_rating_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_rating_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    CONSTRAINT fk_rating_restaurant
        FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id)
);

-- =====================================================================
-- TABLE 12: order_tracking
-- Multiple status updates per order (1:M) -> simulates live tracking.
-- =====================================================================
CREATE TABLE order_tracking (
    tracking_id     INT AUTO_INCREMENT PRIMARY KEY,
    order_id        INT NOT NULL,
    status          ENUM('Placed','Preparing','Out for Delivery','Delivered','Cancelled')
                        NOT NULL,
    status_time     DATETIME DEFAULT CURRENT_TIMESTAMP,
    notes           VARCHAR(255),
    CONSTRAINT fk_tracking_order
        FOREIGN KEY (order_id) REFERENCES orders(order_id)
        ON DELETE CASCADE
);

-- =====================================================================
-- INDEXES for performance (explained in docs/SQL_CONCEPTS_GUIDE.md)
-- =====================================================================
CREATE INDEX idx_orders_customer      ON orders(customer_id);
CREATE INDEX idx_orders_restaurant    ON orders(restaurant_id);
CREATE INDEX idx_orders_status_date   ON orders(order_status, order_date);
CREATE INDEX idx_menu_restaurant      ON menu_items(restaurant_id);
CREATE INDEX idx_menu_category        ON menu_items(category_id);
CREATE INDEX idx_orderitems_order     ON order_items(order_id);
CREATE INDEX idx_orderitems_item      ON order_items(item_id);
CREATE INDEX idx_ratings_restaurant   ON ratings(restaurant_id);
CREATE INDEX idx_tracking_order       ON order_tracking(order_id);
CREATE INDEX idx_customers_city       ON customer_addresses(city);
