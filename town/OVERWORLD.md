# The overworld

Rafael, 2026-12-24: "i want the overworld to be a lot bigger", "i want to have hills and things like that. i want it to look more
organic", "take inspiration from age of empires two for the hills" (clear high and low ground, gentle slopes between; the idea, not the art).
He chose Roblox's smooth Terrain for the ground. Everything that stands on it is made of Parts in code.

About 4,300 by 3,900 studs, eight regions, 18 times the land of the first island. Golems are 21 to 73 studs tall (scale 4 to 14)
and go slowly, like giants: at full stride 29 to 54 studs a second (`WorldConfig.StrollShare`, half of what they run in fights and in the
Deep). So something worth seeing comes every 20 seconds or so, and the map takes a golem back to wherever it has been.

**Teleports.** `Shared/Destinations` lists where one can travel from the map: every place of `DiscoveryConfig` but the runes, and the sites, which
are the little kingdoms and the stair to the Deep. Each opens by going there once (kept in `state.Discoveries`) and glows on the map from then on.
`TravelService` decides and finds dry, free ground beside the place in the same region; how close counts as found is `TravelConfig.SiteReach`.
Of these spots it takes the first that is about as high as the place, has room for the golem's arms, and from which the camera behind the golem sees it, clear of trees, rocks and hills (`Shared/ArrivalView`, `tests/arrival_run`).
A new kind of place needs only an entry in Destinations.

**Walking by itself.** The map's Walk key sends the golem to a place or to any spot touched on the map, found or not.
`WalkService` finds the way (`World/WalkRoute`: roads and bridges first, round cliffs, water, walls and other golems, never into
mist that is still shut), because only the server holds everything solid; `WalkController` walks it by telling `HeftController.Steer`
where to go. The player's own hand, a fight or a teleport ends the walk; while the player builds, the golem sits and the walk waits.
Where a new place stands is in `World/WalkTargets`, all numbers in `Config/WalkConfig`. `tests/walk_ways` walks to every place, so run
it after changing land, roads or anything solid. `Land.FootAt` is where a golem sets its feet: ground, bridge, or a ramp of the giants'
stair (`RegionConfig.Stair`), whose ramps are tagged `Stair` and keep the land below them.

- `Config/RegionConfig`: regions, coast, peaks, rivers, roads. `Config/WorldConfig`: gather places, clouds, lake, mountain.
  `Config/DiscoveryConfig`: places to find, each with the region that builds it. Positions are on the ground; the land is flattened there.
- `Shared/World/Land` (pure): `HeightAt(x, z)`, `StandAt(x, z)` (where feet go: the Terrain shows `HeightAt` up to 2 studs higher, see `WorldConfig.TerrainLift`; for what client code stands on the ground), `SlopeAt`, `GroundAt`, `RegionAt`, `RoadAt` (studs to a road's edge), `WaterAt`, `IsInside`, `WayAt` (see the end).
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

Budgets: 16,000 parts in all (only what is near is sent to a player); 1,800 parts for a region with its places, its deeds' parts (150 at most) included; 60 always loaded; life 40 creatures near a player and 6 parts each.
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

# Finishing it

Rafael, 2026-12-25: "really flesh it out. i want it all finished". Third pass, again with one owner for each file:

| Who | Files |
| --- | --- |
| Land of region R | `server/World/Regions/R`, `Places/*` of R, `Gather/*` that only stand in R, `client/Life/R` |
| People of region R | `client/Hamlets/R`, `client/Moments/R`, and fixes in `shared/Config/Deeds/R`, `server/World/Deeds/R`, `client/Deeds/R` |
| Ground | `shared/World/Land` (GroundAt only), `server/World/Ground`, material colours |
| Hamlet framework | `HamletController`, `shared/HamletRules`, the saved deed counts, their effect on gathering |
| Moment framework | `MomentController`, `shared/MomentRules`, double pay in `DeedService` |
| Guide | `Ui/MapView`, `Ui/MapLayout`, `MapController`, `Ui/Icons` for places without a picture |
| Lead | everything else shared |

## Hamlets
`Config/HamletConfig` says where. `client/Hamlets/R` returns
`{ Build = function(stage: number, folder: Folder, base: CFrame, dice: Dice), Lines = { [0] = { string }, { string }, { string }, { string } } }`.
`stage` 0 is a camp with a name sign, 1 a few homes, 2 a village with a square, 3 a small town with something to be proud of that shows from afar (up to 70 studs tall).
It is built anew for each stage, on the client only, at most 150 parts, nothing collides, all anchored. `base` is on the ground, front (-Z) to the waystone;
the ground is nearly level within 38 studs: ask `Land.StandAt` for each house. `Dice` is `{ Range, Pick }` like Kit.Dice. Things named "Spin" turn about their own X axis, "Bob" go up and down, "Light" glow at night: the framework does it.
Lines: 3 to 5 for each stage, at most 70 letters, what the tiny people say to the golem; funny or warm; hints about places and deeds of the region are welcome.
Shared builders for houses, fences, lamps and flags for all hamlets: `client/HamletKit` (hamlet framework); its first version comes within minutes, until then write your own small ones.

## Moments
`client/Moments/R` returns `{ Start = function(folder: Folder, play: (key: string, at: Vector3) -> ()), Step = function(folder: Folder, share: number, clock: number, golem: Vector3), Stop = function(folder: Folder)? }`.
Only runs for players within 900 studs of the region's middle; `Step` each frame, share 0..1 of the moment, fades in and out by itself. At most 60 parts and 4 emitters, no collisions.
Sounds only with keys of SoundConfig or LifeConfig.Sounds, through the `play` that Start is given.

# What connects the areas

- **Roads** (`RegionConfig.Roads`, `Areas/*`, and the lanes from `RealmConfig.Road` to each kingdom's gate) are graded into the finished
  land by `Shared/World/Land` when it loads: at most `RoadSlope` steep between points that a pad holds fast, a little sunk, banked up in wet
  hollows. Wet stretches up to `BridgeMost` get a bridge, wider ones a dam with bridges in it. An area only adds the line; where it needs its own
  height it lays pads, and those win. A road joins another at the height that one has: put the start on it.
- `Land.WayAt(x, z)`: the height wagons and people go at on a road, on bridges their deck. `HeightAt` is the river bed there.
- `Land.Bridges`: both ends of each. `World/Bridges` builds them from `StoneSpan`, `TimberSpan` and `BridgeHead` (art/world/land.py), called by
  `Outcrops.Build` for each region; the bridge of the Waking Meadow is its own. The invisible solid decks and ramps of all are made there too.
- **Ground**: `Land.GroundAt` gives the kind in broad strokes and the cover the Terrain shows; the materials and their colours are `Ground.Looks` in
  `World/Ground`, which `tests/preview/world_view.luau` reads too. Edges are strewn voxel by voxel, so that no border is a line. Roads are
  worn earth, chalk in Giants' Rest, pale dust in the Red Steps. Frost begins before the Frostcrown's village, snow in it.
- **Mood**: `Config/MoodConfig` has the air and a breath of colour for each area, `Shared/World/Mood` mixes them by place, `MoodController` shows
  it softly. It only writes the Atmosphere and an effect of its own (`AreaMood`); time of day stays the server's. Neutral on Battle Isle and in
  the mine, off inside a golem. `tests/mood_test.luau` keeps it bright and without jumps.
- **Battle Isle**: `World/Isle`. What is solid are plain parts (floor, kerb, mounds, `Cover`); models lie over them and may change freely.
