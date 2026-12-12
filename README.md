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

## Tests (run inside Studio)
Multiplayer tests use `StudioTestService` and live in `tests/` (they are not part of the Rojo build).
Install the server script into ServerScriptService and the client helper into StarterPlayerScripts, then run
from the command bar:

| Test | Scripts | Command |
|---|---|---|
| Stealing, snares, Gust, bounties (29 checks) | `StealTest.server.luau` + `StealTest.client.luau`, set `JoinShieldSeconds = 0` | `ExecuteMultiplayerTestAsync(2, "StealTest")` |
| Trading, rebirth lockout (18 checks) | `TradeTest.server.luau` + `TestClient.client.luau` | `ExecuteMultiplayerTestAsync(2, "TradeTest")` |
| Full-server load | `LoadTest.server.luau` | `ExecuteMultiplayerTestAsync(8, "LoadTest")` |
| Likes and visitor alerts (8 checks) | `LikeTest.server.luau` + `TestClient.client.luau` | `ExecuteMultiplayerTestAsync(2, "LikeTest")` |
| Purchases, simulated receipts (9 checks) | `ReceiptTest.server.luau` in ServerScriptService | press Play, read `workspace:GetAttribute("ReceiptTest")` |

Run the multiplayer tests on a local place file, not the published place: simulated players would write
junk profiles to the live DataStores. Shared logic also has unit tests: `python3 tests/unit/run.py` (93).

`python3 tests/balance_sim.py [hours] [runs]` simulates progression straight from the Luau configs.

See `GAME_DESIGN.md`, `ROADMAP.md`, and `DEVLOG.md`.
