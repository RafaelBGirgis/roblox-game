#!/usr/bin/env python3
"""Sky Orchard progression simulator.

Reads the real numbers from src/shared/Config/*.luau and simulates a reasonably smart player second by
second: buys the best affordable seed in stock for each empty tile, puts the best Sprouts on pedestals,
sells the rest, buys upgrades that pay back quickly, and rebirths as soon as it can. Adds a travel
overhead per hub trip.

Baseline mode (the default, numbers unchanged) ignores mutations, stealing and every bonus coin source:
    python3 tests/balance_sim.py [hours] [runs]

Extended mode adds the newer systems, each behind a named feature so its effect can be isolated:
    python3 tests/balance_sim.py --features full [--hours 6] [--runs 30]
    python3 tests/balance_sim.py --features weather,merchant --runs 40
    python3 tests/balance_sim.py --report          # the whole comparison matrix behind tests/BALANCE.md
    python3 tests/balance_sim.py --verify          # extended engine with no features == baseline engine

Features (see FEATURES below): weather, festival, season, merchant, daily, quests, race, likes,
achievements, codes, index, perks, graft, offline. "full" = everything except festival, season, offline.
One play session (--session-min, default 60) counts as one UTC day for the daily systems.
"""
import argparse
import math
import random
import re
import statistics
import sys
from collections import Counter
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


def legacy_main():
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



# EXT_MARKER
# ---------------------------------------------------------------------------------------------------
# Extended engine: the newer systems, each behind a named feature.
# ---------------------------------------------------------------------------------------------------
FEATURES = {
    "weather": "weather + night mutations on growing plants (income and sell multipliers)",
    "festival": "weekend Bloom Festival: mutation chance x FestivalMutationMultiplier (needs weather)",
    "season": "seasonal event: one mutation x BoostMultiplier + its limited seed in stock (needs weather)",
    "merchant": "Merchant's Special: one guaranteed Legendary/Mythic seed per restock",
    "daily": "login streak reward at the start of each session/day",
    "quests": "three daily quests, claimed when the simulated activity satisfies them",
    "race": "Sky Race daily reward (one run per day)",
    "likes": "island likes received per day (--likes)",
    "achievements": "one-time achievement coin rewards",
    "codes": "the promo codes, redeemed once shortly after joining",
    "index": "Sprout Index first-discovery bonuses (seed price x mutation, once per entry)",
    "perks": "Star Tokens spent across all six perks (off = Rich Start only, like the baseline)",
    "graft": "graft 3 spare plain Sprouts when the expected value beats selling them",
    "offline": "offline earnings between sessions (capped) and plants ripening while away",
}
FULL = ("weather", "merchant", "daily", "quests", "race", "likes", "achievements", "codes", "index", "perks", "graft")
SOURCES = ("pedestal", "sell", "quests", "daily", "race", "likes", "achievements", "codes", "index", "offline")
PED, SELL, QUEST, DAILY, RACE, LIKES, ACH, CODES, INDEX, OFFLINE = range(len(SOURCES))

BASELINE_PERK_ORDER = ("RichStart",) * 5
# Sensible spend order, from the perk lab (--report, section E): the first Rich Start level saves the most
# time per Star Token, then Lucky Sky and Green Start; Haggler, Tailwind and Bloom Battery showed no measurable
# progression value. Entries are bought strictly in order (a 2-token perk waits for the second token).
DEFAULT_PERK_ORDER = (
    ("RichStart",) + ("LuckySky",) * 3 + ("GreenStart",) * 2 + ("RichStart",) * 4
    + ("Tailwind",) * 3 + ("Haggler",) * 3 + ("BloomBattery",) * 3
)

DEFAULT_OPTS = dict(
    session_min=60,  # play time per UTC day; daily systems reset every session
    likes_per_day=3,
    race_at=120,  # seconds into each session when the player flies the Sky Race (after the tutorial)
    race_secs=45,  # time a race run takes the player away from farming
    code_at=60,  # seconds after first joining when the promo codes are redeemed
    reroll_at=600,  # seconds into a session when undoable quests are rerolled
    rings_per_trip=1,  # Wind Rings passed per hub trip (one ring sits on each hub<->island route)
    season="HarvestWinds",
    perk_order=None,  # None = DEFAULT_PERK_ORDER with "perks", Rich Start only without
    start_rebirths=0,
    start_perks=None,
    stop_rebirths=None,
    travel=20,
    save_for_rebirth=False,  # smarter buyer: skip any seed that cannot pay for itself before the next rebirth
    special_margin=1.0,  # buy the Merchant's Special when payback x this < time left to the next rebirth
    graft_horizon=3600,  # cap (s) on how long a grafted Sprout is assumed to stay on a pedestal
    set=(),  # what-if config overrides: (("weather.starlit", 0.004), ("mutations.Starlit", 5), ...)
)


def _pairs(text):
    return {m[1]: luau_number(m[2]) for m in re.finditer(r"(\w+) = ([\d_.]+)", text)}


