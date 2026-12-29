# You Are the Town: how the pieces fit

Tiny people settle on the player's own avatar and build a city on it. The avatar is a giant (scale 4 and up) on an
island sized for giants, so buildings are 1 to 3 studs. Whatever the body does is the town's weather.

Rules from `/CLAUDE.md` apply: `--!strict`, server-authoritative, validate every remote, all tuning in
`src/shared/Config`, geometry from Parts in code, no asset IDs except Roblox library sounds, StyLua + Selene clean.
Must be playable with a thumb on a phone (targets at least 44 px) and with a gamepad.

## Contract

`Shared/Types.luau` and `Shared/Config/*` are the contract. Read them all before writing anything.

- **Host**: the model a town lives on. A player's character or an NPC giant. It has the CollectionService tag
  `TownHost` and the attribute `TownId` (UserId, or negative). It contains BaseParts named `UpperTorso` and `Head`.
- **Shared/Body.luau**
  - `Body.Scale(host): number` — studs per body unit (`Head.Size.Y / 1.2` is not reliable; use `host:GetAttribute("BodyScale")`, which BodyService and NpcService set).
  - `Body.DeckOffset(districtId, scale): CFrame` — from the body part's centre to the deck, for welds.
  - `Body.PlotOffset(districtId, plot, scale): CFrame` — from the body part's centre to the plot's ground, facing outwards.
  - `Body.PlotCFrame(host, districtId, plot): CFrame?` — in the world, now.
  - `Body.DeckCFrame(host, districtId): CFrame?`
- **Shared/Sim/TownSim.luau** (pure Luau, no Roblox services; runs in the `luau` CLI)
  - `TownSim.new(townId, name): TownState`
  - `TownSim.Step(state, sensors, dt): { TownEvent }` — mutates state
  - `TownSim.CanBuild(state, kind, district, plot): (boolean, string?)` — the string is a reason to show the player
  - `TownSim.Build(state, kind, district, plot): (boolean, string?)`
  - `TownSim.RepairCost(state, buildingId): number?` (wood), `TownSim.Repair(state, buildingId): (boolean, string?)`
  - `TownSim.Remove(state, buildingId): (boolean, string?)` — gives half the wood back
  - `TownSim.MainCulture(state): CultureId?`
- **Server services** (`Service:Init(services)` / `Service:Start()`, `Priority`)
  - `WorldService` (Priority 10): builds the island. `:RainAt(position): number`, `:SunAt(position): number`,
    `:ColdAt(position): number`, `:GatheringAt(position): ResourceId?`, `:IsNight(): boolean`, `:WaterSurfaceAt(position): number?`.
    Sets `workspace` attributes that clients read: `RainCloudPosition` (Vector3), `IsNight` (boolean), `DayTime` (0..1).
  - `BodyService` (20): scales characters, tags them, sets `TownId`/`BodyScale`, movement speed, sitting, and samples
    `:Sample(player): Sensors` (resets the held impact). `:SetTier(player, tier)`. `:SetSitting(player, sitting)`. `:BodyPosition(host): Vector3?`.
  - `NpcService` (30): builds Old Moss and runs a town for him. `:GetHost(): Model`, `:GetState(): TownState`.
  - `BridgeService` (40): opens a bridge between two hosts standing close and still. `:IsOpen(townId): boolean`, `:Partner(townId): number?`.
  - `TownService` (50): owns every player's `TownState`, steps them, handles the Build/Repair/Remove/Ready remotes, sends states and events.
- **Client controllers** (same pattern)
  - `TownStore` (10): keeps the latest state of every town. `TownStore.Get(townId): TownState?`, `TownStore.Mine(): TownState?`,
    `TownStore.Changed` (Signal: townId, state), `TownStore.Event` (Signal: townId, event), `TownStore.Removed` (Signal: townId),
    `TownStore.HostOf(townId): Model?`, `TownStore.MyHost(): Model?`.
  - `TownRenderer` (20): decks, buildings, damage, flood, lights at night. Client-only parts. `TownRenderer.BuildingModel(townId, buildingId): Model?`,
    `TownRenderer.PreviewModel(kind, scale): Model` (unparented, anchored, for cards and ghosts).
  - `PeopleController` (30): the tiny people.
  - `BuildController` (40): sit-to-build mode. `BuildController.IsOpen(): boolean`, `BuildController.Opened` / `Closed` (Signals), `BuildController.Toggle()`.
  - `HudController` (50): resources, people, mood, request bubble, toasts, buttons.
  - `CameraController` (35): `CameraController.FocusDistrict(districtId?)`; nil gives the camera back.
  - `WeatherController` (60): rain, snow, wind and night on screen, near this player only.
  - `SoundController` (70): `SoundController.Play(name, loudness?, pitch?)`.
  - `JuiceController` (75): how a moment feels, see "Feel".
  - `MarkerController` (55): the arrow and beam to the request's place.

