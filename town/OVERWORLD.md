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

# Fleshing out the regions

Rafael, 2026-12-25: "use multiple agents for each area to flesh out the overworld and each section". Two agents for each region, side by
side in one working tree. Every file has one owner:

| Who | Files |
| --- | --- |
| Landscape of region R | `server/World/Regions/R`, its files in `server/World/Places`, `client/Life/R` |
| Things to do in region R | `shared/Config/Deeds/R`, `server/World/Deeds/R`, `client/Deeds/R` |
| Deeds framework | `shared/DeedRules`, `shared/Config/DeedConfig`, `shared/Config/RuneConfig`, `DeedService`, `DeedController`, `Ui/DeedView`, `client/RuneMarks` |
| Life framework | `client/Controllers/LifeController`, `shared/Config/LifeConfig`, sounds of regions |
| Lead | everything shared: Kit, Field, Layout, Land, Discoveries, all other configs, tests, joining, git |

R is Home, Fen, Frostcrown, Downs, Rest, Elderwood, RedSteps, Shallows.

Each region should have: its own look and plants, small life, sounds, one landmark seen from afar, things to do and to find, and one clear reason to
go there: Home the start and the mine; Fen rain, herbs, clay; Frostcrown gems and cold; Downs grain, wool, wind; Rest runes; Elderwood wood
and mushrooms; RedSteps coal; Shallows fish. No new big systems (bosses, alliances, currencies). Original ideas only.

Streaming: up to 1,024 studs around a player are loaded, and what is farther is taken out again. At the meadow that is about 3,600 parts of land.

Budgets: 1,600 parts for a region with its places, its deeds' parts (150 at most) included; 60 always loaded; life 40 creatures near a player and 6 parts each.
Life keeps at most 20 hidden models for reuse (`LifeConfig.PoolTotal`), and none of a region that has been out of sight for 20 seconds.

Drawn: `DetailController` leaves out scenery that looks smaller than 1 degree (High), 1.5 (Medium) or 2.2 (Low; phones one step lower), through
`LocalTransparencyModifier`; numbers in `Config/DetailConfig`, rules in `Shared/DetailRules`. Never: solid parts wider than 12 studs, landmarks, waystones,
the folder of the deed going on. Client code that fades scenery itself asks `Ui/ClearView` first (`Holds`, `Rest`). At most 3,000 scenery parts drawn on
High and 1,600 on Low from 60 studs above any place: `tests/detail_run.luau` counts it (2,013 and 1,444 at worst on 2026-12-25).

## Deeds
`Config/Deeds/Types` says what a deed is. `Config/Deeds/R` returns `{ Types.Deed }`, 3 to 5 of them. Rewards: about what 60 to 90 seconds of standing at a
gather place gives of the same good (per minute: TownConfig.Kingdom.Gather), up to twice that for a deed of over two minutes.
`server/World/Deeds/R` returns `{ [deedId] = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice) }`: builds what stands there, for everybody, always the same.
Parts that the client's side shall move need names; each deed's folder is `workspace.Island.Deeds.<deedId>`.
`client/Deeds/R` returns
`{ Carries = { [name] = function(): Model }, Shows = { [deedId] = function(folder: Folder, step: number, share: number, done: boolean) } }`:
what the player who does the deed sees change, only on their screen. `step` is 0 when nothing is going on, `share` 0..1 of that step. Called about five times
a second while a deed goes on, once when it ends. Parts may be missing, because far ones are not loaded: `FindFirstChild`, never `WaitForChild`.
A carried model is at most 8 parts, anchored false, massless, its PrimaryPart in its middle, sized for a golem of scale 1 (5 studs tall); the framework holds and scales it.
Deeds start by coming near, so two starts are never closer than 90 studs, nor within 60 of a gather place or waystone.
Steps stand on land with a slope under 0.35, and not in `Layout.IsFree`'s special places.

## Life
`client/Life/R` returns `{ Kinds = { Kind }, Sounds = { Sound } }`, types in `Config/LifeConfig`:
`Kind = { Name: string, Most: number, Apart: number, Where: "Ground" | "Water" | "Air", Night: boolean?, Build: () -> Model, Move: (state: State, dt: number, golem: Vector3) -> CFrame }`.
`State = { Home: Vector3, At: CFrame, Clock: number, Seed: number, Memory: { [string]: any } }`. The framework picks the homes near the player, builds and removes
the models, calls `Move` for each frame it is drawn and puts the model there. Small life takes notice of the golem: it hides, follows, scatters.
`Sound = { Key: string, Volume: number, Speed: number, Night: boolean?, Every: { number }? }`: Key is a key of `SoundConfig` or of LifeConfig.Sounds; without `Every` it is a loop.
