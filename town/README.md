# You Are the Town

Tiny people settle on your own avatar and build a city on it. Whatever your body does is their weather: stand in the
rain and their barrels fill, run and their windmills spin, land hard and they get an earthquake.

This is the first playable version. Towns are saved; there is no shop or publishing setup yet.

## Play it in Studio

1. `cd town && rojo build -o YouAreTheTown.rbxl`, then open that file in Roblox Studio.
2. Set the avatar type to R15 in Game Settings if Studio asks.
3. Press Play. For two players: Test, Clients and Servers, 2 players.

To see a kingdom with nothing left to build: `rojo build finished.project.json -o YouAreTheTown-finished.rbxl`. It is the
same game, but you start with `KingdomMaker.Finished` and nothing is saved.

Keys: B build, M town book, Q and E change district, 1 to 9 pick a card, R repair, X remove.

## Checks

- `./check.sh`: lint, format, types and all tests at once, including a simulated 45-minute player (about a minute).
- `lune run tests/walkable.luau`: the mountain and the shore can be climbed at every body size. Part of `check.sh`.
- `lune run tests/grid_fit.luau`: the caves and decks of `GridConfig` fit all five golems in every pose. Part of `check.sh`.
- `lune run tests/city_meshes.luau`: the city's models from Blender against `CityConfig`, and what the client makes of them; lists the kinds nobody has modelled yet. Part of `check.sh`.
- `lune run tests/battle_run.luau`: whole rounds on Battle Isle with the real services. Part of `check.sh`.
- `lune run tests/preview/smoke.luau`: the town renderer against a stand-in for Roblox.
- `lune run tests/preview/golem_smoke.luau`: golems in many poses: parts, both sides alike, chest and districts free.
- Pictures of golems: see the first lines of `tests/preview/golem.luau` and `golem.mjs`.

`DESIGN.md` explains how the parts fit together, `UNLOCKS.md` in which order the game opens. Remotes and utilities are shared with Sky Orchard's `src/shared`.