Signals come from `Shared/Util/Signal.luau`. Remotes come from `Shared/Remotes.luau`.

## Looks

Bright, toy-like and warm: rounded mossy decks with little cliffs, crooked roofs, glowing windows at night. Roof colour
follows the town's main culture. Nothing copied from an existing game.

## Feel

Every action answers at once with sound, motion and light, from one place: `JuiceController`, with `Config/JuiceConfig` (what
belongs to which moment) and `Config/SoundConfig` (recordings).

- What the server tells with `TownStore.Event` is played by itself: `JuiceConfig.Events` leads from the event's kind to a moment.
  A new event needs one line there. Do not play a sound for it anywhere else as well.
- Everything else calls `controllers.JuiceController.Play("Unlock")`, `.Play("Mass", { At = cframe, Size = studs })` or
  `.AtCell("Place", grid, cell)`. Guard against nil: tests leave it out.
- `Mass` is for rock packed onto the golem, `Unlock` for anything that opens, `Collect` for goods and coins that come in. When
  the attribute `BodyScale` of the player's body grows, `Grown` plays by itself.
- Steps and landings of all golems nearby are heard from their feet (`Juice/FootSense`), so no animation has to say anything.
- A sound that comes often has several takes (`Or`), a `Rest`, some `Vary` and, where doing it in a row should feel better and
  better, a layer that `Climbs` a scale. Big moments `Duck` the music.
- `Config/SoundTakes` holds what was measured of each recording: `From`, where it is first heard (it starts there, so nothing
  comes late), and `Level`, how loud it is. What is heard is `Level` times the layer's `Volume`, and `tests/juice_test`
  compares those: steps under building, building under unlocking. A new recording needs its line there. `For` on a layer
  fades it out after that many seconds.
- The weight of a golem (`Config/HeftConfig`): `HeftController` stands between the player's stick and the Humanoid, so a golem
  gets going, turns and stops slowly and crouches before a jump, outside fights (attribute `Fighting`). `Juice/Heft` lets every
  golem near the camera sink into its knees, sway, lean and rock, on top of the animation and with the feet left in place; it
  is told of steps and landings by `JuiceController`. While the player looks at their own towns the body holds still. Whoever
  poses joints does it after `Heft.Step`, or before `Heft.Undo` in `GolemController`.
- Shake and push are shares of how far away the camera is (`UiConfig.ShakeShare`, `KickShare`), so they look the same beside
  a house and behind a giant. They stay tiny and go with the player's Shake switch and Roblox's reduced motion. How much flies
  goes by `Settings.Particles()`.
- `Built` and `Rose` are read from the state, not from their events: the event comes up to a step of the town later, when the
  building already stands there.

## Depth (second round)

- **Wonders**: six buildings in `BuildingConfig` with `Culture` and `CulturePoints`. One of each kind per town; can be
  built once the town has that many points of that culture, whatever its main culture is.
- **Residents** (`ResidentConfig`), **discoveries** (`DiscoveryConfig`): see the comments
  there. Both are held in `TownState`, reported as `TownEvent`s, and collected in the town book.
- `Sensors.At`: BodyService fills it from `WorldService:DiscoveryAt(position): string?` (NightOnly places need night).
- **Saving**: `TownSim.Export(state): any` (plain table, versioned, includes Memory) and
  `TownSim.Import(data, townId, name): TownState?` (validates everything, drops what the configs no longer know, nil if
  unusable). `TownSim.Away(state, seconds)` applies an absence and queues the "Away" event for the next step.
  `ProfileService` (Priority 5) follows the kit's service of the same name; TownService starts a town when its save is in.
- `TownSim.CultureProgress(state, kind): number` — 0..1 towards a wonder's culture points, for cards.

## Fighting mode

One game, one town, two ways to play. The island stays peaceful: nobody can be hurt there. The Battle button takes the
giant to Battle Isle, far away in the same server, where giants fight with the towns on their bodies. What you built is
your loadout (`BattleConfig.Weapons`), and where you built it matters, because a hit lands on the district facing it.
Knocks are toy-like: planks, pumpkins and stars, no blood; tiny people tumble, dust themselves off and cheer.

- `Shared/Sim/BattleSim.luau` (pure): `BattleSim.Loadout(state)` (courage, shots, shields and move strengths from a town),
  `BattleSim.HitDistrict(state, localDirection): DistrictId` , `BattleSim.ApplyHit(state, fighter, damage, district, bracing)`,
  and the rest of the arithmetic. BuildingConfig.Fragile counts here too.
