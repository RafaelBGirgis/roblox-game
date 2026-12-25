--!strict
-- The tiny people of the kingdom (client/City/Walks and CityPeople). Lengths are body units unless they say cells;
-- speeds are units per second. What they do follows the economy of KingdomState.
local rgb = Color3.fromRGB

export type Act =
	"Door" -- through a front door and out of sight
	| "Way" -- into a tunnel to the next district
	| "Link" -- over a bridge or stairs to the next district (LinkConfig)
	| "Rope" -- over the edge of the golem and down
	| "Idle"
	| "Heart"
	| "Hoe"
	| "Hammer"
	| "Pick"
	| "Dig" -- at a marked cell of rock
	| "Fish"
	| "Water"
	| "Drill"
	| "Guard"
	| "Look"
	| "Sleep"
	| "Read"
	| "Sit"
	| "Swing"
	| "Party"
export type Use = { Act: Act, Up: number?, Out: number }

-- What people do at the small things, and where: `Out` in cells from the middle towards the viewer or the road, `Up` in cells.
local Uses: { [string]: Use } = {
	Bunk = { Act = "Sleep", Up = 0.35, Out = 0.3 },
	Bookshelf = { Act = "Read", Out = 0.8 },
	LongTable = { Act = "Sit", Out = 0.8 },
	Pond = { Act = "Sit", Out = 1 },
	Fern = { Act = "Water", Out = 0.8 },
	Flowerbed = { Act = "Water", Out = 0.8 },
	Bench = { Act = "Sit", Out = 0.35 },
	Tree = { Act = "Look", Out = 0.8 },
	GlowCaps = { Act = "Look", Out = 0.8 },
	Statue = { Act = "Look", Out = 1 },
	CaveLamp = { Act = "Look", Out = 0.9 },
	Banner = { Act = "Look", Out = 0.9 },
	Swing = { Act = "Swing", Up = 0.35, Out = 0 },
	Fountain = { Act = "Party", Out = 1 },
	DreamGarden = { Act = "Look", Out = 2.4 },
}

-- What the workers of a building are seen doing. Fields are worked in the middle of the plot, everything else in front.
export type Labour = { Act: Act, Field: boolean? }
local Labours: { [string]: Labour } = {
	GrainFarm = { Act = "Hoe", Field = true },
	HerbGarden = { Act = "Water", Field = true },
	TreeNursery = { Act = "Hoe", Field = true },
	MushroomCellar = { Act = "Water" },
	FishingDock = { Act = "Fish" },
	Quarry = { Act = "Pick" },
	ClayPit = { Act = "Pick" },
	CoalPit = { Act = "Pick" },
	OreMine = { Act = "Pick" },
}

-- How a good looks in somebody's arms, in body heights
export type Load = { Shape: "Block" | "Ball" | "Cylinder", Size: Vector3 }
local v = Vector3.new
local CRATE: Load = { Shape = "Block", Size = v(0.5, 0.36, 0.36) }
local SACK: Load = { Shape = "Ball", Size = v(0.46, 0.46, 0.46) }
local BARREL: Load = { Shape = "Cylinder", Size = v(0.5, 0.38, 0.38) }
local BEAM: Load = { Shape = "Block", Size = v(1.15, 0.16, 0.2) }
local Loads: { [string]: Load } = {
	Water = BARREL,
	Ale = BARREL,
	Stew = BARREL,
	Wood = { Shape = "Cylinder", Size = v(1.15, 0.24, 0.24) },
	Planks = BEAM,
	Iron = { Shape = "Block", Size = v(0.62, 0.18, 0.26) },
	Weapons = { Shape = "Block", Size = v(1.2, 0.1, 0.24) },
	Grain = SACK,
	Flour = SACK,
	Wool = SACK,
	Coal = SACK,
	Herbs = SACK,
	Mushrooms = SACK,
	Gems = { Shape = "Ball", Size = v(0.3, 0.3, 0.3) },
	Jewels = { Shape = "Ball", Size = v(0.28, 0.28, 0.28) },
}

