# From town to kingdom

The plan for the second half of the game. Where it differs from DESIGN.md, this file wins.

Rafael asked (2026-12-24): dig "in the arms and the head and the legs"; "I do like the grid system. Just allow a lot more
grids"; city building with "a lot of inspiration from something like Anno 1800"; "these houses are only a small part of a
town, of a kingdom. We create a castle with moats and rivers"; "an underground area so that you can mine ore and make
yourself stronger as a golem", "pretty dangerous", with mobs, "a safe area", "a little bit grindy"; "train soldiers and
send soldiers onto other people so that it fights their soldiers on their land", "the goal is to get to their central
gemstone"; and, for when you are away, "sending your own people out to go farm for you in a safe way. But it's also a lot
slower". The world above ground stays as it is for now. Ideas from city builders are welcome; names, art, texts and
screens of existing games are not.

## How the parts feed each other

    weather and movement ──> raw goods ──> workshops ──> homes rise ──> more workers, coins, castle
            the Deep ──> ore, coal, gems ──┘        └──> weapons ──> soldiers ──> gemstone fights
                └──> gems, iron ──> golem power (skin, fists, pick, core) ──> deeper levels, stronger fights
            expeditions ──> the same goods, slower, also while away

- Nothing is needed from only one source: every good of the Deep also comes slowly from the golem's own rock or expeditions.
- The body still matters: sun grows fields, rain fills barrels, running turns mills and beats the heart that fires the forge.

## Land (`Config/GridConfig`, `Shared/Grid`)

Ten districts, each a grid of cells: six caves to dig (chest, arms, legs, skull) and four decks to lay out (shoulders,
back, crown), 1,858 cells. All open one after the other as people arrive. `Grid.luau` replaces `Cave.luau`,
`DistrictConfig` and the plots.
- **Caves**: dig and fill, as now. Tunnels are the roads.
- **Decks**: paint roads, water (rivers, moats, ponds) and kingdom walls with the same strokes that dig. Roads cost a
  little wood, later stone; water is free; walls cost bricks.
- **Mountains**: each shoulder and the crown is one mountain (`GridConfig.Mountains`), a smooth, rounded slope without
  steps: highest in the middle (0.42 and 0.46), running out near the rim. Its seven tiers are only the outlines that give
  it its shape. `Grid.Rise` is a table of heights at the middles of cells, rounded, and bilinear in between, so a straight
  way from cell to cell lies on the ground; the mesh of the land has its corners there. From one cell to the next the
  shoulders climb at most 0.039, the crown 0.073 just below its fourth tier (0.264). That one is wide and marked `Level`:
  exactly level, for a wall and a moat. Nothing is forbidden there that flat ground allows. A building stands at the height
  of its highest cell on a base down to the lowest (`Grid.Stand`, `Grid.Foot`); ground that differs by less than
  `LevelWithin` (0.01) counts as level and needs no base, as under the Keep on the summit. Water lies on the slope and runs
  down it as a slanting stream; on the level ring it stands level. People have their feet on the slope everywhere
  (`Grid.Ground`), are slower uphill and take a gentler road if it is not much longer; the last bit up to a door that lies
  over the road is a short straight path. Soldiers of a boarding stand on it too (`BoardingPlaces.Settle`). The Back keeps
  one gentle slope of 498 squares with an uneven rim (`Land` in `GridConfig`), on his own rounded rock.
- **Hill towns**: Old Moss and the rivals build along the slope. `Sim/LotFinder.luau` paints streets, the wall and the moat as
  closed rings (`Ring(id, tool, tier, "In" | "Out")`: the cells of a tier that touch a higher one or lower ground; `Grid.Tier`
  is for this) and finds the lots beside the streets (`Stages`): one by one, always the one under which the ground climbs
  least and that leaves no scraps, without dice. `Config/KingdomPlans.luau` says which streets and how many lots; it is
  worked out once, when it loads.
