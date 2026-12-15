# What the 2025 receipts show

These findings come from the original synthetic dataset, queried on MySQL 8.0.46. The generator explicitly varies demand by weekday, month and hour. Treat the findings as a demonstration of how to reason from receipts. They cannot establish how a real restaurant's customers behave.

## 1. Plan shifts around tickets and pizzas

[Q01, Q07–Q10](../sql/04_basic_analysis.sql) and [Q15, Q20](../sql/05_intermediate_analysis.sql) answer different staffing questions. The counter handles tickets. The kitchen handles units.

| Measure | Monday–Friday | Saturday–Sunday |
|---|---:|---:|
| Open days | 261 | 104 |
| Tickets | 18,119 | 9,686 |
| Revenue | $658,353.00 | $406,998.25 |
| Tickets per day | 69.42 | 93.13 |
| Revenue per day | $2,522.43 | $3,913.44 |
| Pizzas per ticket | 2.48 | 2.78 |

Weekdays account for more total revenue because there are many more weekdays. On an average weekend day the kitchen faces both more tickets and larger baskets. Saturday averaged 104.58 tickets, compared with Monday's 59.31. The busiest hour across the year was 19:00–19:59 with 4,701 tickets. [Q35](../sql/06_advanced_analysis.sql) shows 883 Saturday tickets during that hour.

**Decision to test.** Schedule a prep overlap before the Saturday dinner peak and measure ticket completion times. This dataset records placement time only, so it cannot quantify queues or labor savings.

## 2. Separate volume from revenue

| Recipe | Units | Sales | Revenue rank |
|---|---:|---:|---:|
| Pepperoni | 9,496 | $126,540.00 | 1 |
| BBQ Chicken | 6,932 | $107,003.25 | 2 |
| Margherita | 7,487 | $94,602.75 | 3 |

BBQ Chicken outsold Margherita in dollars despite selling fewer units. Use the unit ranking for ingredient demand and the revenue ranking for sales planning. Classic led categories with $339,105.25 (31.83%). The first ten recipes supplied 76.99% of revenue. Adding Forest Mushroom pushed coverage to 81.63%, so the smallest set reaching 80% contains 11 of 16 recipes. A narrow focus on only a handful would miss a substantial share of sales. See Q04–Q05, Q13 and Q29–Q30.

Medium and large sizes sold 29,752 and 29,179 units respectively (Q09). Chicken appeared on 20,442 pizzas (Q14), the highest count after the three universal ingredients. Stock planning still needs portion weights by size, waste rates and supplier lead times.

## 3. Check whether a popular pair is unusual

Margherita and Pepperoni shared 1,353 tickets, or 4.87% of all tickets (Q16). They individually appeared on 6,063 and 7,434 tickets (Q19). Under independence, the expected joint count is the product of those individual counts divided by the total ticket count.

```text
lift = 1,353 × 27,805 / (6,063 × 7,434) = 0.835
```

Lift below one indicates fewer joint appearances than the independence benchmark. No pair with at least 250 shared tickets exceeded one in Q36. The generator draws recipes independently within a limited basket, which constrains possible pairings. Treat the common pair as a candidate for a controlled bundle test. Its frequency alone provides no evidence that discounting will increase revenue.

## 4. Review seasonal changes with a baseline

[Q25 and Q32](../sql/06_advanced_analysis.sql) show different trends. September sales fell 19.56% from August. December led with $105,338.00, up 17.46% from November. Monthly totals reflect month length and the mix of weekdays. A second year would help distinguish repeated seasonal patterns from one-off fluctuations.

Roasted Corn fell from 565 pizzas in Q3 to 408 in Q4, a 27.79% drop across equal-length quarters. The generator intentionally lowers its selection weight through the year. In a live system, check availability, promotion history and substitution before changing the menu.

## 5. Estimate the impact of a price proposal

The [transaction demo](../sql/09_transactions.sql) applies two changes to a temporary copy of the menu. At unchanged historical volumes, adding $0.25 to medium Pepperoni yields $974.75 more and adding $0.50 to large yields $1,892.50 more. These are arithmetic scenarios. They omit demand elasticity and ingredient costs, so neither predicts profit.
