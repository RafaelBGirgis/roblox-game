# War: squads, kingdoms and the modes built on them

Rafael, 2026-12-28: "i need some ideas for some pvp and pve . i want to make it an rts with the golems and the kingdoms", then "build all of it and i will
decide what i like". So there are six modes, and Rafael picks later. Every mode can be switched on alone, tried alone and deleted alone.

| Mode | Id | Thread |
| --- | --- | --- |
| War of the Seven Kingdoms, against players and the rival warlord | `Kingdoms` | "Build the kingdom war RTS", which also owns this core |
| Caravan raids | `Caravans` | "Build caravan raids" |
| Golem siege | `Siege` | "Build the giant golem siege" |
| The giants wake | `Giants` | "Build the waking stone giants" |
| Night hordes | `Hordes` | "Build the night hordes" |

The rival warlord is a computer player inside `Kingdoms`, and any mode may use him (`server/War/LordGolem`, `Sim/War/Captain`).

## Battlefields (Rafael, 2026-12-28, 22:46 UTC)

"when it does the rts i would rather have it go a field with the location where we are fighting so make it like mount and blade banner lord", "the rts should not
be in the overworld", and, asked whether to fight as the hero or the golem, "i want to fight at the source of soldiers from the golem". Read as:

1. **Nothing of a war is in the overworld**: no squads, wagons, giants or rings. Where armies stand and travel is shown on the **war map**, a screen.
2. **Every fight is on a battlefield of its own** that looks like the place it is about: its land, its trees, its air, and the castle when a kingdom is attacked.
3. **You fight as your golem, and it is the source of your soldiers.** Its troops wait inside and march out of it, in ranks. When it falls, nobody comes out any more.

There is one battlefield at a time, far out east of the land (`FieldConfig.Middle`). `WarSim`, orders, blows, `Run` and `Kit` work on it as they are described below;
X and Z are those of the field, still in world studs. A mode never looks at `Land` for a height again: it asks the field.

### What a mode does

A mode that is one fight (siege, giants, hordes) has one more function, and nothing else changes for it:

```lua
Field = function(run: Run, player: Player): Battlefield.Spec   -- before Start. The core builds it, brings the players there and only then calls Start
```

```lua
-- Shared/World/Battlefield: pure, the same on the server, on clients and in tests
type Spec = {
	Land: string | { X: number, Z: number }, -- the place it looks like: an id of RealmConfig.Realms or RegionConfig.Regions, or a spot of the overworld
	Flat: number?,      -- studs round the middle that are level and have nothing tall on them; 200 unless said, 420 at most
	Castle: string?,    -- a kingdom of RealmConfig: its castle stands on the east side, its gate looks at the middle
	Night: boolean?,    -- stars, and light enough to see dark figures
	Above: boolean?,    -- seen and played from above, see "Seen from above"
	Golem: number?,     -- size at which the golems of players are held; FieldConfig.Golem unless said. Their towns are on them as usual
	Name: string?,      -- what the cover says on the way there ("The road to Hoarhold"); the name of the place unless said
	Road: number?,      -- half the width of a strip from north to south through the middle that stays free of trees and rocks
}
Battlefield.New(spec): Field
field.Spec ; field.X, field.Z       -- the middle. Always the same: FieldConfig.Middle. The ground there is at height 0
field.HeightAt(x, z): number        -- the ground. Feet, rings and marks go here
field.Radius                        -- so far from the middle one can go; hills close the field in behind that
field.Starts[1], field.Starts[2]    -- { X, Z, LookX, LookZ }: where the golems of a team begin. Team 1 in the west, team 2 in the east
field.Region                        -- of RegionConfig: whose ground, trees and air it has
field.Castle                        -- nil, or { Id, X, Z, Radius (of the yard), GateX, GateZ }
```

- Server: `run.Field`. Client: `kit.Field`. Both are there before `Start`.
- The core moves players to `Starts[team]` when they are added with `run.AddPlayer(player, team)`, holds their size, and brings back place, size and camera
  at the end. A mode that wants them elsewhere teleports them after that.
