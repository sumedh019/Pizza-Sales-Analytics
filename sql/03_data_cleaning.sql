-- Run after 02 in the same connection. Reject a bad batch as a unit.
USE pizza_sales;
DROP TEMPORARY TABLE IF EXISTS import_issues;
CREATE TEMPORARY TABLE import_issues (issue VARCHAR(80), record_key VARCHAR(100));

-- Normalize only unambiguous differences. Also handle CRLF file endings.
SET @saved_safe_updates = @@SESSION.sql_safe_updates;
SET SESSION sql_safe_updates = 0;
UPDATE raw_categories SET category_name = TRIM(TRAILING CHAR(13) FROM category_name);
UPDATE raw_categories SET category_name = CASE LOWER(TRIM(category_name))
    WHEN 'classic' THEN 'Classic' WHEN 'chicken' THEN 'Chicken'
    WHEN 'vegetarian' THEN 'Vegetarian' WHEN 'specialty' THEN 'Specialty'
    ELSE TRIM(category_name) END;
UPDATE raw_types SET pizza_name = TRIM(TRIM(TRAILING CHAR(13) FROM pizza_name));
UPDATE raw_ingredients SET ingredient_name = TRIM(TRIM(TRAILING CHAR(13) FROM ingredient_name));
UPDATE raw_recipes SET iid = TRIM(TRAILING CHAR(13) FROM iid);
UPDATE raw_pizzas SET size_code = UPPER(TRIM(size_code)), price = TRIM(TRAILING CHAR(13) FROM price);
UPDATE raw_orders SET ordered_at = TRIM(TRAILING CHAR(13) FROM ordered_at);
UPDATE raw_details SET price = TRIM(TRAILING CHAR(13) FROM price);
SET SESSION sql_safe_updates = @saved_safe_updates;

-- Validate required values before numeric conversion. Accept canonical positive IDs.
SET @id_pattern = '^[1-9][0-9]{0,8}$';
SET @price_pattern = '^(0|[1-9][0-9]{0,4})[.][0-9]{2}$';
INSERT INTO import_issues
SELECT 'load warnings or missing import', @load_warnings WHERE COALESCE(@load_warnings,1) <> 0;
INSERT INTO import_issues
SELECT 'invalid or missing category', cid FROM raw_categories
WHERE COALESCE(cid,'') NOT REGEXP @id_pattern
   OR COALESCE(category_name,'') NOT IN ('Classic','Vegetarian','Chicken','Specialty');
INSERT INTO import_issues
SELECT 'invalid or missing type', tid FROM raw_types
WHERE COALESCE(tid,'') NOT REGEXP @id_pattern OR COALESCE(cid,'') NOT REGEXP @id_pattern
   OR CHAR_LENGTH(COALESCE(pizza_name,'')) NOT BETWEEN 1 AND 80;
INSERT INTO import_issues
SELECT 'invalid or missing ingredient', iid FROM raw_ingredients
WHERE COALESCE(iid,'') NOT REGEXP @id_pattern OR CHAR_LENGTH(COALESCE(ingredient_name,'')) NOT BETWEEN 1 AND 60;
INSERT INTO import_issues
SELECT 'invalid recipe key', tid FROM raw_recipes
WHERE COALESCE(tid,'') NOT REGEXP @id_pattern OR COALESCE(iid,'') NOT REGEXP @id_pattern;
INSERT INTO import_issues
SELECT 'invalid variant or menu price', pid FROM raw_pizzas
WHERE COALESCE(pid,'') NOT REGEXP @id_pattern OR COALESCE(tid,'') NOT REGEXP @id_pattern
   OR COALESCE(size_code,'') NOT IN ('S','M','L')
   OR COALESCE(price,'') NOT REGEXP @price_pattern OR price = '0.00';

-- Validate components first. LAST_DAY receives only a valid month and day 01.
INSERT INTO import_issues
SELECT 'invalid order ID or date', oid FROM raw_orders
WHERE COALESCE(oid,'') NOT REGEXP @id_pattern OR
    CASE WHEN COALESCE(ordered_at,'') REGEXP
        '^2025-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01]) ([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]$'
    THEN SUBSTRING(ordered_at,9,2) > DAY(LAST_DAY(CONCAT(LEFT(ordered_at,7),'-01')))
    ELSE TRUE END;
INSERT INTO import_issues
SELECT 'invalid or missing line key', did FROM raw_details
WHERE COALESCE(did,'') NOT REGEXP @id_pattern OR COALESCE(oid,'') NOT REGEXP @id_pattern
   OR COALESCE(pid,'') NOT REGEXP @id_pattern;
