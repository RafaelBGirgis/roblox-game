# Caverns: the inside of the golem as wide floors

Rafael, 2026-12-25: inside the golem you are a hero in "that whole 3D space", and the city is seen in "a 3d view of the
city like anno 1800". The caves of KINGDOM.md are a wall of rooms seen from the front; a city cannot spread out on
that. So the six caves become **caverns**: wide floors seen from above, like the decks, with rock around them that is
dug away. HERO.md says who walks there; INNER.md says what lies in the rock. Where this file differs from the "space"
part of HERO.md, this file counts.

Built **beside** the present caves. `GridConfig.Caverns` (false) switches the six cave grids over. With it off nothing
changes and every test passes as before. It is switched on only when rules, drawing, hero and planning all work.

## Running with the switch on

The switch is one line in `Config/GridConfig.luau`: `local CAVERNS = false`. GridConfig is frozen and read when it is
required, so nothing can flip it while the game runs; the tests and previews read that line as `true` instead, without
a change to the file:

- Unit tests (`luau`): a test file with the line `-- CAVERNS: on` among its first ten runs with the switch on
  (`tests/cavern_test.luau`, `python3 tests/run.py cavern`); with `-- CAVERNS: both` it runs twice, the second time as
  "<name> (caverns)". `TOWN_CAVERNS=1 python3 tests/run.py [filter]` runs everything that matches with it on (tests
  that draw caves by hand then fail, as they must).
- Runs and previews with `lune` (`tests/roblox_loader.luau`): `TOWN_CAVERNS=1 lune run tests/preview/...`, or
  `Loader.Caverns(true)` before the first `Loader.Require`.
- In Studio: set the line to `true` in your own working copy. Do not commit that until everything works.

Code asks `GridConfig.Caverns` (the switch), `Grid.Shape(id).Cavern` (this grid) and `Grid.Shape(id).Deck` (seen from
above: decks and caverns).

## The rules' side, as built (`Shared/Grid`, `Config/GridConfig`)

- `GridConfig.Caverns: boolean`. With it on, `GridConfig.Grids[id]` of the six has `Kind = "Cavern"` and the new
  `Columns`/`Rows`; `Heart`, `Start`, `Paths` and `Ways` are the caverns' (the old values stand beside them in the file).
  `GridConfig.Caves[id]` is always the cave as it shows on the body (its `Columns`, `Rows`, `Center`, `Depth`, `Faces`),
  and `Grid.Room(id)` of a cavern is that cave's room: the mouth. `GridConfig.CavernSizes` is there with the switch off too.
- `Grid.Shape(id): { Deck, Cavern, Columns, Rows, Count }` (frozen).
- `Grid.Place(id, cell)` of a cavern: `((column - (Columns + 1) / 2) * Cell, 0, (row - (Rows + 1) / 2) * Cell)`, row 1 at
  -Z. `Grid.CellAt(id, place)` is its inverse (Y is not read). `Grid.Rise` is 0, `Grid.Facing(id, turn)` as on a deck.
- The heart: columns 21..28, rows 19..26 of the Chest, always ".". The new Chest: floor within 6.5 cells of the
  hollow's middle (12 cells across at its widest: the hollow and a ring of two around it; `GridConfig.Start`), and a
  road in column 24 from row 1 to row 18.