- Hills, trees and rocks stand outside of `Flat`. Nothing taller than 60 studs stands within 420 studs of the middle but a castle.
- Your own bodies (giant, wagon, tower, gate) go on the field as before: `WarSim.AddBody`, `MoveBody`. Your own kinds of squads too (`Kinds`, `Look = "Mode"`).
  They can come in at any time and from anywhere: `WarSim.AddSquad(war, side, kind, x, z)`.
- `Step` gets every event: `BodyDown`, `SquadLost`, and new `ManLost` (`Squad`, `Amount` men, `X`, `Z`).
- Squads do 18 to 44 studs a second (`WarConfig.Kinds[..].Speed`), a player's golem about 30. A ring of 40 studs needs a warning of 1.5 seconds or more.

### Seen from above (Rafael, 2026-12-29, 04:29 UTC)

Rafael on the battlefields: "this looks not good make it a lot better", "not detailed just better and make it more of a 2d rts", "like age of empires". Harrowmead (`Storm`) is the first; the other modes follow once Rafael has seen it.

A mode asks for it with `Above = true` in its Spec, and needs nothing else. The simulation, the server and the remotes are the same. What changes:

- **Picture**: a fixed slant from high up (`FieldConfig.Above`: Yaw, Pitch, Lens), scrolled with WASD, arrows, the window's edge, the middle button, a finger or the small round map; wheel or two fingers for nearer and further. `client/War/AboveView`, `AboveMap`, the numbers in `Shared/AboveMath`.
- **Choosing**: click or tap a squad, twice for all of its kind, Shift for more, a frame with the left button or a finger that rests. G or the health panel for the golem, a second time looks at it; Space looks at it too.
- **Orders**: right click, or tap, on ground, enemy, gate or golem. R, Z, F, C and the number keys are as before. The golem is a piece like the others (`Shared/GolemLead`): it finds its way, goes for a shut gate first, and stomps and throws by itself at whoever is near. Q and E still work. Nobody walks it by hand, so Roblox's thumb stick is off.
- **Field**: a road from the attackers to the gate, crops in farming country, woods beside the open strip, clear air and brighter ground. The starts, the castle and the ways are those of the same field without `Above`.
- **Soldiers**: `WorldArmy` (`art/world/army.py`), a natural body and a cloth in the side's colour, sizes in `WarConfig.Look.Above`. A new kind of soldier needs a model there, `<Name>` and `<Name>Cloth`.
- **Covered men**: whom a tower, a roof, a tree or a golem covers shines through it in his side's colour (`client/War/Behind`, `FieldConfig.Above.Shine`).
  What has a way through it, or is only light, says so in `AboveMath.Boxes`.
- **Everybody**: All, or 0, chooses all squads, also when they are chosen already.
- **Call** (C) puts those who wait inside where the squads' keys were; no sheet lies over the field.
- **Rocks**: a red spot on the ground shows where the next one lands, from `FieldConfig.Above.AimEarly` seconds before it is ready. It goes for whom the
  pointer is near, then for whom the golem was sent at, then for whoever is nearest. The golem's own throws go there too.
- **Counting**: `WarSim.CanFight(war, side)` leaves out those inside a golem that has fallen.
- A mode's own keys (`kit.Keys`) and things in the world stay as they are. Its own cameras (`kit.Camera`) win over this one.

Tests: `above_test`, and the pages "above" in `war_ui`.

### Troops: soldiers come out of the golem

- `WarSim.SetTroops(war, side, { Spears = 3, Archers = 2 })`: so many squads wait inside the side's golem. The key Call lists them, and calling one
  costs nothing; it marches out of the golem two seconds later. A side without troops calls for supplies, as before.