def load_ext():
    seeds, rar, upgrades, cfg = load()
    game = (CFG / "GameConfig.luau").read_text()

    def g(key):
        return luau_number(re.search(rf"{key} = ([\d_.]+)", game)[1])

    def table(key):
        return _pairs(re.search(rf"{key} = \{{([^}}]*)\}}", game)[1])

    seasonal_seeds = {}
    for line in (CFG / "SeedConfig.luau").read_text().splitlines():
        m = re.search(r'Id = "(\w+)".*?Rarity = "(\w+)",\s*Price = ([\d_]+),\s*GrowSeconds = ([\d_]+),\s*Income = ([\d_.]+).*Season =', line)
        if m:
            seasonal_seeds[m[1]] = dict(id=m[1], rarity=m[2], price=luau_number(m[3]), grow=luau_number(m[4]), income=luau_number(m[5]))

    mutations = {}
    for m in re.finditer(r'Id = "(\w+)",\s*DisplayName = "[^"]*",\s*Multiplier = ([\d.]+)', (CFG / "MutationConfig.luau").read_text()):
        mutations[m[1]] = float(m[2])

    wtext = (CFG / "WeatherConfig.luau").read_text()

    def w(key):
        return luau_number(re.search(rf"{key} = ([\d_.]+)", wtext)[1])

    weather_types = []
    for m in re.finditer(r'DurationSeconds = (\d+),\s*Mutation = "(\w+)",\s*ChancePerRoll = ([\d.]+),\s*Weight = (\d+)', wtext):
        weather_types.append(dict(duration=int(m[1]), mutation=m[2], chance=float(m[3]), weight=int(m[4])))

    perks = {}
    for m in re.finditer(r'Id = "(\w+)".*?Cost = (\d+), MaxLevel = (\d+), PerLevel = ([\d.]+)', (CFG / "PerkConfig.luau").read_text()):
        perks[m[1]] = dict(cost=int(m[2]), max=int(m[3]), per=float(m[4]))

    qtext = (CFG / "QuestConfig.luau").read_text()
    quests = []
    for m in re.finditer(r'table\.freeze\(\{\s*Id = "(\w+)",(.*?)\}\)', qtext, re.S):
        body = m[2]
        quests.append(dict(
            id=m[1], stat=re.search(r'Stat = "(\w+)"', body)[1], goal=luau_number(re.search(r"Goal = ([\d_]+)", body)[1]),
            reward=luau_number(re.search(r"Reward = ([\d_]+)", body)[1]), scale="ScaleGoal = true" in body,
        ))

    rtext = (CFG / "RewardConfig.luau").read_text()
    daily = []
    block = rtext[rtext.index("DailyRewards = table.freeze({"):rtext.index(":: { DailyReward }")]
    for line in block.splitlines()[1:]:
        if "table.freeze({" in line:
            coins = re.search(r"Coins = ([\d_]+)", line)
            seeds_m = re.search(r"Seeds = table\.freeze\(\{([^}]*)\}\)", line)
            daily.append(dict(coins=luau_number(coins[1]) if coins else 0, seeds={k: int(v) for k, v in _pairs(seeds_m[1]).items()} if seeds_m else {}))

    achievements = []
    for m in re.finditer(r'Id = "(\w+)".*?Stat = "(\w+)",\s*Goal = ([\d_]+),\s*Reward = ([\d_]+)', (CFG / "AchievementConfig.luau").read_text()):
        achievements.append(dict(id=m[1], stat=m[2], goal=luau_number(m[3]), reward=luau_number(m[4])))

    seasons = {}
    for m in re.finditer(r'Id = "(\w+)",\s*DisplayName = "[^"]*",\s*SeedId = "(\w+)",\s*BoostMutation = "(\w+)",\s*BoostMultiplier = ([\d.]+)', (CFG / "SeasonConfig.luau").read_text()):
        seasons[m[1]] = dict(seed=m[2], mutation=m[3], boost=float(m[4]))

    codes = []
    for m in re.finditer(r"^\t(\w+) = \{(.*?)Expires = (\d+) \}", (ROOT / "src" / "server" / "Config" / "CodeConfig.luau").read_text(), re.M):
        coins = re.search(r"Coins = ([\d_]+)", m[2])
        seeds_m = re.search(r"Seeds = \{([^}]*)\}", m[2])
        codes.append(dict(id=m[1], coins=luau_number(coins[1]) if coins else 0, seeds={k: int(v) for k, v in _pairs(seeds_m[1]).items()} if seeds_m else {}))

    offline_cap = 1
    for part in re.search(r"OfflineCapSeconds = ([\d_ *]+)", game)[1].split("*"):
        offline_cap *= int(luau_number(part.strip()))

    return dict(
        seeds=seeds, rar=rar, upgrades=upgrades, cfg=cfg, seasonal_seeds=seasonal_seeds, mutations=mutations,
        weather=dict(clear_min=int(w("ClearSecondsMin")), clear_max=int(w("ClearSecondsMax")), roll=int(w("RollIntervalSeconds")),
                     starlit=w("StarlitChancePerRoll"), festival=w("FestivalMutationMultiplier"), types=weather_types),
        day_length=g("DayLengthSeconds"), race_reward=g("RaceRewardCoins"), graft_inputs=int(g("GraftInputCount")),
        graft_weights=table("GraftWeights"), like_reward=g("LikeRewardCoins"), like_cap=int(g("LikeRewardsPerDay")),
        special_weights=table("MerchantSpecialWeights"), offline_cap=offline_cap, perks=perks, quests=quests,
        quests_per_day=int(luau_number(re.search(r"QuestsPerDay = (\d+)", qtext)[1])), daily=daily,
        index_bonus=luau_number(re.search(r"IndexBonusMultiplier = ([\d.]+)", rtext)[1]), achievements=achievements,
        seasons=seasons, codes=codes,
    )


def apply_overrides(X, pairs):
    """Copy of the loaded config with dotted-path values replaced, to test a proposed change without editing src/.
    Paths index the dict load_ext() returns, e.g. weather.starlit, mutations.Starlit, index_bonus, cfg.restock,
    special_weights.Mythic, seasons.Sunburst.boost, perks.Haggler.per."""
    import copy

    X = copy.deepcopy(X)
    for path, value in pairs:
        node = X
        keys = path.split(".")
        for key in keys[:-1]:
            node = node[key]
        if keys[-1] not in node:
            sys.exit(f"unknown override path '{path}'")
        node[keys[-1]] = type(node[keys[-1]])(value)
    return X


