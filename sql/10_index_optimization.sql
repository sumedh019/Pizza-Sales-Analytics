USE pizza_sales;

-- Same one-day report, first with an index disabled for this statement only.
-- EXPLAIN estimates work. EXPLAIN ANALYZE runs the SELECT and measures actual work.
EXPLAIN SELECT COUNT(*) FROM orders IGNORE INDEX (ix_order_time)
WHERE ordered_at >= '2025-12-01' AND ordered_at < '2025-12-02';

EXPLAIN ANALYZE SELECT COUNT(*) FROM orders IGNORE INDEX (ix_order_time)
WHERE ordered_at >= '2025-12-01' AND ordered_at < '2025-12-02';

-- Keep the indexed column bare. DATE(ordered_at) would obscure the range.
EXPLAIN SELECT COUNT(*) FROM orders
WHERE ordered_at >= '2025-12-01' AND ordered_at < '2025-12-02';

EXPLAIN ANALYZE SELECT COUNT(*) FROM orders
WHERE ordered_at >= '2025-12-01' AND ordered_at < '2025-12-02';

-- Find tickets containing a specific SKU. The unique order-first key alone
-- cannot seek by pizza_id, so the reverse index covers this lookup.
EXPLAIN ANALYZE SELECT order_id FROM order_details WHERE pizza_id = 1 ORDER BY order_id LIMIT 20;
