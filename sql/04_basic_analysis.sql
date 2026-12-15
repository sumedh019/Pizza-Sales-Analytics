-- Requires 07_views.sql. Each statement returns an independent report.
USE pizza_sales;

-- Q01. What did the restaurant sell? Average tickets after summing their lines.
SELECT SUM(order_value) AS revenue, COUNT(*) AS orders, SUM(units) AS pizzas,
       ROUND(AVG(order_value),2) AS avg_order_value, ROUND(AVG(units),2) AS pizzas_per_order
FROM v_baskets;

-- Q02. What did the register collect each day? Report daily totals in time order.
SELECT sale_date, tickets, units, revenue FROM v_daily ORDER BY sale_date;

-- Q03. Which months generated the most revenue? Keep the year in the grouping key.
SELECT DATE_FORMAT(sale_date,'%Y-%m') AS month_key, SUM(tickets) AS orders,
       SUM(units) AS pizzas, SUM(revenue) AS revenue
FROM v_daily GROUP BY month_key ORDER BY month_key;

-- Q04. Which five recipes brought in the most dollars? Break ties by name.
SELECT pizza_name, revenue FROM v_products ORDER BY revenue DESC, pizza_name LIMIT 5;

-- Q05. Which five recipes moved the most units? Include every size.
SELECT pizza_name, units FROM v_products ORDER BY units DESC, pizza_name LIMIT 5;

-- Q06. Which recipes need review? Retain unsold menu items with a left join.
SELECT t.pizza_name, COALESCE(p.units,0) AS sold
FROM pizza_types t LEFT JOIN v_products p USING (pizza_type_id)
ORDER BY sold, t.pizza_name LIMIT 5;

-- Q07. When are the queues longest by ticket volume? Group by local start hour.
SELECT HOUR(ordered_at) AS start_hour, COUNT(*) AS tickets
FROM orders GROUP BY start_hour ORDER BY tickets DESC, start_hour;

-- Q08. Which days are busiest? Normalize for unequal weekday counts in the year.
SELECT WEEKDAY(sale_date) AS monday_zero, DAYNAME(sale_date) AS day_name,
       SUM(tickets) AS tickets, ROUND(AVG(tickets),2) AS tickets_per_day
FROM v_daily GROUP BY monday_zero, day_name ORDER BY tickets_per_day DESC;

-- Q09. What sizes should the kitchen stock? Divide each size's units by all units.
SELECT size_code, SUM(quantity) AS units,
       ROUND(100 * SUM(quantity) / (SELECT SUM(quantity) FROM order_details),2) AS unit_pct
FROM order_details JOIN pizzas USING (pizza_id) GROUP BY size_code ORDER BY units DESC;

-- Q10. Which dates stressed the kitchen? Rank production by units, not line count.
SELECT sale_date, units, tickets FROM v_daily ORDER BY units DESC, sale_date LIMIT 10;

-- Q11. What price did customers pay per pizza? Weight each line by its quantity.
SELECT size_code, ROUND(SUM(revenue) / SUM(quantity),2) AS realized_unit_price
FROM v_sales GROUP BY size_code ORDER BY realized_unit_price;

-- Q12. How many tickets contained each number of pizzas? Include repeat units.
SELECT units AS pizzas_in_basket, COUNT(*) AS tickets FROM v_baskets GROUP BY units ORDER BY units;
