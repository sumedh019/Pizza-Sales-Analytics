-- Start the mysql client in the repository root with --local-infile=1.
-- Run 03 in this SAME session. Preserve raw fields until validation.
USE pizza_sales;
DROP TEMPORARY TABLE IF EXISTS raw_categories, raw_types, raw_pizzas, raw_ingredients,
    raw_recipes, raw_orders, raw_details;
CREATE TEMPORARY TABLE raw_categories (cid VARCHAR(32), category_name VARCHAR(255));
CREATE TEMPORARY TABLE raw_types (tid VARCHAR(32), cid VARCHAR(32), pizza_name VARCHAR(255));
CREATE TEMPORARY TABLE raw_pizzas (pid VARCHAR(32), tid VARCHAR(32), size_code VARCHAR(16), price VARCHAR(32));
CREATE TEMPORARY TABLE raw_ingredients (iid VARCHAR(32), ingredient_name VARCHAR(255));
CREATE TEMPORARY TABLE raw_recipes (tid VARCHAR(32), iid VARCHAR(32));
CREATE TEMPORARY TABLE raw_orders (oid VARCHAR(32), ordered_at VARCHAR(64), INDEX (oid));
CREATE TEMPORARY TABLE raw_details (
    did VARCHAR(32), oid VARCHAR(32), pid VARCHAR(32), qty VARCHAR(32), price VARCHAR(32),
    INDEX (oid), INDEX (pid)
);

-- LOCAL can downgrade errors to warnings. Count them after each load.
SET @load_warnings = 0;

LOAD DATA LOCAL INFILE 'dataset/categories.csv' INTO TABLE raw_categories
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/ingredients.csv' INTO TABLE raw_ingredients
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/pizza_types.csv' INTO TABLE raw_types
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/pizzas.csv' INTO TABLE raw_pizzas
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/pizza_ingredients.csv' INTO TABLE raw_recipes
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/orders.csv' INTO TABLE raw_orders
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;

LOAD DATA LOCAL INFILE 'dataset/order_details.csv' INTO TABLE raw_details
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES;
SET @load_warnings = @load_warnings + @@warning_count;
SELECT @load_warnings AS import_warnings;
