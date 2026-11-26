#!/usr/bin/env python3
"""Sky Orchard progression simulator.

Reads the real numbers from src/shared/Config/*.luau and simulates a reasonably smart player second by
second: buys the best affordable seed in stock for each empty tile, puts the best Sprouts on pedestals,
sells the rest, buys upgrades that pay back quickly, and rebirths as soon as it can. Ignores mutations,
stealing and daily rewards (all upside). Adds a travel overhead per hub trip.

Usage: python3 tests/balance_sim.py [hours] [runs]
"""
import random
import re
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = ROOT / "src" / "shared" / "Config"


def luau_number(text):
    return float(text.replace("_", ""))


def load():
    seeds = []
    for line in (CFG / "SeedConfig.luau").read_text().splitlines():
        if "Season =" in line:
            continue  # limited-time seeds are a bonus, not part of the baseline curve
        m = re.search(r'Id = "(\w+)".*?Rarity = "(\w+)",\s*Price = ([\d_]+),\s*GrowSeconds = ([\d_]+),\s*Income = ([\d_.]+)', line)
        if m:
            seeds.append(dict(id=m[1], rarity=m[2], price=luau_number(m[3]), grow=luau_number(m[4]), income=luau_number(m[5])))
    rar = {}
    for m in re.finditer(r'(\w+) = rarity\("\w+", \d+, Color3\.fromRGB\([^)]*\), ([\d.]+), (\d+), (\d+)', (CFG / "RarityConfig.luau").read_text()):
        rar[m[1]] = dict(chance=float(m[2]), lo=int(m[3]), hi=int(m[4]))
    up_text = (CFG / "UpgradeConfig.luau").read_text()
    upgrades = {}
    for name in ("Soil", "Pedestals", "Growth", "Sprite"):
        block = up_text[up_text.index(f"{name} = table.freeze({{"):]
        costs = re.search(r"Costs = table\.freeze\(\{([^}]*)\}\)", block)[1]
        upgrades[name] = [luau_number(c.strip()) for c in costs.split(",") if c.strip()]
    game = (CFG / "GameConfig.luau").read_text()

    def g(key):
        return luau_number(re.search(rf"{key} = ([\d_.]+)", game)[1])

    return seeds, rar, upgrades, dict(
        start=g("StartingCoins"), sell=g("SellPriceFraction"), rb_base=g("RebirthBaseCost"),
        rb_growth=g("RebirthCostGrowth"), rb_step=g("RebirthMultiplierStep"), restock=g("RestockSeconds"),
    )


