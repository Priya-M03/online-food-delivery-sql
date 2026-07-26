-- =====================================================================
-- File: 03_views_procedures_triggers.sql
-- Views, Stored Procedures, Functions, Triggers
-- =====================================================================
USE food_delivery_db;

-- =====================================================================
-- SECTION A: VIEWS
-- A view is a saved SELECT query that behaves like a virtual table.
-- Use case: hide complex joins behind a simple name, reused everywhere.
-- =====================================================================

-- View 1: Full order summary (joins 6 tables into one readable row)
CREATE OR REPLACE VIEW vw_order_summary AS
SELECT
    o.order_id,
    c.full_name       AS customer_name,
    r.name            AS restaurant_name,
    o.order_status,
    o.order_date,
    o.total_amount,
    o.discount_amount,
    o.final_amount,
    p.payment_method,
    p.payment_status,
    dp.full_name      AS delivery_partner
FROM orders o
JOIN customers c        ON c.customer_id = o.customer_id
JOIN restaurants r       ON r.restaurant_id = o.restaurant_id
LEFT JOIN payments p     ON p.order_id = o.order_id
LEFT JOIN delivery_partners dp ON dp.partner_id = o.delivery_partner_id;

-- View 2: Restaurant performance (aggregated revenue + rating)
CREATE OR REPLACE VIEW vw_restaurant_performance AS
SELECT
    r.restaurant_id,
    r.name,
    r.city,
    COUNT(DISTINCT o.order_id)                    AS total_orders,
    COALESCE(SUM(o.final_amount),0)               AS total_revenue,
    ROUND(AVG(rt.rating),2)                       AS avg_customer_rating
FROM restaurants r
LEFT JOIN orders o  ON o.restaurant_id = r.restaurant_id AND o.order_status = 'Delivered'
LEFT JOIN ratings rt ON rt.restaurant_id = r.restaurant_id
GROUP BY r.restaurant_id, r.name, r.city;

-- View 3: Currently active ("live") orders for a dashboard
CREATE OR REPLACE VIEW vw_active_orders AS
SELECT o.order_id, c.full_name AS customer, r.name AS restaurant,
       o.order_status, o.order_date, dp.full_name AS delivery_partner
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN restaurants r ON r.restaurant_id = o.restaurant_id
LEFT JOIN delivery_partners dp ON dp.partner_id = o.delivery_partner_id
WHERE o.order_status IN ('Placed','Preparing','Out for Delivery');

-- =====================================================================
-- SECTION B: FUNCTIONS
-- A function returns a single value and can be used inside SELECT.
-- =====================================================================
DELIMITER $$

