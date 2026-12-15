# Pizza Sales Analytics System

A MySQL 8.0 project that turns a year of **synthetic restaurant receipts** into 36 business reports. It follows each sale from CSV import and validation through a normalized database to product rankings, basket analysis and operational planning.

[Data model](docs/ER_Diagram.md) · [Data dictionary](docs/Data_Dictionary.md) · [Business insights](docs/Business_Insights.md) · [Interview guide](docs/Interview_Questions.md)

| 2025 gross sales | Orders | Pizzas sold | Average order | Pizzas per order |
|---:|---:|---:|---:|---:|
| $1,065,351.25 | 27,805 | 71,837 | $38.32 | 2.58 |

Figures above come from Q01 on MySQL Community Server 8.0.46. Dollar amounts are simulated USD before tax and tips.

## Explore the SQL

| Business question | Query | Verified result |
|---|---|---|
| When do the most orders arrive? | [Q07 · Hourly volume](sql/04_basic_analysis.sql#L28) | 4,701 orders between 19:00 and 19:59 across the year |
| How busy is a typical weekend day? | [Q15 · Daily averages](sql/05_intermediate_analysis.sql#L15) | 93.13 orders, compared with 69.42 on weekdays |
| Which two recipes share the most tickets? | [Q16 · Basket pairs](sql/05_intermediate_analysis.sql#L22) | Margherita and Pepperoni share 1,353 tickets |
| How did December sales change? | [Q25 · Monthly growth](sql/06_advanced_analysis.sql#L3) | Revenue rose 17.46% from November |
| How many recipes generate 80% of revenue? | [Q30 · Pareto analysis](sql/06_advanced_analysis.sql#L38) | The first 11 recipes account for 81.63% |
| Does the most frequent pair occur more often than expected? | [Q36 · Lift](sql/06_advanced_analysis.sql#L93) | Its lift of 0.835 falls below the independence benchmark of 1 |

## Business problem

A restaurant manager needs to choose staffing hours, prepare ingredients and decide which products deserve promotion. The same receipts can give misleading answers when a report counts lines as orders or treats a frequent pair as evidence of a successful bundle.

The project separates receipts, units and revenue, checks incoming data before reporting, and tests three decisions.

- **Staffing.** Which days and hours bring the highest ticket volumes? Do weekend orders also contain more pizzas?
- **Menu planning.** Which recipes lead by units and by sales? How many products account for 80% of sales?
- **Promotions.** Which items appear together, and how often would that happen if the two purchases were independent?

## Architecture

MySQL 8.0 and InnoDB handle storage, validation, transactions and analytics. CSVs supply the data. Mermaid renders the diagrams on GitHub. Python's standard library is used only for optional generation and automated testing.

```mermaid
erDiagram
    categories ||--o{ pizza_types : classifies
    pizza_types ||--o{ pizzas : offers
    pizza_types ||--o{ pizza_ingredients : uses
    ingredients ||--o{ pizza_ingredients : appears_in
    orders ||--|{ order_details : contains
    pizzas ||--o{ order_details : sold_as
```

An order contains lines for individual size variants. Each variant belongs to a recipe, and each recipe belongs to one category. The recipe bridge connects ingredients to types so sizes share an ingredient list. The seven base tables follow third normal form. At checkout, a line captures the unit price charged. This preserves historical sales when the current menu changes.

The import reads CSVs into temporary text tables, validates them, then commits all seven tables together. Four views expose distinct reporting levels for lines, baskets, days and products. The [full ER diagram](docs/ER_Diagram.md) shows keys, constraints and an example receipt.

## Dataset and reproducibility

The [seven CSVs](dataset/) are included. They were generated from scratch for a fictional single-location restaurant open every day from January 1 to December 31, 2025. There are 62,366 distinct order lines, 16 recipes across four categories, three sizes, 48 variants priced from $8.75 to $20.75, 30 ingredients and 92 recipe memberships.

The [generator](scripts/generate_dataset.py) uses seed `20250101`. It varies daily volume by weekday and month, draws times from lunch and dinner peaks, and weights basket sizes by service period and weekend status. Repeat variants are consolidated within each ticket. A fading launch promotion and a seasonal special vary the product mix.

To reproduce the CSVs from the repository root, use CPython 3.12 (tested on 3.12.14). The command replaces the seven generated files. No packages are needed.

```powershell
py -3.12 scripts/generate_dataset.py
git diff --exit-code -- dataset
```

The second command applies to a Git checkout. No diff is expected. Git is configured to keep CSV line endings as LF.

## Run locally on Windows

### 1. Prepare MySQL

Install MySQL Community Server **8.0.18 or newer in the 8.0 series**, the classic `mysql.exe` client and MySQL Workbench 8.0. Start the server and connect to a local development instance. Use a setup account allowed to create the database, tables, views, temporary tables, indexes and routines, execute routines and read/write data. Use a fresh connection with no pending transaction.

Download this branch as a ZIP and extract it, or clone the project.

```powershell
git clone --branch feature/pizza-sales-analytics https://github.com/sumedh019/Pizza-Sales-Analytics.git
cd Pizza-Sales-Analytics
```

In Workbench, check the server and confirm that the database name is unused.

```sql
SELECT VERSION(), @@GLOBAL.local_infile;
SHOW DATABASES LIKE 'pizza_sales';
```

If `local_infile` is off, an administrator can temporarily enable it on a **trusted local server** with `SET GLOBAL local_infile = ON;`. Restore the original setting after loading. This option allows a server to request files readable by the client. Avoid enabling it for untrusted connections.

### 2. Load and validate

**Recommended Windows workflow.** Open PowerShell in the project root (the folder containing `dataset`). Run the following, replacing `your_user` with your MySQL account. The client prompts for a password. Use `mysql.exe` directly if it is already on PATH.

```powershell
& 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe' --local-infile=1 -u your_user -p --execute="source scripts/setup.sql"
```

On Linux or macOS, the corresponding batch command is `mysql --local-infile=1 -u your_user -p < scripts/setup.sql`.

The [setup script](scripts/setup.sql) uses classic client `SOURCE` commands. It creates the database, loads and checks the CSVs, installs views and routines, and runs validation. **Expect zero import warnings, an empty issue report and PASS with 16 rejected inputs.** Setup deliberately stops if `pizza_sales` already exists. To rerun reports on an installed database, skip setup. For a full rebuild, use a fresh instance or back up and explicitly remove only your disposable demo schema.

### 3. Explore in MySQL Workbench

Refresh the Schemas panel and select `pizza_sales`. Use **File → Open SQL Script** to open 04, 05 or 06. Execute a selected statement with Ctrl+Enter. Run the whole file with Ctrl+Shift+Enter. The analysis scripts select the database at the top. Run the transaction demo and execution plans separately.

**Workbench-only setup** is also possible. Under the connection's Advanced settings, add `OPT_LOCAL_INFILE=1` in Others and reconnect. In a working copy of 02, replace the seven relative `dataset/` prefixes with an absolute path such as `C:/Projects/Pizza-Sales-Analytics/dataset/`. Use forward slashes. Run the files below in order, with 02 and 03 in the **same connection**. Execute each file in full, including delimiter changes. Stop at any error. Disable the local-file option after import. If Workbench blocks local loads, use the classic client workflow above on a fresh schema.

| Sequence | File | Purpose |
|---:|---|---|
| 1 | [01_database_schema.sql](sql/01_database_schema.sql) | Create the schema, keys, checks and indexes |
| 2 | [02_data_import.sql](sql/02_data_import.sql) | Stage seven CSVs and count warnings |
| 3 | [03_data_cleaning.sql](sql/03_data_cleaning.sql) | Normalize labels, reject invalid records, publish atomically |
| 4 | [07_views.sql](sql/07_views.sql) | Install reusable views **before** the reports |
| 5 | [08_stored_procedures.sql](sql/08_stored_procedures.sql) | Install growth_pct, sales_summary and daily_comparison |
| 6 | [validation.sql](tests/validation.sql) | Check the supplied snapshot and rejected inputs |
| 7 | [04_basic_analysis.sql](sql/04_basic_analysis.sql) | Q01–12, ticket metrics, daily and monthly sales, product leaders |
| 8 | [05_intermediate_analysis.sql](sql/05_intermediate_analysis.sql) | Q13–24, mix, ingredients, combinations and distributions |
| 9 | [06_advanced_analysis.sql](sql/06_advanced_analysis.sql) | Q25–36, windows, growth, concentration, declines and lift |
| 10 | [09_transactions.sql](sql/09_transactions.sql) | Roll back and commit price proposals on a temporary menu |
| 11 | [10_index_optimization.sql](sql/10_index_optimization.sql) | Compare EXPLAIN and EXPLAIN ANALYZE for equivalent queries |

**Troubleshooting.** Error 3948 usually means local loading is disabled on the server or client. Error 2068 can indicate a client file restriction. Check the connection option and path. Error 1419 on function creation requires assistance from the database administrator when binary logging restricts routine creation. For rejected data, follow the [import checks](docs/Data_Dictionary.md#source-and-import-contract). No step needs foreign key checks disabled.

## Example queries and verified results

### Which recipes generated the most revenue?

```sql
SELECT pizza_name, revenue
FROM v_products
ORDER BY revenue DESC, pizza_name
LIMIT 5;
```

| pizza_name | revenue |
|---|---:|
| Pepperoni | 126540.00 |
| BBQ Chicken | 107003.25 |
| Margherita | 94602.75 |
| Meat Feast | 85225.50 |
| Buffalo Chicken | 77962.25 |

### How did December perform?

```sql
CALL sales_summary('2025-12-01','2025-12-31');
```

| tickets | units | revenue | avg_order_value |
|---:|---:|---:|---:|
| 2762 | 7074 | 105338.00 | 38.14 |

Both dates are inclusive. The procedure filters by a half-open timestamp range so it can use the order time index. For a same-weekday comparison, try `CALL daily_comparison('2025-01-07','2025-01-09');`. January 7 has no prior-week observation, so its change is NULL.

## Findings worth investigating

- **Weekend staffing.** Weekends averaged 93.13 orders per day versus 69.42 on weekdays. The 19:00 hour led with 4,701 orders across the year.
- **Revenue concentration.** The first 11 of 16 recipes accounted for 81.63% of sales. Pepperoni alone contributed 11.88%.
- **Pair frequency.** Margherita and Pepperoni shared 1,353 tickets. Their lift was 0.835, below the independent-purchase benchmark of one.
- **Quarterly changes.** Roasted Corn volume fell 27.79% from Q3 to Q4, consistent with the simulated promotion ending.

[Read the decision notes](docs/Business_Insights.md) for calculations, recommendations and caveats.

## SQL techniques and verification

The reports use inner and left joins, anti-joins, GROUP BY, HAVING, CASE, UNION ALL, correlated subqueries and CTEs. Window examples cover ROW_NUMBER, RANK, DENSE_RANK, LAG, LEAD, cumulative sums and seven-day moving averages. The procedure examples handle invalid intervals, empty results and zero baselines.

The MySQL 8.0.46 test run covered all ten SQL files with strict mode and ONLY_FULL_GROUP_BY enabled. The [SQL tests](tests/validation.sql) verify row counts, full-year coverage, referential integrity, unique keys, valid measures, view totals and expected failures. A separate malformed batch test reported eight issues and rejected publication. For December 1, the forced scan read 27,805 rows and the indexed plan read 78 entries. Plans and timing depend on local statistics and hardware.

The optional [integration test](tests/check_reports.py) runs all 36 reports through the classic client and compares selected outputs and invariants with independent CSV calculations. Use an existing local login path, or configure one with `mysql_config_editor set --login-path=pizza --host=localhost --user=your_user --password`. Keep credentials outside the repository.

```powershell
py -3.12 tests/check_reports.py mysql --login-path=pizza
```

The verified run printed `PASS: 36 report checks, 27805 tickets, 71837 units, USD 1065351.25`. The SQL validation also confirmed that 16 invalid inputs were rejected. In a separate rollback test, an extra constraint forced the final order-line insert to fail. The category, order and order-line tables all remained empty.

## Limits and extensions

The data describes completed anonymous baskets in a single synthetic year. It cannot support retention analysis or establish causality. There are no refunds, taxes, delivery fees, ingredient weights or costs. Reported revenue is gross merchandise sales. The seven-row moving average assumes consecutive trading days, checked by validation. One order line allows only one sale price for each variant.

Useful extensions include a calendar table for closures, effective-dated recipes, ingredient quantities and costs for margin analysis, and a second year for year-over-year comparisons. Privacy-preserving customer IDs would enable repeat-purchase analysis.