- `BattleService` (server, Priority 60): entering and leaving, rounds, moves, shots, knockouts, falls, points, spoils.
  `:IsFighting(townId): boolean`. Everything is decided on the server; clients send a move and an aim only.
- `RivalService` (server, 55): stone giants with towns of their own who fight when there are few players. Negative TownIds from -10 down.
- `World/Isle.luau`: builds the isle.
- `TownService:BeginBattle(player): TownState?` returns a deep copy that is stepped by nobody and sent to clients in place of the
  real town; the real one waits, untouched. `TownService:GiveSpoils(player, spoils)` puts winnings into the real town at once, so no
  way of leaving loses them. `TownService:EndBattle(player)` puts the real town back and applies KeepDamageShare.
- `BodyService:Teleport(player, cframe)`, `:Push(player, velocity)`, `:SetSpeedShare(player, share)`, `:Look(player): Vector3`.
  Sitting and building are off during a fight. Battle knocks never count as a town's quake.
- Client: `BattleController` (Priority 65) with buttons, target help and keys; `BattleFx` (66) draws moves, shots, hits and falling
  pieces from BattleEvents; `HudController` shows the battle screen instead of the peaceful one while `BattleController.IsFighting()`.

## Golems, and the town inside (third round)

Rafael: "i would like the people to be golems and the town can also be inside of the person". Players, Old Moss and the
rivals are golems; the tiny people stay people. The town grows on the golem and in the hollow of its chest.

- **Body**: players keep an R15 rig in standard proportions, so walking, swimming and sitting keep working, but its parts
  are invisible and the avatar's clothes and hair are gone. `Shared/Golem.luau` draws the golem on it:
  `Golem.Dress(model: Model, scale: number, kind: string, seed: number)` welds a stone shell of massless, non-colliding
  Parts to the rig's body parts, named after the R15 parts (rivals and Old Moss may use fewer; missing ones are skipped,
  LeftArm/RightArm/LeftLeg/RightLeg of rivals are handled too). The shape is a standing giant: shoulders as broad
  tables that slope away, long forearms with fists and fingers, a heavy belly on short legs, a carved face. The head
  cannot sit lower than its R15 place, because the head district sits on it. Shell sizes live in `Config/GolemShape.luau`
  as body units; at most `GolemConfig.Parts.Near` parts, and far from the camera only the `Far` stones are shown
  (`GolemConfig.Parts.Far`, `DetailWithin`; GolemController hides the others on its own screen).
  Attributes on the host: `GolemKind`, and `ChestDoor` (0 shut .. 100 open, server sets: DoorAjar, DoorOpen when Sitting, DoorShut when fighting).
- **The chest** is hollow: see DistrictConfig.Chest for the room. The shell leaves the front open and has back wall, sides,
  roof and floor, which are the room's walls. Two doors (parts named `ChestDoorLeft/Right`, and the stones on them)
  grow over the opening when `ChestDoor` is 0 and shrink into its broken rim when it is open (`Golem.SetDoors`). Belly rock in front stays below the lowest floor.
- **The heart**: a glowing crystal hanging in the middle of the top floor, part `Heart`, about (0, 0.36, -0.05) from the
  UpperTorso's centre. The client makes it beat: faster when running, brighter with mood, dimming with courage in a fight.
- **Deck** of Chest: caves, see "Caves" below. Buildings are as high as their `Fit` there.
- **Rules**: `BuildingConfig.Place` is enforced in CanBuild; `From = "Heart"`; the Chest is open from the start. Requests
  must know what can stand where. In a fight the front of the body is the Chest, and its doors are armour
  (`BattleConfig.Rules.DoorShare`, share of a front hit that gets in).
  Bracing holds the doors shut: a front hit then costs a little courage and touches no building.
  `TownSim.CanStand(kind, district): boolean` says whether a kind belongs in a district at all.
- **Why both**: outside makes much, but only while the giant does the right thing; inside makes little, but always.
  `tests/bot_test.luau` shows that a town that uses only one of them stays smaller, and that a town without an inside
  costs its giant more time per person.
- **Choosing a stone**: `GolemPick` remote, saved with the town (`TownState.Golem: string`), `TownSim.CanPickGolem(state, kind): (boolean, string?)`, `BodyService:SetGolem(player, kind)`,
  picker in the settings/book. Locked kinds show what they need.

## Caves (fourth round)

Rafael, on the three floors: "I don't like how it looks. I want it to be more of like a cave system that has more of the
ability for people to do their own thing. So they'll have the same amount of space, but they have the ability to like dig
and create other areas and fit certain things within their body." This replaces the floors, walkways and ladders above.