def simulate_ext(hours, seed_value, X, feats=(), opts=None):
    """One run. With no features this reproduces simulate() exactly (see --verify)."""
    o = dict(DEFAULT_OPTS)
    o.update(opts or {})
    F = frozenset(feats)
    if o["set"]:
        X = apply_overrides(X, o["set"])
    seeds, rar, upgrades, cfg = X["seeds"], X["rar"], X["upgrades"], X["cfg"]
    rng = random.Random(seed_value)  # shop stock only: the same stream the baseline engine uses
    rng_x = random.Random(seed_value * 7919 + 17)  # everything else
    all_seeds = list(seeds)
    season = None
    if "season" in F:
        season = X["seasons"][o["season"]]
        all_seeds.append(X["seasonal_seeds"][season["seed"]])
    by_id = {s["id"]: s for s in all_seeds}
    mutmult = X["mutations"]
    sellf = cfg["sell"]
    step = cfg["rb_step"]

    perk_cfg = X["perks"]
    perks = dict(o["start_perks"] or {})
    order = o["perk_order"]
    if order is None:
        order = DEFAULT_PERK_ORDER if "perks" in F else BASELINE_PERK_ORDER
    order = list(order)
    tokens = 0

    def pv(perk_id):
        return perks.get(perk_id, 0) * perk_cfg[perk_id]["per"]

    rebirths = o["start_rebirths"]
    coins = cfg["start"] + pv("RichStart")
    owned_seeds = {"Puffbud": 2}
    soil = {}  # tile -> [seed_id, ready_at, mutation or None]
    pedestals = []  # (income, sell base, seed_id, mutation or "") sorted best first
    ped_sum = ped_mut = ped_star = 0
    inc_mut = inc_star = 0.0  # pedestal coins earned by mutated / Starlit Sprouts
    bag = []  # spare plain Sprouts held back for a graft
    levels = dict(Soil=0, Pedestals=0, Growth=0, Sprite=0)
    stock, bought, next_restock = {}, {}, 0
    special_id = None
    first_owned, rebirth_times = {}, []
    first_rarity = {}  # rarity -> first time a Sprout of it was harvested (owned)
    busy_until = 0
    src = [0.0] * len(SOURCES)
    snap_1h = snap_rb1 = None
    st = Counter()  # lifetime stats (achievements)
    dstat = Counter()  # today's stats (quests)
    index = set()
    ach_done = set()
    mut_harvest = Counter()
    bought_r0 = Counter()  # seeds bought before the first rebirth of this run, by seed id
    graft_log = dict(n=0, sell3=0.0, ev_sell=0.0, ev_ped=0.0, ev_idx=0.0, ev_bonus=0.0, no_bonus_wins=0, considered=0)
    quests, q_claimed, rerolled = [], set(), True
    quests_done = 0
    day_start, day_earn0, raced, likes_today = 0, 0.0, True, 0
    codes_done = "codes" not in F
    session = int(o["session_min"] * 60)
    dailies = bool(F & {"daily", "quests", "race", "likes", "offline"})
    n_likes = o["likes_per_day"] if "likes" in F else 0
    like_times = {int(session * (k + 1) / (n_likes + 1)) for k in range(n_likes)}
    do_weather = "weather" in F
    wx = X["weather"]
    w_cur, w_ends = None, 0
    night_phase = rng_x.uniform(0, X["day_length"])
    fest = wx["festival"] if "festival" in F else 1
    graft_total = sum(X["graft_weights"].values())
    graft_probs = [(m, wgt / graft_total) for m, wgt in X["graft_weights"].items()]
    unlikely = {"Race3"}  # one race a day
    if "race" not in F:
        unlikely.add("Race1")
    if "graft" not in F:
        unlikely.add("Graft1")
    if not do_weather:
        unlikely.add("Mutation1")
    track = bool(F & {"quests", "achievements", "graft"})
    travel = o["travel"]
    T = int(hours * 3600)

    def mult():
        return 1 + rebirths * step

    def sell_price(sid, mut):
        return math.floor(by_id[sid]["price"] * sellf * (mutmult[mut] if mut else 1) * (1 + pv("Haggler")))

    def discover(sid, mut):
        nonlocal coins
        key = (sid, mut or "")
        if key not in index:
            index.add(key)
            if "index" in F:
                bonus = math.floor(by_id[sid]["price"] * (mutmult[mut] if mut else 1) * X["index_bonus"])
                coins += bonus
                src[INDEX] += bonus

    def quest_progress(entry):
        q, offset = entry
        if q["stat"] == "Earn":
            return sum(src) - day_earn0 - offset, (math.floor(q["goal"] * mult()) if q["scale"] else q["goal"])
        return dstat[q["stat"]] - offset, q["goal"]

    def quest_offset(q):
        return (sum(src) - day_earn0) if q["stat"] == "Earn" else dstat[q["stat"]]

    def graft_eval(sid):
        """Expected coins from grafting 3 plain `sid` vs selling them: (sell3, ev_sell, ev_ped, ev_idx, ev_bonus)."""
        s = by_id[sid]
        m = mult()
        sell3 = X["graft_inputs"] * sell_price(sid, None)
        cap = 4 + levels["Pedestals"]
        worst = pedestals[-1][0] if len(pedestals) >= cap else 0.0
        inc = ped_sum * m
        cost = cfg["rb_base"] * cfg["rb_growth"] ** rebirths
        horizon = min(o["graft_horizon"], max(0.0, cost - coins) / inc) if inc > 0 else o["graft_horizon"]
        ev_sell = ev_ped = ev_idx = ev_bonus = 0.0
        for mut, p in graft_probs:
            mm = mutmult[mut]
            v_sell = sell_price(sid, mut)
            v_ped = (s["income"] * mm - worst) * m * horizon  # coins it adds on a pedestal until the next rebirth
            ev_sell += p * v_sell
            ev_ped += p * max(0.0, v_ped - v_sell)
            if "index" in F and (sid, mut) not in index:
                ev_idx += p * math.floor(s["price"] * mm * X["index_bonus"])
        for entry in quests:
            q = entry[0]
            if q["stat"] == "Graft" and q["id"] not in q_claimed:
                have, goal = quest_progress(entry)
                if have < goal:
                    ev_bonus += math.floor(q["reward"] * m) / (goal - have)
        if "achievements" in F:
            for a in X["achievements"]:
                if a["stat"] == "Grafts" and a["id"] not in ach_done:
                    ev_bonus += a["reward"] / a["goal"]
        return sell3, ev_sell, ev_ped, ev_idx, ev_bonus

    def settle(inv):
        """Place the best Sprouts, graft spare triples when worth it, return what is left to sell or hold."""
        nonlocal pedestals, ped_sum, ped_mut, ped_star
        cap = 4 + levels["Pedestals"]
        while True:
            old = pedestals
            pool = sorted(old + inv, reverse=True)
            pedestals, extra = pool[:cap], pool[cap:]
            ped_sum = sum(p[0] for p in pedestals)
            ped_mut = sum(p[0] for p in pedestals if p[3])
            ped_star = sum(p[0] for p in pedestals if p[3] == "Starlit")
            if track:
                placed = sum((Counter(pedestals) - Counter(old)).values())
                dstat["Place"] += placed
            if "graft" not in F or len(extra) < X["graft_inputs"]:
                return extra
            plain = Counter(x[2] for x in extra if x[3] == "")
            made = []
            for sid, count in plain.items():
                while count >= X["graft_inputs"]:
                    sell3, ev_sell, ev_ped, ev_idx, ev_bonus = graft_eval(sid)
                    graft_log["considered"] += 1
                    if ev_sell + ev_ped + ev_idx + ev_bonus <= sell3:
                        break
                    count -= X["graft_inputs"]
                    for _ in range(X["graft_inputs"]):
                        extra.remove((by_id[sid]["income"], by_id[sid]["price"], sid, ""))
                    roll = rng_x.random()
                    mut = graft_probs[-1][0]
                    for name, p in graft_probs:
                        roll -= p
                        if roll <= 0:
                            mut = name
                            break
                    mm = mutmult[mut]
                    made.append((by_id[sid]["income"] * mm, by_id[sid]["price"] * mm, sid, mut))
                    discover(sid, mut)
                    st["Grafts"] += 1
                    dstat["Graft"] += 1
                    mut_harvest["graft:" + mut] += 1
                    graft_log["n"] += 1
                    graft_log["sell3"] += sell3
                    graft_log["ev_sell"] += ev_sell
                    graft_log["ev_ped"] += ev_ped
                    graft_log["ev_idx"] += ev_idx
                    graft_log["ev_bonus"] += ev_bonus
                    if ev_sell + ev_ped > sell3:
                        graft_log["no_bonus_wins"] += 1
            if not made:
                return extra
            inv = made + extra

    def sell(items):
        nonlocal coins
        if not items:
            return
        if perks.get("Haggler", 0) == 0 and all(x[3] == "" for x in items):
            total = sum(x[1] for x in items) * sellf  # the baseline formula, bit for bit
        else:
            total = sum(sell_price(x[2], x[3] or None) for x in items)
        coins += total
        src[SELL] += total
        dstat["Sell"] += len(items)

    for t in range(T):
        if t >= next_restock:
            stock = {}
            for i, s in enumerate(seeds):
                r = rar[s["rarity"]]
                if i == 0 or rng.random() < r["chance"]:
                    stock[s["id"]] = rng.randint(r["lo"], r["hi"])
            if season:  # in-season limited seeds are always stocked
                r = rar[by_id[season["seed"]]["rarity"]]
                stock[season["seed"]] = rng_x.randint(r["lo"], r["hi"])
            special_id = None
            if "merchant" in F:
                roll = rng_x.random() * sum(X["special_weights"].values())
                rarity = "Legendary"
                for name, wgt in X["special_weights"].items():
                    roll -= wgt
                    if roll <= 0:
                        rarity = name
                        break
                special_id = rng_x.choice([s["id"] for s in seeds if s["rarity"] == rarity])
                stock[special_id] = 1
            bought = {}
            next_restock = t + cfg["restock"]

        if t == 3600:
            snap_1h = list(src)
        if dailies and t % session == 0:  # a new session = a new UTC day
            day = t // session
            day_start = t
            if "offline" in F and t > 0:
                gain = math.floor(ped_sum * mult() * min(86400 - session, X["offline_cap"]))
                coins += gain
                src[OFFLINE] += gain
                for rec in soil.values():
                    rec[1] = min(rec[1], t)
            if "daily" in F:
                reward = X["daily"][day % len(X["daily"])]
                gain = math.floor(reward["coins"] * mult())
                coins += gain
                src[DAILY] += gain
                for sid, n in reward["seeds"].items():
                    owned_seeds[sid] = owned_seeds.get(sid, 0) + n
            dstat = Counter()
            day_earn0 = sum(src)
            raced = "race" not in F
            likes_today = 0
            if "quests" in F:
                quests = [[q, 0] for q in rng_x.sample(X["quests"], X["quests_per_day"])]
                q_claimed = set()
                rerolled = False

        if do_weather:
            if t >= w_ends:
                if w_cur is None:
                    roll = rng_x.random() * sum(w["weight"] for w in wx["types"])
                    w_cur = wx["types"][0]
                    for w in wx["types"]:
                        roll -= w["weight"]
                        if roll <= 0:
                            w_cur = w
                            break
                    w_ends = t + w_cur["duration"]
                else:
                    w_cur = None
                    w_ends = t + rng_x.randint(wx["clear_min"], wx["clear_max"])
            if t % wx["roll"] == 0 and soil:
                clock = (((t + night_phase) / X["day_length"]) * 24 + 9) % 24
                night = clock < 6 or clock >= 18
                if w_cur or night:
                    lucky = fest * (1 + pv("LuckySky"))
                    for rec in soil.values():
                        if rec[2] is None and rec[1] > t:
                            if w_cur:
                                chance = w_cur["chance"] * lucky
                                if season and season["mutation"] == w_cur["mutation"]:
                                    chance *= season["boost"]
                                if rng_x.random() < chance:
                                    rec[2] = w_cur["mutation"]
                                    continue
                            if night:
                                chance = wx["starlit"] * lucky
                                if season and season["mutation"] == "Starlit":
                                    chance *= season["boost"]
                                if rng_x.random() < chance:
                                    rec[2] = "Starlit"

        gain = ped_sum * mult()
        coins += gain
        src[PED] += gain
        if ped_mut:
            inc_mut += ped_mut * mult()
            inc_star += ped_star * mult()
        if n_likes and (t - day_start) in like_times:
            st["Likes"] += 1
            if likes_today < X["like_cap"]:
                likes_today += 1
                coins += X["like_reward"]
                src[LIKES] += X["like_reward"]
        if "achievements" in F and t % 10 == 0:
            earned = sum(src)
            for a in X["achievements"]:
                if a["id"] not in ach_done:
                    stat = a["stat"]
                    have = len(index) if stat == "IndexCount" else earned if stat == "Earned" else st[stat]
                    if stat != "Rebirths" and have >= a["goal"]:
                        ach_done.add(a["id"])
                        coins += a["reward"]
                        src[ACH] += a["reward"]
        if t < busy_until:
            continue

        if not codes_done and t >= o["code_at"]:
            codes_done = True
            for code in X["codes"]:
                coins += code["coins"]
                src[CODES] += code["coins"]
                for sid, n in code["seeds"].items():
                    owned_seeds[sid] = owned_seeds.get(sid, 0) + n
        if not raced and t - day_start >= o["race_at"]:
            raced = True
            coins += X["race_reward"]
            src[RACE] += X["race_reward"]
            st["Races"] += 1
            dstat["Race"] += 1
            busy_until = t + o["race_secs"] / (1 + pv("Tailwind"))
            continue

        # Harvest ripe plants (the Sprite does it for free; otherwise it costs a moment).
        harvested = [tile for tile, rec in soil.items() if rec[1] <= t]
        if harvested:
            inventory = bag
            bag = []
            for tile in harvested:
                sid, _, mut = soil.pop(tile)
                seed = by_id[sid]
                mm = mutmult[mut] if mut else 1
                inventory.append((seed["income"] * mm, seed["price"] * mm, sid, mut or ""))
                st["Harvests"] += 1
                dstat["Harvest"] += 1
                if mut:
                    st["Mutations"] += 1
                    dstat["Mutation"] += 1
                    mut_harvest[mut] += 1
                first_rarity.setdefault(seed["rarity"], t)
                discover(sid, mut)
            # Place best Sprouts, sell the rest.
            extra = settle(inventory)
            if "graft" in F and extra:
                keep = {}
                for sid in {x[2] for x in extra if x[3] == ""}:
                    sell3, ev_sell, ev_ped, ev_idx, ev_bonus = graft_eval(sid)
                    keep[sid] = ev_sell + ev_ped + ev_idx + ev_bonus > sell3
                bag = [x for x in extra if x[3] == "" and keep[x[2]]]
                extra = [x for x in extra if not (x[3] == "" and keep[x[2]])]
            sell(extra)

        # Buy upgrades with quick payback (cost <= 3 min of income or <= 25% of coins).
        income = ped_sum * mult()
        green = int(pv("GreenStart"))
        for name in ("Pedestals", "Soil", "Sprite", "Growth"):
            lvl = levels[name]
            if lvl < len(upgrades[name]):
                if name == "Soil" and 4 + lvl + green >= 12:
                    continue
                cost = upgrades[name][lvl]
                if cost <= coins and (cost <= income * 180 or cost <= coins * 0.25):
                    coins -= cost
                    levels[name] += 1

        if quests:
            if not rerolled and t - day_start >= o["reroll_at"]:
                rerolled = True
                open_q = [e for e in quests if e[0]["id"] not in q_claimed and quest_progress(e)[0] < quest_progress(e)[1]]
                if any(e[0]["id"] in unlikely for e in open_q):
                    current = {e[0]["id"] for e in quests}
                    fresh = rng_x.sample([q for q in X["quests"] if q["id"] not in current], len(open_q))
                    quests = [e for e in quests if e not in open_q] + [[q, quest_offset(q)] for q in fresh]
            for entry in quests:
                q = entry[0]
                if q["id"] not in q_claimed:
                    have, goal = quest_progress(entry)
                    if have >= goal:
                        q_claimed.add(q["id"])
                        quests_done += 1
                        gain = math.floor(q["reward"] * mult())
                        coins += gain
                        src[QUEST] += gain

        trip = False
        rb_cost = cfg["rb_base"] * cfg["rb_growth"] ** rebirths
        # Merchant's Special: spend everything on it if it pays for itself before the next rebirth would land.
        if special_id and bought.get(special_id, 0) < stock[special_id]:
            s = by_id[special_id]
            if s["price"] <= coins:
                cap = 4 + levels["Pedestals"]
                worst = pedestals[-1][0] if len(pedestals) >= cap else 0.0
                gain = (s["income"] - worst) * mult()
                if gain > 0:
                    payback = s["grow"] * (1 - 0.1 * levels["Growth"]) + s["price"] / gain
                    if income <= 0 or payback * o["special_margin"] < (rb_cost - coins) / income:
                        coins -= s["price"]
                        bought[special_id] = bought.get(special_id, 0) + 1
                        owned_seeds[special_id] = owned_seeds.get(special_id, 0) + 1
                        st["SeedsBought"] += 1
                        if not rebirth_times:
                            bought_r0[special_id] += 1
                        trip = True

        # Buy + plant seeds for empty tiles: most expensive affordable in stock.
        empty = [tile for tile in range(min(12, 4 + levels["Soil"] + green)) if tile not in soil]
        for tile in empty:
            choice = None
            if not any(owned_seeds.values()):
                for s in sorted(all_seeds, key=lambda s: -s["price"]):
                    left = stock.get(s["id"], 0) - bought.get(s["id"], 0)
                    if left > 0 and s["price"] <= coins * 0.6 + (0 if pedestals else coins * 0.4):
                        if o["save_for_rebirth"] and income > 0 and s["grow"] + s["price"] / (s["income"] * mult()) > (rb_cost - coins) / income:
                            continue  # would not pay for itself before the rebirth: keep the coins
                        coins -= s["price"]
                        bought[s["id"]] = bought.get(s["id"], 0) + 1
                        owned_seeds[s["id"]] = owned_seeds.get(s["id"], 0) + 1
                        st["SeedsBought"] += 1
                        if not rebirth_times:
                            bought_r0[s["id"]] += 1
                        trip = True
                        break
            for sid in sorted(owned_seeds, key=lambda i: -by_id[i]["price"]):
                if owned_seeds[sid] > 0:
                    choice = sid
                    break
            if choice:
                owned_seeds[choice] -= 1
                grow = by_id[choice]["grow"] * (1 - 0.1 * levels["Growth"])
                soil[tile] = [choice, t + grow, None]
                first_owned.setdefault(choice, t)
                dstat["Plant"] += 1
        if trip:
            busy_until = t + travel / (1 + pv("Tailwind"))
            st["Rings"] += o["rings_per_trip"]
            dstat["Rings"] += o["rings_per_trip"]

        # Rebirth (cash in any Sprouts held for grafting first if that gets us there).
        if bag and coins < rb_cost and coins + sum(sell_price(x[2], None) for x in bag) >= rb_cost:
            sell(bag)
            bag = []
        if coins >= rb_cost:
            rebirth_times.append(t)
            if snap_rb1 is None:
                snap_rb1 = list(src)
            rebirths += 1
            tokens += 1
            while order and tokens >= perk_cfg[order[0]]["cost"]:
                perk_id = order.pop(0)
                if perks.get(perk_id, 0) < perk_cfg[perk_id]["max"]:
                    tokens -= perk_cfg[perk_id]["cost"]
                    perks[perk_id] = perks.get(perk_id, 0) + 1
            coins = cfg["start"] + pv("RichStart")
            owned_seeds = {"Puffbud": 2}
            soil, pedestals, bag = {}, [], []
            ped_sum = ped_mut = ped_star = 0
            levels = dict(Soil=0, Pedestals=0, Growth=0, Sprite=0)
            if o["stop_rebirths"] and len(rebirth_times) >= o["stop_rebirths"]:
                break

    return dict(
        rebirths=rebirth_times, first_planted=first_owned, first_rarity=first_rarity, src=src, snap_1h=snap_1h or list(src),
        snap_rb1=snap_rb1 or list(src),
        mut_harvest=dict(mut_harvest), harvests=st["Harvests"], grafts=graft_log, bought_r0=dict(bought_r0),
        quests_done=quests_done, inc_mut=inc_mut, inc_star=inc_star, achievements=sorted(ach_done), perks=perks, index=len(index),
    )


