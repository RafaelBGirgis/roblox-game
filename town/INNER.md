# Inside the golem

Rafael (2026-12-25): "i want to expand the world in the golem more in depth." Read as: more to find and to do in the caves,
more layers, and a reason to dig into every part of the body; not only more cells. Where this file and KINGDOM.md differ
about what the rock holds, this file wins. Grid sizes, digging over time, floors and the building rules stay as they are.

Picture of one golem's inside, drawn from the rules: `lune run tests/preview/inner_map.luau [townId] > inner.json`, then
`python3 tests/preview/inner_map.py inner.json out.png [font.ttf]`.

## What there is

- **Rock** (`InnerConfig.Rocks`, `Strata`). Every cave cell has a kind of rock. Each body part has its own ground rock and
  seams: chest heartstone, clay, roots; arms flint and ironrib; legs old slate and coal; skull chalk and dreamquartz. A rock
  has a `Toil` (how long it takes to dig) and `Gives` (goods out of a cell dug for the first time; this replaces the flat
  `DigStone`). So where to dig is a choice: soft clay first, or the hard iron.
- **Layers** (`InnerConfig.Layers`). 1 to 3 by the distance from a cave's entrance: the heart in the chest, the way towards
  the chest elsewhere. Deeper is slower and gives more; emberstone lies only in the third.
- **Hidden places** (`InnerConfig.Places`, `Hides`). Rectangles of several cells, laid by the town's number, never in the heart,
  a way or the first cave. Found for good when the first of their cells is dug:
  old chamber (opens whole, a ready room, coins), crystal pocket (gems, lasting cheer), hidden spring (water for ever), fossil
  bed (coins, cheer, a story), ember vein (fiery buildings within 8 cells make a quarter more), glow garden (mushrooms for ever),
  root hall (wood for ever), heart shard (one in the third layer of each cave).
  Rock cells of a place that is not found yet show a hint in the wall once open ground touches them (`Inner.Hints`).
  The single-cell finds of `Grid.Secret` stay as they are.
- **The heart** (`InnerConfig.Heart`). Five levels. A level needs so many shards found (not used up) and goods. Each level:
  digging 8% faster, what makes with the heart 10% more, a little lasting cheer, 4% more golem health, more light in the chest.

Nothing can be lost: filling a place in again keeps it found, and what it yields. Other towns' rock can't be known without
their TownId, which every client has, so nothing here is secret from a cheater; it only decides what one finds in one's own body.

## Contract (`Shared/Inner.luau`, pure; state is `KingdomState.Inner = { Found: {[key]: true}, Heart, Shards }`)

- Rock: `Rock(townId, grid, cell): (RockId?, layer)`, `Layer(grid, cell)`, `Toil(townId, grid, cell)`, `Gives(townId, grid, cell)`,
  `Entrance(grid): (column, row)`, `Caves` (the cave grids in order).
- Places: `Spots(townId, grid): { Spot }` (all, found or not; for drawing rivals too), `SpotAt(townId, grid, cell)`,
  `IsFound(state, spot)`, `PlaceAt(state, grid, cell)` (found only), `Found(state, grid)`, `Hints(state, grid): { [cell]: PlaceId }`.
  `Spot = { Key, Id, Grid, Left, Bottom, Right, Top, Layer, Cells, Text }`.
- Digging: `Unearth(state, grid, cell): Find` when a cell is dug for the first time. `Find = { Goods, Coins, Mood, Spot?, Opens? }`:
  the caller gives the goods and coins, tells `Spot.Text`, and opens the cells in `Opens`.
- Lasting: `Yields(state): { [good]: perMinute }`, `Cheer(state)`, `WorkAt(state, kind, grid, plot): factor`,
  `WarmthAt(state, grid, cell): (factor, Spot?)`, `IsFiery(kind)`, `DigBoost(state)`, `HealthBoost(state)`.
- Heart: `Heart(state)`, `Shards(state)`, `NextHeart(state)`, `CanGrowHeart(state)`, `GrowHeart(state): (boolean, string?)`.
- Saving: `Export(state)`, `Import(state, saved)`; shards are counted again from the places, a heart never exceeds them.

Events (KingdomEvent): `"Found"` (Grid, Id = PlaceId, Amount = the first cell, Cells = all cells of the place, Text) and
`"HeartGrew"` (Amount = level, Text). Remote, client to server: `GrowHeart` (no arguments).

## Who owns what

- This thread: `Shared/Inner.luau`, `Config/InnerConfig.luau`, `tests/inner_test.luau`, `tests/preview/inner_map.*`, this file, and the
  small hooks in `Sim/Kingdom/Digging`, `Economy`, `Life`, `Save`, `KingdomTypes`, `KingdomPatch`, `RemoteConfig`, `TownService`
  (agreed with their owners).
- Drawing: `client/City/InnerLand.luau` (rock colours, boulders, hints, found places, the heart on its chains), called from `CaveLand.Draw`; one
  file per kind of place and one for the hints in `client/City/Inner/` (`InnerTypes` is their contract); `client/City/InnerLife.luau`
  (creatures, called from `CityRenderer.Step`); colours and counts in `Config/InnerStyle`. Pictures: `tests/preview/inner.luau`, `inner.mjs`.
  Test: `lune run tests/inner_life.luau`.
- Screens (digging thread): rock and warmth in the planning tools, the heart's card.

## Not done yet

Stranger things in the third layer; the heart's own screen; golem health from the heart in fights and the Deep.

## The boulders

- Near by, the rock is made of boulders in the shapes `Rock1` to `Rock6` (32 to 38 triangles). `art/rocks/make.py` makes them; run it
  again after a change. Every cave is shared out among them for good, so digging only changes the boulders at the hole.
- **They have to be imported once**: import `art/rocks/Rock*.obj` in Studio and put the six MeshParts, named `Rock1` to `Rock6`, into a folder
  `ReplicatedStorage.Shared.Rocks`. Size 1 x 1 x 1, face towards -Z, no texture, `RenderFidelity` Performance, `CollisionFidelity` Box.
  Until then `Kit.Rock` draws plain blocks in their place.
- Sizes, moss and how far they overlap: `Config/InnerStyle`.
