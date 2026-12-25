# Storeys: floors above each other in a cavern

Rafael, 2026-12-25: "how am i going to see the multiple levels"; and on 2026-12-24 that players should "build floors and
levels after digging out". Shown as pictures and told to Rafael (not answered yet): floor buttons at the side, the chosen floor bright, the ones
below dimmed, those above hidden; and the golem cut open, where one taps a floor. Only with `GridConfig.Caverns` on.
With the switch off nothing in the game or in a save changes.

## A storey is a grid of its own

- New GridIds: `Chest2`, `Chest3`, `LeftArm2`, `RightArm2`, `LeftLeg2`, `RightLeg2`, `Skull2`. They are in `GridConfig.Grids` only while
  caverns are on: `Kind = "Storey"`, `Over` = the cavern (`"Chest"` for both), `Storey` = 2 or 3, columns, rows, people, weather and
  body part as the cavern's. A column and row of a storey lies exactly over the same column and row of its cavern.
- Cells, as on a deck: `"x"` no floor there, `"."` timber floor, `"r"` road. No water, no walls.
- `StoreyConfig` has all numbers: `High = { [2] = 7, [3] = 12 }` (cells over the cavern's floor), `Needs = { [2] = 3, [3] = 4 }` (ceiling level
  that must be there), price and time of a cell, the stairs' places and price, how far a floor reaches without a post.
- Room under and over: a building under a storey has the height up to it; one on a storey has the height from it up to the next
  storey or the ceiling. `Carve.TooLow` and the reasons count with that: "The floor above is in the way." where a floor
  is what is too low. A floor can't be laid over a building that is too tall for it.

## Building one

1. The stairs: a fixed place in each cavern near its mouth, open from birth, a way (`GridConfig.Ways`) from the lower floor to the same
   spot on the storey. Chest3's stairs start on Chest2. Until the storey is open the place is ordinary ground, and if a building of
   an old save stands there the stairs wait and say so.
2. `KingdomSim.OpenStorey(state, id): (boolean, reason?)`, remote `OpenStorey`: asks for the cavern open, the ceiling high enough over
   the stairs' landing (reason with the number, as for buildings), the storey below open, and the price. It opens `state.Open[id]` with a
   small landing. A storey never opens by the number of people.
3. The tool **Floor** on a storey marks cells; people lay them one at a time in the order marked, at the pace of digging, for Wood. A cell needs
   the ceiling level under it, and a floor cell beside it that can be reached. **Clear** takes an empty floor cell away again and gives its wood back, but
   never one that is somebody's way (`Grid.CanPaint` as it is).
4. The rock may not be filled back under or into a storey's floor, nor lowered; the reason says so.

Everything else goes on asking `Grid`: buildings, plans, streets, reach, people, boarding, battle damage, saves, patches.
Which buildings: those that fit a cavern, except what needs rock, ore or a spring beside it.

## Seeing it

- `Grid.Storeys(id): { GridId }`: the cavern and its storeys from below, for any of them. `Grid.HighOf(id): number` cells over the cavern's floor.
- From above: `CityRenderer.SetFocus("Chest2")` shows that floor bright, all lower ones dimmed, everything higher gone, and the rock cut at
  the storey's own ceiling. On foot every floor is there.
- Drawn as in the pictures (`/mnt/project-files/you-are-the-town/cavern/floors/`): planks, a beam at the edge, posts under the edge and every so many
  cells that keep off roads, buildings and ways below, a railing where there is a drop, stairs with steps.
- On foot: the floor and the stairs carry the hero, the railing stops them, and there is no door to go through: one walks up.

## Who builds what

- Rules, saves, patches, bots, tests: this thread (branch `storey-rules`).
- Drawing and walking: this thread (branch `storey-look`), against the letters and numbers above.
- Floor buttons, the golem cut open, the Floor tool and its reasons: "Make city planning work well".
