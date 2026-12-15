USE pizza_sales;

-- Q25. Where did monthly sales accelerate? The first month has no baseline.
WITH monthly AS (
    SELECT DATE_FORMAT(sale_date,'%Y-%m') AS month_key, SUM(revenue) AS revenue
    FROM v_daily GROUP BY month_key
), history AS (
    SELECT monthly.*, LAG(revenue) OVER (ORDER BY month_key) AS previous_revenue FROM monthly
)
SELECT month_key, revenue, previous_revenue,
       ROUND(100 * (revenue - previous_revenue) / NULLIF(previous_revenue,0),2) AS growth_pct
FROM history ORDER BY month_key;

-- Q26. How far along are annual targets? Accumulate units and dollars by day.
SELECT sale_date, SUM(units) OVER ytd AS running_units, SUM(revenue) OVER ytd AS running_revenue
FROM v_daily WINDOW ytd AS (ORDER BY sale_date ROWS UNBOUNDED PRECEDING)
ORDER BY sale_date;

-- Q27. What is the underlying trend? Suppress incomplete seven-day windows.
SELECT sale_date, revenue, CASE WHEN COUNT(*) OVER week_frame = 7
       THEN ROUND(AVG(revenue) OVER week_frame,2) END AS seven_day_avg
FROM v_daily WINDOW week_frame AS (ORDER BY sale_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
ORDER BY sale_date;

-- Q28. Which three recipes lead each category? Use a stable tie-break for exactly three.
WITH leaders AS (
    SELECT category_name, pizza_name, revenue,
           ROW_NUMBER() OVER (PARTITION BY category_name ORDER BY revenue DESC, pizza_name) AS position_no
    FROM v_products
)
SELECT * FROM leaders WHERE position_no <= 3 ORDER BY category_name, position_no;

-- Q29. Do volume winners also lead revenue? Tied revenue skips ranks, tied units do not.
SELECT pizza_name, revenue, units, RANK() OVER (ORDER BY revenue DESC) AS revenue_rank,
       DENSE_RANK() OVER (ORDER BY units DESC) AS unit_rank
FROM v_products ORDER BY revenue_rank, pizza_name;

-- Q30. How many recipes cover 80% of revenue? Include the first item crossing 80%.
WITH curve AS (
    SELECT pizza_name, revenue, SUM(revenue) OVER () AS total,
           SUM(revenue) OVER (ORDER BY revenue DESC, pizza_name ROWS UNBOUNDED PRECEDING) AS cumulative
    FROM v_products
)
SELECT pizza_name, revenue, ROUND(100 * revenue / total,2) AS revenue_pct,
       ROUND(100 * cumulative / total,2) AS cumulative_pct,
       IF(cumulative - revenue < 0.80 * total,'Core','Tail') AS segment
FROM curve ORDER BY revenue DESC, pizza_name;

-- Q31. How does each category's share change within a month?
WITH mix AS (
    SELECT DATE_FORMAT(sale_date,'%Y-%m') AS month_key, category_name, SUM(revenue) AS revenue
    FROM v_sales GROUP BY month_key, category_name
)
SELECT month_key, category_name, revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (PARTITION BY month_key),2) AS month_pct
FROM mix ORDER BY month_key, revenue DESC;

-- Q32. Which recipes lost volume in Q4 versus Q3? Both quarters contain 92 days.
WITH quarters AS (
    SELECT pizza_name, SUM(IF(QUARTER(sale_date)=3,quantity,0)) AS q3_units,
           SUM(IF(QUARTER(sale_date)=4,quantity,0)) AS q4_units
    FROM v_sales WHERE ordered_at >= '2025-07-01' AND ordered_at < '2026-01-01'
    GROUP BY pizza_name
)
SELECT *, ROUND(100 * (q4_units - q3_units) / NULLIF(q3_units,0),2) AS change_pct
FROM quarters WHERE q4_units < q3_units ORDER BY change_pct, pizza_name;

-- Q33. Which dates were local sales peaks? Compare both neighboring trading days.
WITH neighbors AS (
    SELECT sale_date, revenue, LAG(revenue) OVER (ORDER BY sale_date) AS prior_day,
           LEAD(revenue) OVER (ORDER BY sale_date) AS next_day
    FROM v_daily
)
SELECT * FROM neighbors WHERE revenue > prior_day AND revenue > next_day
ORDER BY revenue DESC, sale_date LIMIT 10;

-- Q34. Are busy days improving relative to the same weekday last week?
-- A calendar join avoids treating missing dates as sales days.
SELECT d.sale_date, d.tickets, w.tickets AS last_week, d.tickets - w.tickets AS ticket_change
FROM v_daily d LEFT JOIN v_daily w ON w.sale_date = d.sale_date - INTERVAL 7 DAY
ORDER BY d.sale_date;

-- Q35. When should extra shifts start? Find the two busiest hours within each weekday.
WITH hourly AS (
    SELECT WEEKDAY(ordered_at) AS monday_zero, HOUR(ordered_at) AS start_hour, COUNT(*) AS tickets
    FROM orders GROUP BY monday_zero, start_hour
), ranked AS (
    SELECT hourly.*, ROW_NUMBER() OVER (PARTITION BY monday_zero ORDER BY tickets DESC, start_hour) AS slot
    FROM hourly
)
SELECT * FROM ranked WHERE slot <= 2 ORDER BY monday_zero, slot;

-- Q36. Which common pairs exceed independent demand? Lift = P(A,B) / (P(A)*P(B)).
-- Count one appearance per ticket and require 250 joint tickets for support.
WITH items AS (
    SELECT DISTINCT order_id, pizza_name FROM v_sales
), frequency AS (
    SELECT pizza_name, COUNT(*) AS tickets FROM items GROUP BY pizza_name
), pairs AS (
    SELECT a.pizza_name AS item_a, b.pizza_name AS item_b, COUNT(*) AS joint_tickets
    FROM items a JOIN items b ON a.order_id = b.order_id AND a.pizza_name < b.pizza_name
    GROUP BY a.pizza_name, b.pizza_name HAVING COUNT(*) >= 250
)
SELECT p.*, ROUND(p.joint_tickets * (SELECT COUNT(*) FROM orders) / (a.tickets * b.tickets),3) AS lift
FROM pairs p JOIN frequency a ON a.pizza_name = p.item_a JOIN frequency b ON b.pizza_name = p.item_b
ORDER BY lift DESC, joint_tickets DESC, item_a, item_b;
