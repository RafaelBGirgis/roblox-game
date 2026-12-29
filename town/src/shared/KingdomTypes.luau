--!strict
-- Shapes of the second version of the town (KINGDOM.md). They replace TownState and TownEvent in Types.luau.
local GridConfig = require(script.Parent.Config.GridConfig)

export type GridId = GridConfig.GridId
export type Rank = "Settlers" | "Crafters" | "Guildfolk" | "Courtiers"
-- "Raise" is only a free stroke (CarveTool): the Paint remote does not know it
export type Tool = "Dig" | "Raise" | "Unmark" | "Fill" | "Floor" | "Road" | "Water" | "Wall" | "Clear"
-- What a free stroke in a cavern does (KingdomSim.Carve): marks rock, marks ceilings, puts rock back, takes marks away; or
-- takes back the last stroke there, which needs no points
export type CarveTool = "Dig" | "Raise" | "Fill" | "Unmark" | "Undo"
export type Goods = { [string]: number } -- keys of GoodsConfig

export type Building = {
	Id: number, -- unique within the town
	Kind: string, -- key of CityConfig
	Grid: GridId,
	Plot: number, -- the middle cell of its ground (deck) or of its floor (cave)
	Turn: number, -- 0..3 quarter turns on a deck; always 0 in a cave
	Level: number, -- House and Keep 1..4, everything else 1
	Health: number, -- 0..1; below TownConfig.BrokenBelow it does nothing until repaired
	Progress: number, -- 0..1 while under construction
	Work: number, -- 0..1, how well it works right now
	-- The main reason why Work is not 1: "Road", "Workers", "Weather", "Room" (the store is full), "Repair", "Coins" (upkeep
	-- not paid), "Mood" (its workers are unhappy), "Shore" for a dock without painted water, or a key of GoodsConfig
	Lacks: string?,
	Rise: number?, -- House only: 0..1 on the way to asking for the next level; at 1 the player may raise it
}

-- A building the player wants, built by the people when the goods are there (KINGDOM.md, "City planning")
export type Plan = {
	Id: number, -- from NextId; the building keeps it
	Kind: string, -- key of CityConfig
	Grid: GridId,
	Plot: number,
	Turn: number,
}

-- People by key of PartyConfig.Kinds; a kind without any is missing
export type Crew = { [string]: number }

export type Expedition = {
	Id: number,
	Place: string, -- key of ExpeditionConfig.Places
	People: number,
	Seconds: number, -- how long it takes in all
	Left: number, -- 0 = back, waiting to be unpacked
	Brings: Goods, -- decided when it sets out
	-- Only of a party in the mine (Sim/Parties)
	Level: number?,
	Hero: string?, -- key of PartyConfig.Heroes
	Crew: Crew?,
	Led: boolean?, -- by its player: it has no clock
	Hurt: Crew?, -- of the crew, who will come home hurt
	Learned: number?, -- experience for the hero, when it is home
}

-- A caravan of this town (TRADE.md, Sim/Trade)
export type Caravan = {
	Id: number,
	Realm: string, -- key of RealmConfig.Realms
	Good: string, -- what it carries there
	Amount: number,
	Back: string, -- "Coins", or the good it brings home
	Pay: number, -- coins agreed on when it set out; goods are bought with them
	Wagons: number,
	X: number, -- where the golem stood when it set out
	Z: number,
	Way: number, -- seconds one way
	Left: number, -- seconds until it is home again: there, market, and back
	Again: boolean, -- sets out anew by itself
	Waits: boolean?, -- at home, until there are goods for another load
}
-- Met: the golem has been at their gate. Fill: 0..1, how much of the wagons' goods they have had lately
export type Dealings = { Met: boolean, Trips: number, Fill: number }
export type Trade = { Caravans: { Caravan }, Realms: { [string]: Dealings } }

-- What is known of the inside of the golem (INNER.md, Shared/Inner): the hidden places that were found, by their key, the
-- heart's level 0..5, and the heart shards found so far
export type Inner = { Found: { [string]: boolean }, Heart: number, Shards: number }

