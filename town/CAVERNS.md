# Caverns: the inside of the golem as wide floors

Rafael, 2026-12-25: inside the golem you are a hero in "that whole 3D space", and the city is seen in "a 3d view of the
city like anno 1800". The caves of KINGDOM.md are a wall of rooms seen from the front; a city cannot spread out on
that. So the six caves become **caverns**: wide floors seen from above, like the decks, with rock around them that is
dug away. HERO.md says who walks there; INNER.md says what lies in the rock. Where this file differs from the "space"
part of HERO.md, this file counts.

Built **beside** the present caves. `GridConfig.Caverns` (false) switches the six cave grids over. With it off nothing
changes and every test passes as before. It is switched on only when rules, drawing, hero and planning all work.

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
