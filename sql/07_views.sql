-- Install after import and before reports 04 through 06.
USE pizza_sales;

-- One row per purchased variant on a ticket. Never join recipes here:
-- a recipe has several ingredients and would multiply the revenue.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_sales AS
SELECT d.order_detail_id, o.order_id, o.ordered_at, DATE(o.ordered_at) AS sale_date,
       p.pizza_id, p.size_code, t.pizza_type_id, t.pizza_name, c.category_name,
       d.quantity, d.sale_price, d.quantity * d.sale_price AS revenue
FROM order_details d
INNER JOIN orders o USING (order_id)
INNER JOIN pizzas p USING (pizza_id)
INNER JOIN pizza_types t USING (pizza_type_id)
INNER JOIN categories c USING (category_id);

-- One row per completed basket. Count tickets and average their totals here.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_baskets AS
SELECT o.order_id, o.ordered_at, DATE(o.ordered_at) AS sale_date,
       COUNT(*) AS variant_count, SUM(d.quantity) AS units,
       SUM(d.quantity * d.sale_price) AS order_value
FROM orders o INNER JOIN order_details d USING (order_id)
GROUP BY o.order_id, o.ordered_at;

-- One row per trading day. The supplied year has no closed days.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_daily AS
SELECT sale_date, COUNT(*) AS tickets, SUM(units) AS units, SUM(order_value) AS revenue
FROM v_baskets GROUP BY sale_date;

-- Collapse sizes so menu rankings compare recipes.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_products AS
SELECT pizza_type_id, pizza_name, category_name, COUNT(DISTINCT order_id) AS tickets,
       SUM(quantity) AS units, SUM(revenue) AS revenue
FROM v_sales GROUP BY pizza_type_id, pizza_name, category_name;