- `run.AddPlayer(player, team, squads, { Troops = { ... } })`: the same for a player. Without it they get `WarConfig.Troops`.
- Worn squads that stand in peace beside their golem (`Line.JoinAfter`) become whole ones by themselves: those of one kind join up (the smaller one is gone,
  without an event), then men of that kind who wait inside come down to them. Only for sides with troops.
- When a castle's gate breaks, squads of the defenders that nobody has told anything since they came out (`Order.Unasked`) stand in line behind it.
- While the golem is down nobody comes out. `WarSim.CountTroops(war, side)`.

### Ranks, new orders and heart

- `Squad.Form`: `"Line"` (usual), `"Wall"` (close together: half the harm from arrows, slow), `"Loose"` (half the harm from stomps and rocks, weaker by hand).
  `WarSim.Form(war, side, squads, form)`.
- Squads sent to one spot stand in a line. All places are on the same side of the castle's wall as the spot: the line slides along, or its ends come in.
- `{ Do = "Charge" }`: they go for whoever is nearest, anywhere on the field, until told otherwise. Without an enemy they go for the places to take (`AddPlace`), such as the ropes of the siege, at most `WarConfig.ChargeMost` for each; whoever has none waits at `Squad.RestAt`, which a mode may set.
- `Squad.Heart`, 0 to 1: it sinks with every man lost and when their golem falls, and rises in peace. At 0 they run home into the golem: `SquadFled`; those men
  are not lost, they are troops again. Kinds with `Heart = false` (creatures, stone) never run.

### A war with a map and many fights (kingdoms, caravans)

Such a mode has no `Field`. It begins on the war map, which then fills the screen, and starts fights itself:

- `run.Board = { Tokens = { [id]: { X, Z, Icon, Color, Name, Men: number?, ToX: number?, ToZ: number?, Beside: id? } } }`, in studs of the overworld. The core sends it five times a second and
  draws it: armies, wagons, kingdoms (`Realm = true` for a castle). Nobody and nothing stands in the world for it.
- `Tap = function(run, player, id: string?, x, z)`: a player touched a token, or a spot of the land. The map travels by `WarRoute`, as squads did.
- `run.Battle({ Field: Spec, Start: (run) -> (), Step: (run, dt, events) -> () })`: a fight begins. The map stands still, everybody in the run goes to the field, and `run.War` is a
  fresh war there. `run.Battle` returns at once; `Start` is called when the ground is ready.
- `run.EndBattle()`: back to the map. Read who is left (`run.War`, `CountTroops`) before that, and write it into your armies.
- On the client `Update` and `Step` go on in both; `kit.Field` is nil while the map is open.

One battlefield is made and shown to Rafael first (Harrowmead, castle and all); the other lands come out of the same code after that.

**State:** this section is the contract. What is on the branch already is said at the end of this file.

## Rules for every mode

1. **Its own files, and one entry.** `Config/ModeConfig` has one entry for each mode. Everything else is in files of its own:
   `server/Modes/<Id>`, `client/Modes/<Id>`, `shared/Config/Modes/<Id>` (all its numbers), `shared/Sim/War/<Id>*` (pure rules),
   `tests/war_<id>_test.luau`. To remove a mode: delete these and its entry. `On = false`: its files are never even required.
2. **Shared files are not touched.** TownService, KingdomSim, HudController, CityController, MapController and this core stay as they are.
   Something missing in the core? Write to its thread; do not build a second one.
3. **One run on a server at a time**, of one mode. It owns the war screen, the camera of the war and every squad. Others can join it when
   the mode is `Open`. Who is in a run cannot go to Battle Isle, into the mine, into the golem or travel by map until they leave, and nobody who
   is there can join (`ModeService:Refusal`).
4. **Nobody else is touched.** A player who is not in the run cannot be hurt, slowed or robbed by it.
5. **Nothing is lost for good, nothing is saved.** A war is fought with squads of its own; the town, its army, its stores and its caravans
   are not spent. Never add a field to `KingdomState`. What is won goes through `ModeService:Reward`.
