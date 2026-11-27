# Sky Orchard balance check: do the newer systems unbalance progression?

Generated from `tests/balance_sim.py` on 2026-11-26. Reproduce everything below with:

```
python3 tests/balance_sim.py --report --hours 8 --runs 40   # ~1.5 min on a multi-core machine
python3 tests/balance_sim.py --verify                       # extended engine with no features == baseline
python3 tests/balance_sim.py 3 20                           # the original baseline report, unchanged
python3 tests/balance_sim.py --features full,-index --runs 40 --set weather.starlit=0.004
```

## Method

The simulator parses the real Luau configs and plays one "sensible" player second by second (buy the
most expensive affordable seed in stock, place the best Sprouts, sell the rest, buy quick-payback
upgrades, rebirth as soon as possible). The baseline engine is untouched; the extended engine reproduces
it exactly when no feature is on (`--verify`) and adds one named feature per system: `weather`,
`festival`, `season`, `merchant`, `daily`, `quests`, `race`, `likes`, `achievements`, `codes`, `index`,
`perks`, `graft`, `offline`. **FULL** = all of them except `festival`, `season` and `offline`.

- 40 random seeds per configuration (400 for the perk lab), 8 h cap. Times are minutes of play since
  first join, **median (p10-p90)**.
- One 60-minute session counts as one UTC day (daily reward, quests, race reward and likes reset).
- "Baseline" is the old simulator: no mutations, no bonus coin sources, Rich Start as the only perk.

## Results

### Time to rebirth

| Configuration | Rebirth #1 | Rebirth #2 | Rebirth #3 | #3 vs baseline |
|---|---|---|---|---|
| Baseline | 43.1 (39.0-52.0) | 89.8 (81.7-100.9) | 142.3 (131.3-153.0) | |
| **FULL** | **23.6 (18.7-32.6)** | **55.0 (46.3-63.2)** | **84.1 (71.3-97.4)** | **-41%** |
| FULL + Harvest Winds (live in November) | 21.1 (15.9-25.7) | 47.3 (40.5-58.9) | 75.7 (63.3-83.7) | -47% |
| FULL + festival + Sunburst (worst stack) | 15.4 (13.3-20.7) | 38.4 (32.4-43.6) | 58.4 (47.6-67.6) | -59% |
| only weather | 33.2 (25.7-39.2) | 67.0 (58.1-76.2) | 102.1 (90.8-117.8) | -28% |
| only index + graft | 37.8 (34.3-42.4) | 80.5 (74.1-87.2) | 132.8 (124.6-142.8) | -7% |
| only codes | 38.0 (32.2-45.0) | 85.3 (75.5-94.9) | 136.9 (126.6-149.3) | -4% |
| only achievements | 40.9 (35.8-49.1) | 87.6 (78.7-96.7) | 138.1 (125.8-147.0) | -3% |
| only graft | 41.4 (37.3-47.6) | 86.9 (78.7-95.7) | 137.5 (127.0-148.2) | -3% |
| only index | 41.2 (37.4-49.0) | 86.9 (79.0-94.1) | 139.4 (127.3-146.6) | -2% |
| only quests / race / daily | 41.7 / 42.7 / 42.9 | 87.9 / 88.9 / 89.0 | 140.2 / 140.2 / 140.2 | -1% |
| only likes (3 a day) | 43.1 (39.0-52.0) | 89.5 (79.8-100.9) | 141.8 (127.4-152.9) | 0% |
| only perks (all six, sensible order) | 43.1 (39.0-52.0) | 89.8 (81.7-100.9) | 143.8 (132.8-153.3) | +1% |
| only merchant | 51.0 (46.6-56.5) | 98.2 (91.4-104.1) | 142.1 (136.6-152.1) | 0% |
| FULL minus weather | 33.5 (29.1-35.9) | 75.3 (68.9-80.7) | 117.1 (109.4-125.1) | -18% |
| FULL minus index | 27.6 (21.4-37.6) | 61.2 (52.1-71.3) | 92.6 (81.1-104.5) | -35% |
| only offline (approximate) | 43.1 (39.0-52.0) | 60.0 (60.0-77.1) | 114.0 (107.1-120.0) | -20% |

Weather mutations are the one system that moves pacing on their own; every other system is worth 0-7%
alone. Removing any single other feature from FULL moves rebirth #3 by 5 minutes or less (inside the
run-to-run spread), except the Index (+8.5 min).

### Where a first-hour player's coins come from (FULL, mean share; median coins)

| Source | Up to first rebirth (median total 284,394) | First hour (median total 1,059,251) |
|---|---|---|
| Pedestal income | 66.7% (191,429) | 73.1% (767,298) |
| Sprout Index bonuses | **25.4% (63,406)** | **21.3% (164,532)** |
| Achievements | 5.2% (15,300) | 4.3% (69,550) |
| Selling | 1.4% (3,585) | 0.9% (8,564) |
| Codes | 0.6% (1,500) | 0.2% (1,500) |
| Quests | 0.4% (1,075) | 0.1% (1,075) |
| Sky Race | 0.3% (750) | 0.1% (750) |
| Daily reward | 0.0% (100) | 0.0% (100) |
| Likes | 0.0% (50) | 0.0% (150) |