-- What the four ranks wear. `Wide` is the coat's width at the hem and `Long` its height, in body heights.
export type Clothes = {
	Coats: { Color3 },
	Trim: Color3, -- sleeves
	Hats: { Color3 },
	Hat: "Straw" | "Cap" | "Beret" | "Crown",
	Wide: number,
	Long: number,
}
local Clothes: { [string]: Clothes } = {
	-- Undyed wool and straw hats
	Settlers = {
		Coats = { rgb(176, 138, 92), rgb(150, 150, 104), rgb(196, 160, 118), rgb(134, 116, 98) },
		Trim = rgb(222, 204, 170),
		Hats = { rgb(238, 200, 110), rgb(224, 184, 98) },
		Hat = "Straw",
		Wide = 0.36,
		Long = 0.54,
	},
	-- Bright shirts and caps
	Crafters = {
		Coats = { rgb(66, 134, 206), rgb(224, 100, 70), rgb(82, 164, 116), rgb(232, 168, 62) },
		Trim = rgb(246, 238, 220),
		Hats = { rgb(110, 76, 56), rgb(72, 78, 98) },
		Hat = "Cap",
		Wide = 0.38,
		Long = 0.56,
	},
	-- Long robes in deep colours, and berets
	Guildfolk = {
		Coats = { rgb(126, 44, 74), rgb(34, 92, 104), rgb(78, 62, 138) },
		Trim = rgb(236, 184, 82),
		Hats = { rgb(236, 184, 82), rgb(206, 74, 86) },
		Hat = "Beret",
		Wide = 0.46,
		Long = 0.6,
	},
	-- White and gold down to the ground
	Courtiers = {
		Coats = { rgb(250, 246, 238), rgb(240, 214, 236), rgb(206, 226, 250) },
		Trim = rgb(255, 204, 70),
		Hats = { rgb(255, 204, 70) },
		Hat = "Crown",
		Wide = 0.54,
		Long = 0.62,
	},
}

export type Quality = {
	People: number, -- on the own golem, residents, soldiers and sheep included
	Parts: number, -- for all of them together
	Full: number, -- at most so many are drawn whole
	Residents: number, -- at most so many named people at once
	Others: number, -- figures on each of the nearest other golems
	OtherTowns: number,
	Ladders: number, -- parts for ladders and ropes
	Bubbles: number,
	Rate: number, -- moves per second of those drawn whole; the others take half
}

