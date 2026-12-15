"""Generate original synthetic restaurant receipts for 2025. No dependencies."""
import csv
from datetime import date, timedelta
from pathlib import Path
from random import Random

OUT = Path(__file__).resolve().parents[1] / "dataset"
SEED = 20250101
CATEGORIES = ["Classic", "Vegetarian", "Chicken", "Specialty"]
# Name, category ID, small price in US cents, relative demand, toppings.
MENU = [
    ("Pepperoni", 1, 950, 19, "Pepperoni"),
    ("Margherita", 1, 875, 15, "Basil,Tomato"),
    ("Ham and Pineapple", 1, 1025, 8, "Ham,Pineapple"),
    ("Sausage Melt", 1, 1050, 9, "Sausage,Onion"),
    ("Garden Fresh", 2, 975, 11, "Bell pepper,Onion,Tomato,Olive"),
    ("Forest Mushroom", 2, 1025, 7, "Mushroom,Garlic,Thyme"),
    ("Spinach Feta", 2, 1075, 6, "Spinach,Feta,Olive"),
    ("Roasted Corn", 2, 950, 5, "Corn,Jalapeno,Onion"),
    ("BBQ Chicken", 3, 1150, 14, "Chicken,BBQ drizzle,Onion"),
    ("Chicken Pesto", 3, 1225, 8, "Chicken,Pesto,Tomato"),
    ("Buffalo Chicken", 3, 1175, 10, "Chicken,Hot sauce,Celery"),
    ("Chicken Tikka", 3, 1200, 9, "Chicken,Tikka spice,Bell pepper"),
    ("Truffle Supreme", 4, 1450, 4, "Truffle oil,Mushroom,Parmesan"),
    ("Meat Feast", 4, 1350, 10, "Ham,Sausage,Pepperoni"),
    ("Pear and Brie", 4, 1400, 3, "Pear,Brie,Thyme"),
    ("Chilli Honey", 4, 1275, 6, "Pepperoni,Honey,Jalapeno"),
]
DAY = [0.79, 0.84, 0.90, 0.96, 1.21, 1.40, 1.10]
MONTH = [0.90, 0.93, 1, 0.99, 1.03, 1.09, 1.13, 1.06, 0.97, 1, 1.04, 1.19]
# Opening hours 11:00 through 22:59. Lunch and dinner peaks.
HOUR = [5, 13, 10, 5, 3, 4, 9, 15, 17, 12, 6, 2]


def write(table, header, rows):
    with (OUT / f"{table}.csv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(header.split())
        writer.writerows(rows)


def main():
    OUT.mkdir(exist_ok=True)
    rng = Random(SEED)
    write("categories", "category_id category_name", enumerate(CATEGORIES, 1))
    types, variants, recipes = [], [], []
    ingredients = {}
    for tid, (name, category, cents, _, toppings) in enumerate(MENU, 1):
        types.append((tid, category, name))
        for size, extra in zip("SML", (0, 325, 625)):
            price = cents + extra
            variants.append((len(variants) + 1, tid, size, f"{price // 100}.{price % 100:02d}"))
        for item in ["Dough", "Tomato sauce", "Mozzarella"] + toppings.split(","):
            recipes.append((tid, ingredients.setdefault(item, len(ingredients) + 1)))
    write("pizza_types", "pizza_type_id category_id pizza_name", types)
    write("pizzas", "pizza_id pizza_type_id size_code unit_price", variants)
    write("ingredients", "ingredient_id ingredient_name", ((v, k) for k, v in ingredients.items()))
    write("pizza_ingredients", "pizza_type_id ingredient_id", recipes)

    orders, details = [], []
    for offset in range(365):
        day = date(2025, 1, 1) + timedelta(days=offset)
        weekend = day.weekday() >= 5
        mean = 72 * DAY[day.weekday()] * MONTH[day.month - 1]
        volume = round(mean * rng.uniform(0.82, 1.18))
        weights = [row[3] for row in MENU]
        # Simulate a fading launch promotion and a late-year seasonal special.
        weights[7] *= 1.8 - 0.11 * day.month
        weights[14] *= 2 if day.month >= 11 else 1
        times = sorted((rng.choices(range(11, 23), HOUR)[0], rng.randrange(3600))
                       for _ in range(volume))
        for hour, seconds in times:
            oid = len(orders) + 1
            orders.append((oid, f"{day} {hour:02}:{seconds // 60:02}:{seconds % 60:02}"))
            group = weekend or hour >= 17
            count = rng.choices(range(1, 6), [21, 35, 26, 13, 5] if group else [46, 34, 14, 5, 1])[0]
            basket = {}
            for _ in range(count):
                kind = rng.choices(range(len(MENU)), weights)[0]
                size = rng.choices(range(3), [14, 40, 46] if group else [35, 45, 20])[0]
                pid = 3 * kind + size + 1
                basket[pid] = basket.get(pid, 0) + rng.choices([1, 2, 3], [89, 10, 1])[0]
            for pid, units in basket.items():
                details.append((len(details) + 1, oid, pid, units, variants[pid - 1][3]))
    assert len(orders) >= 20000 and len(details) >= 40000
    write("orders", "order_id ordered_at", orders)
    write("order_details", "order_detail_id order_id pizza_id quantity sale_price", details)


if __name__ == "__main__":
    main()
