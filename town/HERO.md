# The hero inside the golem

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

- `Inside.Scale`, `Inside.Frame(grid): CFrame` (where the grid's body part stands on the stage), `Inside.Place(grid, cell): Vector3`
  (middle of the cell's floor), `Inside.CellAt(grid, position): cell?`, `Inside.GridAt(position): GridId?`.
- `Inside.Solids(state, grid): { Box }`: what a body can't pass. Caves: the rock, as few boxes as a simple cover gives, the full
  depth of the room, plus back, sides, floor, roof, and an unseen wall at the open front. A dug cell with rock or a floor
  ("2") under it is ground. Decks: the ground (with its steps), water as a low wall, kingdom walls, and a box for each building.
  Buildings in a cave take the back part of the room (`InsideConfig.BuildingDepth`), so the hero walks past in front of them,
  as the people do. `Box = { Key, Center, Size, Kind }`; keys are stable so that only what changed is rebuilt.
- `Inside.Climbs(state, grid): { Climb }`: where dug cells stand above each other without a floor between: a ladder to climb
  (the same places as the people's ladders, `CavePaths`). Falling never hurts.
- `Inside.Doors(state, grid): { Door }`: every way of `GridConfig.Ways` whose two ends are open: a doorway in the cell; walking
  into it puts the hero in front of the other end. `Door = { Grid, Cell, To: Spot, Name }`. A way to a grid that is not open
  yet is a shut door with the number of people it needs.
- `Inside.Start(state): (GridId, Vector3)`: in front of the heart.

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
kit welded on (`Shared/HeroLook.luau`, sketched like the golem's stones). The same hero stands as a small figure in the heart
hollow when the kingdom is seen from outside, so that others can see who lives in this golem.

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
