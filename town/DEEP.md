# The Deep: how it works and how it is joined

The mine under the island, planned in KINGDOM.md. It is joined with the kingdom.

- `Config/DeepConfig` all numbers; `Config/PowerConfig` strength.
- `Sim/DeepMap` makes the ways of a level (new ones every day). `Sim/DeepSim` is all the rules, pure Luau.
- `DeepPlace` where levels are in the world, the shape of `DeepState`, and the packing of mob positions.
- `Services/DeepService` runs it. A level is shared by everybody on it; loot goes in full to each who helped.
- `Controllers/DeepController`, `client/Deep/*` (drawing), `Ui/DeepView`, `World/DeepDoor` (the stair on the meadow).

## How it is joined

- Goods, strength and counts are TownService's: `Deposit`, `GetPower`, `BuyPower`, `CountDeep` (saved in `Totals`: Mined,
  MobsBeaten, Deepest) and `GetDeepest`. BuyPower is only answered in the camp, where the anvil is.
- While `DeepService:IsDeep(player)` the town feels no sun, rain, cold or water, and the golem's size waits. Building, sitting
  and Battle Isle are refused with a message, and going down is refused while fighting or sitting.
- `ProfileService.BeforeClose` brings the golem home and banks the bag before the last save.
- `TownStore.IsFighting` is also true below, so the island's screens hide.
- One price for a power's next step: `Shared/PowerPrice`, used by `DeepSim.PowerCost` and `KingdomSim.PowerCost`.
- The goals FirstDeep, FirstHaul, FirstPower and SecondLevel (KingdomRequestConfig) lead a player down.

## Trying and testing

- `python3 tests/deep_play.py YouAreTheTown-deep.rbxl` builds a place to play it in.
- `python3 tests/run.py deep`: the rules, and simulated players on every level with what they bring home a minute.
- `lune run tests/deep_run.luau`: a whole visit with the real service, controller and drawing.
- `lune run tests/deep_layout.luau`: the screens at eight sizes.
- `lune run tests/preview/deep.luau <folder>`, then `tests/preview/deep.mjs`: part counts and pictures.
