# The overworld

Rafael, 2026-12-24: "i want the overworld to be a lot bigger", "i want to have hills and things like that. i want it to look more
organic", "take inspiration from age of empires two for the hills" (clear high and low ground, gentle slopes between; the idea, not the art).
He chose Roblox's smooth Terrain for the ground. Everything that stands on it is made of Parts in code.

About 4,300 by 3,900 studs, eight regions, 18 times the land of the first island. Golems are 21 to 73 studs tall (scale 4 to 14)
and run 58 to 108 studs a second, so something worth seeing comes every 10 seconds or so.

- `Config/RegionConfig`: regions, coast, peaks, rivers, roads. `Config/WorldConfig`: gather places, clouds, lake, mountain.
  `Config/DiscoveryConfig`: places to find, each with the region that builds it. Positions are on the ground; the land is flattened there.
- `Shared/World/Land` (pure): `HeightAt(x, z)`, `SlopeAt`, `GroundAt`, `RegionAt`, `RoadAt` (studs to a road's edge), `WaterAt`, `IsInside`.
  `Shared/World/Weather` (pure): clouds, rain, cold, wind. Same numbers on server, clients and in tests.
- `World/Ground` writes Terrain: what is near the meadow in Init, the rest over the first seconds.
- `World/Field`: where things can stand: `At`, `Frame`, `IsFree`, `Scatter(region, dice, rules, place)`, `AlongRoads`, `Landmark`.
- `World/Regions/<Id>`: `Build(folder, dice)` for what is all over the region, `Discoveries = { [id] = builder(folder, base, dice, lights) }`.
- `World/Gather/<Good>`: `(folder, at, dice)`, what stands at a gather place of that good. The floor shows its radius.
- The water of sea, rivers and lakes is all at Y -6; golems wade and swim.
- `WorldService`: `RainAt`, `SunAt`, `ColdAt`, `WindAt`, `GatheringAt`, `RegionAt`, `DiscoveryAt`, `WaterSurfaceAt`.

Looks: bright, toy-like, warm, rounded. Tiny people an inch high lived here, so their things are ankle high to a golem; other giants'
things are golem-sized. Small things don't collide. Nothing solid narrower than a golem's way through: at scale 14 a body is 28 studs
wide and steps over 14.

Budgets: 1,300 parts for a region with its places, 12,000 in all; at most 60 parts in things that are always loaded (`Field.Landmark`).

Pictures without Studio: `tests/preview/world_view.luau` and `.mjs` (see their first lines), the map: `world_map.luau` and `.py`.
