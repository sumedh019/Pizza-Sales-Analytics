# Data model

Read each relationship from left to right. The two bars mean exactly one. A circle and a crow's foot mean zero or more.

```mermaid
erDiagram
    categories ||--o{ pizza_types : classifies
    pizza_types ||--o{ pizzas : offers
    pizza_types ||--o{ pizza_ingredients : uses
    ingredients ||--o{ pizza_ingredients : appears_in
    orders ||--|{ order_details : contains
    pizzas ||--o{ order_details : sold_as

    categories {
        INT category_id PK
        VARCHAR category_name UK
    }
    pizza_types {
        INT pizza_type_id PK
        INT category_id FK
        VARCHAR pizza_name UK
    }
    pizzas {
        INT pizza_id PK
        INT pizza_type_id FK
        CHAR size_code
        DECIMAL unit_price
    }
    ingredients {
        INT ingredient_id PK
        VARCHAR ingredient_name UK
    }
    pizza_ingredients {
        INT pizza_type_id PK,FK
        INT ingredient_id PK,FK
    }
    orders {
        INT order_id PK
        DATETIME ordered_at
    }
    order_details {
        INT order_detail_id PK
        INT order_id FK
        INT pizza_id FK
        SMALLINT quantity
        DECIMAL sale_price
    }
```

The composite unique keys are `(pizza_type_id, size_code)` and `(order_id, pizza_id)`. The diagram describes completed orders. A foreign key prevents an orphan line, but cannot force a header to have a child. The staged import rejects empty baskets.

## Trace a receipt

Ticket 1 arrived at 11:10:18 on January 1. Its lines refer to variant 17 (medium Forest Mushroom, $13.50) and variant 26 (medium BBQ Chicken, $14.75). The receipt total is $28.25. Joining either line to all of its ingredients repeats that line for every ingredient. Keep financial aggregation on the sales side and use the recipe bridge only to measure ingredient coverage.

## Why third normal form works here

1. **Atomic values.** Each ingredient has its own row. A recipe is a set of pairs, so searching by ingredient requires no string parsing.
2. **Whole-key dependence.** The recipe bridge has no non-key columns. For a ticket and variant, one line records the consolidated quantity and price. A receipt timestamp belongs to the header.
3. **No transitive descriptive dependencies.** The variant references its type, the type references its category, and the category owns its name. Changing one category label updates one row. A variant determines its current list price. The price charged depends on the sale, so the two prices can later differ.

Names are unique within each catalog table. All six foreign keys use InnoDB's default restrictive behavior. Deleting a referenced menu item would break receipt history, so the database blocks it. Historical category and recipe changes would require versioning. See the [dictionary](Data_Dictionary.md) for field rules.
