"""What units turn out to be worth, against what they cost. Reads .run/duels.txt from tools/duels.sh.

Each fight scores (share of the enemy destroyed) - (share of its own side lost), from -1 to 1. The normal game's units fought
twice, once with 1.6 times the metal, which says how much score a given amount of metal buys. So a score becomes a price:
"worth 1.3" means it fights like a normal unit costing 1.3 times as much. Usage: strength.py [least fights for a group]"""
import json, subprocess, sys
from collections import defaultdict
from pathlib import Path

import numpy as np

R = Path(__file__).resolve().parent.parent
LEAST = int(sys.argv[1]) if len(sys.argv) > 1 else 12
rows = []
for l in (R / ".run/duels.txt").read_text(encoding="utf-8").splitlines():
    p = l.split()
    code, mass, key, tier, n, own0, own1, foe0, foe1, rng = p[0], int(p[1]), p[2], int(p[3]), int(p[5]), *map(int, p[7:9]), *map(int, p[10:12]), int(p[13])
    if own0 <= 0 or foe0 <= 0:
        continue
    rows.append(dict(code=code, mass=mass, key=key, tier=tier, n=n, score=(foe0 - foe1) / foe0 - (own0 - own1) / own0, name=" ".join(p[14:]), pay=own0 / foe0))
js = """import fs from 'node:fs'; import { makeCore, decode } from './src/core.js';
const C = makeCore(JSON.parse(fs.readFileSync('data/catalog.json'))), o = {};
for (const code of process.argv.slice(2)) C.roll(decode(code)).factions.forEach(F => F.tiers.forEach(T => T.labs.forEach(L => L.units.forEach(u => {
  o[code + ' ' + u.key] = { k: u.k, body: u.body.n, bmv: u.body.mv, bt: u.body.t, bm: u.body.m, br: u.body.r, gun: u.gun.w, own: u.gun === u.body, gt: u.gun.t, gm: u.gun.m, gr: u.gun.r, mv: u.mv, pow: u.pow, metal: u.metal, hp: u.hp, dps: u.dps, sp: u.sp, L: u.L }; }))))); console.log(JSON.stringify(o));"""
(R / ".run/roll.mjs").write_text(js.replace("'./src", "'../src"), encoding="utf-8")
info = json.loads(subprocess.run(["node", ".run/roll.mjs", *sorted({r["code"] for r in rows})], cwd=R, capture_output=True, text=True, check=True).stdout)
for r in rows:
    r.update(info[r["code"] + " " + r["key"]])

plain = lambda r: ".duel-n" in r["code"]
a = {(r["code"], r["key"]): r for r in rows if plain(r) and r["mass"] == 100}
b = {(r["code"], r["key"]): r for r in rows if plain(r) and r["mass"] == 160}
mid = [k for k in a if k in b]
base = {t: np.mean([a[k]["score"] for k in mid if a[k]["tier"] == t]) for t in {r["tier"] for r in rows}}
up = np.mean([b[k]["score"] - a[k]["score"] for k in mid])
slope = up / np.log(1.6)
print(f"{len(rows)} fights. Normal units: average score {', '.join(f'tier {t} {v:+.2f}' for t, v in sorted(base.items()))}; 1.6 times the metal adds {up:+.2f}")
rows = [r for r in rows if r["mass"] == 100]
for r in rows:
    r["over"] = (r["score"] - base[r["tier"]]) / slope      # log of what it is worth over its price
worth = lambda x: float(np.exp(np.mean(x)))


def table(title, key, rs):
    g = defaultdict(list)
    for r in rs:
        k = key(r)
        if k is not None:
            g[k].append(r["over"])
    print(f"\n{title}")
    for k, v in sorted(g.items(), key=lambda kv: -np.mean(kv[1])):
        if len(v) >= LEAST:
            e = np.std(v) / np.sqrt(len(v))
            print(f"  {k:<28} {len(v):4}  worth {worth(v):.2f} of its price  ({np.exp(np.mean(v) - 2 * e):.2f} to {np.exp(np.mean(v) + 2 * e):.2f})")


odd = [r for r in rows if not plain(r)]
MV = {"air": "flies", "hover": "hovers", "bot": "walks", "tank": "drives"}
table("By setup and tier", lambda r: ("normal" if plain(r) else "wild" if ".duel-w" in r["code"] else "middling") + f" tier {r['tier']}", rows)
table("Movement", lambda r: MV.get(r["mv"], r["mv"]) + (" (always did)" if r["mv"] == r["bmv"] else " (new)"), rows)
table("Power", lambda r: r["pow"] or "none", odd)
table("Weapon, its own", lambda r: r["gun"] if r["own"] else None, rows)
table("Weapon, borrowed", lambda r: None if r["own"] else r["gun"], odd)
table("Borrowed from tier", lambda r: None if r["own"] else f"tier {r['gt']} gun in tier {r['tier']}", odd)
table("Range", lambda r: "under 300" if r["gr"] < 300 else "300-450" if r["gr"] < 450 else "450-700" if r["gr"] < 700 else "700-1000" if r["gr"] < 1000 else "over 1000", rows)
table("Size against usual", lambda r: "shrunk below 0.5" if r["k"] < 50 else "0.5-0.9" if r["k"] < 90 else "usual" if r["k"] <= 110 else "1.1-2" if r["k"] <= 200 else "over 2", rows)

# All at once, so that one oddity is not blamed for another's effect. Ridge: rare features stay near zero.
F = {"flies, new": lambda r: r["mv"] == "air" != r["bmv"], "flies, always did": lambda r: r["mv"] == r["bmv"] == "air", "hovers, new": lambda r: r["mv"] == "hover" != r["bmv"],
     "range (each doubling)": lambda r: np.log2(r["gr"] / 450), "size (each doubling)": lambda r: np.log2(r["k"] / 100), "tier 2": lambda r: r["tier"] == 2, "tier 3": lambda r: r["tier"] == 3}
for w in ("Cannon", "Laser", "Rocket", "Missile", "Bomb", "Stun", "Flame", "Lightning", "Plasma", "Gauss"):
    if sum(r["gun"] == w for r in rows) >= LEAST:
        F["weapon " + w] = lambda r, w=w: r["gun"] == w
for p in sorted({r["pow"] for r in odd if r["pow"]}):
    F["power " + p] = lambda r, p=p: r["pow"] == p
X = np.array([[float(f(r)) for f in F.values()] for r in rows]); y = np.array([r["over"] for r in rows])
X1 = np.c_[np.ones(len(X)), X]; I = np.eye(X1.shape[1]) * 4; I[0, 0] = 0
A = np.linalg.inv(X1.T @ X1 + I); beta = A @ X1.T @ y; s2 = np.var(y - X1 @ beta); se = np.sqrt(np.diag(A) * s2)
print(f"\nAll at once (beam weapons that walk are 1.00; explains {1 - s2 / np.var(y):.0%} of the differences)")
for n, v, e in sorted(zip(F, beta[1:], se[1:]), key=lambda t: -t[1]):
    print(f"  {n:<28} x{np.exp(v):.2f}  ({np.exp(v - 2 * e):.2f} to {np.exp(v + 2 * e):.2f}){'' if abs(v) > 2 * e else '   not clear'}")
print("\nStrongest and weakest")
for r in sorted(odd, key=lambda r: -r["over"])[:8] + sorted(odd, key=lambda r: r["over"])[:8]:
    print(f"  {r['score']:+.2f} tier {r['tier']} {r['name']:<46} {r['metal']:>6} metal")
