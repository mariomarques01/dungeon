"""Card strength from balance_sim.gd results. Usage: balance_report.py A.csv [B.csv ...]

Win effect: change in win chance, in points, for one more copy in the deck than
the rival, with every other card held equal (linear regression, 95% margin)."""
import csv, json, sys
import numpy as np

rows, head = [], None
for path in sys.argv[1:]:
    r = csv.reader(open(path))
    head = next(r)
    rows += [[float(v) for v in x] for x in r]
d = np.array(rows)
n = (len(head) - 2) // 2
ids = head[2:2 + n]
y, X, plays = d[:, 0], d[:, 2:2 + n], d[:, 2 + n:]
A = np.column_stack([np.ones(len(y)), X])
# Decks always hold 30 cards, so the columns sum to zero: the pseudo inverse centres the effects.
pinv = np.linalg.pinv(A)
b = pinv @ y
res = y - A @ b
se = np.sqrt((pinv ** 2).sum(1) * res.var())
cards = json.load(open('godot/tavern_assets/cards.json'))
print(f'{len(y)} matches, side 0 wins {100 * y.mean():.1f}%, median {np.median(d[:, 1]):.0f}s, p90 {np.percentile(d[:, 1], 90):.0f}s, unfinished {100 * (d[:, 1] >= 600).mean():.2f}%')
eff = b[1:] * 100
print(f'spread {eff.std():.2f}')
for i in np.argsort(-eff):
    c = cards[ids[i]]
    print(f"{eff[i]:+5.1f} ±{196 * se[1 + i]:.1f}  {c['name']:<22} custo {c['cost']:<2} {c.get('attack', '')}/{c.get('health', '')}  {c['ability']}  jogadas/partida {plays[:, i].mean():.2f}")
