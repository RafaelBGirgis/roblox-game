--!strict
-- Every network remote. src/shared/Remotes.luau (shared with Sky Orchard) creates these.
export type RemoteKind = "Event" | "Function"
export type Direction = "ToServer" | "ToClient" | "Both"

export type RemoteDefinition = {
	Kind: RemoteKind,
	Direction: Direction,
	MaxCalls: number?,
	WindowSeconds: number?,
}

local definitions: { [string]: RemoteDefinition } = {
	-- Server → client
	-- One kingdom, whole: when it appears, after Ready, and every 20 seconds. (state: KingdomTypes.KingdomState)
	TownState = { Kind = "Event", Direction = "ToClient" },
	-- What changed since. (townId: number, patch: KingdomPatch.Patch); use KingdomPatch.Apply(state, patch)
	TownChange = { Kind = "Event", Direction = "ToClient" },
	-- (townId: number, events: { KingdomTypes.KingdomEvent })
	TownEvents = { Kind = "Event", Direction = "ToClient" },
	-- (townId: number)
	TownRemoved = { Kind = "Event", Direction = "ToClient" },
	-- A bridge between two towns opened or closed. (townA: number, townB: number, open: boolean)
	Bridge = { Kind = "Event", Direction = "ToClient" },
	-- Short message for this player. (text: string, kind: "Info" | "Good" | "Bad")
	Notify = { Kind = "Event", Direction = "ToClient" },

	-- (state: Types.BattleState)
	BattleState = { Kind = "Event", Direction = "ToClient" },
	-- (events: { Types.BattleEvent })
	BattleEvents = { Kind = "Event", Direction = "ToClient" },

	-- Client → server
	-- (order: "Board" | "Home", kinds: { string }) — kinds of BoardingConfig.Trained that go over
	BoardingOrder = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- (kind: string)
	Train = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- To clients: (snapshot: BoardingSim.Snapshot), ({ BoardingSim.Event })
	BoardingState = { Kind = "Event", Direction = "ToClient" },
	BoardingEvents = { Kind = "Event", Direction = "ToClient" },

	-- The Deep. To this player: (state: DeepPlace.State, or {} back on the island), ({ DeepSim.Event }), and where the
	-- mobs are (DeepPlace.PackMoves), ten times a second
	DeepState = { Kind = "Event", Direction = "ToClient" },
	DeepEvents = { Kind = "Event", Direction = "ToClient" },
	DeepMoves = { Kind = "Event", Direction = "ToClient" },
	-- The people of the parties on this level (DeepPlace.PackCrew), as often
	DeepCrew = { Kind = "Event", Direction = "ToClient" },
	-- A hero and people of the town set out for the mine: `seconds` 0 leads them, else they go alone for so long, one of
	-- ExpeditionConfig.Seconds. (level: number, hero: string, crew: { [kind]: number }, seconds: number)
	PartyGo = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 4 },
	-- The party screen is open: have the sculptures made that a trip needs. No arguments
	PartyLook = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 10 },
	-- A hero puts on a piece of gear, or takes it off. (hero: string, piece: string, keys of PartyConfig and GearConfig)
	WearGear = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },
	-- The hero's rune. No arguments
	DeepSkill = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 3 },
	-- With a lift, to the camp (0) or to a level. (level: number)
	DeepEnter = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- Go home to the island.
	DeepLeave = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 5 },
	-- (direction: Vector3, level, length 1)
	DeepHit = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	DeepDash = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 2 },
	-- Choose what stone the golem is made of. (kind: string, a key of GolemConfig.Kinds)
	PickGolem = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 5 },
	-- Go to Battle Isle, or back to the peaceful island. (enter: boolean)
	BattleEnter = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 5 },
	-- (move: BattleMove, aim: Vector3 unit direction, holding: boolean for Brace)
	BattleMove = { Kind = "Event", Direction = "ToServer", MaxCalls = 20, WindowSeconds = 2 },
	-- The client is ready for the state of every town.
	Ready = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 10 },
	-- Dig, fill or lay out cells with one stroke. (grid: GridId, cells: { number } at most SendConfig.PaintMostCells,
	-- tool: KingdomTypes.Tool)
	Paint = { Kind = "Event", Direction = "ToServer", MaxCalls = 14, WindowSeconds = 2 },
	-- A free stroke in a cavern (CARVING.md). (grid: GridId, tool: KingdomTypes.CarveTool, points: { Vector2 } at most
	-- CarveConfig.MostPoints, in cells from the grid's corner, rounded by Carve.Snap, radius: number, a place in
	-- CarveConfig.Radius)
	Carve = { Kind = "Event", Direction = "ToServer", MaxCalls = 14, WindowSeconds = 2 },
	-- Build the stairs to a storey over a cavern (STOREYS.md). (storey: GridId, a key of StoreyConfig.Storeys)
	OpenStorey = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (kind: string, a key of CityConfig, grid: GridId, plot: number, turn: number 0..3)
	Build = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- A row of one kind, built at once where it can be paid (`now`) or laid out to be built later. (kind: string, grid:
	-- GridId, plots: { number } at most TownConfig.Kingdom.Planning.MostRow, turn: number 0..3, now: boolean)
	Plan = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- Take plans away. (ids: { number }? at most Planning.MostPlans; nil = all of them)
	Unplan = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- Plans are only laid out, or are built again. (wait: boolean)
	PlansWait = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },
	-- Put a building or a site somewhere else. (buildingId: number, grid: GridId, plot: number, turn: number 0..3)
	Move = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- A house or the Keep gets its next level. (buildingId: number)
	Rise = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- (buildingId: number)
	Repair = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- (buildingId: number)
	Remove = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- (place: string, only letters, people: number, seconds: number)
	SendExpedition = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- Take in what an expedition brought. (expeditionId: number)
	Unpack = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },
	-- A caravan to a little kingdom (TRADE.md). (realm: string, a key of RealmConfig.Realms; good: string and back: string, keys
	-- of GoodsConfig, back also "Coins"; again: boolean)
	SendCaravan = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- Whether it sets out anew by itself. (caravanId: number, again: boolean)
	CaravanAgain = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },
	-- Make the golem stronger. (id: string, a key of PowerConfig)
	BuyPower = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- Pack rock onto a part of the golem, or take some off. (part: string, a key of MassConfig.Parts, more: boolean)
	BuildLink = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 2 }, -- key of LinkConfig.Links
	PackMass = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- Put something on the next free ledge of a part, or clear its last one. (part: string, a key of CliffConfig.LevelsPerLedge,
	-- kind: string, a key of CliffConfig.Kinds, or false)
	SettleCliff = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- Let the heart grow by one level; it needs heart shards from the caves and goods (INNER.md). No arguments.
	GrowHeart = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- Travel to a place that was found. (id: string, a key of Destinations.Places)
	Travel = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- How that goes: "Go", soon the golem jumps; "There", it stands beside the stone; "Stay", it did not work out.
	-- (step: string, id: string)
	Travelled = { Kind = "Event", Direction = "ToClient" },
	-- Look for the way to a spot, for a golem that walks there by itself. (ask: number, sent back with the answer; x: number,
	-- z: number; again: boolean, it got stuck on the last one)
	WalkTo = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	-- (ask: number, way: { number }?, x and z in turn (WalkRoute.Pack), nil when there is none; text: string?, why, or that it
	-- ends short of the spot)
	WalkWay = { Kind = "Event", Direction = "ToClient" },
	-- A deed in the overworld, sent when something changes. (id: string, a key of DeedConfig.Deeds; step: number;
	-- share: number, 0..1 of that step; state: "Going" | "Done" | "Dropped" | "Passed" (left before
	-- anything was done for it) | "Resting"; seconds: number, left for this step, or for the rest)
	Deed = { Kind = "Event", Direction = "ToClient" },
	-- Sit down to build, or stand up again. (sitting: boolean)
	Sit = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 3 },

	-- The hero inside the golem (HERO.md), behind Inside.On(). No arguments: the golem sits down where it
	-- stands and the player walks through the kingdom as its hero; back out again; "my ground is built, let go of me".
	InsideEnter = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	InsideLeave = { Kind = "Event", Direction = "ToServer", MaxCalls = 4, WindowSeconds = 4 },
	InsideReady = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 4 },
	-- To this player. (state: { Inside: boolean, Slot: number, Hero: string }): Slot is the stage's, for Inside.Origin;
	-- Hero a key of InsideConfig.Heroes
	InsideState = { Kind = "Event", Direction = "ToClient" },

	-- War modes (WAR.md). Start a mode, or join the one that runs. (id: string, a key of ModeConfig)
	ModeGo = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 4 },
	ModeLeave = { Kind = "Event", Direction = "ToServer", MaxCalls = 3, WindowSeconds = 4 },
	-- Something only this mode knows (kit.Ask). (action: string, up to three numbers or short strings)
	ModeAsk = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- (order: "Move" | "Attack" | "Defend" | "Capture" | "Charge", squads: { number } at most WarConfig.Most.SideSquads, x: number?, z: number?,
	-- kind: "Squad" | "Body" | "Place" | nil, id: number | string | nil)
	WarOrder = { Kind = "Event", Direction = "ToServer", MaxCalls = 16, WindowSeconds = 2 },
	-- (kind: string, a key of WarConfig.Kinds)
	WarRecruit = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- What the golem does. (move: "Stomp" | "Throw", x: number, z: number)
	WarMove = { Kind = "Event", Direction = "ToServer", MaxCalls = 6, WindowSeconds = 2 },
	-- How squads stand on a battlefield. (squads: { number }, form: a key of WarConfig.Forms)
	WarForm = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- A tap on the war map of a mode that has one. (id: string?, a token, x: number, z: number)
	WarTap = { Kind = "Event", Direction = "ToServer", MaxCalls = 8, WindowSeconds = 2 },
	-- To those in the war: ({ [string]: ModeService.Token })
	WarBoard = { Kind = "Event", Direction = "ToClient" },
	-- To everybody. (state: ModeService.Now): what runs, who is in it, whether you are
	ModeState = { Kind = "Event", Direction = "ToClient" },
	-- To those in the war: (packed: WarView.Packed, clock: number, info: { [string]: any }), (moves: buffer, WarView.ReadMoves),
	-- ({ WarSim.Event }), (payload: any, run.Tell), (text: string, tone: string), (result: ModeService.Result)
	WarState = { Kind = "Event", Direction = "ToClient" },
	WarMoves = { Kind = "Event", Direction = "ToClient" },
	WarEvents = { Kind = "Event", Direction = "ToClient" },
	ModeTold = { Kind = "Event", Direction = "ToClient" },
	WarSay = { Kind = "Event", Direction = "ToClient" },
	WarResult = { Kind = "Event", Direction = "ToClient" },
}

for _, definition in definitions do
	table.freeze(definition)
end

return table.freeze(definitions)
