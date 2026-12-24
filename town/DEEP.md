# The Deep: how it works and how to join it

The mine under the island, planned in KINGDOM.md. Everything is in its own files; until it is joined, DeepService only
warns that its remotes are missing.

- `Config/DeepConfig` all numbers; `Config/PowerConfig` strength.
- `Sim/DeepMap` makes the ways of a level (new ones every day). `Sim/DeepSim` is all the rules, pure Luau.
- `DeepPlace` where levels are in the world, the shape of `DeepState`, and the packing of mob positions.
- `Services/DeepService` runs it. A level is shared by everybody on it; loot goes in full to each who helped.
- `DeepStandIn` uses TownService's `Deposit`, `GetPower`, `BuyPower`, `CountDeep` and `GetDeepest` where they exist, and a
  forgetful little town of its own where they don't. Delete it when all five are there.
- `Controllers/DeepController`, `client/Deep/*` (drawing), `Ui/DeepView`, `World/DeepDoor` (the stair on the meadow).

## Joining

1. The remotes in `tests/deep_play.py` (`REMOTES`) go into RemoteConfig. BuyPower belongs to TownService once it has it.
2. Screens of the island hide while `DeepController.IsDeep()`: one line in `TownStore.IsFighting` does it (same file, `PATCHES`).
3. TownService: `CountDeep(player, { Mined, MobsBeaten, Deepest })` adds the first two to `Totals` and keeps the highest
   Deepest; `GetDeepest(player): number`. `GetState(userId).Goods` is what the anvil shows.
4. While `DeepService:IsDeep(player)`: sensors without sun, rain, cold, gathering and water, and no `SetTier`.
5. When a player leaves the game DeepService still deposits the bag, so the last save must come after it.
6. Price of a power's next step: `DeepSim.PowerCost(id, level)`.

## Trying and testing

- `python3 tests/deep_play.py YouAreTheTown-deep.rbxl` builds a place where it can be played before joining.
- `python3 tests/run.py deep`: the rules, and simulated players on every level with what they bring home a minute.
- `lune run tests/deep_run.luau`: a whole visit with the real service, controller and drawing.
- `lune run tests/deep_layout.luau`: the screens at eight sizes.
- `lune run tests/preview/deep.luau <folder>`, then `tests/preview/deep.mjs`: part counts and pictures.
