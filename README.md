# 🍔 Online Food Delivery Database Management System (MySQL)

A realistic, production-style relational database for an online food delivery
platform (think Swiggy/Zomato/DoorDash) — built entirely in **MySQL** to
demonstrate intermediate-to-advanced SQL engineering skills: schema design,
constraints, joins, subqueries, CTEs, window functions, views, stored
procedures, functions, triggers, transactions, and query optimization.

> Built as a self-directed learning project to practice real-world database
> design and advanced SQL querying, closely modeled on how food-delivery
> companies structure their data.

---

## 📌 Project Overview

The system models the complete lifecycle of a food order:

`Customer browses restaurant menu → places order → pays → order is tracked
in real time → a delivery partner delivers it → customer rates the
experience.`

It includes **12 normalized, related tables**, **1,300+ sample rows** of
realistic data, and a full SQL toolkit (views, procedures, functions,
triggers) layered on top.

---

## ✨ Features

- 12-table normalized relational schema (3NF) with proper PK/FK relationships
- `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`, `DEFAULT`, `ENUM`, and a
  `GENERATED ALWAYS AS` computed column
- 1,300+ realistic, referentially-consistent sample records
- 3 **views** for dashboards and reporting
- 2 **functions** (customer lifetime spend, order-size classifier)
- 3 **stored procedures** (place order end-to-end, order history, top
  restaurants report)
- 3 **triggers** (auto-update restaurant rating, auto-log status changes,
  block ordering unavailable items)
- **45 interview-level queries** covering every major SQL concept, each with
  a line-by-line explanation
- Transaction examples (`COMMIT`, `ROLLBACK`, `SAVEPOINT`)
- Indexing strategy + `EXPLAIN` walkthroughs for query optimization

---

## 🗂️ Database Schema

### Tables (12)

| # | Table | Purpose |
|---|-------|---------|
| 1 | `customers` | End users of the app |
| 2 | `customer_addresses` | Delivery addresses (1 customer → many addresses) |
| 3 | `restaurants` | Partner restaurants |
| 4 | `categories` | Food categories (Starters, Desserts, etc.) |
| 5 | `menu_items` | Dishes sold by each restaurant |
| 6 | `delivery_partners` | Riders who deliver orders |
| 7 | `coupons` | Discount codes |
| 8 | `orders` | Core transaction table |
| 9 | `order_items` | Line items within an order (M:M bridge) |
| 10 | `payments` | Payment record per order (1:1) |
| 11 | `ratings` | Customer review per delivered order |
| 12 | `order_tracking` | Live status history per order (1:M) |

### Entity-Relationship Diagram

```mermaid
erDiagram
    CUSTOMERS ||--o{ CUSTOMER_ADDRESSES : has
    CUSTOMERS ||--o{ ORDERS : places
    CUSTOMERS ||--o{ RATINGS : writes
    RESTAURANTS ||--o{ MENU_ITEMS : offers
    RESTAURANTS ||--o{ ORDERS : receives
    RESTAURANTS ||--o{ RATINGS : receives
    CATEGORIES ||--o{ MENU_ITEMS : classifies
    CUSTOMER_ADDRESSES ||--o{ ORDERS : "delivered to"
    DELIVERY_PARTNERS ||--o{ ORDERS : delivers
    COUPONS ||--o{ ORDERS : "applied on"
    ORDERS ||--o{ ORDER_ITEMS : contains
    MENU_ITEMS ||--o{ ORDER_ITEMS : "ordered as"
    ORDERS ||--|| PAYMENTS : "paid via"
    ORDERS ||--|| RATINGS : "rated as"
    ORDERS ||--o{ ORDER_TRACKING : "tracked by"

    CUSTOMERS {
        int customer_id PK
        varchar full_name
        varchar email UK
        varchar phone UK
    }
    RESTAURANTS {
        int restaurant_id PK
        varchar name
        varchar city
        decimal avg_rating
    }
    MENU_ITEMS {
        int item_id PK
        int restaurant_id FK
        int category_id FK
        decimal price
    }
    ORDERS {
        int order_id PK
        int customer_id FK
        int restaurant_id FK
        int address_id FK
        int delivery_partner_id FK
        int coupon_id FK
        enum order_status
        decimal final_amount
    }
    ORDER_ITEMS {
        int order_item_id PK
        int order_id FK
        int item_id FK
        int quantity
    }
    PAYMENTS {
        int payment_id PK
        int order_id FK "UNIQUE"
        enum payment_status
    }
    RATINGS {
        int rating_id PK
        int order_id FK "UNIQUE"
        tinyint rating
    }
```

**Design notes:**
- `orders` is the central "fact" table — every other table connects to the
  business either directly or through it (classic star-like pattern).
- `payments` and `ratings` are **1:1 with orders** (enforced with a
  `UNIQUE` constraint on `order_id`) — one payment and one rating per order.
- `order_items` is the **many-to-many bridge** between `orders` and
  `menu_items`, letting one order contain many dishes and one dish appear
  in many orders.