def simulate(hours, seed_value, seeds, rar, upgrades, cfg, travel=20, verbose=False):
    rng = random.Random(seed_value)
    by_id = {s["id"]: s for s in seeds}
    coins = cfg["start"]
    rebirths = 0
    owned_seeds = {"Puffbud": 2}
    soil = {}  # tile -> (seed_id, ready_at)
    pedestals = []  # incomes (base)
    levels = dict(Soil=0, Pedestals=0, Growth=0, Sprite=0)
    stock, bought, next_restock = {}, {}, 0
    first_owned, rebirth_times, snapshots = {}, [], []
    busy_until = 0

    def mult():
        return 1 + rebirths * cfg["rb_step"]

    for t in range(int(hours * 3600)):
        if t >= next_restock:
            stock = {}
            for i, s in enumerate(seeds):
                r = rar[s["rarity"]]
                if i == 0 or rng.random() < r["chance"]:
                    stock[s["id"]] = rng.randint(r["lo"], r["hi"])
            bought = {}
            next_restock = t + cfg["restock"]

        coins += sum(inc for inc, _ in pedestals) * mult()
        if t < busy_until:
            continue

        # Harvest ripe plants (the Sprite does it for free; otherwise it costs a moment).
        harvested = [tile for tile, (_, ready) in soil.items() if ready <= t]
        inventory = []
        for tile in harvested:
            seed = by_id[soil.pop(tile)[0]]
            inventory.append((seed["income"], seed["price"]))
        # Place best Sprouts, sell the rest.
        cap = 4 + levels["Pedestals"]
        pool = sorted(pedestals + inventory, reverse=True)
        placed, extra = pool[:cap], pool[cap:]
        pedestals = placed
        if extra:
            coins += sum(price for _, price in extra) * cfg["sell"]

        # Buy upgrades with quick payback (cost <= 3 min of income or <= 25% of coins).
        income = sum(inc for inc, _ in pedestals) * mult()
        for name in ("Pedestals", "Soil", "Sprite", "Growth"):
            lvl = levels[name]
            if lvl < len(upgrades[name]):
                cost = upgrades[name][lvl]
                if cost <= coins and (cost <= income * 180 or cost <= coins * 0.25):
                    coins -= cost
                    levels[name] += 1

        # Buy + plant seeds for empty tiles: most expensive affordable in stock.
        empty = [tile for tile in range(4 + levels["Soil"]) if tile not in soil]
        trip = False
        for tile in empty:
            choice = None
            if not any(owned_seeds.values()):
                for s in sorted(seeds, key=lambda s: -s["price"]):
                    left = stock.get(s["id"], 0) - bought.get(s["id"], 0)
                    if left > 0 and s["price"] <= coins * 0.6 + (0 if pedestals else coins * 0.4):
                        coins -= s["price"]
                        bought[s["id"]] = bought.get(s["id"], 0) + 1
                        owned_seeds[s["id"]] = owned_seeds.get(s["id"], 0) + 1
                        trip = True
                        break
            for sid in sorted(owned_seeds, key=lambda i: -by_id[i]["price"]):
                if owned_seeds[sid] > 0:
                    choice = sid
                    break
            if choice:
                owned_seeds[choice] -= 1
                grow = by_id[choice]["grow"] * (1 - 0.1 * levels["Growth"])
                soil[tile] = (choice, t + grow)
                first_owned.setdefault(choice, t)
        if trip:
            busy_until = t + travel

        # Rebirth
        cost = cfg["rb_base"] * cfg["rb_growth"] ** rebirths
        if coins >= cost:
            rebirth_times.append(t)
            rebirths += 1
            # Each rebirth's Star Token goes into Rich Start first (PerkConfig: +500 coins/level, max 5).
            coins = cfg["start"] + 500 * min(rebirths, 5)
            owned_seeds = {"Puffbud": 2}
            soil, pedestals = {}, []
            levels = dict(Soil=0, Pedestals=0, Growth=0, Sprite=0)
        if t % 600 == 0:
            snapshots.append((t, coins, income, rebirths))
    return first_owned, rebirth_times, snapshots


def main():
    hours = float(sys.argv[1]) if len(sys.argv) > 1 else 3
    runs = int(sys.argv[2]) if len(sys.argv) > 2 else 20
    seeds, rar, upgrades, cfg = load()
    firsts = {s["id"]: [] for s in seeds}
    rebirth_at = [[] for _ in range(6)]
    for run in range(runs):
        first, rbs, snaps = simulate(hours, run, seeds, rar, upgrades, cfg)
        for sid in firsts:
            if sid in first and first[sid] is not None:
                firsts[sid].append(first[sid])
        for i, t in enumerate(rbs[:6]):
            rebirth_at[i].append(t)
        if run == 0:
            print("run 0 every 10 min: t(min) coins income/s rebirths")
            for t, c, inc, rb in snaps[::3]:
                print(f"  {t/60:5.0f} {c:12.0f} {inc:10.1f} {rb}")
    print(f"\nFirst planted (median minutes over {runs} runs, n = runs that got there):")
    for s in seeds:
        v = firsts[s["id"]]
        print(f"  {s['id']:12s} {s['rarity']:10s} " + (f"{statistics.median(v)/60:6.1f} min  n={len(v)}" if v else "   never"))
    print("\nRebirths (median minutes since start):")
    for i, v in enumerate(rebirth_at):
        if v:
            print(f"  #{i+1}: {statistics.median(v)/60:6.1f} min  n={len(v)}")


if __name__ == "__main__":
    main()