- Ways (`GridConfig.Ways`; a way's cell is a road "r", always): mouths Chest (24, 1) to the left shoulder, arms and
  legs (11, 1), Skull (16, 1). The Chest's other doors: (48, 22) to the right shoulder, (1, 22) to the back, (2, 44)
  and (47, 44) to the legs, (24, 44) stairs to the Skull; the Skull's way to the crown is (16, 30). The neighbours and
  the decks' own cells are today's, so the arms still hang on the shoulders: the door in the Chest's right side leads
  to the right shoulder and from there to the right arm, the mouth at the front to the left shoulder and the left arm.
  A door of the Chest straight into an arm would change the decks, which this thread may not.
- Walking: as on a deck people keep to roads, and the heart's hollow counts as one: `Grid.Reach`, `Reached`, `Near`,
  `Path`, `Walkable` all follow. Open floor without a road joins nothing; a building's door must be beside a road or
  the hollow.
- `Grid.Fits`: by the deck's rules on W x D cells with a turn; refused on rock ("Dig a bigger space for that."), road,
  pool, way and heart; `Place = "Deck"` is refused in a cavern, `"Cave"` and `"Any"` fit.
- `Grid.Valid`: only `0 . r w x`, ways "r", heart ".". `Grid.IsDug(cells, cell)` is "not rock" for a cavern's cells.
- `Grid.Secret` gives finds in a cavern's rock as in a cave's.

### Strokes and digging in a cavern (`Grid.CanPaint`, `KingdomSim.Paint`, `Sim/Kingdom/Digging`)

- `Dig`: marks rock, as in a cave (`Grid.CanMark`: any rock of an open cavern). The people dig a marked cell once it
  touches (four neighbours) floor they can walk to: floor, road or pool joined to one of the cavern's ways or to the
  heart (`Grid.IsTrodden(state, id, cell)`). A pocket shut off by filling is out of reach. Marks, toil, pace, events and
  `Digging` are the caves' own; a dug cell is "." (`Grid.Leaves("Dig", id)`).
- `Fill`: "." with no building on it back to "0"; refused on a road ("Clear the road first."), a pool, a way, the heart.
- `Road`: "." to "r"; refused on rock, on a pool ("Lay a floor over the pool first."), in the heart, under a building.
- `Clear`: "r" to "." (the road's wood comes back); and a timber floor off a pool.
- `Floor`: "w" to ".", for `TownConfig.Kingdom.Paint.Floor`; nothing comes back for it.
- `Water` and `Wall` change nothing in a cavern (no reason given).
- Pools: a found place with `InnerConfig.Places[id].Pool` (the hidden spring) holds water: its cells are "w" as they
  are dug, and `Clear` on its floored cells gives the pool back. `Grid.IsFed(state, id, cell)` tells where;
  `Grid.Paints(state, id, cell, tool)` is the character a stroke leaves in that very cell. Grid learns of springs from
  `Shared/Inner` (`Grid.Springs`), so load Inner wherever strokes are judged.
- An old chamber opens whole as "."; nothing is held back under marks or plans, since nothing stands on what opens.
- `Grid.FindRoom(state, id, kind)` in a cavern gives `plot, turn, roads, dig`: the rock to dig first (the way to the
  door, then the building's own ground) and then the cells to paint as road. It knows nothing of springs: lay a floor
  over a pool that shows up in what was dug.
- Requests that ask for floors are not asked in a cavern.

## The grid

- The same six ids: Chest, LeftArm, RightArm, LeftLeg, RightLeg, Skull. With the switch on their `Kind` is `"Cavern"`.
- A cavern is ground seen from above, exactly like a deck: Columns along X, Rows along Z from the front (-Z, row 1)
  to the back. `Grid.Shape(id).Deck` is **true** for a cavern, so everything that works on a deck works on it, and
  `Shape.Cavern` is true as well. Code that must tell them apart asks `Shape.Cavern`.
- Cells: `"0"` rock (only in caverns), `"."` open floor, `"r"` road, `"w"` water (a pool), `"x"` no ground.
  No kingdom wall `"#"` in a cavern.
- Sizes in cells: Chest 48 x 44, arms and legs 22 x 36 each, Skull 32 x 30. Together 6,240 (the caves had 2,976).
- **Bigger on the inside.** A cavern is not drawn on the golem's body. It is drawn only on the inside stage of
  HERO.md, at 6 studs a cell, each cavern at its own place there (`Inside.Frame`). On the body a cave shows only its
  mouth, with light in it. So a cavern's `Center`, `Depth` and `Faces` on the body mean nothing; nobody may use
  `Grid.Place` of a cavern to draw on the body (`Grid.Place` of a cavern gives the place on a flat floor around the
  cavern's own middle, Y = 0, in body units as for a deck, and the stage scales it).
- Sun, Rain and Wind are 0 in a cavern, Quake as today.
- The heart: a hollow of 8 x 8 cells in the middle of the Chest (`GridConfig.Heart`, cavern values beside the old
  ones). Always open, nothing is built in it; the heart stone hangs above it.
- A new golem's Chest: a round cavern about 9 cells across around the heart, and a road from it to the mouth in the
  middle of the front edge, which is the way to the left shoulder. The other five are solid rock with one open
  cell at their mouth.
- Ways: every cavern has a mouth cell on its front edge (row 1) and the same neighbours as today. The Chest also has
  a mouth on each side for the arms, at the back corners for the legs, and stairs at the back for the Skull.

## Digging

- Tools in a cavern: **Dig** (rock to open floor), **Fill** (open floor with nothing on it back to rock: this is how
  a mistake is repaired), **Road**, **Clear** (a road back to floor), **Floor** (a timber floor over a pool cell:
  "w" to ".", removable with Clear, which gives the pool back where a spring feeds it).
- Digging takes time, as today: cells are marked, people dig them one by one, a cell can be dug when it touches open
  floor (four neighbours) that people can walk to. Toil per cell = today's toil x `Inner.Toil`. The pace limits in
  tests/kingdom_bot_test are not changed.
- Second step, not in the first build: **storeys**. A gallery above part of a cavern, its own small grid, reached
  by stairs that are built and removed like a building.

## What lies in the rock (INNER.md)

Unchanged in meaning. Rock kind and layer per cell (`Inner.Rock`), layer by distance from the mouth, places hidden in
the rock with their footprint on the floor, heart shards deep in. An old chamber opens as open floor. `Inner.luau`
reads sizes from `Grid`, so its tests run with the switch on and off.

## Buildings

- A building with `Place = "Cave"` or `"Any"` fits a cavern, by the rules of a deck: free floor under all of it, its
  door beside a road. `Place = "Deck"` does not fit.
- The simulated player of the tests (KingdomMaker, kingdom_bot_test) digs and builds in caverns when the switch is on.

## Drawing (client/City/CavernLand.luau, this thread's)

- Floor: one skin of worn stone, roads like on a deck, pools.
- Rock: not a part per cell. Boulders along the border between rock and open floor, about 4 cells high, round and
  chiselled as in PR 22, flat and dark on top so that the view from above reads "solid rock". Rock kinds colour them.
- No roof in the view from above. For the hero on foot the dark closes over: fog and a dark vault high above.
- Light: the heart, lamps along roads, glow of places. Not the sun.
- Budget: a full Chest within 700 parts on a phone without its buildings.

## The stage and the hero (HERO.md)

- `Inside.Solids` of a cavern: ground as for a deck, plus one unseen box for every run of rock cells along open floor.
- Two views of the same space: **on foot** (an ordinary Roblox camera behind the hero) and **from above** (the
  Anno view: about 55 degrees down, turns, zooms, slides; the planning screens work in it). The hero stands still
  while the view from above is on.

## Who builds what

- Rules (Grid, GridConfig, Digging, Inner, Plans, Layout, Requests, Save, KingdomMaker, tests): this thread.
  Grid and GridConfig belong to the land thread: the cavern kind is added, nothing of the decks is changed.
- CavernLand, Inside, InsideService, InsideController, the hero: this thread.
- Planning screens in a cavern: "Make city planning work well", after the rules are in.
- Rock, places and heart drawn in a cavern: "Flesh out the underground levels", after CavernLand is in.

## The look, as built (`client/City/CavernLand`, `Config/CavernStyle`)

- `CavernLand.Is(id)`, `Draw(b, view, level, memo)` (called by CityRenderer where it draws a grid's land),
  `Sketch(b, cavern, level, memo)` (the same from a made-up `Cavern`, for tests), `Glows` and `Light` (the heart's light and
  a few lamps as PointLights on the land's own parts), `Marks` and `Digging`. Roads are a deck's: `DeckLand.Roads`.
- Space: body units around the middle of the floor, Y = 0 the floor, as `Grid.Place` says. CityRenderer gives a cavern the
  origin of its body part without `Center`.
  CityRenderer draws it on a host with the attribute `Stage` only (`Inside.Carrier(id)` names the part that holds it).
- Rock: `CavernStyle.Margin` cells of it are drawn around the grid. Its shapes are the mesh set `Cavern`, modelled by
  `art/cavern/make.py` (`pip install bpy scipy scikit-image`, then `python3 art/cavern/make.py [sheet.png]` in `town/`).
  Cliffs follow `Carve.Outline`, with piers at outer corners and heaps in inner ones; every piece belongs to a fixed place
  of a lattice, so a stroke of digging changes few. Broad slabs lie over each other on top, slopes fall away at the rim.
  Under them the floor goes on: there is no block of a cell that could come to light. Lines: `City/CavernLines`.
- Ceiling, on foot only (keys that begin with "v"): at each level's height plates seen from below only (`Roof1`, `Roof2`),
  between two levels rock that comes forward (`Crag1`, `Crag2`) along the line of the higher one, dripstones, and glowing
  crystals that take their lights from the lamps' number (heart and six at most). A dark box stands behind all of it.
- `CavernLand.ShowCeilings(on)`: from above, a tint with an edge for each level on the floor of the cavern that is looked at
  (an overlay that does not count among the parts; `CavernStyle.Tint.Most` by quality). Off until the Raise tool calls it.
- Marks: a white line around nooks to be dug, a gold one with an arrow up around ceiling to be raised.
- Before the meshes are there, plain parts stand in (`MeshConfig.Shapes`); `Kit.Dress` puts the meshes in their place.
- `CavernLand.SetView("Foot" | "Above")`: the roof with its dripstones shows only on foot. Until it is called: "Above".
- Roads lie `CavernStyle.RoadTop` cells over the floor, much lower than a deck's `LandStyle.RoadTop`.
- A way's cell on the edge opens a short passage outwards.
- Parts (tests/cavern_parts.luau, level 4 with a deck's roads): a new Chest 297, half dug with streets 564, all dug 479, the
  freely carved city of the pictures with four ceilings 628. tests/cavern_rock.luau: a wall along every line and a roof over
  every nook, no floor buried, no roof too low, the meshes' arrival.
- Pictures: `lune run tests/preview/cavern.luau /tmp/cavern`, then `node tests/preview/cavern.mjs /tmp/cavern <folder>`
  (cavern.html; THREE_DIR and NODE_PATH as for hero.mjs). The city of the pictures is tests/preview/cavern_city.luau.
  `LEVEL=1` to `3` draws a lower level, `BARE=1` what stands in before the meshes are there. `SWEEP=1` looks around from all
  over the floor; with `HOLES=1` for cavern.mjs what shows nothing is magenta.

## Both switches together, as built (`GridConfig.Caverns` and `InsideConfig.Enabled`)

- **On the stage** every cavern has a flat floor of its own under all decks (`InsideConfig.Cavern`): Chest in the middle, an
  arm on each side, the Skull behind it and the legs at the back corners, `Gap` studs of nothing between their rock. `Inside.Solids`
  of a cavern: "Ground", "Rock" (merged unseen walls along open floor, `WallHigh`), "Water", "Building"; `Climbs` is empty.
  A door is the passage behind a way's cell; its `Face` is where one who comes in looks. `Inside.Walkable`, `Spread` (what
  the view from above shows first), `Unstick` (out of rock that was filled in), `Start` with a third result: the heart.
- **On a body** (own, others', the one that sleeps) no cavern, building, person, mark or light of one is drawn. The chest
  has a small shut hollow with one light (`City/ChestMouth`, `LandStyle.ChestMouth`); limbs and skull stay shut. Boarding
  soldiers in the Chest walk in that hollow (`BoardingFxConfig.Recess`), elsewhere unseen in the stone; shots of a
  cavern's buildings leave by `Grid.Mouth(host, id)`.
- **People** (`City/Walks`): roads and open floor of a cavern, never rock; off the road costs more. No stairs in a cavern.
- **Light** (`Inside/InsideLight`, `InsideConfig.Light`): in a cavern (and an old cave) of the stage; a deck has the island's
  sky. Weather, its colours, the request's pin and the golem's far view rest while the player is a hero.
- **View from above**: starts over the open floor, as near as fills the picture (`InsideConfig.Above.Span...`). Rock between
  the camera and open floor, or between it and the hero, is seen through (`Inside/NearWall`), from above only half, so that
  the shape of the cavern stays. On foot the camera's farthest distance follows the ceiling (`InsideConfig.Foot.Under`), and
  the hero has a soft light of its own (`InsideConfig.Light.Lantern`).
- **Planning** opens in a cavern only on the stage (`CityMath.IsThere`); from a golem's body it goes to a deck and says so. The
  camera and pointer work there; the tools, words and marks of the screens for caverns are the planning thread's to do.
- **Where the golem is**: `TownStore.Golem()` (the one that sleeps outside while the player is a hero), `IsHero()`,
  `BodyOf(townId)`; `HostOf` and `MyHost` give the stage.
- Tests: `tests/inside_cavern_test`, `lune run tests/stage_run.luau`, `lune run tests/inside_play.luau`.
