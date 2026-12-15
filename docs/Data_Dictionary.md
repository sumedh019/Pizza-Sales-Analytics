# Data dictionary

Each CSV maps to its namesake table in `pizza_sales`. All base columns are required. IDs are unsigned integers, prices are USD per pizza, and times are local to one fictional restaurant. The dataset contains no personal information.

| File in dataset/ | Rows | One row represents |
|---|---:|---|
| categories.csv | 4 | A menu section |
| pizza_types.csv | 16 | A named recipe |
| pizzas.csv | 48 | One sellable size of a recipe |
| ingredients.csv | 30 | A distinct recipe component |
| pizza_ingredients.csv | 92 | A component used by a recipe |
| orders.csv | 27,805 | A completed ticket |
| order_details.csv | 62,366 | A distinct variant on a ticket |

## Fields

| Table | Column | MySQL type | Rule or meaning |
|---|---|---|---|
| categories | category_id | INT UNSIGNED | Primary key |
| categories | category_name | VARCHAR(40) | Unique, nonblank menu section |
| pizza_types | pizza_type_id | INT UNSIGNED | Primary key |
| pizza_types | category_id | INT UNSIGNED | References categories |
| pizza_types | pizza_name | VARCHAR(80) | Unique, nonblank recipe name |
| pizzas | pizza_id | INT UNSIGNED | Primary key, also called a SKU |
| pizzas | pizza_type_id | INT UNSIGNED | References pizza_types |
| pizzas | size_code | CHAR(1) | S, M or L, case-sensitive, unique per type |
| pizzas | unit_price | DECIMAL(7,2) | Current list price above zero |
| ingredients | ingredient_id | INT UNSIGNED | Primary key |
| ingredients | ingredient_name | VARCHAR(60) | Unique, nonblank ingredient |
| pizza_ingredients | pizza_type_id | INT UNSIGNED | References pizza_types, first part of primary key |
| pizza_ingredients | ingredient_id | INT UNSIGNED | References ingredients, second part of primary key |
| orders | order_id | INT UNSIGNED | Auto-increment primary key, CSV supplies IDs |
| orders | ordered_at | DATETIME | Local time to the second, defaults to CURRENT_TIMESTAMP |
| order_details | order_detail_id | INT UNSIGNED | Auto-increment primary key |
| order_details | order_id | INT UNSIGNED | References orders |
| order_details | pizza_id | INT UNSIGNED | References pizzas, unique per order |
| order_details | quantity | SMALLINT UNSIGNED | 1–100 pizzas inclusive, default 1 |
| order_details | sale_price | DECIMAL(7,2) | Actual unit price at checkout, above zero |

## Reporting contracts

| View | Grain | Calculated measures |
|---|---|---|
| v_sales | One line | revenue = quantity × sale_price, sale_date strips time |
| v_baskets | One nonempty order | variant_count counts lines, units sums quantity, order_value sums revenue |
| v_daily | One trading date | tickets counts baskets, units and revenue sum their measures |
| v_products | One sold recipe across sizes | tickets counts distinct orders with the recipe, units and revenue sum its lines |

A recipe-level ticket count cannot be added across recipes. A ticket can contain several. The same caution applies to ingredient counts. Growth compares the change with the earlier value. NULL means a baseline is zero or absent.

## Source and import contract

The generator writes UTF-8 CSVs with one header, comma delimiters, LF endings, decimal points and local `YYYY-MM-DD HH:MM:SS` timestamps. Fields follow the table order above. The loader skips the first line and expects that exact layout. Keep the header and column order intact. It handles an optional final carriage return. IDs in this release are positive integers with up to nine digits, and prices use exactly two decimal places.

`02` reads into seven connection-local text tables. `03` trims labels, standardizes category and size case, and checks those tables before inserting. Accepted categories are Classic, Vegetarian, Chicken and Specialty. The year and counts are pinned to this release. Changes to the simulator require corresponding changes to the import contract and regression expectations.

| Check | Expected on shipped files | Failure handling |
|---|---|---|
| LOAD DATA warnings | 0 | Reject incomplete, truncated or otherwise suspect loads |
| Missing fields, invalid quantities or prices | No rows | Correct the source, never impute revenue |
| Duplicate IDs, labels or compound keys | No rows | Review the specific key before reloading |
| Unknown categories, invalid dates and times | No rows | Check labels and calendar validity including month length |
| Orphans and empty baskets | No rows | Restore parent or missing detail rows |
| File counts | Match the table above | Regenerate all seven files together |

On rejection the SQL client reports error 1644. If still connected, inspect `SELECT * FROM import_issues ORDER BY issue, record_key;`. The staging tables disappear on disconnect. Correct the source and run 02 and 03 together again against the empty schema. Any insert failure rolls back all seven inserts. DDL such as the original table definitions remains in place.
