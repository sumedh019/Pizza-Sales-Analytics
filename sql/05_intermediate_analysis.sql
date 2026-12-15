USE pizza_sales;

-- Q13. Which categories fund sales? Divide category revenue by the grand total.
SELECT category_name, SUM(revenue) AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (),2) AS revenue_pct
FROM v_sales GROUP BY category_name ORDER BY revenue DESC;

-- Q14. Which ingredients appear most often? Count pizzas containing each,
-- and count each ticket once per ingredient even if two recipes share it.
SELECT i.ingredient_name, SUM(s.quantity) AS pizzas, COUNT(DISTINCT s.order_id) AS tickets
FROM v_sales s JOIN pizza_ingredients r USING (pizza_type_id)
JOIN ingredients i USING (ingredient_id)
GROUP BY i.ingredient_id, i.ingredient_name ORDER BY pizzas DESC, i.ingredient_name;

-- Q15. Should weekend staffing differ? Compare daily sales as well as period totals.
SELECT CASE WHEN WEEKDAY(sale_date) >= 5 THEN 'Weekend' ELSE 'Weekday' END AS day_group,
       COUNT(*) AS days_open, SUM(tickets) AS tickets, SUM(revenue) AS revenue,
       ROUND(AVG(tickets),2) AS orders_per_day, ROUND(AVG(revenue),2) AS revenue_per_day,
       ROUND(SUM(units)/SUM(tickets),2) AS units_per_ticket
FROM v_daily GROUP BY day_group ORDER BY day_group;

-- Q16. What could be bundled? Deduplicate sizes, then count unordered recipe pairs.
WITH items AS (SELECT DISTINCT order_id, pizza_name FROM v_sales)
SELECT a.pizza_name AS first_item, b.pizza_name AS second_item, COUNT(*) AS joint_tickets,
       ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM orders),2) AS ticket_pct
FROM items a JOIN items b ON a.order_id = b.order_id AND a.pizza_name < b.pizza_name
GROUP BY a.pizza_name, b.pizza_name ORDER BY joint_tickets DESC, first_item, second_item LIMIT 10;

-- Q17. How much do customers spend? Use mutually exclusive dollar bands.
WITH spending AS (
    SELECT order_value, CASE WHEN order_value < 20 THEN '1. Under $20'
        WHEN order_value < 40 THEN '2. $20 to under $40'
        WHEN order_value < 60 THEN '3. $40 to under $60' ELSE '4. $60+' END AS band
    FROM v_baskets
)
SELECT band, COUNT(*) AS tickets, SUM(order_value) AS revenue FROM spending GROUP BY band ORDER BY band;

-- Q18. Which recipes exceed their own category's average sales? Correlate by category.
SELECT p.category_name, p.pizza_name, p.units FROM v_products p
WHERE p.units > (SELECT AVG(q.units) FROM v_products q WHERE q.category_name = p.category_name)
ORDER BY p.category_name, p.units DESC;

-- Q19. Which recipes reach at least one ticket in ten? Filter after aggregation.
SELECT pizza_name, COUNT(DISTINCT order_id) AS tickets FROM v_sales
GROUP BY pizza_name HAVING COUNT(DISTINCT order_id) >= (SELECT COUNT(*) / 10 FROM orders)
ORDER BY tickets DESC, pizza_name;

-- Q20. How does basket size change by service period? Compare ticket-level averages.
SELECT CASE WHEN HOUR(ordered_at) < 14 THEN '1. Lunch'
            WHEN HOUR(ordered_at) < 17 THEN '2. Afternoon'
            ELSE '3. Evening' END AS service_period,
       COUNT(*) AS tickets, ROUND(AVG(units),2) AS avg_units, ROUND(AVG(order_value),2) AS avg_value
FROM v_baskets GROUP BY service_period ORDER BY service_period;

-- Q21. Which variants never sold? Probe the detail index for each menu variant.
SELECT t.pizza_name, p.size_code FROM pizzas p JOIN pizza_types t USING (pizza_type_id)
WHERE NOT EXISTS (SELECT 1 FROM order_details d WHERE d.pizza_id = p.pizza_id)
ORDER BY t.pizza_name, p.size_code;

-- Q22. How much do large purchases contribute? Compare ticket counts with dollar share.
SELECT IF(units >= 5,'5+ pizzas','1-4 pizzas') AS basket_group, COUNT(*) AS tickets,
       ROUND(100 * SUM(order_value) / SUM(SUM(order_value)) OVER (),2) AS revenue_pct
FROM v_baskets GROUP BY basket_group ORDER BY basket_group;

-- Q23. Which days merit investigation? Stack high and low outliers against the same mean.
WITH benchmark AS (SELECT AVG(revenue) AS avg_day FROM v_daily)
SELECT 'High' AS flag, sale_date, revenue FROM v_daily CROSS JOIN benchmark WHERE revenue > 1.5 * avg_day
UNION ALL
SELECT 'Low', sale_date, revenue FROM v_daily CROSS JOIN benchmark WHERE revenue < 0.5 * avg_day
ORDER BY sale_date;

-- Q24. Which size leads each category in volume? Compare every category-size cell.
SELECT category_name, size_code, SUM(quantity) AS units,
       ROUND(100 * SUM(quantity) / SUM(SUM(quantity)) OVER (PARTITION BY category_name),2) AS pct_in_category
FROM v_sales GROUP BY category_name, size_code ORDER BY category_name, units DESC;