6. **Phones.** Everything by tap, keys of 44 px. Server steps at 5 a second. At most `WarConfig.Most.Squads` squads and `Most.Bodies` bodies in
   a run. The core draws the squads and keeps to its budget; a mode adds at most 120 parts of its own (40 on Low), no collisions, no lights
   with shadows, and only meshes that exist already or a `Lazy` set.
7. THEME.md holds: earnest and medieval, no blood. Beaten squads throw up their hands and run home.

## Words

- **Side**: who commands. A player's id is their UserId. The free people of the land are `0`. Sides without a player get `WarSim.WildId(war)`.
- **Team**: sides of the same team never harm each other. All players on one team is a mode against the computer.
- **Squad**: up to `Men` soldiers who move as one. The only thing that takes orders.
- **Body**: one big thing with health: a player's golem, a sleeping giant, a siege golem, a wagon. The core moves the golems of players;
  a mode moves its own bodies with `WarSim.MoveBody`.
- **Place**: a ring on the ground that somebody holds: a kingdom, a pass, a fallen golem's gemstone.

Studs everywhere, X east and Z south. Heights are only for drawing: `field.HeightAt`.

## `Shared/Sim/WarSim` (pure, runs in the `luau` CLI)

```lua
WarSim.New(random: () -> number, kinds: { [string]: WarConfig.Kind }?): War   -- kinds: squads that only this mode has
WarSim.WildId(war): number                                   -- a fresh negative side id
WarSim.AddSide(war, id, { Name, Team, Color: "Blue"|"Red"|..., Supplies: number? }): Side
WarSim.HandOver(war, from, to)                               -- squads, places and supplies of one side go to another
WarSim.RemoveSide(war, id)                                   -- with its squads and bodies; its places go free
WarSim.Enemies(war, sideA, sideB): boolean

WarSim.AddSquad(war, side, kind, x, z, men: number?): Squad? -- kind of WarConfig.Kinds; nil when there is no room
WarSim.RemoveSquad(war, id)
WarSim.AddBody(war, { Side, Kind: string, Name, X, Z, Radius, Health, Damage: number?, Reach: number?, Every: number?, Tag: any }): Body?
WarSim.MoveBody(war, id, x, z)
WarSim.RaiseBody(war, id, health)                            -- a fallen one stands again
WarSim.RemoveBody(war, id)
WarSim.AddPlace(war, { Id: string, Name, X, Z, Radius, Owner: number?, Seconds: number?, Income: number?, Unit: string?, For: number? }): Place
WarSim.RemovePlace(war, id)                                  -- For: only this team may take it

WarSim.Order(war, side, squads: { number }, order: Order): (number, string?)   -- how many obey, or why nobody does
WarSim.Strike(war, side, x, z, radius, damage, only: "Squads"|"Bodies"|nil): number  -- one blow on every enemy within; how many it hit
WarSim.HurtSquad(war, id, damage, by) ; WarSim.HurtBody(war, id, damage, by)
WarSim.Recruit(war, side, kind): (Squad?, string?)           -- costs Supplies, appears beside the side's golem or a place it holds
WarSim.Step(war, dt): { Event }
WarSim.Near(war, x, z, radius, notTeam: number?): ({ Squad }, { Body })
WarSim.Give(war, side, supplies)                             -- more, or less
WarSim.TakeMen(war, squad, many): number                     -- men leave the squad and are the mode's; no loss, nobody runs home
WarSim.CountSquads(war, side) ; WarSim.CountPlaces(war, side) ; WarSim.Men(squad) ; WarSim.CanRecruit(war, side, kind): (boolean, string?)
```

`war.Sides`, `war.Squads`, `war.Bodies`, `war.Places` are dictionaries by id; read them freely, change them only through these functions.

