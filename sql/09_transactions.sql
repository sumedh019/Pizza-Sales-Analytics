USE pizza_sales;

-- A manager wants to compare menu price proposals without repricing the live menu.
-- Use an isolated InnoDB copy. DDL belongs outside the transaction.
DROP TEMPORARY TABLE IF EXISTS proposed_prices;
CREATE TEMPORARY TABLE proposed_prices LIKE pizzas;
INSERT INTO proposed_prices SELECT * FROM pizzas;

-- Reject an overly broad $2 increase to all sizes of Pepperoni.
START TRANSACTION;
UPDATE proposed_prices SET unit_price = unit_price + 2 WHERE pizza_type_id = 1;
SELECT size_code, unit_price AS rejected_proposal FROM proposed_prices WHERE pizza_type_id = 1;
ROLLBACK;
SELECT COUNT(*) AS differences_after_rollback FROM proposed_prices x
JOIN pizzas p USING (pizza_id) WHERE x.unit_price <> p.unit_price;

-- Accept a narrower proposal for the two larger sizes together.
START TRANSACTION;
UPDATE proposed_prices SET unit_price = unit_price + 0.25 WHERE pizza_type_id = 1 AND size_code = 'M';
UPDATE proposed_prices SET unit_price = unit_price + 0.50 WHERE pizza_type_id = 1 AND size_code = 'L';
COMMIT;

-- Estimate the change at fixed historical volume, ignoring any demand response.
SELECT p.size_code, p.unit_price AS original, x.unit_price AS proposed,
       SUM(d.quantity * (x.unit_price - p.unit_price)) AS hypothetical_change
FROM proposed_prices x JOIN pizzas p USING (pizza_id) JOIN order_details d USING (pizza_id)
WHERE x.unit_price <> p.unit_price
GROUP BY p.size_code, p.unit_price, x.unit_price ORDER BY p.size_code;
DROP TEMPORARY TABLE proposed_prices;