# ---------------------------------------------------------------------------------------------------
# Harness
# ---------------------------------------------------------------------------------------------------
INF = float("inf")
_X = None


def _job(args):
    global _X
    if _X is None:
        _X = load_ext()
    hours, seed_value, feats, opts = args
    return simulate_ext(hours, seed_value, _X, feats, opts)


def run_many(configs, hours, runs, jobs):
    """configs: list of (feats, opts). Returns one list of run results per config."""
    tasks = [(hours, seed_value, tuple(feats), opts) for feats, opts in configs for seed_value in range(runs)]
    if jobs > 1:
        import multiprocessing

        with multiprocessing.Pool(jobs) as pool:
            flat = pool.map(_job, tasks, chunksize=1)
    else:
        flat = [_job(task) for task in tasks]
    return [flat[i * runs:(i + 1) * runs] for i in range(len(configs))]


def quantile(values, q):
    """Linear-interpolated quantile; runs that never got there count as infinity."""
    v = sorted(values)
    pos = q * (len(v) - 1)
    lo, hi = int(math.floor(pos)), int(math.ceil(pos))
    if v[hi] == INF:
        return INF
    return v[lo] + (v[hi] - v[lo]) * (pos - lo)


def spread(values, scale=60.0):
    """'median (p10-p90)' in minutes."""
    def f(x):
        return ">cap" if x == INF else f"{x / scale:.1f}"
    return f"{f(quantile(values, 0.5)):>6} ({f(quantile(values, 0.1))}-{f(quantile(values, 0.9))})"


