"""Summarize league results: side win rates, per-character and per-team win rates.
Usage: python summarize_league.py [results.csv ...]   (default: lua/cpuai/data/results_i*.csv)
"""
import csv, glob, sys
from collections import defaultdict

files = sys.argv[1:] or sorted(glob.glob("lua/cpuai/data/results_i*.csv"))
rows = []
for f in files:
    with open(f, newline="", encoding="utf-8") as fh:
        rows += [r for r in csv.DictReader(fh) if r.get("winner")]
if not rows:
    sys.exit("no results yet")

n = len(rows)
side = defaultdict(int)
for r in rows: side[r["winner"]] += 1
print(f"matches: {n}   P1 wins {side['P1']} ({side['P1']/n:.1%})   P2 wins {side['P2']} ({side['P2']/n:.1%})   draws {side['DRAW']}")

char = defaultdict(lambda: [0, 0])       # name -> [wins, games]
team = defaultdict(lambda: [0, 0])
for r in rows:
    for s, lead, partner in (("P1", r["p1_lead"], r["p1_partner"]), ("P2", r["p2_lead"], r["p2_partner"])):
        won = r["winner"] == s
        for c in {lead, partner}:
            char[c][1] += 1; char[c][0] += won
        key = " + ".join(sorted((lead, partner)))
        team[key][1] += 1; team[key][0] += won

print("\ncharacter win rate (games include both lead and partner)")
for c, (w, g) in sorted(char.items(), key=lambda kv: -kv[1][0] / kv[1][1]):
    print(f"  {c:12s} {w:4d}/{g:<4d} {w / g:6.1%}")

print("\nteams with 3+ games")
for k, (w, g) in sorted(team.items(), key=lambda kv: (-kv[1][0] / kv[1][1], -kv[1][1])):
    if g >= 3: print(f"  {k:28s} {w:3d}/{g:<3d} {w / g:6.1%}")