- `Shared/Cave.luau` is the contract: a 12 x 12 grid of rock (DistrictConfig.Chest.Cave), dug and filled cell by cell by the
  player, from the first minute, free of charge. Everybody has the same rock; what they make of it is theirs. More of the
  body may get a `Cave` later, so never write "Chest" where "a district with a Cave" is meant.
- A building's `Plot` in a cave is a cell. `Fit` is its size, `Hangs` its way up, `Decor` marks small personal things.
- `TownSim.Dig(state, district, cells, fill): (number, string?)` returns how many cells changed and a reason if none did.
  Cells are taken in an order that works (each must touch a cave by then). Buried things pay once and are shown by glints in
  the rock beside open cells (`Cave.Secret`).
  What they give is in `SecretConfig`; `Caves[id].Found` marks the cells that have nothing (more) to give, so no glint there.
- `Cave.Survey` and `Cave.FindRoom` say what can be dug and where a building could go; `CavePlans` holds the hand-made
  caves of Old Moss and the rivals.
- **Decorations** cheer a little (`TownConfig.Mood.MaxFromDecor`), break in no quake or fight and are no weapons.
- **Look**: a real cave, not shelves in a cupboard. Rounded, irregular rock with depth, the hollows dark at the back and lit
  by the heart, crystals, lamps and glowing mushrooms; roots, moss, drips. No straight floors, no wallpaper, no visible grid.
- **Doors**: shut in a fight; otherwise the golem's chest is an opening of broken rock, not a cupboard with two doors.
- **People** walk on dug ground and climb where they must; ladders and ropes appear by themselves.
- **Drawing**: `CaveRock.Draw` makes the rock from the `Dug` string; every piece has a key, so `Kit.Redraw` touches only
  what changed. `TownRenderer.Crumble(district, cells, fill?)` shows one's own digging at once, before the server answers;
  the "Dug" event that follows is not played again, and without one the rock is back after `StyleConfig.Cave.GuessSeconds`.
- **Digging**: paint with a finger, the mouse or a stick; rock crumbles at once, tiny people cheer. Tools: Dig, Fill, Place.

## Meshes

Everything modelled in Blender comes into the game without an upload: as text in ModuleScripts that the server turns into
MeshParts after it has started.

1. Model it. Write it from Python with `art/pack.py`: `out = pack.start("Trees")`, then `pack.write_object(out, "Oak", object)` or
   `pack.write(out, "Oak", V, T, C)`. That makes `src/server/Sculpture/Trees`. Never edit those files. Commit the script that
   models it under `art/<set>/`.
2. Name the set in `Config/MeshConfig.luau`, with its `Order`. `Lazy` sets are only made when the server calls `Meshes.Want(set)`.
3. Clone it on server or client: `Meshes.Get("Trees", "Oak")`, and `Meshes.When("Trees", redraw)`.

Rules:

- **Never wait for a mesh.** `Get` gives nil at first, and for good if Roblox refuses. Draw the parts you have now, and draw again in `When`.
- One mesh for one thing that moves or repeats. No textures, only vertex colours; leave `Color` white or nearly so. Windows and lamps that
  glow stay small Neon parts.
- Collision stays with plain invisible parts, or `CollisionFidelity.Box`; meshes come without any.
- The front looks towards -Z, Y is up. The origin is the middle of the box, so set the foot with `Size.Y / 2`.
- Repeat few shapes often, turned and scaled: a clone costs nearly nothing, a new shape costs memory on every phone.

Loading: there is one queue, on the server. Sets are made one after the other in their `Order`, eight meshes at a time. Clients make
none: `Meshes.Want` does nothing there, and the finished meshes reach them by themselves. Nobody else calls `CreateEditableMesh`:
a client can only keep eight of them alive. What the first minute shows gets a low `Order`; far regions, the mine and rare things
are `Lazy`.

Measured in Studio on the Mac, one player, no phone (2026-12-25):