def nth_rebirth(results, n):
    return [r["rebirths"][n] if len(r["rebirths"]) > n else INF for r in results]


def first_of(results, rarity):
    return [r["first_rarity"].get(rarity, INF) for r in results]


def parse_features(text):
    feats = []
    for name in (text or "").split(","):
        name = name.strip()
        if name in ("", "none", "baseline"):
            continue
        if name == "full":
            feats.extend(FULL)
        elif name.startswith("-") and name[1:] in FEATURES:
            feats = [f for f in feats if f != name[1:]]
        elif name in FEATURES:
            feats.append(name)
        else:
            sys.exit(f"unknown feature '{name}'. Known: full, {', '.join(FEATURES)}")
    return tuple(dict.fromkeys(feats))


def share_table(results, key="snap_1h"):
    """Mean share of coin income per source, plus the median total."""
    totals = [sum(r[key]) for r in results]
    rows = []
    for i, name in enumerate(SOURCES):
        shares = [r[key][i] / sum(r[key]) for r in results if sum(r[key]) > 0]
        coins = [r[key][i] for r in results]
        rows.append((name, statistics.mean(shares) if shares else 0, statistics.median(coins)))
    return rows, statistics.median(totals)


def print_config(label, results, hours):
    runs = len(results)
    print(f"== {label}  ({runs} runs, cap {hours:g} h; times in minutes: median (p10-p90))")
    for n in range(3):
        v = nth_rebirth(results, n)
        print(f"  rebirth #{n + 1}: {spread(v)}  reached {sum(x != INF for x in v)}/{runs}")
    for rarity in ("Legendary", "Mythic"):
        v = first_of(results, rarity)
        print(f"  first {rarity:9s} Sprout: {spread(v)}  reached {sum(x != INF for x in v)}/{runs}")
    rows, total = share_table(results)
    print(f"  first-hour coin income: median total {total:,.0f}")
    print("    " + "  ".join(f"{name} {share * 100:.1f}%" for name, share, _ in rows if share > 0))
    harvests = sum(r["harvests"] for r in results)
    muts = Counter()
    for r in results:
        muts.update(r["mut_harvest"])
    if muts:
        print("  harvests mutated: " + "  ".join(f"{m} {c / harvests * 100:.1f}%" for m, c in sorted(muts.items()) if not m.startswith("graft:")))
    g = Counter()
    for r in results:
        g.update(r["grafts"])
    if g["considered"]:
        print(f"  grafts: {g['n'] / runs:.1f} per run of {g['considered'] / runs:.1f} triples considered")