export type KingdomState = {
	Version: number,
	TownId: number, -- UserId, or a negative number for a giant without a player
	Name: string,
	-- Rock: of a cavern only (CARVING.md): one character for each nook, a quarter of a cell: "0" rock, "1" to "4" open, with
	-- the ceiling at that level. Read it with Carve.Rock
	Land: { [GridId]: { Cells: string, Found: string, Rock: string? } },
	Marks: { [GridId]: { number } }?, -- cells to be dug, in the order they were marked; of a storey: cells that get a floor
	-- Of caverns (CARVING.md): nooks to be dug and nooks to be raised by one level, in the order they were painted. Marks of
	-- a cavern follow from Carving: the cells with a marked nook
	Carving: { [GridId]: { number } }?,
	Raising: { [GridId]: { number } }?,
	DigRate: number?, -- cells per second right now
	-- The cell they work on, dug or (on a storey) laid with a floor, and how much of it is done. In a cavern also the nook, and whether its ceiling is raised
	Digging: { Grid: GridId, Cell: number, Share: number, Nook: number?, Raise: boolean? }?,
	Inner: Inner?, -- nil until something was found
	Open: { [GridId]: boolean },
	Buildings: { Building },
	Plans: { Plan }?, -- in the order they were planned; nil when there are none. Only the town's own player hears of them
	PlansWait: boolean?, -- true = laid out only: nothing of it is built until the player says so
	Goods: Goods,
	Limits: Goods,
	Rates: { [string]: { In: number, Out: number } }, -- per minute, smoothed
	Coins: number,
	CoinsPerMinute: number,
	People: { [Rank]: number }, -- fractional while someone is on the way
	Homes: { [Rank]: number }, -- beds
	Workers: { [Rank]: { Free: number, Needed: number } },
	-- Key of GoodsConfig, "Food" (mushrooms or fish) or a service → 0..1 met. Only what this rank asks for by now: people
	-- don't ask for what nobody can build yet. Empty while nobody of that rank lives here.
	Needs: { [Rank]: { [string]: number } },
	Mood: number,
	Castle: { Rank: number, Walls: number, Moat: number }, -- Rank 0..5; shares of the ring round the Keep
	Power: { [string]: number }, -- key of PowerConfig → level
	Mass: { [string]: number }, -- key of MassConfig.Parts → level of packed rock; a part without any is missing
	-- Key of MassConfig.Parts → what stands on the ledges in its rock, from the first on (keys of CliffConfig.Kinds)
	Cliffs: { [string]: { string } },
	Links: { [string]: number }?, -- key of LinkConfig.Links → level of a bridge or stairs; one that is not built is missing
	Expeditions: { Expedition },
	Heroes: { [string]: number }?, -- key of PartyConfig.Heroes → experience
	Gear: { [string]: number }?, -- key of GearConfig.Pieces → how often it was found
	Worn: { [string]: { [string]: string } }?, -- hero → GearConfig.Slot → piece
	Spoils: { Day: number, Bits: number }?, -- who has left gear on this day of the mine, see Sim/Gear.Find
	Hurt: { { Kind: string, Count: number, Left: number } }?, -- of a party in the mine: they rest, for Left seconds
	Trade: Trade,
	Army: { [string]: number }, -- key of BoardingConfig.Trained → soldiers; a kind without any is missing
	Tier: number,
	Culture: { [string]: number },
	-- Kind is a key of KingdomRequestConfig
	Request: { Id: number, Kind: string, Progress: number }?,
	Flood: number,
	Legends: { string },
	NextId: number, -- for buildings, requests and expeditions alike
	Clock: number,
	Residents: { string },
	Discoveries: { [string]: boolean },
	Helped: { [string]: number }, -- region → deeds done there (HamletRules); a region without any is missing
	Golem: string,
	MostPeople: number,
	Totals: { [string]: number }, -- Quakes, FriendSeconds, NightSeconds, Visitors, Mined, MobsBeaten, Deepest,
	-- Finds (bits, see DeepSim.HasFind), Expeditions (those that came back), Dug (cells of rock). Deepest is the deepest level of the Deep; 0 = never went down.
	-- Depth is the deepest floor of the endless depths below them. Caravans that came back; Fights: whole rounds on Battle Isle
}

-- As TownEvent in Types.luau, with Grid instead of District and Good instead of Resource. New kinds: "Painted" (Grid, Cells,
-- Id = Tool), "Rose" (BuildingId, Amount = level), "RankUp" (Id = Rank, the first of them), "CastleUp" (Amount),
-- "ExpeditionBack" (Id = place), "Powered" (Id, Amount = level), "Packed" (Id = part, Amount = level), "Linked" (Id = link, Amount = level),
-- "WantsRise" (BuildingId: its people ask for the next
-- level). "Dug" is gone. "RequestDone" also has Id = the request's Kind. "PlanLost" (Id = the plan's Kind, Grid, Cells = its
-- plot, Amount = its Id): a plan that has no room any more. "Moved" (BuildingId, Grid). "Found" (Grid, Id = a place of InnerConfig, Amount = the
-- cell that found it, Cells = all its cells, Text), "HeartGrew" (Amount = level, Text).
-- In caverns (CARVING.md): "Carved" (Grid, Nooks, Id = "Dig", "Raise" or "Fill"): nooks that changed; "Painted" still tells of the
-- cells that opened or closed whole. "LowRoof" (Building = its Id, Grid, Plot, Level): a house is ready for this level, but the
-- ceiling over it is too low, or the floor of a storey is in the way.
-- Of storeys (STOREYS.md): "StoreyOpened" (Grid): its stairs are built. Floor that was laid is "Painted" with Id = "Floor".
-- "SiteFound" (Id = a site of Destinations, Text = its name): the map can take the golem there now.
-- Trade (TRADE.md), Id = the kingdom: "RealmMet" (Text), "RealmFriend" (Amount = level, Text), "CaravanBack" (Amount = coins; Good and
-- Level = how many of it came along), "CaravansAway" (Amount = coins earned while the player was gone, Text).
export type KingdomEvent = {
	Kind: string,
	Amount: number?,
	BuildingId: number?,
	Cells: { number }?,
	Grid: GridId?,
	Good: string?,
	Text: string?,
	Id: string?,
	Nooks: { number }?,
	Building: number?,
	Plot: number?,
	Level: number?,
}

return nil
