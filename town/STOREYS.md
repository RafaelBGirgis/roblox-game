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

## The rules as built (branch `storey-rules`)

Where this differs from the lines above, this is what the code does.

**Stairs.** `StoreyConfig.Storeys[id].Stairs`: `From`, the way's cell `Column`, `Row` (a road below and above), the 2 x 2 cells they take
(`Left` to `Right`, `Front` to `Back`) and the `Landing`. In only four cells they have to wind. Upstairs the other three cells are the open stairwell
(`"x"` for good, `Grid.IsWell`), the landing is road and stays (`Grid.IsLanding`).

| Storey | Starts on | Way (column, row) | Cells | Landing |
| --- | --- | --- | --- | --- |
| Chest2 | Chest | 25, 18 | 25-26 x 17-18 | 24 x 17-18, over the road from the mouth |
| Chest3 | Chest2 | 23, 18 | 22-23 x 17-18 | 24 x 17-18 |
| LeftArm2, RightArm2, LeftLeg2, RightLeg2 | the cavern | 12, 1 | 12-13 x 1-2 | 11 x 1-2, over the mouth |
| Skull2 | Skull | 17, 1 | 17-18 x 1-2 | 16 x 1-2, over the mouth |

- **Only the chest's places are open from birth.** In limbs and skull only the mouth's cell is (CAVERNS.md), so there one digs the place first:
  "Dig out the place for the stairs first." More open ground at birth would have moved what INNER.md hides there.
- The ways are in `GridConfig.Ways` with `Stairs = true` (A below, B the storey). Below, the cell is ordinary ground until the storey is open;
  whoever walks the ways must ask `state.Open[way.B]`. `Grid.StairsAt(id, cell)` names the storey whose stairs stand, or will, on a cell.
- Price (`StoreyConfig.Price`): second floors 80 wood, 40 stone, 150 coins; the third 120 wood, 40 planks, 30 bricks, 800 coins.
- `KingdomSim.CanOpenStorey(state, id): (boolean, reason?)`, `KingdomSim.StoreyCost(id): (Goods, coins)`, `KingdomSim.OpenStorey(state, id)`.
  Event `StoreyOpened` (Grid). The stairs can't be taken away again.

**Floor.** `KingdomSim.Paint(state, storey, cells, "Floor")` marks (at most `MostMarks`), `KingdomSim.CanPaint` says why not; the marks are `state.Marks[storey]`.
"Unmark", or "Clear" on a marked cell, takes them back.
- They lay floor before they dig on. The oldest mark that has floor beside it comes first; one that has none yet waits.
- The wood is paid when a cell is laid, not when it is marked. Without wood the floor waits and the digging goes on.
- While they lay, `state.Digging` is `{ Grid = storey, Cell, Share }` without a `Nook`. Laid cells come as `Painted` with `Id = "Floor"`.
- Not over the heart and its hollow, which stays open to the top, nor in a stairwell.
- "Clear" on a road leaves the floor; on a floor it takes it and gives the wood back, never a landing or what others hang on.

**Buildings.** Those of a cavern but not `StoreyConfig.Grounded`: Quarry, CoalPit, OreMine, ClayPit, DripWell, Springs.
`Carve.TooLow(id, land, kind, level, plot, turn, state)` needs the state to know of floors above. `Carve.CanFloor(state, id, cell)`.

**Fights.** Boarders land in the cavern and climb the stairs. A hit on a cavern finds the buildings of its storeys too, and their shields help it.

**Saves and patches.** `state.Land` and `state.Open` always have every storey. One that is not open is neither saved nor sent;
`KingdomPatch.Fill(state)` puts it into a whole state that was received. A storey that a save can't hold up any more (no ceiling, no lower floor, a
cavern of another size) is taken down and paid back. Read with caverns off, a save gets back the price of its stairs, floors and
buildings up there; everything else stays.

## Seeing it

- `Grid.Storeys(id): { GridId }`: the cavern and its storeys from below, for any of them. `Grid.HighOf(id): number` cells over the cavern's floor.
- From above: `CityRenderer.SetFocus("Chest2")` shows that floor bright, all lower ones dimmed, everything higher gone, and the rock cut at
  the storey's own ceiling. On foot every floor is there.
- Drawn as in the pictures (`/mnt/project-files/you-are-the-town/cavern/floors/`): planks, a beam at the edge, posts under the edge and every so many
  cells that keep off roads, buildings and ways below, a railing where there is a drop, stairs with steps.
- On foot: the floor and the stairs carry the hero, the railing stops them, and there is no door to go through: one walks up.

### As built (branch `storey-look`)

- `Shared/StoreyShape` says what a storey is made of: its floor, its open edges, its posts, its stairs. `client/City/StoreyLand` draws just that and
  `Shared/Inside` makes the hero's ground of it, so what is seen and what is felt are the same. Numbers of the look: `Config/StoreyStyle`.
- A Chest2 with floor from wall to wall costs 7, 60, 86, 112 and 117 parts at levels 0 to 4; the one in the pictures, with streets and lamps, 132 at the highest.
- An edge has a beam and a railing where the cell beside it could have a floor (`"Drop"`); where rock takes a part of that cell it has none.
- The stairs wind twice around a post in their four cells, flat for the first and last eighth of a turn. One comes in at the way's half, from the
  landing's side, and steps off at the other half. The hero walks on unseen tilted plates.
- From above: `CityRenderer.SetView("Above")` and `SetFocus(storey)`. One dark see-through pane (`StoreyLand.Shade`) lies right under the floor in focus; nothing
  below it is changed. The rock goes up to the storey's ceiling (`CavernLand.Cut`), only where its face is turned to the camera. From the floor below only the
  first turn of the stairs shows. Pointing (`Pick`) finds the floor in focus alone, also cells without a floor.
- `CityRenderer.Guess(host, storey, cells, "Floor" | "Unmark" | "Clear")` shows a stroke at once. Marked floor is pale planks, the cell being laid grows plank by plank.
- `Inside.GridAt(position, state, now)` tells floors apart by height, `Inside.Level(id)` how high one lies, `Inside.IsStaged(id)` whether a grid is a cavern or
  a storey, `Inside.Headroom(state, id, cell)` the air over a cell. "Plan city" opens on the floor the hero stands on.
- People live on a storey, but nobody is seen on the stairs: they go in at the foot and come out at the landing.

## Who builds what

- Rules, saves, patches, bots, tests: this thread (branch `storey-rules`).
- Drawing and walking: this thread (branch `storey-look`), against the letters and numbers above.
- Floor buttons, the golem cut open, the Floor tool and its reasons: "Make city planning work well".