def verify(runs=10, hours=3):
    X = load_ext()
    for seed_value in range(runs):
        first, rbs, _ = simulate(hours, seed_value, X["seeds"], X["rar"], X["upgrades"], X["cfg"])
        r = simulate_ext(hours, seed_value, X)
        if rbs != r["rebirths"] or first != r["first_planted"]:
            sys.exit(f"MISMATCH on seed {seed_value}: {rbs} vs {r['rebirths']}")
    print(f"ok: extended engine with no features matches the baseline engine on {runs} seeds x {hours} h")


def _mut_share(results):
    """(share of harvests mutated, share Starlit, share of pedestal coins from mutated Sprouts, from Starlit)."""
    harvests = sum(r["harvests"] for r in results) or 1
    muts = Counter()
    for r in results:
        muts.update({k: v for k, v in r["mut_harvest"].items() if not k.startswith("graft:")})
    ped = sum(r["src"][PED] for r in results) or 1
    return (sum(muts.values()) / harvests, muts.get("Starlit", 0) / harvests,
            sum(r["inc_mut"] for r in results) / ped, sum(r["inc_star"] for r in results) / ped)


def _bought(results, X, rarity):
    ids = {s["id"] for s in X["seeds"] if s["rarity"] == rarity}
    return statistics.median(sum(n for sid, n in r["bought_r0"].items() if sid in ids) for r in results)


def _planted(results, ids):
    return [min((r["first_planted"].get(i, INF) for i in ids)) for r in results]


def _saved(ref, values):
    """Mean minutes saved vs the reference runs (paired by seed) and its standard error."""
    diffs = [(a - b) / 60 for a, b in zip(ref, values) if a != INF and b != INF]
    return statistics.mean(diffs), statistics.stdev(diffs) / math.sqrt(len(diffs))


