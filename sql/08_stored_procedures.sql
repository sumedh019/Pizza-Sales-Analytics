USE pizza_sales;
DROP PROCEDURE IF EXISTS sales_summary;
DROP PROCEDURE IF EXISTS daily_comparison;
DROP FUNCTION IF EXISTS growth_pct;
DELIMITER //

-- Undefined growth (including zero baseline) returns NULL instead of a false 0%.
CREATE FUNCTION growth_pct(current_amount DECIMAL(18,2), prior_amount DECIMAL(18,2))
RETURNS DECIMAL(24,2) DETERMINISTIC NO SQL SQL SECURITY INVOKER
RETURN ROUND(100 * (current_amount - prior_amount) / NULLIF(prior_amount,0),2)//

-- Include every second of the requested end date. Return a single row even for no sales.
CREATE PROCEDURE sales_summary(IN from_day DATE, IN through_day DATE)
READS SQL DATA SQL SECURITY INVOKER
BEGIN
    IF from_day IS NULL OR through_day IS NULL OR from_day > through_day OR through_day = '9999-12-31' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Supply ordered dates ending before 9999-12-31';
    END IF;
    SELECT COUNT(DISTINCT o.order_id) AS tickets, COALESCE(SUM(d.quantity),0) AS units,
           COALESCE(SUM(d.quantity * d.sale_price),0) AS revenue,
           ROUND(SUM(d.quantity * d.sale_price) / NULLIF(COUNT(DISTINCT o.order_id),0),2) AS avg_order_value
    FROM orders o JOIN order_details d USING (order_id)
    WHERE o.ordered_at >= from_day AND o.ordered_at < through_day + INTERVAL 1 DAY;
END//

-- Bring in the prior week even when it falls outside the reporting interval.
CREATE PROCEDURE daily_comparison(IN from_day DATE, IN through_day DATE)
READS SQL DATA SQL SECURITY INVOKER
BEGIN
    IF from_day IS NULL OR through_day IS NULL OR from_day > through_day THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Supply both dates in chronological order';
    END IF;
    SELECT d.sale_date, d.revenue, w.revenue AS previous_week,
           growth_pct(d.revenue,w.revenue) AS weekly_growth_pct
    FROM v_daily d LEFT JOIN v_daily w ON w.sale_date = d.sale_date - INTERVAL 7 DAY
    WHERE d.sale_date BETWEEN from_day AND through_day ORDER BY d.sale_date;
END//
DELIMITER ;

CALL sales_summary('2025-12-01','2025-12-31');
CALL daily_comparison('2025-01-07','2025-01-09');
