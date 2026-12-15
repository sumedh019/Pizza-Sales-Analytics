-- Run on the supplied 2025 snapshot after 07 and 08, in a fresh session.
-- A mismatch raises SQLSTATE 45000. DDL commits any open transaction.
USE pizza_sales;
DROP PROCEDURE IF EXISTS validate_snapshot;
DELIMITER //
CREATE PROCEDURE validate_snapshot()
BEGIN
    DECLARE rejected INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- All seven file counts exclude CSV headers.
    IF (SELECT COUNT(*) FROM categories) <> 4 OR (SELECT COUNT(*) FROM ingredients) <> 30
       OR (SELECT COUNT(*) FROM pizza_types) <> 16 OR (SELECT COUNT(*) FROM pizzas) <> 48
       OR (SELECT COUNT(*) FROM pizza_ingredients) <> 92 OR (SELECT COUNT(*) FROM orders) <> 27805
       OR (SELECT COUNT(*) FROM order_details) <> 62366 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Table count mismatch';
    END IF;
    -- Full-year coverage is necessary for the rolling seven-row window.
    IF (SELECT COUNT(*) FROM v_daily) <> 365 OR (SELECT MIN(sale_date) FROM v_daily) <> '2025-01-01'
       OR (SELECT MAX(sale_date) FROM v_daily) <> '2025-12-31' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Missing or unexpected dates';
    END IF;
    -- Check grain and referential coverage, including recipes outside the sales join.
    IF (SELECT COUNT(*) FROM v_sales) <> 62366 OR (SELECT COUNT(*) FROM v_baskets) <> 27805
       OR (SELECT COUNT(*) FROM v_products) <> 16
       OR (SELECT COUNT(*) FROM pizza_ingredients JOIN ingredients USING (ingredient_id)
           JOIN pizza_types USING (pizza_type_id)) <> 92
       OR EXISTS (SELECT pizza_type_id FROM pizzas GROUP BY pizza_type_id HAVING COUNT(*) <> 3)
       OR EXISTS (SELECT 1 FROM pizza_types t WHERE NOT EXISTS
                  (SELECT 1 FROM pizza_ingredients r WHERE r.pizza_type_id = t.pizza_type_id))
       OR EXISTS (SELECT 1 FROM v_sales WHERE quantity NOT BETWEEN 1 AND 100 OR sale_price <= 0)
       OR EXISTS (SELECT order_id, pizza_id FROM order_details GROUP BY order_id, pizza_id HAVING COUNT(*) > 1)
    THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Broken relationship, duplicate or invalid line';
    END IF;
    -- Independent totals from CSVs, checked again through every reporting grain.
    IF (SELECT SUM(quantity) FROM order_details) <> 71837
       OR (SELECT SUM(quantity * sale_price) FROM order_details) <> 1065351.25
       OR (SELECT SUM(revenue) FROM v_sales) <> 1065351.25
       OR (SELECT SUM(order_value) FROM v_baskets) <> 1065351.25
       OR (SELECT SUM(revenue) FROM v_daily) <> 1065351.25
       OR (SELECT SUM(revenue) FROM v_products) <> 1065351.25
       OR (SELECT SUM(units) FROM v_products) <> 71837
       OR (SELECT SUM(tickets) FROM v_daily) <> 27805
       OR (SELECT SUM(revenue) FROM v_daily WHERE sale_date >= '2025-12-01') <> 105338.00 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Totals do not reconcile';
    END IF;
    IF growth_pct(10,0) IS NOT NULL OR growth_pct(10,NULL) IS NOT NULL
       OR NOT (growth_pct(80,100) <=> -20.00) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unexpected growth calculation';
    END IF;

    -- Each test handles only its expected MySQL error. Use existing keys
    -- for updates so no auto-increment IDs are consumed by failed writes.
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819 SET rejected = rejected + 1;
        UPDATE order_details SET quantity = 0 WHERE order_detail_id = 1;
        UPDATE order_details SET quantity = 101 WHERE order_detail_id = 1;
        UPDATE order_details SET sale_price = 0 WHERE order_detail_id = 1;
        UPDATE pizzas SET unit_price = -1 WHERE pizza_id = 1;
        UPDATE pizzas SET size_code = 'X' WHERE pizza_id = 1;
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET rejected = rejected + 1;
        UPDATE order_details SET pizza_id = 26 WHERE order_detail_id = 1;
        INSERT INTO pizza_ingredients VALUES (1,1);
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET rejected = rejected + 1;
        UPDATE order_details SET order_id = 999999 WHERE order_detail_id = 1;
        UPDATE order_details SET pizza_id = 999999 WHERE order_detail_id = 1;
        UPDATE pizzas SET pizza_type_id = 999999 WHERE pizza_id = 1;
        UPDATE pizza_types SET category_id = 999999 WHERE pizza_type_id = 1;
        INSERT INTO pizza_ingredients VALUES (999999,1);
        INSERT INTO pizza_ingredients VALUES (1,999999);
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1048 SET rejected = rejected + 1;
        UPDATE order_details SET quantity = NULL WHERE order_detail_id = 1;
    END;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET rejected = rejected + 1;
        CALL sales_summary('2025-02-01','2025-01-01');
        CALL daily_comparison(NULL,'2025-01-01');
    END;
    ROLLBACK;
    IF rejected <> 16 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected 16 rejected inputs';
    END IF;
    SELECT 'PASS' AS snapshot_validation, rejected AS rejected_inputs;
END//
DELIMITER ;
CALL validate_snapshot();
DROP PROCEDURE validate_snapshot;

-- Visual boundary checks. Expected results below are tickets, units, revenue, AOV.
CALL sales_summary('2025-01-01','2025-01-01'); -- 60, 148, 2151.00, 35.85
CALL sales_summary('2026-01-01','2026-01-01'); -- 0, 0, 0.00, NULL