- `order_tracking` is **1:many with orders** — every status change
  (Placed → Preparing → Out for Delivery → Delivered) is logged as its own
  row, simulating real-time tracking history.
- Deleting a customer cascades to their addresses (`ON DELETE CASCADE`),
  but deleting a category is `RESTRICT`ed if menu items still use it —
  this mirrors real referential-integrity trade-offs companies make.

---

## 🛠️ Installation Steps

### Prerequisites
- MySQL 8.0+ (or MariaDB 10.5+) installed locally, **or** access to a
  MySQL Workbench / phpMyAdmin instance.

### Steps

```bash
# 1. Clone the repository
git clone https://github.com/<your-username>/online-food-delivery-sql.git
cd online-food-delivery-sql

# 2. Log in to MySQL
mysql -u root -p

# 3. Run the scripts IN ORDER
SOURCE sql/01_schema.sql;
SOURCE sql/02_data.sql;
SOURCE sql/03_views_procedures_triggers.sql;
SOURCE sql/04_interview_queries.sql;
```

Or, from the terminal without opening a MySQL shell:

```bash
mysql -u root -p < sql/01_schema.sql
mysql -u root -p < sql/02_data.sql
mysql -u root -p < sql/03_views_procedures_triggers.sql
mysql -u root -p food_delivery_db < sql/04_interview_queries.sql
```

Verify it worked:

```sql
USE food_delivery_db;
SHOW TABLES;                 -- should list 12 tables
SELECT COUNT(*) FROM orders; -- should return 130 (+ any you add)
```

---

## 📚 SQL Concepts Used

| Category | Concepts |
|---|---|
| **DDL** | `CREATE DATABASE`, `CREATE TABLE`, `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`, `DEFAULT`, `ENUM`, `GENERATED ALWAYS AS` |
| **DML / Querying** | `SELECT`, `WHERE`, `ORDER BY`, `LIKE`, `IN`, `BETWEEN`, `IS NULL` |
| **Aggregation** | `GROUP BY`, `HAVING`, `COUNT`, `SUM`, `AVG`, `MAX`, `MIN` |
| **Joins** | `INNER JOIN`, `LEFT JOIN`, `RIGHT JOIN`, multi-table joins |
| **Subqueries** | Scalar, correlated, `IN`, `EXISTS` / `NOT EXISTS` |
| **CTEs** | `WITH` clause, chained CTEs |
| **Window Functions** | `ROW_NUMBER`, `RANK`, `DENSE_RANK`, `NTILE`, `LAG`, `LEAD`, running `SUM() OVER()` |
| **Views** | `CREATE VIEW` for reusable reporting queries |
| **Stored Procedures** | Parameters (`IN`/`OUT`), control flow, error handling |
| **Functions** | Scalar user-defined functions (UDFs) |
| **Triggers** | `BEFORE INSERT`, `AFTER INSERT`, `AFTER UPDATE` |
| **Transactions** | `START TRANSACTION`, `COMMIT`, `ROLLBACK`, `SAVEPOINT` |
| **Performance** | `EXPLAIN`, single-column & composite indexes |

A full teaching write-up of every concept (with line-by-line breakdowns) is
in [`docs/SQL_CONCEPTS_GUIDE.md`](docs/SQL_CONCEPTS_GUIDE.md).

---

## 🗃️ Repository Structure

```
online-food-delivery-sql/
├── README.md
├── sql/
│   ├── 01_schema.sql                     -- DDL: database + 12 tables + indexes
│   ├── 02_data.sql                       -- 1,300+ sample rows
│   ├── 03_views_procedures_triggers.sql  -- views, functions, procedures, triggers
│   └── 04_interview_queries.sql          -- 45 practice/interview queries
├── docs/
│   ├── SQL_CONCEPTS_GUIDE.md             -- every concept explained, beginner-friendly
│   └── INTERVIEW_PREP.md                 -- Q&A, resume points, how to present this project
└── screenshots/                          -- (add your own ER diagram / query output screenshots)
```

---

## 📸 Screenshots to Include (when you publish this)

Add these to `screenshots/` and reference them here for a stronger GitHub page:
1. ER diagram rendered in MySQL Workbench or dbdiagram.io
2. Output of `SHOW TABLES;` and `DESCRIBE orders;`
3. A sample result from `vw_restaurant_performance`
4. `EXPLAIN` output before/after adding an index (optimization proof)
5. Terminal output of `CALL sp_place_order(...)` succeeding

---

## 🚀 How to Extend This Project

- Add a `refunds` table and a trigger that auto-inserts a refund when an
  order is cancelled after payment.
- Add a `restaurant_working_hours` table and filter "restaurants open now."
- Build a simple front-end (Node/Flask) on top of the stored procedures.
- Add partitioning on `orders` by month once the dataset grows large.

---

## 📄 License

This is an educational portfolio project — free to use, fork, and adapt.
