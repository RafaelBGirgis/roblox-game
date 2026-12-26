# The hero inside the golem

**Since 2026-12-25 nobody walks through the towns on foot** (`InsideConfig.OnFoot = false`, Rafael's wish): going inside
opens the city view from above, and closing it leads out again. What this file says about the view on foot is the other setting.

Rafael (2026-12-25): "when you go inside, you take the form of like a character. Let's say you get one specific hero per golem
that you can see on the inside of the golem, and then it'd be the same as like a regular Roblox game where you see that whole
3D space and you can move around and run around and then do the city planning from there."

So "going inside" stops being a camera on the golem's open chest. The player becomes a hero the size of the tiny people, stands
in their own kingdom, and runs through it with the ordinary Roblox controls and camera. Planning happens from there.
Where this file and KINGDOM.md differ about going inside, this file wins. The rules of the kingdom do not change at all.

## The idea in one line

The whole kingdom is drawn a second time, big, on a **stage**: a model with the golem's body parts as invisible anchored
parts and `BodyScale = InsideConfig.Scale`. `CityRenderer` and `CityPeople` already draw any kingdom on any host at any
scale, so rock, rooms, buildings, people, marks, digging, hidden places and creatures all come for free, and stay the same
code as on the golem. New is only what a body needs: ground to stand on, ways to climb, doors between the parts of the body.

## Sizes (`Config/InsideConfig`)

- `Cell = 6` studs: a cell of any grid is 6 studs wide and high. `Scale = Cell / GridConfig.Cell` (about 130 studs per body
  unit). A cottage of 3 x 3 cells is 18 studs wide; a hero of 5 studs fits a tunnel one cell high and can hop up one cell.
- The chest is 240 x 240 studs and about 166 deep (`Grid.Depth`); an arm 108 x 84 and 78 deep; a shoulder deck 180 x 204.
- The stage of a player stands at `Origin + Apart * slot`, far from the island, the Deep and Battle Isle. The body parts stand
  as on a golem that stands upright, so the kingdom has the golem's own shape: chest in the middle, arms beside it, legs
  below, skull and crown on top. Nothing else of the golem is drawn there.

## The space (`Shared/Inside.luau`, pure; the stage's own space is studs from the stage's origin)

The stage's origin is the middle of the root of a golem that stands upright and looks to -Z, so the stage is a body's own
space times `Scale`. `Inside.Origin(slot)` is that point in the world. `InsideConfig.Floor` is a height in the stage's
space (under everything). No body part is turned on the stage, and the tests have no CFrame, so the pure API gives places
(`Vector3`), never CFrames: the host's part stands at `CFrame.new(origin + Inside.Frame(grid))`.

- `Inside.Scale`; `Inside.Frame(grid): Vector3` (where the grid's body part stands); `Inside.PartFrames(): { [R15 part]: Vector3 }`
  (all 15, to build the host: anchored unseen parts, `BodyScale = Scale` on the host; then `Grid.Look(host, grid, cell)`
  is `Inside.Place`); `Inside.Origin(slot): Vector3`.
- `Inside.Place(grid, cell): Vector3` (middle of the cell's floor), `Inside.CellAt(grid, position): cell?` (seen from the
  front in a cave, from above on a deck), `Inside.GridAt(position): GridId?` (in a cave's room, or up to `InsideConfig.Sky`
  over a deck), `Inside.Room(grid): (low: Vector3, high: Vector3)` (a cave's room; the box of a deck).
- `Inside.Solids(state, grid): { Box }`: what a body can't pass. `Box = { Key: string, Center: Vector3, Size: Vector3, Kind: string }`,
  never turned but for the plates of kind "Hill". A key holds the block's cells, so the same key is always the same block:
  keep those whose key is still there, build the new ones, drop the rest. Rock, water and walls are covered in squares of `InsideConfig.Chunk` cells, so a stroke
  changes a handful of blocks.
  - Caves, kinds "Rock" (the full depth of `Grid.Room`), "Platform" (a floor "2" over open space: `InsideConfig.Platform`
    thick, under its cell; with a hole where a ladder comes up through it), "Building" (its cells, over the back
    `InsideConfig.BuildingDepth` share of the room, so the hero walks past in front, as the people do), "Back", "Side",
    "Bottom", "Roof", and "Front": the unseen wall at the open side. A dug cell with rock, a platform or the bottom under it
    is ground.
  - Decks, kinds "Ground" (one block per terrace or few; a terrace's block goes down to the next, so its edge is a cliff),
    "Hill" (plates that lie on the slope and are turned with it: `Right` and `Up` are the ways their `Size.X` and `Size.Y`
    run; at most `InsideConfig.Hill.Off` off the drawn ground, so that a hero walks up everywhere and no lip between two is
    higher than a character steps), "Water" (a low wall), "Wall" (kingdom walls), "Building" (one block; the
    road through a gatehouse stays free), and "Rim": an unseen rail round the deck and over the cells without ground, so
    that nobody falls off. Ground, hills and rim never change.
- `Inside.Climbs(state, grid): { Climb }`, `Climb = { Key, Grid, Kind: "Ladder" | "Terrace", Cell, Top, Center, Size }`:
  a block to fill with trusses. "Ladder": in a cave, found as the people's ladders are (`Walks`): where ground lies two
  cells or more over other ground and no walk or hop joins them, and up through a floor where there is no other way. It
  stands on the ground of `Cell`, is a cell wide, reaches the floor of `Top`, and stands where the people's ladder is drawn
  (`InsideConfig.LadderOut` before the middle of the room); one gets off onto every ledge beside it. The hero does not
  jump over the mouth of a shaft as the people do, so now and then there is one ladder more. "Terrace": on a deck, where a
  road goes over the edge of a terrace and on below, against the cliff. Falling never hurts.
- `Inside.Doors(state, grid): { Door }`: both ends of every way of `GridConfig.Ways` that touches the grid.
  `Door = { Key, Grid, Cell, To: Spot, Name, Open, People, Center, Size, Arrive }`: a hero who walks into the block
  (`Center`, `Size`) of a door that is `Open` stands at `Arrive` in `To.Grid` next: before the other end, outside its block.
  In a cave the doorway is at the back wall of the cell (`InsideConfig.Door.Deep`); on a deck it is the whole cell, and one
  arrives on the cell beside it. A door is not `Open` while one of its two grids is not: then it is a shut door that says
  `Name` and the `People` it waits for.
- `Inside.Start(state): (GridId, Vector3)`: on the ground under the heart, `InsideConfig.StartOut` before it.

## Coming and going (server `InsideService`; remotes in RemoteConfig)

- `InsideEnter` (client to server, no arguments): refused in a fight and in the Deep, with a reason. The golem sits down where
  it stands and stays there as a **sleeping golem**: the server leaves a stand-in (v1: a boulder of a few parts in the golem's
  stone with its glowing heart and the player's name; later the whole seated golem). Then `BodyService:BecomeHero(player)`:
  the golem's stone comes off, the body is held at ordinary size, speed and jump (`InsideConfig.Hero`), dressed as the hero
  of its golem kind, and put at `Inside.Start`. The root stays anchored until the client says `InsideReady` (its ground is
  built) or 5 seconds have passed; a small unseen server floor under the start keeps a slow client from falling.
- `InsideLeave`: `BodyService:BecomeGolem(player)`, back to where the stand-in sits; the stand-in goes. Also on a fight
  invitation accepted, on death, and when the player leaves.
- `InsideState` (server to client): `{ Inside: boolean, Slot: number }`.
- The town's senses while inside: the golem rests. Sun, rain and cold are read where the stand-in sits; speed, impact and
  swimming are 0. So a town keeps working while its player plans, and a long visit costs nothing.
- Server-authoritative as ever: the hero's position gives no rights. Paint, Build and all other remotes are checked exactly as
  before; the stage exists only on the player's own client. Falling out of the stage (below `InsideConfig.Floor`) puts the
  hero back at the start.

## The hero (`InsideConfig.Heroes`, one per golem kind; original names and looks, made of parts)

    Fieldstone   Bram the Mason       grey cloak, trowel, moss on the hat
    Clay         Odile the Potter     rust apron, rolled sleeves, a clay lantern
    Slate        Corvin the Scribe    blue coat, slate tablet on the back
    Ember        Hesper the Smith     dark leather, glowing hammer
    Crystal      Linnea the Cutter    pale robe, a rose-quartz crown

The hero is the player's own character (R15) with a fixed `HumanoidDescription` (plain body, the hero's colours) and the hero's
kit welded on (`Shared/HeroLook.luau`, sketched like the golem's stones) until the figure from Blender is there; see "The
figure on the player's body". The same hero stands as a small figure in the heart
hollow when the kingdom is seen from outside, so that others can see who lives in this golem.

### The figure on the player's body

- **Meshes**: the lazy set `CityHero` with `Config/CityMeshes/Hero`, one figure a kind (`InsideConfig.Heroes[kind].Figure`), 5
  studs high at 6 studs a cell. The first player who goes in asks for it (`Meshes.Want`). Nobody waits: the hero wears the
  sketch, `BodyService` dresses it again in `Meshes.When`, and without meshes the sketch stays.
- **Joints** (`Shared/HeroRig`, pure): the figures bend lower than an R15 body. `HeroRig.Fit` measures the body that is there
  and gives the C0 of both hips, both shoulders and the neck, so that they lie on the pieces' `Pivot` and on `Marks.Neck`, the
  `HipHeight` that puts the soles on the ground (about 1.4 instead of 2), and the part and offset of every weld. No C1, no
  size and no other joint changes. It works on Motor6Ds and on AnimationConstraints (there the attachment moves).
- **Pieces**: LegL and LegR on the upper legs, ArmL and ArmR on the upper arms, Body on UpperTorso, Head on Head, Tool on the
  right upper arm. Knees, elbows and what hangs behind them are unseen; the unseen feet reach into the ground.
- **What collides** is the body's own HumanoidRootPart, LowerTorso, UpperTorso and Head, unseen; it stays over the ground and
  under 5.5 studs. Arms, legs and all pieces never collide.
- **Back again**: `HeroLook.Begin` remembers, every change is written down with what was before, `HeroLook.End` takes all of
  it back. In between nobody may call `Model:ScaleTo` on the body: `BodyService` sets the size before and after.
- **Swing** (`client/Inside/HeroPose`, every frame after the animations): limbs without knees would come through skirts, and
  the hammers through the faces. `InsideConfig.Heroes[kind].Swing` says how far legs and the arm with the tool go at most;
  `Hold` turns Bram's mallet in his hand, which was modelled into his beard.
- Tests: `lune run tests/hero_run.luau`. Picture: `tests/preview/heroes.luau`, then `heroes.mjs` (how is written there).

## The client

- `Controllers/InsideController`: asks to enter and leave (key I and the Inside button now mean this), builds the stage host,
  hands it to `StageController` as the host of the own town while inside (so `CityRenderer.SetState/Patch/Guess`, `CityPeople`
  and the events go there), keeps the solid ground in step (`client/Inside/Ground.luau`: unseen `CanCollide` parts from
  `Inside.Solids`, TrussParts from `Inside.Climbs`, door triggers), says `InsideReady`, and frees the camera: Roblox's own
  follow camera, with zoom. The open front of a cave is toward the camera's far side; rock in front of the camera fades.
- Only the grid the hero stands in, and its neighbours through open doors, are drawn in full; the rest stay in few parts
  (the budgets of KINGDOM.md "Speed" hold: the stage replaces the own golem's town in the count while inside).
- Light: caves are lit by the heart, lamps and glowing things, as on the golem; decks have the island's sky and time of day.

## Planning from inside (thread "Make city planning work well"; screens stay theirs)

- The hero's **planning mode** is the existing build screen with the stage as host: `CityRenderer.Pick(ray, stage)` gives grid
  and cell under the pointer, `CityRenderer.Ghost` shows what is held, `CityRenderer.CellCFrame(stage, grid, cell)` places marks.
- Two views, one button: **walk** (follow camera; tap or click rock to mark it, a building card to place it where the hero
  looks) and **plan** (the camera steps back out of the open front of the cave, or above the deck, and looks straight at the
  grid as the build screen does today; the hero stands still). Everything the build screen can do works in plan view unchanged.
- `InsideController.Grid(): GridId?` is the grid the hero stands in; `InsideController.Host(): Model?` the stage.

## Who does what

- This thread: `Shared/Inside`, `InsideConfig`, `HeroLook`, `InsideService`, `InsideController`, `client/Inside/*`, the remotes,
  tests and previews, this file. Hooks elsewhere, as small as they can be: `BodyService` (`BecomeHero`, `BecomeGolem`; a held
  scale and a look that is not the golem), `TownService` (senses while inside), `StageController` (host of the own town),
  `HudController` (the Inside button), `CameraController` (stand aside while inside).
- "Make the golems giant-sized": owns BodyService, CameraController and GolemController: review those hooks; later the seated
  golem as stand-in and the hero figure in the heart hollow.
- "Make city planning work well": walk and plan view in CityController and the build screens, with the stage as host.
- "Build You Are the Town test": joins it into the one play file and runs it in Studio.

## Order

1. Space, coming and going, ground, doors, hero look: the player can run through the caves and the decks they have.
2. Planning from there (walk view marking and placing; plan view).
3. Stand-in golem, hero figure in the heart, visiting a friend's inside.

## Step 1 as built (behind `Inside.On()`, false until a run in Studio)

- **Switch**: `Inside.On()`: `InsideConfig.Enabled` and `GridConfig.Caverns`, both. They belong together: in the old caves
  a hero could walk through the back wall and vanish (seen in Studio), so `Enabled` alone does nothing. Nobody reads
  `InsideConfig.Enabled` but that function. Off: nothing below runs; key I and the Inside key are the old camera on the chest.
  On: `CityController.GoInside` (key I, the Inside key, gamepad X, the chest pin) asks `InsideController.Toggle()`.
- **Remotes**: `InsideEnter`, `InsideLeave`, `InsideReady` (to the server, no arguments, rate limited) and `InsideState`
  (`{ Inside, Slot, Hero }`, to the player).
- **Rules** (`Shared/InsideRules`, pure): who may go in (`Refusal`), one stage slot per player, lowest free first, and
  the steps of a visit: Held at the start until `InsideReady` or `ReadySeconds`, then Free, until Leave.
- **Server**: `InsideService` keeps the book. `BodyService:BecomeHero(player, start)` seats a stand-in
  (`World/Sleeper`: the whole seated golem, eyes shut, the player's name over it; it carries the tag `TownHost`, `TownId`
  and `BodyScale`, so every client draws the town on it), takes the stone off the body, holds it at scale 1
  (`HoldScale(…, true)` before the teleport), dresses it (`Shared/HeroLook`) and puts it at `Inside.Start`, anchored.
  `BecomeGolem(player)` undoes all of it and stands the golem where it sat, held until the island has streamed back in.
  While inside, `BodyService:GetHost` gives the stand-in, `Sample` reads sun, rain and cold there with speed, impact and
  water 0, and `Teleport` or `SetFighting(true)` by any service bring the player out first. A hero who dies wakes as
  the golem where it sat. Falling below `InsideConfig.Floor` puts the hero back at the start.
- **Client**: `InsideController` (`IsInside`, `Host`, `Grid`, `View`, `SetView`, `SetPainting`, `Toggle`, `Changed`),
  `Inside/Stage` (the host: attribute `Stage = true`, `BodyScale = Inside.Scale`), `Inside/Ground` (unseen parts by
  `Shared/InsideGround`: only what is new is made; `workspace:SetAttribute("ShowInsideGround", true)` before going in
  shows them), `Inside/InsideHud` (the keys "Back outside" and "From above" / "On foot"; key H changes the view).
  `TownStore.HostOf(own id)` and `MyHost()` give the stage while inside.
- **Views**: "Foot" is Roblox's own camera on the hero. "Above" is `Shared/InsideCamera`: 55 degrees down over a floor
  (decks, and caverns when they come); a wall of rooms (the caves of today) is looked at from before its open side.
  Drag, WASD or one finger slide; Q, E, the right mouse button or two fingers turn; wheel or pinch zoom.
- **Light and rock before the camera**: `Inside/InsideLight` in caves and caverns, `Inside/NearWall` in caverns. With
  `GridConfig.Caverns` on, the stage is as CAVERNS.md says under "Both switches together".
- **Not yet**: planning from inside (step 2), the hero figure in the heart, rock that fades before the camera in the old
  caves.