- **First look.** On Rafael's PC the picture stutters while the land's shapes arrive at the start; the Mac shows nothing of it, so
  never call a start smooth because the Mac is. In Studio there, build e2984b9 ran at 8 to 26 frames a second for 60 seconds while
  about 530 shapes came in. With the rules below (3f4ee4e) it holds 60 from second 40, and the cover hides most of what is before.
  - Why, as far as the logs of four plays there tell: a shape that is new to the picture waits in a queue in the engine, which
    takes in about ten a second, and frames are slow as long as many are waiting (150 at once: 11 frames a second). Making
    meshes waits in the same queue. Ten new ones handed over within a second cost no slow frame there. Copies of a shape that
    has been shown are free, and shapes uploaded to Roblox made no difference to the frames.
  - The server gives scenery its mesh only where a golem can see it (`Models.Dress`, `DetailRules.Dresses`): all of it within
    `DressNear`, big things up to `DressFar`. Until then its invisible holder stands there. It begins when all of the land's meshes are made
    (`Models.HoldLand`, `HoldMost`). What is within `DressAtOnce` of a new golem, or of where one teleports to, is dressed at
    once, behind the cover. After that it looks every `DressEvery` seconds and brings at most `DressNew` new shapes, the nearest
    first. What is dressed stays so. Not solved: who joins a server that already runs gets all of its shapes at once.
  - `LoadingController` keeps its cover, and the drawn picture turned to the sky, until the land around the golem is dressed and
    30 frames in a row were quick, 40 s at most.
  - Pictures on cards are filled one shape at a time, only on cards that can be seen. Golems start in their Light meshes.
  - `RenderFidelity.Automatic` took 16 ms a shape, `Precise` 32. A new shape costs memory and loading, however few triangles it has: prefer turning,
    scaling and tinting one shape over modelling another. A new set that can be seen from the start belongs in `LoadingConfig.Far`.
- Only the golem, its cave and the land (up to Order 3) are made at full speed, behind the loading cover. The rest follows with
  4 workers and 2 ms of unpacking per frame (`First` and `Later` in MeshConfig). At full speed it took 50 s on Rafael's PC on 2026-12-25
  (i9, RTX 4070, Studio as server and client in one), and the game lagged.
- Never set `Weld.C0` on the golem every frame: with a town on him one costs 20 to 35 microseconds. Tiny people are anchored and moved
  together by `PeopleFigure.Place`.
- In Studio, and in the Roblox app for the game's owner, `PaceController` writes lines that begin with `[Pace]` to the log: frame rate, longest frame, stutters, triangles.
- 400 meshes take 13.4 s one by one, 1.7 s with eight at a time, and 0.8 s with 64, but then the server runs at 43 frames a second.
  Whether a mesh has 1,000 or 4,000 triangles hardly matters: **few big meshes load faster than many small ones.**
- 800 different meshes reached the client after 7 s (small ones) or 16 s (large ones) and took 60 to 342 MB there.
- 800 different meshes with 3.2 million triangles still ran at 60 frames a second, with 806 draw calls. 1,000 clones of 10 meshes took
  16 draw calls and under 2 MB.
- Phones are not measured. Limits: see "Phones" below.