INSERT INTO import_issues
SELECT 'invalid quantity', did FROM raw_details
WHERE COALESCE(qty,'') NOT REGEXP '^([1-9][0-9]?|100)$';
INSERT INTO import_issues
SELECT 'invalid sale price', did FROM raw_details
WHERE COALESCE(price,'') NOT REGEXP @price_pattern OR price = '0.00';

-- Check identifiers and natural keys. Equal timestamps are legitimate.
INSERT INTO import_issues SELECT 'duplicate category ID', cid FROM raw_categories GROUP BY cid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate category', LEFT(category_name,80) FROM raw_categories GROUP BY category_name HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate type ID', tid FROM raw_types GROUP BY tid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate pizza', LEFT(pizza_name,80) FROM raw_types GROUP BY pizza_name HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate ingredient ID', iid FROM raw_ingredients GROUP BY iid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate ingredient', LEFT(ingredient_name,80) FROM raw_ingredients GROUP BY ingredient_name HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate recipe pair', CONCAT_WS('/',tid,iid) FROM raw_recipes GROUP BY tid,iid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate variant ID', pid FROM raw_pizzas GROUP BY pid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate type/size', CONCAT_WS('/',tid,size_code) FROM raw_pizzas GROUP BY tid,size_code HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate order', oid FROM raw_orders GROUP BY oid HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate detail', did FROM raw_details GROUP BY did HAVING COUNT(*) > 1;
INSERT INTO import_issues SELECT 'duplicate order/variant', CONCAT_WS('/',oid,pid) FROM raw_details GROUP BY oid,pid HAVING COUNT(*) > 1;

-- Anti-joins expose orphaned records without silently dropping them.
INSERT INTO import_issues
SELECT 'unknown category', t.tid FROM raw_types t LEFT JOIN raw_categories c USING (cid) WHERE c.cid IS NULL;
INSERT INTO import_issues
SELECT 'unknown type', p.pid FROM raw_pizzas p LEFT JOIN raw_types t USING (tid) WHERE t.tid IS NULL;
INSERT INTO import_issues
SELECT 'unknown recipe reference', r.tid FROM raw_recipes r
LEFT JOIN raw_types t USING (tid) LEFT JOIN raw_ingredients i USING (iid)
WHERE t.tid IS NULL OR i.iid IS NULL;
INSERT INTO import_issues
SELECT 'unknown order or variant', d.did FROM raw_details d
LEFT JOIN raw_orders o USING (oid) LEFT JOIN raw_pizzas p USING (pid)
WHERE o.oid IS NULL OR p.pid IS NULL;
INSERT INTO import_issues
SELECT 'empty basket', o.oid FROM raw_orders o LEFT JOIN raw_details d USING (oid) WHERE d.oid IS NULL;

-- Pin batch sizes to the shipped release so truncated files cannot pass silently.
INSERT INTO import_issues
SELECT 'unexpected batch size', 'see data dictionary'
WHERE (SELECT COUNT(*) FROM raw_categories) <> 4 OR (SELECT COUNT(*) FROM raw_types) <> 16
   OR (SELECT COUNT(*) FROM raw_pizzas) <> 48 OR (SELECT COUNT(*) FROM raw_ingredients) <> 30
   OR (SELECT COUNT(*) FROM raw_recipes) <> 92 OR (SELECT COUNT(*) FROM raw_orders) <> 27805
   OR (SELECT COUNT(*) FROM raw_details) <> 62366;

SELECT issue, COUNT(*) AS occurrences, MIN(record_key) AS example_key FROM import_issues GROUP BY issue;
DROP PROCEDURE IF EXISTS publish_batch;
DELIMITER //
CREATE PROCEDURE publish_batch()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    IF EXISTS (SELECT 1 FROM import_issues) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Batch rejected. Inspect import_issues and correct source files.';
    END IF;
    START TRANSACTION;
    INSERT INTO categories (category_id, category_name) SELECT cid, category_name FROM raw_categories;
    INSERT INTO pizza_types (pizza_type_id, category_id, pizza_name) SELECT tid, cid, pizza_name FROM raw_types;
    INSERT INTO ingredients (ingredient_id, ingredient_name) SELECT iid, ingredient_name FROM raw_ingredients;
    INSERT INTO pizzas (pizza_id, pizza_type_id, size_code, unit_price) SELECT pid, tid, size_code, price FROM raw_pizzas;
    INSERT INTO pizza_ingredients (pizza_type_id, ingredient_id) SELECT tid, iid FROM raw_recipes;
    INSERT INTO orders (order_id, ordered_at) SELECT oid, ordered_at FROM raw_orders;
    INSERT INTO order_details (order_detail_id, order_id, pizza_id, quantity, sale_price)
    SELECT did, oid, pid, qty, price FROM raw_details;
    COMMIT;
END//
DELIMITER ;
CALL publish_batch();
DROP PROCEDURE publish_batch;