- **Ways** join the districts. A building works only if a road or tunnel leads from it to a storehouse; the heart's cave is the
  first storehouse. Digging from the heart to a way is what opens an arm or a leg.
- A building's `Plot` is the middle cell of its ground (deck) or the middle cell of its floor (cave). `Fit = { W, D, H }`, W and
  D odd: W x D on a deck, W x H in a cave. `Turn` 0..3 on decks. The front must touch a road, or open ground in a cave.
- State: `TownState.Land: { [GridId]: { Cells: string, Found: string } }`.

`Grid.luau` (pure except `Look`; owner "grid"). `state` is a KingdomState; `Land`, `Open` and `Buildings` are all it reads.
- Cells: `Ids` (in order), `Of(id)`, `Count(id)`, `Cell(id, column, row)`, `At(id, cell): (column, row)`, `Within(id, column, row)`,
  `IsCell(id: any, cell: any)` (check a client's words), `Start(id): string`, `NewLand()`, `Valid(id, cells)`, `Set(cells, cell, char)`,
  `IsHeart(id, cell)`, `IsWay(id, cell)`, `WayTo(id, cell): Spot?`; `Spot = { Grid, Cell }`.
- Places: `Place(id, cell): Vector3` (body units from the BodyPart's centre: middle of the cell's floor), `CellAt(id, place): cell?`,
  `Shelf(id, row)`, `Facing(id, turn): Vector3`, `Look(host, id, cell, turn?, kind?): CFrame?` (in the world, on rivals too; with a
  kind where that building stands), `Room(id): (low, high)`. Heights: `Tier(id, cell)` (between which outlines of its
  mountain a cell lies, 0.. from the foot up; only for planning), `Rise(id, column, row)` (over the deck's flat ground, also
  between the middles of cells), `Ground(id, x, z)` (the same as a height from the BodyPart's centre, for any place),
  `OnHill(id, cell)` (only the Back's hills), `Stand(id, kind, plot, turn): Vector3` (where a building stands: use it wherever
  one is placed, drawn, hit or ghosted), `Foot(id, kind, plot, turn)` (the height of its stone base), `Spur(id, angle, index)`,
  `Meets(id, from, along, terrace)` (a ray against the ground; exact on a mountain).
  Turn 0 looks to -Z on every deck, each turn is a quarter to the left: `CFrame.Angles(0, math.rad(90) * turn, 0)`.
- Buildings: `Footprint(id, kind, plot, turn): { number }`, `Front(...)` (the cells before the door),
  `Doors(...)` (where it meets the road: every cell that touches it, corners too, whichever way its door faces), `Owner(id, buildings)`,
  `BuildingAt(id, buildings, cell)`, `Beside(state, id, kind, plot, turn, char): number`, `Fits(state, id, kind, plot, turn): (boolean, string?)`,
  `BestTurn(state, id, kind, plot, turn)`, `FindRoom(state, id, kind): (plot?, turn, cells)` (cells to dig, or to paint as road, first).
  `Fits` does not ask for a road: what has none is cut off (`Reach`). A gatehouse stands with its middle on a road, its sides on wall or
  ground; a watchtower may stand on a wall; a fishing dock needs water beside it. A grid whose `Open` is not true takes nothing.
- Strokes: `CanPaint(state, id, cell, tool): (boolean, string?)`, `Leaves(tool): char`. No reason means: nothing to change.
- Roads: `Reach(state): { [building id]: steps }` (to the nearest storehouse joined to the heart, or the heart), `Reached(state): { [GridId]: true }`,
  `Near(state, buildingId, range): { [building id]: steps }` (services), `Walkable`, `Neighbours(state, id, cell): { Spot }`,
  `Path(state, id, fromCell, toGrid, toCell): { Spot }?`. In a cave people walk past buildings; on a deck a building stands for the roads
  that touch it. `Access(state, id, kind, plot, turn): ({ cell }, joined)` says the same of one that is still in hand. All of it is kept until land or buildings change; do not write into the results.
- By hand: `Read(id, picture)`, `ReadPlaces(id, picture, legend): (cells, { { Kind, Plot, Turn } })` with a legend like `{ H = "House 2" }`.
- `Secret(townId, id, cell)`, shares in `GridConfig.Secrets`.

### How the golem opens (owner "land"; numbers checked by `tests/grid_fit.luau`)

Arms, legs and skull are solid stone until their cave opens. Then, for every stone of the shell:
1. Held by the cave's BodyPart and `Grid.Hides(id, at, size)` (`at` = its weld's C0 in body units): hide it, and put the blocks of
   `Grid.Cut(id, at, size, shape)` in its colour in its place. They keep the back of the limb, and the face.
2. `GridConfig.Shells[id].Moves`: the upper arm draws back, the thigh gets shorter, two broken stones at the chest's lower corners
   go or shrink. What has a Size may as well be changed in GolemShape for good, and `Shells`' neighbour `DoorLow` into `Door.Low`.
3. Rock walls between `Grid.Room(id)` and `Shells[id].Low/High`.

What goes: arms: Forearm piles, moss, bands, spikes. Legs: Shin piles, bands. Skull: Skull, Jaw, Slate's Brow and Snow, Clay's Rim, seen
from behind only. Eyes, nose, mouth, horns and ears stay. The arms' caves look forwards, the skull's backwards; a seated golem's shins lie
flat, so the leg caves then look up: the camera must follow the grid's own up and front, `Grid.Look`. While he sits, the chest's floor
cuts up to 0.07 (less than a cell) into the top inner corner of each leg's cave.

## Goods (`Config/GoodsConfig`, owner "sim")

Raw: Water, Wood, Grain, Mushrooms, Fish, Herbs, Wool, Clay, Stone, Coal, Ore, Gems.
Made: Planks, Bricks, Flour, Bread, Ale, Cloth, Soap, Stew, Iron, Tools, Weapons, Jewels. And Coins, from homes.
One stock for the whole town with a limit per good, raised by storehouses. The old "Food" is gone.

## Buildings (`Config/CityConfig`, owner "sim")

    Homes      House (one building, Level 1..4: the home rises with its people)
    Raw        RainBarrel DripWell TreeNursery GrainFarm MushroomCellar FishingDock HerbGarden Sheepfold ClayPit Quarry CoalPit OreMine
    Workshops  Sawmill Brickworks Windmill Bakery Brewery Weaver SoapMaker Cookhouse HeartForge Toolsmith Armory Jeweller
    Services   Storehouse Market Tavern EchoHall School Bathhouse Springs BridgeHouse Lantern WayfarersHall
    Defence    Gatehouse Watchtower Barracks
    Kingdom    Keep (Level 1..4) SunTemple RainOrgan CoralPalace StarDome KiteTower DreamGarden
    Small      CaveLamp GlowCaps Bunk Bookshelf LongTable Pond Fern Banner Swing Statue Tree Fountain Bench Flowerbed

Sizes: homes 3x3x3; raw 3x3 to 5x5; workshops 3x3x3 or 5x3x4; services 3x3 to 5x5; Keep 7x7x7; wonders 5x5x6; Gatehouse 3x1x3
(stands in a wall line over a road); Watchtower 1x1x4; small things 1x1x1 to 3x1x2.
Fields: Name, Description, Cost {good = n}, Coins, Upkeep, People (to unlock), Tier (who works there), Workers, Makes { Good, PerMinute, From? },
Uses { [good] = PerMinute }, Range (services, in steps along roads), Serves (a need), Homes, Stock, Place, Fit, Group (as above), Order,
Mood, QuakeGuard, FloodDrain, Fragile, Defence, Culture, CulturePoints, Decor, Hangs.

Productivity of a building = connection x workers x goods in stock x weather x health; players must be able to see which one is missing.

## People (`Config/PeopleConfig`, owner "sim")

Four ranks: Settlers, Crafters, Guildfolk, Courtiers. Each lives in a House of that level, works in buildings of its Tier, pays
coins, and has needs. Goods: Settlers water, mushrooms or fish; Crafters also bread, cloth, soap; Guildfolk also stew, ale, tools;
Courtiers also jewels. Services: Market; Tavern, School; Bathhouse, EchoHall; Keep. When every need of a home is met for a while
its people ask to rise: the player pays planks, bricks or tools and the house gets its next level. Needs that stop being met make
people unhappy and slow, never a sudden collapse. Several hundred people in a full kingdom.
The castle: Keep, closed walls, towers, gatehouse and a moat of water around them give a castle rank with its own rewards and defence.

`TownState` second version: Land, Buildings (with Level, Turn), Goods, Limits, Rates { [good] = { In, Out } } per minute, Coins, People
{ [rank] = number }, Workers { [rank] = { Free, Needed } }, Needs { [rank] = { [need] = share 0..1 } }, Castle { Rank, Walls, Moat },
Power, Expeditions, plus what is still used of the first version. Per building only what clients need: `Work` 0..1 and `Lacks`
("Road" | "Workers" | "Weather" | "Room" | a good | nil). State is sent as changes, not whole, once it gets big.

## The Deep (owner "deep")

A mine under the island, far below it in the same server, entered from a stair in the meadow and with the Deep button. A hero
with settlers and soldiers goes down, not the golem: DEEP.md, "Parties".
- **Camp**: safe, warm, no mobs. Lift, chest where the haul is banked, anvil where the golem gets stronger, a map of the levels.
- **Levels** 1..5, each deeper, darker and richer: big caves and tunnels for giants, veins to break with the pick (hit, crack, burst,
  pieces fly to you), some cave-ins to dodge. New rocks and mobs after a while; the way changes from day to day.
- **Mobs**, original, readable, and all telegraph: small ones in packs, one that shoots, one that hides as an ore vein, a big slow one,
  and a boss on level 5. They come more often the longer one stays, so a player has to stay awake.
- **Risk**: a bag with room for so much. Bank it at a lift. Knocked out: half of the bag stays behind for a few minutes, golem wakes in
  the camp. The town is never hurt in the Deep.
- **Power** (`Config/PowerConfig`), bought at the anvil with iron, gems and tools: Skin (base health), Fists, Pick, Bag, Core (recovery).
  Many small steps, each a bit dearer. It counts in fights on Battle Isle too, softened so that a new golem still has a chance.
- Everybody is the same size down there.
- Contract: `TownService:Deposit(player, goods): goods` (what fitted), `TownService:GetPower(player): { [string]: number }`,
  `TownService:BuyPower(player, id): (boolean, string?)`.

## Expeditions (owner "sim", screens "ui")

From the WayfarersHall: choose a place, how many free people, and for how long (15 minutes to 8 hours). Safe: everybody comes back.
Clearly slower than playing: about a fifth of what the same time in the Deep gives. They go on while the player idles or is away.
Rules are in `Sim/Expeditions`. `Left` changes all the time and is only sent with whole states; clients count down themselves.

## Boarding (third round, after the city)

Barracks turn weapons, food and coins into soldiers: Spears, Archers, Climbers. On Battle Isle golems still fight, and soldiers are
sent over when two golems are close: ropes fly, soldiers land on a shoulder, the back or a foot and walk the real roads and tunnels
towards the heart. Gates, towers, walls, moats and the defender's own soldiers slow them, and so does a cleverly dug cave. Holding the
heart long enough takes the gemstone and wins the fight. The town is whole again afterwards.
Soldiers are `KingdomState.Army`, trained with the remote `Train` (kind) and cleaned by `BoardingSim.CleanArmy` when loaded.

## Speed

A full kingdom must run on phones. Only the district in view of the building camera is drawn in full; everything else in few parts.
Budgets for the own golem, with people, land and buildings: high 1500, medium 700, low 380 parts; other golems 250, 120, 60.
The simulation steps a kingdom of 150 buildings in under 1 ms.

## Files and names (wins over names used further up)

New modules stand beside the old ones until everything is joined: `KingdomTypes` (state and events), `Config/GridConfig`,
`GoodsConfig`, `CityConfig`, `PeopleConfig`, `PowerConfig`, `ExpeditionConfig` (sim writes it), `Shared/Grid`, `Sim/KingdomSim`.
`KingdomSim` (pure): `new(townId, name)`, `Step(state, sensors, dt): { KingdomEvent }`, `CanBuild/Build(state, kind, grid, plot, turn)`,
`CanPaint/Paint(state, grid, cells, tool): (number, string?)`, `Rise(state, buildingId)`, `Repair`, `RepairCost`, `Remove`,
`Send(state, place, people, seconds)`, `Unpack(state, expeditionId)`, `PowerCost(state, id)`, `BuyPower(state, id)`, `Deposit(state, goods): goods`,
`CastleOf(state)`, `PickGolem`, `Export`, `Import` (also takes a first-version save: people, golem, culture, discoveries kept,
buildings paid back in goods), `Away(state, seconds)`. Every action returns `(boolean, string?)` with a reason a child understands.

Remotes (client to server): `Paint` (grid, cells <= 40, tool), `Build` (kind, grid, plot, turn), `Rise`, `Repair`, `Remove` (id), `SendExpedition`
(place, people, seconds), `Unpack` (id), `PickGolem`, `BuyPower` (id), `DeepEnter`, `DeepLeave`, `DeepHit` (direction), `DeepDash`.
Server to client: `TownState` (whole state, on join and every 20 s), `TownChange` (townId, patch: only the top-level keys, buildings and
grids that changed), `TownEvent`, `DeepState`, `DeepEvents`.

## Second round (2026-12-24, evening): bigger, slower digging, floors. This section wins over everything above.

Rafael: "i want to scale to be a lot higher"; "build floors and levels after digging out so that they wont make mistake and its
irreversible"; "i want the digging to take time not have it be automatic", "since they are able to build on top of the golem".

**Scale.** GridConfig.Cell is 0.046: twice as many cells each way, 7,432 in all (chest 40 x 40). Buildings keep their Fit in cells, so
they are half as wide on the body. The golem grows bigger too (TownConfig.Tiers, agent "deep"). A full kingdom has up to 400 buildings
and well over a thousand people. Part budgets do not grow.

**Cave cells**: "0" rock, "1" dug, "2" dug with a floor under it. A building in a cave stands on rock or on floors: under each cell of its bottom
row there is rock, or that bottom cell is "2". People walk in every dug cell as before (ladders come by themselves). New tools:
`Floor` ("1" to "2"; 1 Wood for each 4 cells, never in the heart, not under or in a building except where it keeps standing) and `Clear` in a cave ("2" to "1", refused with a reason while a
building stands on it). `Fill` works on "1" and "2" without a building; it is quick and free. Everywhere in the code "dug" means "not 0": use Grid.IsDug(cells, cell).

**Digging takes time.** `KingdomState.Marks: { [GridId]: { number } }`: cells the player wants dug, in the order they were marked, at most 600 in all.
`Paint` with `Dig` only marks (what is already marked or dug is left out); `Unmark` takes marks away; both are free. Each step the people dig marked cells that
touch dug space, oldest first: `KingdomState.DigRate` cells per second (shown to the player) from free workers, tools in stock and the Pick power, slower far from the heart and in
limbs. The first 40 cells of a new kingdom go at 6 a second; later about 0.5 to 4 a second. The rest goes on while the player builds elsewhere, and while
they are away. `Digging: { Grid, Cell, Share }?` is the cell being worked on now. A cell that is done gives what it hid and is told as the event
"Painted" with Id "Dig" (Grid, Cells), several at once. Marks are allowed on rock that touches nothing yet, but only where Grid.CanDig would allow it once reached.
Marks that the digging never comes to (no way of marks leads there from a room, or the rock holds up a building) stay marked: `Ui/CityReach` finds them as
the rules would (flood from the marks that Grid.CanPaint lets be dug now, through the marks beside them; tests/ui_run compares it with KingdomSim.Step), the
line that counts what is left says "Nobody can get to these 12 squares yet. Dig a way from a room." and counts only the others for its time, a stroke of
nothing else is told so at once, and they wear small red locks over the chalk (`CityUiConfig.StuckSigns` at most).

**Tools** are now "Dig" | "Unmark" | "Fill" | "Floor" | "Road" | "Water" | "Wall" | "Clear".

**Undo** (client): the last 20 strokes; undoing asks the server for the opposite (Unmark, Fill, Clear, the former tool). Not for what buildings stand on.

Who does what: soldiers thread: Shared/Grid, GridConfig, grid tests, KingdomMaker, Boarding on the new grid. Expeditions thread: KingdomSim and Sim/Kingdom (marks, digging, save, requests, pace,
150 to 400 buildings), KingdomTypes, StateService/TownService/KingdomPatch for marks. Deep thread: body size (Tiers, BodyConfig, camera distances, speeds, world and battle sizes that depend on it).
In the lead's thread: City/* (drawing, people who dig, 400 buildings in budget), Ui and controllers.

**Sizes** (agent "deep"). Tiers are 4, 5.5, 7.5, 10.5 and 14: a new golem is 21 studs tall, a full-grown one 73, twice the largest before.
Speed grows with the root of the size (RunSpeed 58 to 108; outside fights and the Deep half of that, `WorldConfig.StrollShare`), so a giant feels heavy. Fights have sizes of their own: `BattleSim.BodySize` maps
4..14 onto 8..14 (`BattleConfig.Rules.Size`), which is exactly twice the old 4..7. The isle, reach, pushes, shots and speeds are twice as big
too, so a fight keeps its old length and balance. `BodyService:HoldScale(player, scale, true)` sets such a size at once, before a teleport.
The Deep holds everybody at 4. Old Moss is 8 (`WorldConfig.OldMoss.Scale`).

## City planning

Rafael, 2026-12-25: "have it so that the city planning can be done in a good way". The aim: a player lays out a street or a
quarter in a few strokes, sees beforehand whether it will work, and can change their mind for free. Simple at the start: a
new player sees none of the extra keys until they are useful (`CityUiConfig`, by how many people have ever lived here).

### Plans (rules)
- `KingdomState.Plans: { Plan }?`, `Plan = { Id: number, Kind: string, Grid: GridId, Plot: number, Turn: number }`, in the order they were
  planned, at most `TownConfig.Kingdom.Planning.MostPlans` (60); nil when there are none. `Id` comes from `NextId`, and the building
  that is made of a plan keeps it. `PlansWait: boolean?` true = laid out only, nothing is built yet (nil otherwise).
- A plan costs nothing. It needs room as a building does (`Grid.Fits`, other plans count as taken) and a kind that is open by
  people and culture (`OnlyOne` counts plans too). Goods and coins don't matter.
- `KingdomSim.Step` builds plans in order, at most one each `Planning.Seconds` (1). A plan that can't be paid yet keeps what it
  waits for: later ones go first only if they leave enough of every good and coin it needs. What a later plan does not cost itself
  never holds it up. A plan whose price the stores can't hold yet saves up for nothing, so it does not block the storehouse behind it.
  What the player builds or paints by hand does not wait, and plans are not in its way.
- A plan that has no room any more (something else was built, moved or painted there, or the one Keep there may be was built
  elsewhere) goes away at the next step with an event `PlanLost` (Id = Kind, Grid, Cells = { its plot }, Amount = its Id).
- Plans are saved (a broken entry in a save is dropped, a doubled Id is given anew) and sent only to their own player: with every
  patch of view "Mine" (`Cleared` when the last one is gone), never with view "Theirs", and the whole state for the others is
  `KingdomPatch.Outside(state)`, without them. While the player is away a long time (`SaveConfig.AwayFromSeconds`) the people begin
  every plan the stores pay for, in order, and it is nearly done like other sites; after a short time the first step does it.
- `KingdomSim.CanPlan(state, kind, grid, plot, turn): (boolean, string?)`
- `KingdomSim.Plan(state, kind, grid, plots, turn, now): (built: number, planned: number, reason: string?)`: a row of up to
  `Planning.MostRow` (12) plots at once; a longer one is refused whole. With `now`, each is built if it can be paid at this moment and
  planned if not; else all are planned. `reason` is the first reason why some of them could be neither.
- `KingdomSim.Unplan(state, ids: { number }?): number`; without ids all of them.
- `KingdomSim.SetPlansWait(state, wait: boolean)`

### Moving (rules)
- `KingdomSim.CanMove(state, id, grid, plot, turn): (boolean, string?)`, `KingdomSim.Move(...)`, the same results. Free, at any time, also to
  another district, for buildings and sites. Id, level, health, progress, rise, soldiers and people stay. The building itself does not
  count as being in the way; everything else that `Build` asks of a place is asked (open district, sky or rock, a gate's road, a
  dock's water). Plans are not in the way and are lost under it. Where it stands already is no move. Event `Moved` (BuildingId, Grid).
  For caves: only where it fits without digging first; the turn is 0 there.
- Whom the services reach is right at the next step (`Layout.Moved`), without looking up the whole town again.

### Seeing what a place is worth (rules, pure and cheap, no change to the state)
- `KingdomSim.Cover(state, kind, grid, plot, turn, moving: number?): { Homes: { number }, Fresh: number }` for kinds with `Serves` and
  `Range`: ids of the homes it would reach along the roads from there, in rising order, and how many of them no service of that
  sort reaches yet (sites count as services). `moving`: the Id of the building in the hand when one is being moved; it then does not
  count as already serving. Empty where no road joins the place to the town, as the real building would reach nobody.
- `KingdomSim.Around(state, grid, plot, turn): { [string]: boolean }` for a house there: which services (`Serves`) would reach it.
- Both look along the roads once (`Grid.NearFrom`, `Grid.NearSome`): under 1 ms on average and about 2 ms at most in a town of 370
  buildings in the luau CLI; the first call after land or buildings changed takes about 6 ms, because Grid looks at all roads again.

### Remotes (all rate limited and checked)
- `Plan(kind, grid, plots: { number }, turn, now: boolean)`, `Unplan(ids: { number }?)`, `PlansWait(wait: boolean)`, `Move(buildingId, grid, plot, turn)`.
  Refusals come as `Notify` "Bad" as for `Build`; a row of which only a part could be laid out comes with the reason as "Info".
  Not during a fight or in the Deep, as `Build`.

### Screens
- Open districts (Kind "Deck") are seen as a city that fills the screen, with small controls at its edges (`CityLayout.City`); caves keep the
  panel beside the rock (`CityLayout.Build`). At least 65% of a phone's screen is free with nothing open, 55% with a thing in hand.
  - On top one slim line: goods, the request as a picture with a few words (a tap unfolds it with "Show me"; for a new player it unfolds by
    itself), Done. Undo, redo, map, north and check stand small on the left. The round tools stand on the right of a phone held sideways,
    along the bottom elsewhere.
  - Build opens the groups and one low row of tiles along the bottom and closes them again, as does a tap on empty land. A thing taken into
    the hand leaves only a slim bar; Back brings the tiles again. A brush pressed a second time is put away.
  - A building's card is at most a third of the width or 40% of the height (136 px on very low screens). It changes sides, or the view slides
    or goes further out, so that its building stays in sight (`Act.showBeside`, `CitySight.Away`).
  - A finger points at what it sees: the nearest building's body along the ray (`CitySight.Building`), else the ground.
  - Signs are small, and from far away only those that tell of trouble are left. The lines of the grid show softly only around the thing or
    brush in hand (`CitySight.Lines`), and are drawn by the screens, not by the renderer.
- With a thing in hand: "Build here"; if it can't be paid, the same key is "Plan it: built when the goods are there". From `CityUiConfig.PlanFrom` people a second key "Plan" lays it out without building.
- Rows: homes and small things. With the mouse: press and drag. On touch: a "Row" key on the card, then drag. All of them are seen before the finger lifts, with their number and price. A row follows the road or a straight line, doors to the road.
- Planned buildings are seen as pale sites with a sign, and have a card: cancel, build now. The list "12 planned", with "Build them" / "Wait" and "Clear plans", is on the build screen when there are any.
- A building's card has a "Move" key: the building goes into the hand, the next tap puts it down, Back leaves it where it was.
- Holding a service: homes it would reach light up, and the card says "Reaches 8 homes, 5 of them new". Holding a house: the card shows which services reach the spot.
- "Check" key: signs over every building of the district: fine, slow (and what it lacks), standing still, broken; and a line with the three worst problems.
  Equal ones share a key ("3 Houses / No road"), which leads to the first and with every further press to the next.
- Undo and redo also for building, planning and moving.
- Keys of the planning screens (tests/ui_play plays them): Return, Space or gamepad A held down with a home or small thing in hand draws a
  row while the mouse or the cross moves on, and lays it out when let go (let go on the spot: one, as ever; Backspace or B drops the row).
  C or the right stick's click (ButtonR3): check mode on and off. T: take the building whose card is open in hand to move it (no gamepad key:
  the card's Move key). L or the left stick's click (ButtonL3): with a thing in hand lay it out as a plan, with empty hands open the list of plans.

## Links

Bridges and stairs join the towns on the golem's outside (`Config/LinkConfig`): stairs from each shoulder to the back, a
bridge from shoulder to shoulder, and one from each shoulder to the crown. The player builds and improves them on the
"Bridges" page of the town book, as soon as both towns are open; there is no unlock of their own.

- State: `Links` (link → level), saved and sent like everything else. Remote `BuildLink`, event `Linked`.
- `Grid` treats a built link like a way: roads run on over it, so shops, stores, schools and `Reach` count on both sides.
  Both ends become road and can't be painted over. A town that only a link leads to is reached.
- Level 2 adds stock to every good. It has chains, towers and lanterns, or laid steps.
- `client/City/Links` draws them from `LinkShapes`; a bridge to the crown hangs on the torso and turns after the head, as
  one piece. Others' golems and slow devices get a few plain pieces.
- `Walks` finds ways over tunnels and links alike, part by part of a district; `CityPeople` shows who crosses. Nobody ends
  an errand on a link.
- Over every link in sight somebody free is sent every few seconds (`CityPeople` sendOver, `Walks.Over`), from both ends in
  turn: with goods to a store or workshop, to a shop, or to a neighbour.
- `KingdomMaker` gives Old Moss and rivals every link that their streets lead to.
- Raiding soldiers (`BoardingSim`) don't use links yet.
- Links with `Own` lead to the shelves in packed rock and come with them (DESIGN.md, "Shelves"). A `Gate` is a door at each end and a
  way inside the rock: `DeckLand` draws the doors, and who goes through is not to be seen between them.

Where the ways into the caves come out on a deck stands a stone gate with shut doors (`LinkShapes.Gate`).