Baseline first hour: 193,920 coins, 94.9% pedestals, 5.1% selling. FULL earns 5.5x that in the same hour.
Inside pedestal income, with only weather on, mutated Sprouts earn 72.4% of all pedestal coins and Starlit
alone 44.9%, from 8.6% and 2.4% of harvests (FULL over the whole run: 90.9% and 58.9%).

### Degenerate-strategy checks

- **Starlit dominates.** The roll is per 5 s of growth at night (half of every 10-minute day), so the
  chance scales with grow time: slow, expensive seeds are the ones that get the x10. See above.
- **Sprout Index is a second income stream, not a collection bonus.** Bonus = seed price x mutation
  multiplier, so one Starlit Sunpetal pays 180,000 (3.6x the first rebirth cost). 25% of all coins before
  the first rebirth.
- **Festival + season stack**: multiplicative on the same roll. FULL goes 84.1 -> 70.8 (festival) ->
  58.4 min to rebirth #3 with Sunburst (Starlit x1.5); first-hour income 1.06M -> 2.06M. Sunburst is the
  outlier season (67.7 min alone vs 73.8-76.0 for the other three) because it boosts Starlit.
- **Grafting**: resale alone never wins (output worth 1.94x one plain Sprout vs 3x for selling the
  inputs, 65%). The sim still grafted 280 of 476 spare triples per run with only `graft` on (207 of 389
  in FULL), because a mutated Sprout that replaces the worst pedestal earns more than the three sell
  prices before the next rebirth (97-100% of grafts won on that reason alone; Index and quest bonuses
  added about 1% of the estimated value). Measured effect: rebirth #3 -3% alone, about 3 min in FULL (87.0 without, 84.1 with).
  Working as designed, not degenerate.
- **Merchant's Special** does not trivialise the early game. It halves the wait for a Legendary but a
  greedy buyer reaches rebirth #1 **later** (51.0 vs 43.1 min) because the guaranteed 18-30k seed soaks
  up coins near the 50k rebirth. With a buyer who skips seeds that cannot pay back before the rebirth:
  41.9 vs 41.6 min to #1, 128.9 vs 135.2 to #3 (FULL: 75.8 with, 86.6 without).
- **One-time rewards**: codes put a Rare in the ground at 1.2 min instead of 11.3 and cut rebirth #1 by
  12% (38.0 vs 43.1), but the player still buys 83 Common seeds before rebirth #1 (92 in baseline)
  because better seeds are stock-limited. All bonus sources together: first Epic at 16.6 vs 25.6 min,
  rebirth #1 at 32.8. A head start, not a skipped tier.
- **Quests, daily reward, race, likes** are under 1% of first-hour income combined. Harmless, but also
  irrelevant after about the first ten minutes (race and likes do not scale with rebirths).

### First Legendary / Mythic Sprout harvested

| Configuration | Legendary | Mythic | reached Mythic |
|---|---|---|---|
| Baseline | 85.0 (44.8-183.1) | 277.2 (186.9-407.0) | 38/40 |
| only merchant | 42.9 (35.5-52.7) | 220.9 (144.3-251.4) | 40/40 |
| FULL minus merchant | 55.2 (21.9-119.3) | 181.2 (111.2-331.4) | 39/40 |
| FULL | 26.0 (20.6-45.1) | 132.9 (107.2-202.2) | 40/40 |

### Rebirth perks (minutes saved on one ~32 min rebirth cycle, mean +/- standard error, 400 paired runs)

| Perk | Cycle from rebirth 1: L1 / max | per token (L1 / max) | Cycle from rebirth 3: L1 / max | per token (L1 / max) |
|---|---|---|---|---|
| Rich Start (1 tok, max 5) | +1.33 +/- 0.32 / +2.90 +/- 0.34 | **+1.33** / +0.58 | +1.06 +/- 0.37 / +2.07 +/- 0.37 | **+1.06** / +0.41 |
| Lucky Sky (2 tok, max 3) | +1.29 +/- 0.25 / +2.92 +/- 0.31 | +0.65 / +0.49 | +1.31 +/- 0.28 / +3.73 +/- 0.34 | +0.66 / +0.62 |
| Green Start (2 tok, max 2) | +1.12 +/- 0.29 / +2.49 +/- 0.29 | +0.56 / +0.62 | +0.86 +/- 0.35 / +1.92 +/- 0.33 | +0.43 / +0.48 |
| Tailwind (1 tok, max 3) | +0.05 +/- 0.32 / -0.11 +/- 0.33 | 0 | +0.21 +/- 0.34 / +0.32 +/- 0.36 | 0 |
| Haggler (1 tok, max 3) | -0.01 +/- 0.20 / -0.15 +/- 0.28 | 0 | -0.06 +/- 0.18 / +0.12 +/- 0.28 | 0 |
| Bloom Battery (1 tok, max 3) | 0 | 0 | 0 | 0 |