-- Function 1: Compute a customer's lifetime spend
CREATE FUNCTION fn_customer_lifetime_spend(p_customer_id INT)
RETURNS DECIMAL(12,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE total DECIMAL(12,2);
    SELECT COALESCE(SUM(final_amount),0) INTO total
    FROM orders
    WHERE customer_id = p_customer_id AND order_status = 'Delivered';
    RETURN total;
END$$

-- Function 2: Classify an order size (business logic reused everywhere)
CREATE FUNCTION fn_order_size_label(p_amount DECIMAL(10,2))
RETURNS VARCHAR(20)
DETERMINISTIC
BEGIN
    RETURN CASE
        WHEN p_amount < 200 THEN 'Small'
        WHEN p_amount BETWEEN 200 AND 599 THEN 'Medium'
        ELSE 'Large'
    END;
END$$

DELIMITER ;

-- =====================================================================
-- SECTION C: STORED PROCEDURES
-- A procedure is a saved block of SQL that can take parameters,
-- contain logic (IF/loops), and perform multiple statements/transactions.
-- =====================================================================
DELIMITER $$

-- Procedure 1: Place a new order (header + items) inside a TRANSACTION
CREATE PROCEDURE sp_place_order(
    IN p_customer_id INT,
    IN p_restaurant_id INT,
    IN p_address_id INT,
    IN p_coupon_id INT,
    IN p_item_id INT,
    IN p_quantity INT,
    OUT p_new_order_id INT
)
BEGIN
    DECLARE v_price DECIMAL(8,2);
    DECLARE v_total DECIMAL(10,2);
    DECLARE v_discount DECIMAL(10,2) DEFAULT 0;
    DECLARE v_final DECIMAL(10,2);

    -- If anything fails, roll back the whole transaction
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT price INTO v_price FROM menu_items WHERE item_id = p_item_id;
    SET v_total = v_price * p_quantity;

    IF p_coupon_id IS NOT NULL THEN
        SELECT LEAST(v_total * discount_percent/100, max_discount_amount)
        INTO v_discount
        FROM coupons
        WHERE coupon_id = p_coupon_id AND is_active = TRUE AND v_total >= min_order_value;
    END IF;

    SET v_final = v_total - IFNULL(v_discount,0);

    INSERT INTO orders (customer_id, restaurant_id, address_id, coupon_id,
                         order_status, total_amount, discount_amount, final_amount)
    VALUES (p_customer_id, p_restaurant_id, p_address_id, p_coupon_id,
            'Placed', v_total, IFNULL(v_discount,0), v_final);

    SET p_new_order_id = LAST_INSERT_ID();

    INSERT INTO order_items (order_id, item_id, quantity, price_at_order)
    VALUES (p_new_order_id, p_item_id, p_quantity, v_price);

    INSERT INTO order_tracking (order_id, status, notes)
    VALUES (p_new_order_id, 'Placed', 'Order received');

    INSERT INTO payments (order_id, payment_method, payment_status, amount)
    VALUES (p_new_order_id, 'UPI', 'Success', v_final);

    COMMIT;
END$$

-- Procedure 2: Get complete order history for a customer
CREATE PROCEDURE sp_customer_order_history(IN p_customer_id INT)
BEGIN
    SELECT o.order_id, r.name AS restaurant, o.order_status,
           o.order_date, o.final_amount
    FROM orders o
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
    WHERE o.customer_id = p_customer_id
    ORDER BY o.order_date DESC;
END$$

-- Procedure 3: Top N restaurants by revenue in a date range
CREATE PROCEDURE sp_top_restaurants_by_revenue(
    IN p_start_date DATE,
    IN p_end_date DATE,
    IN p_limit INT
)
BEGIN
    SELECT r.name, COUNT(o.order_id) AS orders_count,
           SUM(o.final_amount) AS revenue
    FROM orders o
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
    WHERE o.order_status = 'Delivered'
      AND o.order_date BETWEEN p_start_date AND p_end_date
    GROUP BY r.restaurant_id, r.name
    ORDER BY revenue DESC
    LIMIT p_limit;
END$$

DELIMITER ;

-- =====================================================================
-- SECTION D: TRIGGERS
-- A trigger fires automatically before/after INSERT/UPDATE/DELETE.
-- =====================================================================
DELIMITER $$

-- Trigger 1: Whenever a new rating is added, refresh that restaurant's avg_rating
CREATE TRIGGER trg_after_rating_insert
AFTER INSERT ON ratings
FOR EACH ROW
BEGIN
    UPDATE restaurants
    SET avg_rating = (
        SELECT ROUND(AVG(rating),1) FROM ratings WHERE restaurant_id = NEW.restaurant_id
    )
    WHERE restaurant_id = NEW.restaurant_id;
END$$

-- Trigger 2: Log every order status change into order_tracking automatically
CREATE TRIGGER trg_after_order_status_update
AFTER UPDATE ON orders
FOR EACH ROW
BEGIN
    IF OLD.order_status <> NEW.order_status THEN
        INSERT INTO order_tracking (order_id, status, notes)
        VALUES (NEW.order_id, NEW.order_status,
                CONCAT('Status changed from ', OLD.order_status, ' to ', NEW.order_status));
    END IF;
END$$

-- Trigger 3: Prevent negative stock-like issue -- block orders for unavailable items
CREATE TRIGGER trg_before_order_item_insert
BEFORE INSERT ON order_items
FOR EACH ROW
BEGIN
    DECLARE v_available BOOLEAN;
    SELECT is_available INTO v_available FROM menu_items WHERE item_id = NEW.item_id;
    IF v_available = FALSE THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Cannot order an item that is currently unavailable.';
    END IF;
END$$

DELIMITER ;
