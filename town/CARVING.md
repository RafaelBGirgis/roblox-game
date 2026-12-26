# Carving: digging a cavern freely, and raising its ceiling

Rafael, 2026-12-25: "dont keep the gird for digging"; the ceiling should count when digging, as a second step ("Dig up as
a second step"). Coordinator's reading: drag to dig any shape, rounded natural walls; the grid stays for buildings and
streets; new rooms start low and are raised afterwards; a tall building says how much more room it needs.
Only caverns (`GridConfig.Caverns`). Goes over "Digging" in CAVERNS.md where they differ.

## The rock field

- Beside `Land[id].Cells` a cavern has `Land[id].Rock`: one character for each **nook**, a square of half a cell. A cavern of
  C x R cells has 2C x 2R nooks, counted along X, then the next row, as cells are.
  `"0"` rock, `"1"` to `"4"` open, with the ceiling at that level.
- **`Cells` follows from it.** A cell is open (`"."`, or the road or pool on it) when its four nooks are open, else `"0"`.
  So buildings, streets, reach, plans, people and boarding go on asking `Cells` and know nothing of nooks.
- The wall is not drawn or felt along nooks: `Carve.Outline` gives smooth closed lines round the open nooks. Drawing and
  the hero's unseen walls both use it. The inside of an open cell is never behind the wall line.
- Ceiling levels: `CarveConfig.Ceilings`, heights in cells: 4, 7, 11, 16. A cell's ceiling is the lowest of its nooks.
- The heart's hollow, the start cavern and mouths are level 2 from birth. Everything newly dug is level 1.

## Digging

- A stroke is a brush of `Radius` (0.75, 1.5 or 3 cells) drawn along points. `Carve.Stroke(id, points, radius)` gives its nooks;
  client (ghost) and server (truth) use the same function.
- Tools: **Dig** marks rock nooks. **Raise** marks open nooks to go up by one level. **Fill** puts rock back into open nooks,
  except under and beside buildings and under roads; a marked nook is only unmarked. Undo works as today.
- Marks are nooks in the order they were painted. People dig one that touches open ground they can get to. A nook takes a
  quarter of a cell's toil; raising takes `CarveConfig.RaiseToil[level]` times that. Pace limits of the tests stay.
- Places of INNER.md still count in cells: one is found when any nook of it opens; an old chamber opens whole at level 2.

## Room for buildings

- `Carve.Tall(kind, level)`: the ceiling level a building needs, from the real heights of the models
  (`CarveConfig.Tall`, checked by a test against Config/CityMeshes). Everything a new player can build fits level 1.
- Placing or upgrading without the room is refused with a reason that has the number in it: "The ceiling must be 3 higher
  here. Raise it first." Houses that grow by themselves wait and say so (event "LowRoof": Building, Grid, Plot, Level).
- Nothing standing is ever lost: loading a save raises the ceiling over a building to what it needs.
- `Place = "Any"` and `"Cave"` buildings only, as in CAVERNS.md.

## On the wire

- `KingdomSim.Carve(state, grid, tool, points, radius)`; remote `Carve` (to server): grid, tool, points (at most 48, each a
  Vector2 in cells from the grid's corner, rounded to 1/8), radius index. Validated and rate limited.
- State: `Land[id].Rock`, `Carving: { [GridId]: { number } }?` (marked nooks, in order), `Raising` likewise. Patches send what
  changed, not the whole string. Saves pack `Rock` by run lengths; a save without it gets it from `Cells`, level 2 throughout.

## Who builds what

- Rules (Carve, CarveConfig, Digging, sim, saves, bots) and drawing (CavernLand, Inside.Solids): this thread.
- Brush, Raise button, reasons in the building card, the grid shown on the floor where a building fits: "Make city planning
  work well", against this file.

## The API of `Shared/Carve`, as built

Pure, for server and client. `id` is a cavern (`Carve.Is(id)`). A nook is a number from 1, along X, then the next row. Places `x, y` are
cells from the grid's corner (x right, y to the back; the first cell is 0..1). `rock` is the string of the rock field.

- **Read the rock with `Carve.Rock(id, land)`**, never `land.Rock` alone: it is made from `Cells` where there is none, unpacked where it
  was sent packed, and put right where `Cells` was changed by hand or ahead of the server (the cells win). Free to ask again.
- Nooks: `Shape(id): { Columns, Rows, Count }`, `Nook(id, column, row)`, `At(id, nook): (column, row)`, `IsNook(id, nook)`,
  `Middle(id, nook): (x, y)`, `NookAt(id, x, y): nook?`, `CellOf(id, nook)`, `NooksOf(id, cell): (n, n, n, n)`,
  `CellsOf(id, nooks): { cell }`.
- Strokes: `Stroke(id, points: { Vector2 }, radius): { nook }`, in the order the brush comes to them; `radius` is a **place in
  `CarveConfig.Radius`** (1, 2, 3), here as in the remote and the sim. `Snap(point)` is how a point is rounded. A stroke holds nooks
  of rock and open ones alike; at most `MostPoints` points and `MostLength` cells count.
- Rock: `Start(id)` (a new golem's), `FromCells(id, cells, level?)`, `Cells(id, rock, cells)` (the cells that follow; roads and pools
  stay), `Valid(id, rock)`, `Set(rock, nooks, level)`, `Lift(id, rock, cells, level)` (raised to at least that).
- Ceilings: `LevelAt(rock, nook)`, `CeilingAt(id, rock, cell)` (0 = not open whole), `Lowest(id, rock, cells)`, `Tall(kind, level)`.
  Heights in cells: `CarveConfig.Ceilings[level]`.
- The wall: `Outline(id, rock): { Line }`, `Line = { Points: { Vector2 }, Hole: boolean }` in cells, closed, without the first point again.
  Open ground is on the right hand (y down the page); `Hole` runs round a pillar. A straight wall stands `CarveConfig.Line.Out`
  nooks back from the open nooks, room corners are round, slanting walls straight. No open nook is ever cut, no two lines
  cross. A way's passage out of the grid is part of it (3 cells). Nothing changes far from a change. Do not write into it.
  `Inside(id, rock, x, y)`: on the open side of the wall.
- Room: `TooLow(id, land, kind, level, plot, turn): (reason?, neededLevel)`: the reason that `Grid.Fits`, `KingdomSim.CanBuild`,
  `CanPlan`, `CanMove` and `CanRise` give; nil with enough room or where there is rock. `Grid.Fits` asks for level 1 of the kind.
- Text: `Pack(rock)`, `Unpack(id, text)?`, `PackCells(cells)?`, `UnpackCells(id, text)`, `Write(nooks, first?)`, `Read(id, text)`;
  `WayOut(id, cell)`.

## The rules, as built

- `KingdomSim.Carve(state, grid, tool, points, radius): (nooks, reason?)`. Tools `Dig`, `Raise`, `Fill`, `Unmark` and `Undo`, which takes back
  the last stroke of that cavern (points may be empty; the last `CarveConfig.UndoStrokes`, for this visit): marks go, what was dug
  meanwhile is filled where it may be, filled rock is marked again, a ceiling stays raised. `KingdomSim.LowRoof(state, building)`:
  why it has no room for its next level, or nil.
- The older `Paint` tools work on whole cells: Dig and Unmark on their four nooks, Fill as before.
- `state.Carving[id]` and `state.Raising[id]` are nooks in order. `state.Marks[id]` holds the cells of `Carving`, for what knows cells only.
  Both kinds of marks share `CarveConfig.MostMarks`. Within a cavern raising goes before digging. `state.Digging` also has `Nook`, and
  `Raise = true` for a ceiling; `Share` is then of that nook's raising, else of the whole cell.
- What lies in a cell is found when it is open whole. "Painted" tells of whole cells, "Carved" (Grid, Nooks, Id = "Dig", "Raise", "Fill") of
  every nook. "LowRoof" comes once for a house at its level; it waits just below `Rise = 1` and asks ("WantsRise") when the ceiling is up.
- `CarveConfig.Tall` is the lowest ceiling over the model, where its smoke starts and `CarveConfig.Air`. Never less than at a lower level.
- Wire: a whole state has `Rock` packed (`Carve.Rock` reads it). A patch has `Land[id].Carved`, by level the nooks that have it now, and
  `Carving`/`Raising` as text, "+" what is new or "=" all. After `KingdomPatch.Apply` the patch holds the whole land and whole lists, and
  the cells of the marks are in `Marks`. Nobody else hears of marks. Whoever copies `Land[id]` must take `Rock` along.
- Saves: `Land[id].Rock` packed, `Carving` and `Raising` as text. Without a sound `Rock` it is made from `Cells`, at level 2; old `Marks` are read.
  A ceiling too low over a building is raised on loading.
- The hero: `Inside.Solids` gives thin walls along `Carve.Outline`; `Box.Turn` is their turn round Y. `Inside.Walkable` goes through partly
  open cells and names only whole ones.

## The brush, as built

- `Ui/CityCarve` is the pure model of the round brush: it foresees a stroke with `KingdomSim.Carve` on a copy, sends it when the finger
  goes up, and has undo and redo. `CityController` (`Act.freeOn`, `Act.freeSeen`) turns a finger into a place: the top of the rock
  (`WallHigh + Mark.Over`, where the chalk lies), the wall that stands before the floor, or the floor. Raising always aims at the floor.
- `CavernLand.Marks` draws every marked place; with many of them all lines get coarser, none is left out.
- `Ceiling` comes into the tool row at `CityUiConfig.RaiseFrom` people, or by the key "Raise the ceiling" on a building that needs it.
- Pictures with the real screens: `sh tests/preview/cavernview.sh /tmp/cavern`. Tests: `ui_carve`, `inside_play`.