Best per Star Token: the first level of Rich Start; after that Lucky Sky and Green Start are level with
each other. Worst with a measured value: Haggler, indistinguishable from zero because selling is about 1%
of income (raising it to +25% per level in a what-if still measured -0.22 +/- 0.30 min). Tailwind is also
indistinguishable from zero here, and Bloom Battery is zero by construction: both are movement/defence
perks whose real value (stealing, racing) the sim does not model. No perk is strong: the best saves about
4% of a cycle per token, against +50% income from the rebirth itself. The sim's spend order is Rich Start,
Lucky Sky x3, Green Start x2, Rich Start x4, then the rest.

## Recommended config changes (ranked)

What-if runs used `--set` overrides; nothing under `src/` was edited.

| # | File | Key | Current | Proposed | Reason and measured effect |
|---|---|---|---|---|---|
| 1 | `src/shared/Config/WeatherConfig.luau` | `StarlitChancePerRoll` | `0.012` | `0.004` | Starlit earns 44.9% of pedestal coins from 2.4% of harvests. With the change (FULL): rebirths 27.0 / 61.0 / 97.9 min instead of 23.6 / 55.0 / 84.1; Starlit share of pedestal coins 58.9% -> 23.6%. |
| 2 | `src/shared/Config/RewardConfig.luau` | `IndexBonusMultiplier` | `1` | `0.25` | Index pays 25% of pre-rebirth coins. Alone the change is small (25.5 / 55.7 / 88.7) because Starlit income swamps it; **with #1: 32.5 / 68.6 / 101.4** and first-hour income 1,059,251 -> 543,226 (baseline 193,920). |
| 3 | `src/shared/Config/WeatherConfig.luau` | `FestivalMutationMultiplier` | `2` | `1.5` | Worst stack (festival + Sunburst) is 15.4 / 38.4 / 58.4 today. With #1 and #2: 22.5 / 50.0 / 78.5; adding this: 25.9 / 55.4 / 85.1. A Sunburst festival weekend then reaches rebirth #3 16% sooner than an ordinary day (101.4), against 31% sooner today (58.4 vs 84.1). |

Not recommended as number changes:

- **Haggler** (`PerkConfig`, `PerLevel = 0.10`): no value tested made it matter; it needs a different
  effect, not a bigger number.
- **Merchant's Special**, **GraftWeights**, **achievement rewards**, **quest/daily/race/like rewards**:
  no change needed on pacing grounds. If the daily systems are meant to matter after the first rebirth,
  the race and like rewards would have to scale with the rebirth multiplier (a code change in
  `RaceService`/`LikeService`, not a config value).
- **Promo codes** (`src/server/Config/CodeConfig.luau`): 1,500 coins and a Cloudberry against 50 starting
  coins cut rebirth #1 by 12%. Acceptable for a one-time reward; lower values were not tested.
- **Offline earnings** (`GameConfig.OfflineCapSeconds = 2 * 60 * 60`): in the rough model below, a
  one-hour-a-day player gets rebirth #2 on logging in for day 2 (median exactly 60.0 min). Worth a proper
  look before changing anything.

## What is approximate, and what is missing

Modelled approximately:

- **Days**: one 60-minute session = one UTC day, played on consecutive days. Three likes arrive per day.
- **Quests**: three random quests a day; one reroll 10 minutes in if a quest cannot be done (Race x3 is
  never done; the player flies the race once a day, 45 s, 2 minutes into the session). The real per-user
  seeded pick is replaced by a random one.
- **Wind Rings**: one per hub trip (drives the Rings quest and Wind Rider).
- **Tailwind**: shortens the 20 s hub-trip overhead and the race by its percentage.
- **Grafting**: the value of a grafted Sprout on a pedestal assumes it stays there until the next
  rebirth at current income (capped at 1 h), which overstates it; spare Sprouts are held until there are
  three only while a graft looks worthwhile.
- **Merchant's Special**: bought with all coins when it would pay back before the next rebirth; the
  default buyer is otherwise the baseline's greedy one (the "saver" policy is a separate option).
- **Seasonal event**: the boosted mutation plus the limited seed always in stock. The stall's own
  seasonal-seed stock roll uses a separate random stream.
- **Offline earnings**: 2 h (the cap) of current income at each new session and all plants ripe on
  return; excluded from FULL.
- Grow time is not floored to whole seconds; harvesting is instant with or without the Sprite; the
  120-Sprout bag limit never binds. These are inherited from the baseline engine.

Ignored entirely: stealing, shields, snares and Bloom Battery; trading; comet showers (free Rare-Mythic
seeds); game passes and developer products (2x income, extra pedestals, personal restock); the
achievements tied to those systems (Sky Thief, Cloud Bandit, Comet Catcher, Trader); selling Sprouts off
pedestals to reach a rebirth sooner; other players on the server.

The "sensible player" is one fixed policy. A smarter or lazier player shifts every absolute time; the
comparisons between configurations are the reliable part.