def report(hours, runs, jobs, opts):
    X = load_ext()
    base = dict(opts)

    def go(named, extra=None, h=hours, n=runs):
        o = dict(base)
        o.update(extra or {})
        out = run_many([(feats, dict(o, **(more or {}))) for _, feats, more in named], h, n, jobs)
        return {name: res for (name, _, _), res in zip(named, out)}

    def without(feature):
        return tuple(x for x in FULL if x != feature)

    print(f"Sky Orchard balance report: {runs} runs per configuration, cap {hours:g} h of play, "
          f"{base['session_min']:g} min session = 1 day, {base['likes_per_day']} likes/day.")
    print("Times are minutes of play since first join: median (p10-p90). '>cap' = not reached within the cap.\n")

    # A. Rebirth pacing ---------------------------------------------------------------------------
    named = [("baseline", (), None)]
    named += [(f"only {f}", (f,), None) for f in FULL]
    named += [("only index+graft", ("index", "graft"), None), ("only offline", ("offline",), None)]
    named += [("FULL", FULL, None)]
    named += [(f"full - {f}", without(f), None) for f in FULL]
    named += [("full + offline", FULL + ("offline",), None)]
    A = go(named)
    print("A. Time to rebirth #1 / #2 / #3")
    print(f"  {'configuration':22s} {'#1':>20s} {'#2':>22s} {'#3':>24s}  1h income")
    base_med = [quantile(nth_rebirth(A["baseline"], n), 0.5) for n in range(3)]
    for name, _, _ in named:
        res = A[name]
        cells = [spread(nth_rebirth(res, n)) for n in range(3)]
        med = [quantile(nth_rebirth(res, n), 0.5) for n in range(3)]
        delta = "" if med[2] == INF else "  vs baseline " + " / ".join(f"{100 * (med[n] / base_med[n] - 1):+.0f}%" for n in range(3))
        print(f"  {name:22s} {cells[0]:>20s} {cells[1]:>22s} {cells[2]:>24s}  {share_table(res)[1]:>9,.0f}{delta}")

    # B. Income shares ----------------------------------------------------------------------------
    print("\nB. Share of gross coin income by source, FULL (mean share across runs; median coins)")
    for key, label in (("snap_rb1", "up to the first rebirth"), ("snap_1h", "first hour of play"), ("src", "whole run")):
        rows, total = share_table(A["FULL"], key)
        print(f"  {label}: median total {total:,.0f}")
        print("    " + "  ".join(f"{name} {share * 100:.1f}% ({coins:,.0f})" for name, share, coins in rows if share > 0))
    rows, total = share_table(A["baseline"], "snap_1h")
    print(f"  baseline first hour: median total {total:,.0f}: " + "  ".join(f"{name} {share * 100:.1f}%" for name, share, _ in rows if share > 0))
    q = [r["quests_done"] for r in A["FULL"]]
    print(f"  FULL: quests claimed per run median {statistics.median(q):.0f}; achievements unlocked median "
          f"{statistics.median(len(r['achievements']) for r in A['FULL']):.0f}; Index entries median {statistics.median(r['index'] for r in A['FULL']):.0f}")

    # C. Degenerate strategies --------------------------------------------------------------------
    print("\nC1. Grafting (the sim grafts a spare plain triple only when its expected value beats selling all three)")
    for name in ("only graft", "only index+graft", "FULL"):
        g = Counter()
        for r in A[name]:
            g.update(r["grafts"])
        n = g["n"]
        line = f"  {name:17s} triples considered {g['considered'] / runs:6.1f}/run, grafted {n / runs:6.1f}/run"
        if n:
            line += (f"; per graft: sell 3 plain = {g['sell3'] / n:,.0f}, graft EV = resale {g['ev_sell'] / n:,.0f} + pedestal {g['ev_ped'] / n:,.0f}"
                     f" + Index {g['ev_idx'] / n:,.0f} + quest/achievement {g['ev_bonus'] / n:,.0f}; {100 * g['no_bonus_wins'] / n:.0f}% would win without one-time bonuses")
        print(line)
    probs = [(m, wgt / sum(X["graft_weights"].values())) for m, wgt in X["graft_weights"].items()]
    ev = sum(p * X["mutations"][m] for m, p in probs)
    print(f"  closed form: graft output is worth {ev:.2f}x one plain Sprout vs {X['graft_inputs']}x for selling the inputs ({ev / X['graft_inputs'] * 100:.0f}% of sell value)")

    print("\nC2. One-time and daily rewards vs the first seed tiers (before the first rebirth)")
    bonus = ("daily", "quests", "race", "likes", "achievements", "codes", "index")
    named = [("baseline", (), None), ("only codes", ("codes",), None), ("only race", ("race",), None),
             ("codes+race", ("codes", "race"), None), ("all bonus sources", bonus, None), ("FULL", FULL, None)]
    C2 = go(named)
    rare_ids = [s["id"] for s in X["seeds"] if s["rarity"] == "Rare"]
    epic_ids = [s["id"] for s in X["seeds"] if s["rarity"] == "Epic"]
    unc_ids = [s["id"] for s in X["seeds"] if s["rarity"] == "Uncommon"]
    print(f"  {'configuration':18s} {'Common bought':>13s} {'Uncommon bought':>15s} {'first Uncommon planted':>24s} {'first Rare planted':>22s} {'first Epic planted':>22s} {'rebirth #1':>20s}")
    for name, _, _ in named:
        res = C2[name]
        print(f"  {name:18s} {_bought(res, X, 'Common'):13.0f} {_bought(res, X, 'Uncommon'):15.0f} {spread(_planted(res, unc_ids)):>24s} "
              f"{spread(_planted(res, rare_ids)):>22s} {spread(_planted(res, epic_ids)):>22s} {spread(nth_rebirth(res, 0)):>20s}")

    print("\nC3. Weather, Bloom Festival and seasonal events")
    print("  (harvests = share of harvested Sprouts that were mutated / Starlit; ped income = share of all pedestal coins they earned)")
    named = [("baseline", (), None), ("weather", ("weather",), None), ("weather+festival", ("weather", "festival"), None)]
    for sid in X["seasons"]:
        named.append((f"weather+{sid}", ("weather", "season"), dict(season=sid)))
    for sid in X["seasons"]:
        named.append((f"weather+festival+{sid}", ("weather", "festival", "season"), dict(season=sid)))
    named += [("FULL", FULL, None)]
    for sid in X["seasons"]:
        named.append((f"FULL+{sid}", FULL + ("season",), dict(season=sid)))
    named += [("FULL+festival", FULL + ("festival",), None)]
    for sid in X["seasons"]:
        named.append((f"FULL+festival+{sid}", FULL + ("festival", "season"), dict(season=sid)))
    C3 = go(named)
    print(f"  {'configuration':32s} {'harvests mut':>12s} {'Starlit':>8s} {'ped income mut':>14s} {'Starlit':>8s} {'#1':>20s} {'#3':>24s}  1h income")
    for name, _, _ in named:
        res = C3[name]
        m, s, im, istar = _mut_share(res)
        print(f"  {name:32s} {m * 100:11.1f}% {s * 100:7.1f}% {im * 100:13.1f}% {istar * 100:7.1f}% {spread(nth_rebirth(res, 0)):>20s} {spread(nth_rebirth(res, 2)):>24s}  {share_table(res)[1]:>10,.0f}")

    print("\nC4. Merchant's Special vs buying policy (greedy = the baseline buyer; saver = skips seeds that cannot pay back before the rebirth)")
    named = []
    for saver in (False, True):
        tag = "saver" if saver else "greedy"
        named += [(f"baseline, {tag}", (), dict(save_for_rebirth=saver)), (f"only merchant, {tag}", ("merchant",), dict(save_for_rebirth=saver)),
                  (f"full - merchant, {tag}", without("merchant"), dict(save_for_rebirth=saver)), (f"FULL, {tag}", FULL, dict(save_for_rebirth=saver))]
    C4 = go(named)
    print(f"  {'configuration':26s} {'#1':>20s} {'#3':>24s} {'first Legendary':>22s} {'first Mythic':>24s}")
    for name, _, _ in named:
        res = C4[name]
        print(f"  {name:26s} {spread(nth_rebirth(res, 0)):>20s} {spread(nth_rebirth(res, 2)):>24s} {spread(first_of(res, 'Legendary')):>22s} {spread(first_of(res, 'Mythic')):>24s}")

    # D. Legendary / Mythic -----------------------------------------------------------------------
    print("\nD. First Legendary / Mythic Sprout harvested")
    named = [("baseline", (), None), ("only merchant", ("merchant",), None), ("full - merchant", without("merchant"), None), ("FULL", FULL, None)]
    print(f"  {'configuration':18s} {'Legendary':>22s} {'reached':>8s} {'Mythic':>24s} {'reached':>8s}  Legendary seeds bought before rebirth #1 (median)")
    for name, _, _ in named:
        res = A[name]
        leg, myth = first_of(res, "Legendary"), first_of(res, "Mythic")
        print(f"  {name:18s} {spread(leg):>22s} {sum(x != INF for x in leg):5d}/{runs} {spread(myth):>24s} {sum(x != INF for x in myth):5d}/{runs}  {_bought(res, X, 'Legendary'):.0f}")

    # E. Perk lab ---------------------------------------------------------------------------------
    lab_feats = ("weather", "merchant", "graft")
    lab_runs = max(runs, 400)
    print(f"\nE. Perk lab: one rebirth cycle from a fresh rebirth with {', '.join(lab_feats)} on; {lab_runs} runs each.")
    print("   Minutes for the cycle (median) and mean minutes saved vs no perks (paired seeds, +/- standard error), per Star Token.")
    for start in (1, 3):
        named = [("none", lab_feats, dict(start_perks={}))]
        for pid, pc in X["perks"].items():
            named.append((f"{pid} L1 ({pc['cost']} tok)", lab_feats, dict(start_perks={pid: 1})))
            named.append((f"{pid} L{pc['max']} ({pc['cost'] * pc['max']} tok)", lab_feats, dict(start_perks={pid: pc["max"]})))
        E = go(named, dict(start_rebirths=start, stop_rebirths=1, perk_order=()), h=12, n=lab_runs)
        ref = nth_rebirth(E["none"], 0)
        cost = X["cfg"]["rb_base"] * X["cfg"]["rb_growth"] ** start
        print(f"  cycle from rebirth {start} (cost {cost:,.0f}, income x{1 + start * X['cfg']['rb_step']:g}); no perks: {spread(ref)}")
        for name, _, more in named[1:]:
            v = nth_rebirth(E[name], 0)
            (pid, lvl), = more["start_perks"].items()
            toks = X["perks"][pid]["cost"] * lvl
            saved, se = _saved(ref, v)
            print(f"    {name:24s} {spread(v):>22s}  saves {saved:+6.2f} +/- {se:.2f} min total, {saved / toks:+6.2f} min/token")

    # F. What-if: proposed config changes ---------------------------------------------------------
    print("\nF. What-if runs for the proposed config changes (overrides via --set; src/ untouched)")
    starlit = (("weather.starlit", 0.004),)
    idx = (("index_bonus", 0.25),)
    fest = (("weather.festival", 1.5),)
    stack = FULL + ("festival", "season")
    named = [
        ("baseline (no new systems)", (), None),
        ("FULL, current config", FULL, None),
        ("FULL, Starlit chance 0.012->0.004", FULL, dict(set=starlit)),
        ("FULL, Index bonus x1->x0.25", FULL, dict(set=idx)),
        ("FULL, both", FULL, dict(set=starlit + idx)),
        ("FULL+HarvestWinds, current", FULL + ("season",), dict(season="HarvestWinds")),
        ("FULL+HarvestWinds, both", FULL + ("season",), dict(season="HarvestWinds", set=starlit + idx)),
        ("FULL+Sunburst, current", FULL + ("season",), dict(season="Sunburst")),
        ("FULL+Sunburst, both", FULL + ("season",), dict(season="Sunburst", set=starlit + idx)),
        ("FULL+festival+Sunburst, current", stack, dict(season="Sunburst")),
        ("FULL+festival+Sunburst, both", stack, dict(season="Sunburst", set=starlit + idx)),
        ("FULL+festival+Sunburst, both+fest x1.5", stack, dict(season="Sunburst", set=starlit + idx + fest)),
        ("only weather, current", ("weather",), None),
        ("only weather, Starlit 0.004", ("weather",), dict(set=starlit)),
    ]
    Fr = go(named)
    print(f"  {'configuration':40s} {'#1':>20s} {'#2':>22s} {'#3':>24s} {'Starlit ped income':>18s}  1h income")
    for name, _, _ in named:
        res = Fr[name]
        print(f"  {name:40s} {spread(nth_rebirth(res, 0)):>20s} {spread(nth_rebirth(res, 1)):>22s} {spread(nth_rebirth(res, 2)):>24s} "
              f"{_mut_share(res)[3] * 100:17.1f}%  {share_table(res)[1]:>10,.0f}")
    lab = dict(start_rebirths=1, stop_rebirths=1, perk_order=())
    hag = go([("none", lab_feats, dict(start_perks={})), ("Haggler L3 at +10%/level", lab_feats, dict(start_perks={"Haggler": 3})),
              ("Haggler L3 at +25%/level", lab_feats, dict(start_perks={"Haggler": 3}, set=(("perks.Haggler.per", 0.25),)))], lab, h=12, n=lab_runs)
    ref = nth_rebirth(hag["none"], 0)
    for name in ("Haggler L3 at +10%/level", "Haggler L3 at +25%/level"):
        saved, se = _saved(ref, nth_rebirth(hag[name], 0))
        print(f"  perk what-if, cycle from rebirth 1: {name}: saves {saved:+.2f} +/- {se:.2f} min")