**Orders**: `{ Do = "Move", X, Z }` marches there and fights on arrival. `{ Do = "Attack", Squad = id }` or `{ Do = "Attack", Body = id }` follows it until it is
beaten. `{ Do = "Defend", X, Z }`, `{ Do = "Defend", Body = id }` (goes along with it: guard a golem or a wagon) or `{ Do = "Defend", Place = id }` stays near and
fights what comes within `WarConfig.Guard`. `{ Do = "Capture", Place = id }` goes there, fights who is in the ring and holds it. A squad whose order is done defends
the spot. Long ways go by the roads and bridges (`World/WarRoute`).

**Taking a place**: enemies in the ring have to be beaten first. Then squads that stand in it take it in `Seconds`, faster with more of them. Bodies don't count:
a golem strikes, soldiers hold.

**Damage**: spears beat climbers, climbers beat archers, archers beat spears (`WarConfig.Beats`). Kinds have an extra share against bodies (`Siege`).

**Events** (`{ Kind, Side?, By?, Squad?, Body?, Place?, X?, Z?, Amount? }`): `SquadBorn`, `SquadLost`, `BodyDown`, `BodyUp`, `PlaceTaken` (Side = new owner, By = the one
before), `PlaceAttacked` (once in 15 s), `Struck`. Golem moves: `WindStomp`, `WindThrow` when they begin, `Stomp`, `Throw` when they land (`Body`, `Amount` = radius).
A body at no health is `Down` and stays, unhurt and harmless, until the mode raises or removes it.

## The server: `ModeService` and `server/Modes/<Id>`

```lua
return {
	Start = function(run: Run) end,                 -- build the field: sides, places, bodies
	Join = function(run: Run, player: Player) end,  -- call run.AddPlayer(player, team): makes their side, golem body and first squads
	Leave = function(run: Run, player: Player) end, -- the core has removed the side already
	Step = function(run: Run, dt: number, events: { WarSim.Event }) end, -- 5 times a second, after WarSim.Step
	Ask = function(run: Run, player: Player, action: string, a, b, c) end, -- optional: kit.Ask of a player in the run. Check every value
	Stop = function(run: Run) end,                  -- destroy everything you made
}
```

`type Run = ModeService.Run` (`require(script.Parent.Parent.Services.ModeService)`). Squads that only your mode has: a table `Kinds` in `Config/Modes/<Id>`, with the
fields of `WarConfig.Kinds` (`Damage` is per man and second; `Class` nil stands outside of what beats what). With `Look = "Mode"` the core draws only banner and
health, and gives you `kit.MenAt(squad)`, where its men stand; draw at most three parts for each.

`Run` has `Id`, `Mode`, `War`, `Players: { [Player]: true }`, `Clock` (seconds since the start), `Info: { [string]: any }` (small, plain, yours; clients get it whenever it
changed, twice a second at most), `Services`, `Folder` (server parts of this run go in here; destroyed at the end) and

- `run.AddPlayer(player, team, squads: { string }?, { NoGolem: boolean?, Color: string? }?)`: put the player where they begin (`run.Services.BodyService:Teleport`)
  before this, or the squads stand where the golem was. Without `Join` the core does it, team 1
- `run.GolemOf(player): Body?`
- `run.Tell(payload, player?)`: at once, to `Told` of the client's mode
- `run.Hold(player, on)`: the player's character no longer moves the golem in the war, it makes no moves, and nobody can hurt it (`Body.Safe`): for a player who is
  something else for a while
- `run.Say(text, tone: "Info"|"Good"|"Bad", player?)`: a line on the war screen
- `run.Finish({ Won: { [Player]: boolean }, Title: string, Titles: { [Player]: string }?, Text: string, Coins: { [Player]: number }? })`: ends the run, shows the result, pays

`ModeService:Strike(body, "Stomp" | "Throw", x, z, ready)` lets a golem that no player leads do its moves; `ready` is an empty table you keep for it.

When somebody leaves, or the run ends, the core puts them back where they stood before it, at their own speed. What else you changed on them (`HoldScale`) you undo.

