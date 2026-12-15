# Interview guide

## A 60-second introduction

> I built a MySQL analytics system for a fictional pizza restaurant to answer three questions. When is the kitchen busiest, which products generate sales, and which pizzas share a basket? I generated a reproducible year of synthetic receipts with about 28,000 orders. I modeled recipes separately from sellable sizes and stored the price charged on each line so menu changes preserve historical revenue. Before importing, I checked the raw CSV fields and rejected invalid batches in SQL. I then wrote 36 reports using joins, common table expressions and window functions. One finding surprised me. Margherita and Pepperoni were the most frequent pair, but their lift was only 0.835, so the pair was less common than an independence model predicted. I also compared execution plans for a daily report, tested constraint failures, and reconciled sales back to the raw CSVs. The main lesson was to define exactly what each row represents before aggregating it.

## Model and data quality

1. **What does a line represent?** One variant on one ticket. Two identical large Pepperoni pizzas become one line with quantity two. Different sizes have separate variant IDs.
2. **Why separate pizza_types from pizzas?** A name, category and recipe describe the type. Size and list price describe a variant. Sixteen recipes produce 48 variants without repeating the recipe for every size.
3. **How did you achieve 3NF?** I separated categories, types, variants, orders and recipes by their dependencies. For example, storing category_name on every variant would make it depend transitively on the variant through its type and category.
4. **Why use a bridge table?** A recipe can contain several ingredients and an ingredient can appear in multiple recipes. The pair of foreign keys identifies one membership and prevents duplicates.
5. **Why store two prices?** A menu price can change after checkout. The line's sale_price preserves the amount charged for one unit at that time.
6. **Why DECIMAL rather than FLOAT?** A fixed-point column stores cent amounts exactly. Multiplication and summation avoid binary floating-point drift.
7. **Why use both a line ID and a composite unique key?** The ID gives a stable reference. The unique order/variant pair enforces consolidation even when an incoming duplicate has a different ID.
8. **How is a malformed date detected?** The staging check validates the timestamp shape and time components before comparing its day with the last valid day of the supplied month. February 29 fails in 2025.
9. **Why stage raw fields as text?** Numeric conversion during a permissive load can hide malformed input. Text preserves the value for checking, and load warnings also block publication.
10. **Can the schema guarantee a nonempty receipt?** The line foreign key guarantees a parent. The import separately checks headers with no lines using a left anti-join.

## Queries and analytical reasoning

11. **Why is COUNT(*) on order_details a poor order count?** It counts 62,366 lines. There are 27,805 tickets. Count headers or distinct order IDs instead.
12. **How do you calculate AOV?** Sum each basket's lines and average those totals. Gross sales divided by completed tickets gives the same $38.32 after rounding.
13. **When did you need a LEFT JOIN?** Q06 starts with all menu types so an unsold type can still appear with zero units. An inner join would lose it.
14. **Why avoid summing sales after joining ingredients?** Each line repeats for every ingredient. Q14 measures ingredient presence. Financial reports use the original line grain.
15. **How do WHERE and HAVING differ here?** WHERE narrows input rows before grouping. Q19 uses HAVING to filter recipes after counting their distinct tickets.
16. **What is a correlated subquery?** Q18 references the current outer product's category inside its average calculation. Each recipe is compared with peers in that category.
17. **What does a CTE add to Q16?** The first step collapses sizes into distinct ticket/recipe pairs. A self-join then compares names in one direction, excluding reversed and self pairs.
18. **How do window functions differ from GROUP BY?** GROUP BY reduces rows to one per group. A window can retain each day's row and append a cumulative amount over earlier days.
19. **How do the ranking functions handle ties?** For equal first values, ROW_NUMBER yields 1, 2, 3 with a tie-breaker, RANK yields 1, 1, 3 and DENSE_RANK yields 1, 1, 2. Q28 uses ROW_NUMBER to return exactly three per category.
20. **Why specify a ROWS frame?** It counts physical rows. Q27 takes today plus six previous dates and suppresses partial windows. With missing dates I would first join a calendar and define how to treat closures.
21. **How do LAG and LEAD help?** LAG provides the previous monthly baseline in Q25. Q33 uses both neighbors to detect a local peak. A missing neighbor produces NULL.
22. **What happens at a zero baseline?** The growth function uses NULLIF to avoid division by zero. Undefined growth stays NULL, distinguishable from unchanged sales.
23. **Why include the Pareto crossing row?** Stopping at cumulative share below 80% covers only 76.99%. Q30 tests the cumulative amount before each item, retaining the recipe that reaches 81.63%.
24. **Why use UNION ALL in Q23?** Each date can be unusually high or unusually low, never both. Stacking the two sets requires no duplicate elimination.

## Engineering and interpretation

25. **Why use a view for baskets?** It centralizes the quantity and price calculation at ticket level. Reports can reuse that definition. MySQL views store a query definition and do not guarantee cached results.
26. **How does the procedure handle the last day?** It uses a lower inclusive bound and an upper bound before midnight after the end date. This includes late orders without extracting a function from the indexed column.
27. **How does the function differ from a procedure?** growth_pct returns one value in an expression. daily_comparison accepts two dates, validates them and returns rows that use the function.
28. **What makes publication atomic?** All seven inserts run in one InnoDB transaction with an exception handler that rolls back and rethrows failures. The earlier schema DDL commits independently.
29. **What does the price demo commit?** It rolls back a broad proposal, then commits two selective changes to a session-local table. The accepted proposal is visible until the table is dropped. Original menu prices stay intact.
30. **Why are both composite line indexes useful?** The unique key begins with order_id and supports basket retrieval. The reverse key begins with pizza_id and covers a query listing tickets for one variant. Each index adds storage and write cost.
31. **What did EXPLAIN ANALYZE establish?** The tested one-day lookup read 78 index entries versus 27,805 rows in the forced scan. EXPLAIN supplies estimates. EXPLAIN ANALYZE actually executes the statement, so measured times vary with the machine and cache.
32. **Would you discount the most popular pair?** Its 1,353 joint tickets show reach, but lift of 0.835 gives no evidence of positive affinity. I would measure incremental profit in a controlled pilot before scaling.
33. **Which operational metric would you prioritize?** Weekend daily orders averaged 93.13 versus 69.42 on weekdays, with larger baskets too. I would measure preparation time during the 19:00 peak to test whether extra staffing helps.
34. **What can't this dataset tell you?** There is no customer ID, so repeat visits, retention and lifetime value are unknown. Costs and refunds are absent too. Gross sales cannot establish profit.
35. **How would you check reproducibility?** Regenerate using the documented Python version and seed, compare CSV hashes, run the SQL validation, then independently recalculate controls from the CSVs with the report test.
