# Sky Orchard (Roblox)

Grow living creature-fruits on your floating sky island, protect them, and raid your rivals.

## Play it in Studio
1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
2. Install the Rojo Studio plugin (`rojo plugin install`).
3. Run `rojo serve`, open a new Baseplate in Roblox Studio, click **Connect** in the Rojo plugin.
4. Press Play.

Or build a place file: `rojo build -o SkyOrchard.rbxl` and open it.

The world (hub + 8 islands) is built by server scripts at runtime, so an empty Workspace in Edit mode is
expected. Before publishing, set real game pass / product Ids in `src/shared/Config/MonetizationConfig.luau`.

## What's in the game
- **Core loop:** buy seeds at the Seed Stall (rotating stock) → plant → grow → harvest Sprouts → place them on
  pedestals for coins/second (offline earnings capped at 2 h) → sell extras at the Sell Booth.
- **Progression:** island upgrades (soil, pedestals, growth speed, Orchard Sprite auto-harvester), rebirths
  with a permanent income multiplier, 16 seeds across 6 rarities (4 seasonal), Sprout Index collection book.
- **PvP:** glide between islands (updraft pads), steal unshielded Sprouts and carry them home; anyone can tag a
  carrier. Timed island shields.
- **World:** day/night, weather that mutates growing Sprouts (Rainy, Frozen, Golden, Starlit), Comet Showers.
- **Social & retention:** trading, daily login streak, three daily quests, global leaderboard.
- **Platform:** touch-first HUD (verified on phone/tablet), gamepad shortcuts, console safe zone.
- **Backend:** session-locked DataStore profiles, server-authoritative remotes with rate limits and validation,
  analytics funnel + economy events, game passes / dev products with receipt de-duplication.

## Tests
None of these need anyone to click in Studio, publish anything, or touch live data. `C` below is
`~/.claude/skills/roblox-luau-checks/scripts`.

| What | Command | Time |
|---|---|---|
| Everything offline: format, lint, types, Roblox rules, build, unit and simulated-server tests | `python3 $C/check.py` | 1 s |
| Pure game logic (93 checks) | `python3 tests/unit/run.py` | <1 s |
| Saving and purchases on simulated servers with outages, crashes and shutdowns (14) | `python3 $C/simtest.py` | <1 s |
| Boot the real game and fail on any script error | `python3 $C/enginetest.py . boot` | 30 s |
| In-engine tests: stealing (29), trading (18), likes (8), receipts (9) | `python3 $C/enginetest.py` | 4 min |
| Full server of 8 late-game players | `python3 $C/enginetest.py . LoadTest` | 5 min |

The engine tests are listed in `tests/engine.json`. They run in a throwaway local place, so simulated players never
write to the live data stores. Play-tests in Studio on the published place use separate `_Studio` stores.

`python3 tests/balance_sim.py [hours] [runs]` simulates progression straight from the Luau configs.

See `GAME_DESIGN.md`, `ROADMAP.md`, and `DEVLOG.md`.
