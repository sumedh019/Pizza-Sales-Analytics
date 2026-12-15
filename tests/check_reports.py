"""Optional integration test. Pass a mysql client command with non-interactive login."""
import csv
import re
import subprocess
import sys
from collections import Counter, defaultdict
from datetime import date, timedelta
from decimal import Decimal, ROUND_HALF_UP
from itertools import combinations
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def rows(table):
    with (ROOT / 'dataset' / f'{table}.csv').open(encoding='utf8', newline='') as f:
        yield from csv.DictReader(f)


def rounded(value, places=2):
    return str(Decimal(value).quantize(Decimal(1).scaleb(-places), rounding=ROUND_HALF_UP))


def run_reports():
    # Insert a result marker before each numbered statement, including empty results.
    sql = '\n'.join(path.read_text(encoding='utf8') for path in sorted((ROOT / 'sql').glob('0[456]*.sql')))
    sql = re.sub(r'^-- Q(\d+)\.', r"SELECT 'REPORT_\1';\n-- Q\1.", sql, flags=re.M)
    client = sys.argv[1:] or ['mysql']
    output = subprocess.run(client + ['--batch', '--raw', '--skip-column-names'],
                            input=sql, capture_output=True, text=True)
    if output.returncode:
        sys.exit(output.stderr)
    reports = {}
    for line in output.stdout.splitlines():
        if line.startswith('REPORT_'):
            key = int(line[7:])
            reports[key] = []
        else:
            reports[key].append(line.split('\t'))
    assert set(reports) == set(range(1, 37))
    assert all(result or q == 21 for q, result in reports.items())
    return reports


def main():
    q = run_reports()
    orders = {r['order_id']: r['ordered_at'] for r in rows('orders')}
    types = {r['pizza_type_id']: r['pizza_name'] for r in rows('pizza_types')}
    pizzas = {r['pizza_id']: types[r['pizza_type_id']] for r in rows('pizzas')}
    daily, volume, units, sales, sizes = (Counter() for _ in range(5))
    baskets = defaultdict(set)
    for line in rows('order_details'):
        oid = line['order_id']
        day = orders[oid][:10]
        name = pizzas[line['pizza_id']]
        count = int(line['quantity'])
        amount = count * Decimal(line['sale_price'])
        daily[day] += amount
        volume[day] += count
        units[name] += count
        sales[name] += amount
        sizes[oid] += count
        baskets[oid].add(name)

    n = len(orders)
    gross, total = sum(daily.values()), sum(units.values())
    assert q[1] == [[str(gross), str(n), str(total), rounded(gross/n), rounded(Decimal(total)/n)]]
    assert {day: Decimal(money) for day, _, _, money in q[2]} == daily
    months = Counter()
    for day, amount in daily.items():
        months[day[:7]] += amount
    assert {month: Decimal(money) for month, _, _, money in q[3]} == months
    assert q[4] == [[name, str(value)] for name, value in sales.most_common(5)]
    assert q[5] == [[name, str(value)] for name, value in units.most_common(5)]
    assert q[6][0][0] == min(units, key=units.get)
    hours = Counter(int(time[11:13]) for time in orders.values())
    assert {int(h): int(c) for h, c in q[7]} == hours
    assert sum(int(row[2]) for row in q[8]) == n
    assert sum(int(row[1]) for row in q[9]) == total
    assert q[10][0][0] == max(volume, key=volume.get)
    assert len(q[11]) == 3
    assert {int(k): int(v) for k, v in q[12]} == Counter(sizes.values())
    assert sum(Decimal(row[1]) for row in q[13]) == gross
    assert len(q[14]) == 30 and int(q[14][0][1]) == total
    assert sum(Decimal(row[3]) for row in q[15]) == gross
    pairs = Counter(pair for names in baskets.values() for pair in combinations(sorted(names), 2))
    assert [(a, b, int(c)) for a, b, c, _ in q[16]] == [
        (a, b, count) for (a, b), count in sorted(pairs.items(), key=lambda p: (-p[1], p[0]))[:10]]
    assert sum(Decimal(row[2]) for row in q[17]) == gross
    assert all(units[name] == int(count) for _, name, count in q[18])
    freq = Counter(name for names in baskets.values() for name in names)
    assert {k: int(v) for k, v in q[19]} == {k: v for k, v in freq.items() if v * 10 >= n}
    assert sum(int(row[1]) for row in q[20]) == n
    assert not q[21]
    assert sum(int(row[1]) for row in q[22]) == n
    assert {row[1] for row in q[23]} == {d for d, x in daily.items() if abs(x - gross/365) > gross/730}
    assert sum(int(row[2]) for row in q[24]) == total
    previous = None
    for month, revenue, prior, growth in q[25]:
        assert Decimal(revenue) == months[month]
        assert prior == ('NULL' if previous is None else str(previous))
        assert growth == ('NULL' if previous is None else rounded(100*(months[month]-previous)/previous))
        previous = months[month]
    days = sorted(daily)
    assert len(q[26]) == len(q[27]) == len(q[34]) == len(days) == 365
    running = 0
    for i, day in enumerate(days):
        running += daily[day]
        assert q[26][i][2] == str(running)
        avg = 'NULL' if i < 6 else rounded(sum(daily[d] for d in days[i-6:i+1])/7)
        assert q[27][i][2] == avg
        prior_day = str(date.fromisoformat(day) - timedelta(days=7))
        assert q[34][i][2] == ('NULL' if i < 7 else q[34][i-7][1])
        assert i < 7 or q[34][i-7][0] == prior_day
    assert Counter(row[0] for row in q[28]) == Counter(dict.fromkeys(
        [r['category_name'] for r in rows('categories')], 3))
    assert [row[0] for row in q[29]] == sorted(sales, key=sales.get, reverse=True)
    core = [Decimal(row[1]) for row in q[30] if row[-1] == 'Core']
    assert sum(core[:-1]) < gross * Decimal('0.8') <= sum(core)
    assert len(q[31]) == 48 and sum(Decimal(row[2]) for row in q[31]) == gross
    assert all(int(after) < int(before) for _, before, after, _ in q[32])
    assert all(Decimal(x) > max(Decimal(a), Decimal(b)) for _, x, a, b in q[33])
    assert len(q[35]) == 14
    assert {(a, b) for a, b, *_ in q[36]} == {pair for pair, count in pairs.items() if count >= 250}
    for a, b, count, lift in q[36]:
        assert int(count) == pairs[a, b]
        assert lift == rounded(Decimal(n * int(count)) / (freq[a] * freq[b]), 3)
    print(f'PASS: 36 report checks, {n} tickets, {total} units, USD {gross}')


if __name__ == '__main__':
    if not __debug__:
        sys.exit('Run without -O to enable assertions')
    main()