An error in a mode ends its run and takes the players home; it never stops the server.

`ModeService:Go(player, id)` (starts it, or joins it), `:Join(player)`, `:Leave(player)`, `:Now(): Run?`, `:IsIn(player)`, `:Refusal(player): string?`, `:Reward(player, coins, goods?)`.

The golem of every player in a run is a body of `WarConfig.Golem`. With no courage left it sits down for `DownSeconds` and gets up again by itself; a mode
hears `BodyDown`. Its moves, on keys and by touch, are the same in every mode: **Stomp** around it and **Throw** a rock at a spot.

## The client: `ModeController` and `client/Modes/<Id>`

The core draws squads, banners, rings, health, the bar with the squads, the orders by tap, the war map, the clock and the result. A mode only says what is special:

```lua
return {
	Start = function(kit: Kit) end,                 -- kit.Folder: parts of yours, destroyed at the end
	Update = function(kit: Kit) end,                -- new state: kit.War (what WarView.Read gives), kit.Info
	Step = function(kit: Kit, dt: number) end,      -- each frame, optional
	Events = function(kit: Kit, events: { any }) end, -- optional
	Told = function(kit: Kit, payload: any) end,    -- optional: run.Tell
	Stop = function(kit: Kit) end,
}
```

- `kit.Goal(text, share: number?)`: the line at the top of the screen: what to do now, and how far it is
- `kit.Clock(seconds: number?)`: counts down beside it
- `kit.Marks({ { Id, X, Z, Icon, Color, Text? } })`: signs of yours on the war map; in the world a mode draws its own
- `kit.Hint(text?)`: what to do first, at the foot of the war map that fills the screen, until it is done; nil takes it away. While that map
  is open the camera looks at the sky, so that the hidden world costs next to nothing
- `kit.Notes({ [id] = { Text, Color } })`: a word under signs of `run.Board`, for this player only; `{}` takes them away
- `kit.BodyAt(id): CFrame?`: where a body is drawn right now, smoothly between two messages. The core draws a ring and health for each body;
  the thing itself (wagon, giant) is the mode's, unless it is a player's golem
- `kit.Root`: a frame for a screen of your own, over the war screen; nothing may cover the bar with the squads
- `kit.Free(): { X, Y, W, H }`: the part of it that stays free, at least 172 x 176 px on phones, held upright or sideways (only the smallest, 320 px wide and upright, has 138 px of height): a column at the left edge. Ask again
  when `kit.Root` changes its size
- `kit.Ask(action, a?, b?, c?)`: numbers and strings of at most 40 letters, to `Ask` of the server's mode
- `kit.Keys({ { Id, Text, Icon?, Color? } }, onPress: (id) -> (), hideMoves: boolean?)`: up to four keys of yours beside Stomp and Throw, or instead of them; `{}` takes
  them away
- `kit.Camera(fn: ((dt: number) -> CFrame?)?)`: your camera, each frame; nil gives it back
- `kit.ColorOf(side): Color3` ; `kit.MenAt(squad): { CFrame }` ; `kit.Me`: this player's side

## Trying a mode alone

- In the game: the key **War** opens one sheet with every mode that is on. In the finished kingdom (`finished.project.json`) all of them are open.
- In Studio, on the server: `workspace:SetAttribute("TryMode", "Kingdoms")` starts it at once for everybody; `""` ends it.

## Who changes what

Only "Build the kingdom war RTS" changes `WarSim`, `WarConfig`, `ModeConfig` (but for your own entry), `ModeService`, `ModeController`, `client/War/*`. "Build You Are
the Town test" joins branches. A mode with nothing but its own files and its entry can be joined in any order.

## The two wars over the kingdoms

Both are a campaign on the war map; every fight is on a battlefield. Nothing of them is in the overworld.

- **War of the Seven Kingdoms** (`Kingdoms`): two teams with a kingdom each, five free ones. Four held for a minute win; after 15 minutes of the map whoever holds
  more. Players are shared out between the teams. `Warlord Grimstone` leads the team nobody plays, and hands all he has to a player who joins there.
