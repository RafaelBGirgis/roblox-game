# The way through the game

Rafael, 2026-12-25: "i want it to be unlocked and progression". A new golem has its chest to dig, one shoulder to build
on and the Waking Meadow. Everything else opens one after the other, by the most people that ever lived on it. What has
opened never shuts again. Digging is never locked: Rafael could not find the caves when they opened later.

| People | Opens |
| --- | --- |
| 0 | Chest, left shoulder, Waking Meadow |
| 12 | Weeping Fen |
| 18 | The Deep (its levels and barred shafts are their own way down, DEEP.md) |
| 24 | Trips: the Wayfarers' Hall |
| 30 | Right shoulder |
| 33 | Trade: caravans from the Market to the little kingdoms (TRADE.md) |
| 36 | Battle Isle |
| 40 | Your shape: rock packed onto the golem |
| 45 | Left arm |
| 52, 62 | Frostcrown, Windy Downs |
| 70 | Right arm |
| 80 | Giants' Rest |
| 100 | Back |
| 110 | Soldiers: armory and barracks |
| 120 | Skull |
| 135 | Elderwood |
| 150 | Crown |
| 170 | Red Steps |
| 200 | Castle: the Keep |
| 220, 250, 280 | Left leg, Coral Shallows, right leg |

- `Config/UnlockConfig` has the steps, `Config/GridConfig` the districts of the body; `Shared/Unlocks` makes one list of both.
- **A new step**: one row in UnlockConfig, then `Unlocks.IsOpen(state, id)` on the server and before its key is shown.
  `UnlockService:Refusal(player, id)` says why not, in words. Never leave a row for something that isn't in the game.
- **On screen**: the thin line at the foot of the crest with the people (top left), the page "Path" of the kingdom sheet, a moment when something opens
  (`HudController.Opened`). A `Quiet` step makes no moment, because something else already does.
- **Asked for once**: what opens is also asked for by a request, one at a time (`KingdomRequestConfig`): the first party in the mine,
  the first trip, caravan, round on Battle Isle and rock on the golem, then soldiers, the Keep and the endless depths. "Show me"
  leads to the right sheet (`CityWords.Goal`). A trip, a caravan and a round are put off after four minutes, like all outings.
- **Shut land**: `UnlockController` draws mist along the border (`Shared/MistLine`, from `Land.RegionAt`) with an unseen wall
  in it, on the player's own machine only. The sea is open, so the line runs along the coast of shut land too. `UnlockService`
  puts back whoever gets further in than `Guard.Slack`. Travel, requests, the map and special moments keep to open regions.
- **Trying things out**: in Studio, tick the attribute `OpenAllPlaces` of Workspace. It opens places, not the body. It does
  nothing in a published game.
- `tests/unlock_test.luau`: the order, a dry way to every region when it opens, requests, the mist and the guard.