Budget (Claude's targets, to be checked on a phone):

| | triangles a mesh | a whole set |
|---|---|---|
| golem, each kind | 14,000 at most | 79,000 |
| house, tree, rock, prop | 150 to 600 | |
| landmark, castle, big creature | 1,500 to 4,000 | |
| city buildings, all sets | | 120,000 |
| overworld, all sets (the villages in sets of their own, `World<Region>Folk`) | | 148,000 |
| mine, all sets | | 40,000 |

These count different meshes in memory, not clones. The golem's set takes about 11 MB of graphics memory, so with two kinds of stone
in use everything together is about 60 MB. If a phone can't take that, city and overworld are cut first. In view at once: at most
500,000 triangles on a phone. Merge what never moves apart: one house is one mesh, not twenty.

## Phones

Rafael: "this game needs to work on mobile". About four of five Roblox players are on a phone, so every part has to hold this.

**One quality for everybody.** `Ui/Settings.Level()` is High, Medium or Low: what the player chose, or for "Auto" what the measured
frame rate allows (`StageController`; everybody starts at Medium and never goes above it by themselves). Low has no shadows at all, nor has a cave's screen; Terrain's blades of grass are off for everybody (half of all shadow triangles, and no script may switch them). Whoever draws reads `Level()` and listens to
`Settings.Changed` ("Level"). Never decide by `TouchEnabled` alone, and never measure the frame rate a second time. Particle rates are
multiplied by `Settings.Particles()`.

**A shadow costs four times its mesh.** Measured in Studio on the Mac on 2026-12-25 at High (meadow, two golems, about 175 buildings): 240,000 to
710,000 triangles in view, up to 990 draw calls, and 910,000 to 1,500,000 triangles more for shadows. So `CastShadow` is off unless it matters:

| | High | Medium | Low |
|---|---|---|---|
| golem's meshes | full near by, else light | light | light |
| golem's shadow | within 60 studs per body scale | within 30 | none |
| buildings with a shadow | all | parts of 3.5 cells and more | none |
| scenery with a shadow | all | from 30 studs on | landmarks only |

An upright phone sees only about 35 degrees from side to side. There the walking camera stands up to 1.8 times further back
(`UiConfig.WalkNarrow`), and a full-grown golem takes about 60 % of the width instead of all of it (calculated).

**Limits on a phone** (Medium; targets until a real phone has been measured):

- In view: 500,000 triangles, 500 draw calls. Shadows: 700,000 triangles more, of which scenery at most 320,000.
- The own golem 700 parts with its town, others 120. Scenery about 1,500 parts.
- A golem 34,000 triangles in its light set, 80,000 in its full one; all the rock that can be packed onto it 12,500 more, or 40,000, and every cliff village in it 14,500, or 60,000. After every `export.py` run `python3 art/golem/light.py <Kind>`.
- All sets that everybody gets at the start: 460,000 triangles, 1,300 different meshes. Anything that would go over that has to be `Lazy`.
- At most 3 lights of the own town, none on Low; no light casts shadows.
- Memory: 1 GB in all on a phone, as the developer console shows it there. Studio's number holds Studio itself and says nothing.

`tests/phone_limits.luau` and `tests/detail_run.luau` hold what can be counted without Roblox.

**Battlefields, counted in Studio on the Mac on 2026-12-29** (finished kingdom, one player, picture quality Medium, all eight directions). What counts is Roblox'
own graphics level as well: at 21, which Studio on a fast computer takes, the giants and the siege draw up to 990,000 triangles in 1,170 draw calls, and about
600,000 of them are the ground of the far overworld, which Roblox goes on drawing when it has long been streamed out. At level 5 and 8 it draws that ground
more simply: the giants, the siege, the storm and the night hordes stay at 455,000 triangles and 495 draw calls at most. So measure with
`settings().Rendering.QualityLevel` at 5 and 8 (and put it back to Automatic), not only as Studio starts. That phones run at such levels is an assumption;
none has been measured. Clearing the ground on a client is no way out: for two seconds there is nothing to stand on, and most of it comes back.
Roblox' own sphere has about 340 triangles, so a small far model gets `CityRound` (80) from `Ctx.Ball`.

**Far trees.** Thirteen kinds of trees and the boulder wear a simpler mesh (`WorldFar`, made by `art/world/far.py`) when they are far away.
`FarShapeController` swaps it on the client; how far is in `DetailConfig.FarFrom`. The names come from `DetailConfig.FarShapes`, so after changing one of
those shapes in Blender, run `far.py` again. In the meadow beside a full-grown kingdom (Medium, graphics level 5, all eight directions) this brought
596,000 to 602,000 triangles down to 497,000 to 557,000. That is still up to 11 % over the 500,000, and draw calls did not fall (624 to 666, limit 500):
most of those are the ground's. Every leaf, fruit and stone keeps its place and colour and only has fewer triangles: smooth lumps for crowns (the first try)
were lighter still, but one saw the oaks change and get darker.

**Hands.** Everything works with one or two thumbs: no key, wheel or hover without a key on the screen for it; targets at least 44 px;
nothing under the thumbstick, the jump key, the notch or Roblox' top bar (`Screen.Mount` keeps the safe area). Every layout is tested from 568 x 262
to 1920 x 900, upright as well. New words are 12 px or larger.

## The city from Blender

`art/city` models every building of `CityConfig` with its raised levels, the kingdom's wall, props, people and heroes; `art/city/README.md`
says how. `build.py export <module>` writes the sets `City<Group>` and `Config/CityMeshes/<Group>` (pieces, joints, smoke, all in cells).
`client/City/Models` asks `Models/Meshed` first and draws today's parts when the meshes are not there and from far away. In a
cave a building that is too high or deep for its room is pressed into it. One shape gives many houses: plaster and roof are tinted. `CityHero` and
`CityWalls` are lazy: whoever uses them asks with `Meshes.Want` on the server, then `Meshed.Figure` or `Meshed.Wall`. The wall
that players paint is still drawn in blocks by `DeckLand`.

The tiny people (`CityPeople`, `PeopleFigure`) wear the figures of `CityPeople` as soon as those are there: far away the body
alone, nearer with legs, nearest with arms that wave, reach and swing (`PeopleFigure.Bend`). Who gets which figure is in
`CityPeopleConfig`. `StreetProps` sets barrels, benches, lamps and flower beds on free cells beside houses and roads, for the
player's own town only (`StreetPropsConfig`); they take no room. `art/city/town.py` draws a district as the game builds it.

## The sculpted golem

Golems wear a body modelled in Blender, one for each kind, instead of stones put together from parts (`GolemConfig.Sculpted`).

1. `lune run tests/preview/body_dump.luau /tmp/body.json` writes the skeleton, the rooms and the decks.
2. `python3 art/golem/sculpt.py /tmp/body.json /tmp/gol Fieldstone` models the body around them (numpy, scipy, scikit-image).
3. `python3 art/golem/export.py /tmp/gol /tmp/body.json Fieldstone` makes it light (Blender's `bpy`) and writes it as a set.
4. `python3 art/golem/render.py /tmp/gol picture.png` shows it.

`Golem.Dress` puts the meshes on. Until they are there, or if Roblox refuses (a published game needs "Allow Mesh / Image
APIs"), the golem wears its plain stones. The body stays below
the ground of every deck (`LandStyle.BaseTop`); the land draws its own mountains there.

## The mountains on the golem

Both shoulders and the crown wear one mesh each (set `LandMountains`): the slope of `Grid.Rise`, with turf that hangs over the rim.

1. `lune run tests/preview/heights_dump.luau /tmp/heights.json` writes the height of every cell.
2. `python3 art/land/mountains.py /tmp/heights.json` models the mountains and the small shapes that lie on them (lane, stream and
   its bend, bank, knoll, boulder), and writes the set and `Config/LandMeshData.luau` (never edit that).
3. `lune run tests/preview/mountain_smoke.luau` checks that the drawn ground is `Grid.Rise` within 0.003 body units, that nothing
   reaches more than 0.3 past the rim, and prints the parts of every level.

**Run all three again when `GridConfig.Mountains`, `Cell` or the size of a deck changes**: feet and houses follow `Grid.Rise`, the mesh does
not. `client/City/Mountain.luau` draws them. Without the meshes a mountain is a few tilted slabs along the same slope, and it draws itself again
when the set arrives. Lanes take the soft line through their cells (`Hills.Smooth`), a house stands on a knoll that covers how far
the ground falls under it (`Grid.Foot`).

## Rock packed onto the golem

Players make parts of their golem bigger with stone: each arm, each leg, the belly, the head and the back, `MassConfig.MostLevel` levels
each (`KingdomState.Mass`, `KingdomSim.PackMass`, remote `PackMass`, page "Your shape" in the town book). Taking a level off gives
part of its stone back. `Shared/Mass` holds the arithmetic: arms shove harder, legs stand firmer against pushes, belly and back give
courage, the head a longer dash, and every level slows the golem a little (`BodyService:SetMass`). Land and caves keep their
places and sizes. It opens at `UnlockConfig.Steps.Mass`; taking off and what is already there stay.

What one sees is a second layer of meshes on the sculpted body, made by `art/golem/mass.py` for each kind of stone (sets
`Mass<Kind>`, made by the server when the first golem of that kind wears rock; places in `Config/MassMeshData`).
`Shared/GolemMass` welds them to the same body parts, into the golem's shell. They grow out of the body: from `SizeAtNone` of
their size, where they would vanish inside it, to all of it at the last level. A golem in plain stones shows none. While one
looks into a limb's cave its rock is out of the way (`GolemConfig.SculptedVeils`). `BodyService` puts the rock on, also on the
golem that waits outside while its player is a hero. `tests/mass_body.luau` checks that no corner of it stands in a room or over
a deck. To change its shape:

    lune run tests/preview/body_dump.luau body.json
    python3 art/golem/mass.py make body.json out/ Fieldstone

That writes `Mass<Kind>Light` as well, for phones and far away: `GolemController` changes to it together with the light golem.

## Cliff villages

On legs and belly the packed rock opens ledges, one for every second level (arms and back have shelves, see below)
(`CliffConfig.LevelsPerLedge`). On a free ledge the player puts homes (beds for settlers), a garden or a quarry
(`CliffConfig.Kinds`; `KingdomState.Cliffs`, `KingdomSim.SettleCliff`, remote `SettleCliff`, page "Cliffs" in the town book). They
stand at once, need no workers and no road, and are cleared from the last one on for half of the price. Rock whose ledge is
taken can't be taken off. They are no districts of `GridConfig`: nothing else is built there, and fights leave them alone.

`Shared/GolemCliffs` puts them on the golem after `GolemMass`: a ledge of the golem's own stone (sets `Cliff<Kind>`), what stands
on it, and stairs, a bridge or a ladder to an earlier ledge (set `CliffTown`, stretched between the two). All are welded to the
limb that carries the rock, move outwards with it and keep their size. A few shapes are used many times, so phones draw them
together; all of them have a light set as well. `tests/cliff_body.luau` keeps them out of rooms and off decks.

    python3 art/golem/cliffs.py town                         after a change of the houses in art/city
    python3 art/golem/cliffs.py ledges body.json Fieldstone   after a change of the body or of mass.py, for every kind

## Shelves

Rock on an arm or on the back opens shelves at levels 2, 5 and 8, from the uppermost down: three on each, `LeftCliff1..3`,
`RightCliff1..3` and `BackCliff1..3`. They are decks of `GridConfig` with `Pack = { Part, Level }`: one plans on them as on any other land.

- **Opening** (`Sim/Kingdom/Shelves`): rock opens them, never people (`Grid.Earned`, `Grid.Closed`); taken off, the shelf goes and its
  land starts again. Rock whose shelf has a building on it can't be taken off. Growth and saves leave them to the rock as well. In a save
  from before them the ledges on the arms are paid back in full.
- **Way in** (`LinkConfig`, `Own`): a gate from each shoulder into its arm, because arms swing, steps from the back, and steps from shelf to
  shelf. They come with the shelf as soon as both ends are free ground, cost nothing and are not on the page "Bridges".
  The land they start from opens with the first shelf, however few people there are, and stays open (`Grid.Earned`). Steps are drawn only
  while one of their ends is in sight; who is on steps that are not drawn is not seen either (`Links.Conceal`).
- **Height**: a shelf under another one has a `Roof`; what is in `GridConfig.TooTall`, the Keep, can't stand there. It fits on the uppermost
  ones. `tests/shelf_test` measures the models.
- **Water** falls down the back from shelf to shelf (`Fall` in `ShelfData`); a street across it is a bridge.
  All falls of the back hang in one plane, in front of the shelf that sticks out most, so each ends in the arc of the next one; the last,
  and one whose next shelf is closed or has its stream filled in, goes on to the ground (`Mountain`, `LandStyle.Mountain.FallGround`).
- **Sitting** (`Shared/Seat`): where the terrain would reach the open shelves on its arms, a golem turns as it sits down until its arms lie
  along the slope and it looks down it; uphill the houses on its legs would go under. It turns as if all shelves were open, so that more
  rock doesn't turn it again. What that leaves is made up by sitting higher, up to `BodyConfig.SitRaise`; more would look like floating. On level
  ground it sits as it stands. `tests/seat_run` tries it on the island, `tests/mass_body` holds `SitShelves` against the land.
- **City view**: `CityFloors` leads from shelf to shelf like from floor to floor, the golem to tap has a sign for each part with shelves.
  While one plans on a lower shelf, those over it and their rock are out of sight on that screen (`CityRenderer`, `GolemMass.Uncover`).
- **Rock** (`Mass<Kind>`, entries with `Level`): modelled with the land, there in full from its level on.

Everything about their shape comes from `art/golem/shelves.py`; its head says what to run, and in which order, after a change.

## Screens

- **Look** (`Ui/Theme`, `Ui/Kit`, `Ui/Skin`): made by the townspeople. Pages are tanned leather in oak edges, keys are painted
  oak, letters and requests are parchment with a wax seal, the ways into the golem are its own stone, the other round keys are
  slices of wood. Shortcut letters stand on `Kit.Shortcut`, never loose on a key. Amber (`Accent`) marks what is chosen; cyan (`Rune`) is only for magic. `Persimmon` is for the one main action,
  `Leaf` for "yes". `Theme.Title` only from 24 pixels up. No screen has colours or fonts of its own.
- **Pictures**: icons and frames are modelled and rendered in Blender (`art/ui/build.py`), packed as text into `Ui/Pictures`
  (`art/ui/pack.py`) and unpacked into two EditableImages by `Ui/Skin`, without an upload. `Ui/Icons` and `Kit` draw simpler shapes
  where a picture is missing or memory is short, so every screen must work without them. Never edit `Ui/Pictures` by hand.
- **Map of the world**: painted by `art/ui/map.py` from the land as `MapLayout` measures it. Paint it again (see the head of that file)
  whenever the land, its roads or its rivers change; nothing in the game notices that the picture is old.
- **Main screen** (`CityLayout.Hud`): who lives here on the banner at the top left, goods on the beam in the middle, castle, book and
  settings at the top right, one request as a letter (the whole letter is the key), one row of keys at the foot.
  `HudController:AddButton` adds to that row.
- **The golem to tap** (`CityLayout.Cut`, `CityFloorsView`): the modelled golem with a sign on every part and a small key for each
  upper floor beside it, or under it on a narrow page. Keys of fights and of the mine (`Battle/MoveKey`) are painted boards in the
  move's colour, or slices of wood with a ring in that colour where they are round.
- **Quiet by rule**: a message is for what the player just did, or for what goes wrong and lasts (`CityUiConfig.WarnWait`). What
  happens elsewhere goes through `HudController.News`, which keeps silent at the start and is seldom after it. New residents and stories only
  leave a mark on the book. Big moments that come together are shown as one.