- **Rival warlord** (`Warlord`): everybody together against him. He holds three kingdoms and gathers soldiers faster every minute. Six in his hand lose.
- In both, an army that is beaten flees to the nearest kingdom of its team. A team that holds none then has lost.
- A golem with its soldiers is one army. A tap on a kingdom marches there: to storm it, or to stand in it, where squads come twice as fast. A tap on an enemy goes
  after him. A kingdom that falls sends two squads of its own people along, and puts others on its walls after a while.
- Under every enemy and free kingdom, and enemy armies in the open, stands what a fight there would be like with the soldiers one has now: good odds,
  risky or too strong (`Campaign.Odds`, numbers in `CampaignConfig.Odds`, measured with simulated battles of a beginner). An order that is too strong is
  carried out, with a warning, also when it only becomes so on the way.
- A fight: at a castle (its guards on the walls, without a golem; armies near it take part) or in the open, on the land where they met. On the field team 1 are the
  attackers. The map waits. Sieges by the warlord that no player is near to are counted out in `SiegeSeconds`: time to come and help.
- Files: `Sim/War/Campaign` (the rules, pure), `server/War/CampaignRun` (map, battles and pay), `client/War/CampaignView` (screen), `Config/CampaignConfig` (shared numbers),
  and for each mode its three small files with `Rules`. To remove one mode delete its files and its entry.
- Another mode can have the warlord too, on a battlefield: `LordGolem.New(run, team, start?, numbers)`, then `Step(dt)` five times a second and `Destroy()`.

## State of the battlefields

- 2026-12-28, 23:45 UTC: all of it is built, and one mode uses it: `Storm`, the Battle for Harrowmead (`On`, everybody against Warlord Grimstone in his castle).
  A whole battle was played in Studio on the Mac: 60 fps at Medium, no errors. Not tried: two players, a phone, the war map, nights and the other lands in Studio.
- 2026-12-29: every mode fights on battlefields. The core still can have squads in the overworld (supplies, places, the map with orders), but no mode does.
- Golems are 6.5 on a field (`FieldConfig.Golem`), and a castle's yard has a radius of about 120, its middle 300 east.
- `run.Rise = false` in `Start`: a golem that falls has fallen, and golems don't heal. `Battle.Winner(war)`: a team is beaten when it has neither a golem on its
  feet nor soldiers on the field. `Battle.ShutGate(war, side)`; arrows over the wall do half harm (`Line.Wall`) while the gate stands.
- `run.Finish` on a battlefield: everybody still sees the field for `FieldConfig.Aftermath` seconds (`run.Info.Over` is the title meanwhile, and `Step` goes on).
- Soldiers decide a battle, not two golems that trade blows (`WarConfig.Line`): on a field they hurt a golem more (`ToGolem`), golems hurt each other (`Duel`)
  and soldiers (`Blow`) less. Defenders stand loosely until the gate is broken, and come out at a golem that stands outside and throws.
- On a field the camera looks down more steeply (`FieldConfig.Slope`), and walls and trees before the golem fade (`ClearView`).
- `WarRecruit "All"` lets everybody out, one squad after the other. A computer's golem: `LordGolem.New(run, team, nil, numbers)` with `Captain` and `Troops` or `Men`.
- The war map (`client/War/WarBoard`; played in Studio by the caravan war) opens when `run.Board` is sent and closes when a battle begins.
- A battle on a player's screen: `kit.Field`, the sky and the air of the place (`client/War/FieldSky`), a cover while the ground is made (`WarCover`).
- 2026-12-29, 04:50 UTC: Harrowmead is seen from above. Won in Studio on the Mac by the normal rules with the mouse: 60 fps at Medium, at most about 400,000
  triangles and 440 draws, no errors. Touch and every phone size only in `war_ui`, not on a real phone; not with two players.