local CityPeopleConfig = {
	Quality = {
		High = {
			People = 50,
			Parts = 150,
			Full = 14,
			Residents = 8,
			Others = 6,
			OtherTowns = 2,
			Ladders = 60,
			Bubbles = 4,
			Rate = 60,
		},
		Medium = {
			People = 26,
			Parts = 70,
			Full = 6,
			Residents = 5,
			Others = 4,
			OtherTowns = 1,
			Ladders = 30,
			Bubbles = 3,
			Rate = 60,
		},
		Low = {
			People = 20,
			Parts = 40,
			Full = 3,
			Residents = 3,
			Others = 0,
			OtherTowns = 0,
			Ladders = 14,
			Bubbles = 2,
			Rate = 30,
		},
	} :: { [string]: Quality },
	FullParts = 5, -- coat, head, hat, arms and what they carry
	SomeParts = 2, -- coat, and head or load
	SortSeconds = 0.5, -- who is near is looked at this often
	KeepShare = 0.8, -- somebody drawn whole stays so until others are this much nearer

	-- How many
	PerVisible = 1.6, -- people of the town per figure
	Least = 4,
	CastPerFrame = 2, -- new figures at most
	PlanSeconds = 3, -- errands are planned anew at most this often
	GraphsPerFrame = 1, -- districts whose ways are worked out anew
	GraphSeconds = 0.7, -- and none more often than this, however fast they dig

	-- Who is who among the figures from Blender (CityMeshes/People): <kind>_<level>_, then one of so many variants
	Figures = {
		Settlers = { Kind = "Settler_1_", Grown = 2, Child = 3 },
		Crafters = { Kind = "Crafter_1_", Grown = 2, Child = 3 },
		Guildfolk = { Kind = "Guildfolk_1_", Grown = 2, Child = 3 },
		Courtiers = { Kind = "Courtier_1_", Grown = 2, Child = 3 },
		Traveller = { Kind = "Carrier_1_", Grown = 3, Child = 3 },
		Sheep = { Kind = "Sheep_1_", Grown = 3, Child = 3 },
	} :: { [string]: { Kind: string, Grown: number, Child: number } },
	-- Soldiers are armed better as their people rise
	SoldierFigures = {
		Settlers = "Soldier_1_1",
		Crafters = "Soldier_3_1",
		Guildfolk = "Soldier_5_1",
		Courtiers = "Soldier_5_1",
	} :: { [string]: string },
	-- Named people by their hat
	ResidentFigures = {
		Wide = "Settlers",
		Cap = "Crafters",
		Hood = "Crafters",
		Flower = "Settlers",
		Tall = "Guildfolk",
		Crown = "Courtiers",
	} :: { [string]: string },
	CoatTint = 0.16, -- how much of a coat's own colour lies over the painted figure
	ResidentTint = 0.26,

	-- A body, in units: a cottage is 0.14 high, a cell 0.046, and a tunnel may be one cell high
	Height = 0.04,
	Skins = { rgb(255, 219, 186), rgb(234, 186, 142), rgb(190, 132, 92), rgb(128, 86, 62), rgb(248, 204, 160) },
	ChildSize = 0.68,
	ResidentSize = 1.14,
	HatRoom = 1.24, -- how much higher than their body a resident is with a hat on
	NameWithin = 4.5, -- units from the camera in which a resident's name shows
	Soldier = { Coat = rgb(176, 52, 52), Trim = rgb(236, 224, 200), Hat = rgb(150, 158, 176) },
	Traveller = { Pack = rgb(150, 104, 62) }, -- on the back of those who set out

	-- Walking
	Walk = 0.07,
	PanicSpeedup = 3.2,
	Hurry = 2.1,
	ChildHurry = 1.5,
	RainHurry = 1.45,
	LoadSlow = 0.85,
	CartSlow = 0.75,
	Climb = 0.8, -- share of the walking speed
	SideSpeed = 0.08, -- units per second towards the viewer or away
	RoadLane = 0.24, -- in cells to the right of the middle: they pass each other
	RoadSpread = 0.14, -- and some walk nearer to the middle than others
	Crowded = 0.5, -- people per cell of ground at most
	Lane = 0.115, -- in a cave they walk this far out from the middle, in front of the houses
	LaneSpread = 0.012,
	LadderOut = 0.135,
	ClimbOut = 0.152,
	DeepIn = 0.03, -- how far back they gather where nothing stands
	OutBeyond = 0.05, -- in front of all rock

	FloodDeep = 0.07, -- how high the water stands in the streets at flood 1; they swim in it
	FloodInside = 1.6, -- times deeper in the caves
	CastShare = 0.04, -- a district with a smaller share of the view gets nobody

	-- Hopping, falling and ducking, as in client/Town/CaveWalk
	HopSeconds = 0.4,
	JumpHeight = 0.02,
	DropSpeed = 0.4,
	DropGain = 1,
	DuckSpeed = 0.8,
	RopeFrom = 8, -- a climb of so many cells gets a rope ladder
	LadderNoise = 3, -- a ladder in front of a house counts as so many cells longer, twice that before its door
	HangRows = 12,
	-- Body units between two neighbouring cells of a deck: a higher step is the edge of a terrace, with a ladder; a lower
	-- one is the slope of a hill or a mountain, a bridge included, and people walk it (tests/grid_test)
	Ledge = 0.12,
	-- On the slope of a mountain (GridConfig.Mountains) their feet are on the ground everywhere, and climbing makes them slow:
	Uphill = 0.9, -- each unit up takes as long as so many more on the level. The shoulder's slope is walked at half the speed
	SlopeCost = 1.6, -- halves of a cell that a cell as high as it is wide counts more, up or down, when they choose their way
	DoorClimb = 6, -- cells further from the front's middle that a door counts for each cell it lies over or under the road
	CartSteep = 0.05, -- body units from cell to cell: a cart takes no steeper road
	-- In a cavern (CAVERNS.md) they walk on open floor as well. A cell off the road, and one beside rock, count as so many
	-- half cells more, so that they keep to the roads and away from the boulders.
	OffRoad = 1,
	BesideRock = 1,
	MouthOut = 2.2, -- cells into the passage out of a cavern before they are out of sight
	TurnSpeed = 11,

	-- Tunnels between districts: seconds out of sight
	WaySeconds = 0.8,
	StairOut = 0.35, -- cells from the middle of the stairs' way towards their landing, where people go up or down
	WayDeep = 0.06, -- the steps down from a deck
	RopeDeep = 0.42,
	RopeOut = 2.4, -- cells from the last ground, past the bushes on the rim

	-- What they do, as shares of the figures. A share without errands goes to the others.
	Shares = {
		Carry = 0.36,
		Work = 0.2,
		Shop = 0.13,
		Serve = 0.07,
		Child = 0.05,
		Herd = 0.03,
		Visit = 0.16,
	} :: { [string]: number },
	-- Over every bridge and stairs somebody is sent this often, and at most so many are on the way over one at a time
	OverSeconds = { 3, 7 },
	OverMost = 3,
	OverShare = 0.35, -- of all people in sight, over all of them
	OverServes = 4, -- shops and stores are so much more often where they go than homes
	DrillMost = 6, -- soldiers in front of one barracks
	DrillShare = 0.2, -- of the figures at most, guards included
	GuardMost = 2,
	WorkersSeen = 3, -- at one building
	UserShare = 0.6, -- of what is made goes straight to a workshop that needs it, if there is one
	Needy = { "Bread", "Fish", "Mushrooms", "Stew", "Cloth", "Soap", "Ale", "Water" }, -- in the shoppers' baskets
	CartShare = 0.4, -- of the carriers whose way is all road
	CartFrom = 9, -- cells at least
	CartLag = 0.045,
	SheepLag = 0.03,
	HerdSheep = 2,
	PartyMost = 4, -- people seen leaving on one expedition
	PartySeconds = 30, -- a return seen later than this is not played
	HeartShare = 0.3, -- of the visits in the heart's cave
	RestDance = 0.25, -- share of the strollers who dance while the golem rests; a festival is for everybody
	RainVisits = 0.3, -- share of the strolls left in the rain

	Uses = Uses,
	Labours = Labours,
	Labour = { Act = "Hammer" } :: Labour,
	Loads = Loads,
	Load = CRATE,
	Clothes = Clothes,

	-- Seconds at a place, from and to
	Stay = {
		Door = { 0.8, 2.5 },
		Way = { 0.8, 0.8 },
		Link = { 0, 0 },
		Rope = { 0, 0 },
		Idle = { 0.6, 2.5 },
		Heart = { 2, 6 },
		Hoe = { 7, 16 },
		Hammer = { 7, 16 },
		Pick = { 6, 14 },
		Dig = { 4, 8 },
		Fish = { 10, 22 },
		Water = { 5, 11 },
		Drill = { 40, 60 },
		Guard = { 30, 50 },
		Look = { 2, 5 },
		Sleep = { 7, 16 },
		Read = { 4, 9 },
		Sit = { 4, 10 },
		Swing = { 5, 11 },
		Party = { 2, 6 },
	} :: { [string]: { number } },

	-- When the player digs
	SeenWithin = 0.35,
	CheerSeconds = 0.9,
	CheerAgain = 9,
	Diggers = 5, -- in one cave
	DigPlaces = 12, -- marked cells at the edge of a cave where they may work at the same time
	DigLean = 0.2, -- cells towards the rock, in a cavern
	DigUp = 6, -- cells over their heads at most
	DigHurry = 1.6, -- times as fast on their way to the rock
	HaulShare = 0.4, -- of those whose rock is dug away: they carry it off, the others take the next one
	Rubble = "Stone", -- what they carry away looks like this good
	DigWithin = 14,
	NewCaveCells = 40,

	-- A bubble over a home whose people miss something
	NeedBelow = 0.6, -- of a need met, 0..1
	BubbleSeconds = 7, -- then other homes have their say
	BubbleWithin = 9, -- units from the camera
	Services = {
		Market = "Market",
		Tavern = "Tavern",
		School = "School",
		Bathhouse = "Bath",
		EchoHall = "Music",
		Keep = "Keep",
	} :: { [string]: string },

	-- Which district the camera looks at
	ViewAngle = 0.62, -- radians from the middle of the picture to its rim
	FocusPower = 1.6, -- how much more the district in the middle gets than the others
	FarRate = 12, -- moves per second of a town far away
	NearWithin = 80, -- studs
}

return table.freeze(CityPeopleConfig)