def main():
    if not any(a.startswith("--") for a in sys.argv[1:]):
        return legacy_main()  # the original report, unchanged
    ap = argparse.ArgumentParser(description="Sky Orchard progression simulator (extended mode)")
    ap.add_argument("--features", default="", help="comma list: full, none, or any of " + ", ".join(FEATURES) + "; '-name' removes one")
    ap.add_argument("--hours", type=float, default=6)
    ap.add_argument("--runs", type=int, default=30)
    ap.add_argument("--jobs", type=int, default=0, help="worker processes (0 = all cores)")
    ap.add_argument("--session-min", type=float, default=DEFAULT_OPTS["session_min"])
    ap.add_argument("--likes", type=int, default=DEFAULT_OPTS["likes_per_day"], help="likes received per day")
    ap.add_argument("--season", default=DEFAULT_OPTS["season"], help="SeasonConfig event id used by the 'season' feature")
    ap.add_argument("--perk-order", default="", help="comma list of perk ids, bought in order")
    ap.add_argument("--set", action="append", default=[], metavar="PATH=VALUE",
                    help="what-if config override, e.g. --set weather.starlit=0.004 --set index_bonus=0.25")
    ap.add_argument("--list", action="store_true", help="list the features")
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--report", action="store_true", help="run the comparison matrix used for tests/BALANCE.md")
    args = ap.parse_args()
    if args.jobs <= 0:
        import os

        args.jobs = os.cpu_count() or 1
    if args.list:
        for name, text in FEATURES.items():
            print(f"  {name:13s} {text}")
        print(f"  full = {', '.join(FULL)}")
        return
    if args.verify:
        return verify()
    opts = dict(session_min=args.session_min, likes_per_day=args.likes, season=args.season)
    if args.set:
        opts["set"] = tuple((item.split("=")[0], float(item.split("=")[1])) for item in args.set)
    if args.perk_order:
        opts["perk_order"] = tuple(args.perk_order.split(","))
    if args.report:
        return report(args.hours, args.runs, args.jobs, opts)
    feats = parse_features(args.features)
    (results,) = run_many([(feats, opts)], args.hours, args.runs, args.jobs)
    print_config(",".join(feats) or "baseline", results, args.hours)


if __name__ == "__main__":
    main()
