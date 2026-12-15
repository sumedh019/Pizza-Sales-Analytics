-- Run once on a new schema. Never drop an existing database on setup.
CREATE DATABASE pizza_sales CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE pizza_sales;

CREATE TABLE categories (
    category_id INT UNSIGNED PRIMARY KEY,
    category_name VARCHAR(40) NOT NULL UNIQUE,
    CONSTRAINT ck_category_name CHECK (CHAR_LENGTH(TRIM(category_name)) > 0)
) ENGINE=InnoDB;

CREATE TABLE pizza_types (
    pizza_type_id INT UNSIGNED PRIMARY KEY,
    category_id INT UNSIGNED NOT NULL,
    pizza_name VARCHAR(80) NOT NULL UNIQUE,
    CONSTRAINT ck_pizza_name CHECK (CHAR_LENGTH(TRIM(pizza_name)) > 0),
    CONSTRAINT fk_type_category FOREIGN KEY (category_id) REFERENCES categories(category_id)
) ENGINE=InnoDB;

CREATE TABLE pizzas (
    pizza_id INT UNSIGNED PRIMARY KEY,
    pizza_type_id INT UNSIGNED NOT NULL,
    size_code CHAR(1) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    unit_price DECIMAL(7,2) NOT NULL,
    UNIQUE KEY uq_variant (pizza_type_id, size_code),
    CONSTRAINT ck_size CHECK (size_code IN ('S','M','L')),
    CONSTRAINT ck_price CHECK (unit_price > 0),
    CONSTRAINT fk_variant_type FOREIGN KEY (pizza_type_id) REFERENCES pizza_types(pizza_type_id)
) ENGINE=InnoDB;

CREATE TABLE ingredients (
    ingredient_id INT UNSIGNED PRIMARY KEY,
    ingredient_name VARCHAR(60) NOT NULL UNIQUE,
    CONSTRAINT ck_ingredient_name CHECK (CHAR_LENGTH(TRIM(ingredient_name)) > 0)
) ENGINE=InnoDB;

CREATE TABLE pizza_ingredients (
    pizza_type_id INT UNSIGNED NOT NULL,
    ingredient_id INT UNSIGNED NOT NULL,
    PRIMARY KEY (pizza_type_id, ingredient_id),
    CONSTRAINT fk_recipe_type FOREIGN KEY (pizza_type_id) REFERENCES pizza_types(pizza_type_id),
    CONSTRAINT fk_recipe_item FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id)
) ENGINE=InnoDB;

CREATE TABLE orders (
    order_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ordered_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX ix_order_time (ordered_at)
) ENGINE=InnoDB;

CREATE TABLE order_details (
    order_detail_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    order_id INT UNSIGNED NOT NULL,
    pizza_id INT UNSIGNED NOT NULL,
    quantity SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    sale_price DECIMAL(7,2) NOT NULL,
    UNIQUE KEY uq_order_variant (order_id, pizza_id),
    INDEX ix_variant_order (pizza_id, order_id),
    CONSTRAINT ck_quantity CHECK (quantity BETWEEN 1 AND 100),
    CONSTRAINT ck_sale_price CHECK (sale_price > 0),
    CONSTRAINT fk_line_order FOREIGN KEY (order_id) REFERENCES orders(order_id),
    CONSTRAINT fk_line_variant FOREIGN KEY (pizza_id) REFERENCES pizzas(pizza_id)
) ENGINE=InnoDB;
