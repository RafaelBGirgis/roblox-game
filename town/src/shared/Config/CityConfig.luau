--!strict
-- Everything that can stand on or in the golem (KINGDOM.md). Fit counts cells: W along the front, D deep on a deck, H high
-- in a cave. Rates are per minute at full work. It replaces BuildingConfig.
local UnlockConfig = require(script.Parent.UnlockConfig)

export type Entry = {
	Name: string,
	Description: string,
	Group: "Homes" | "Raw" | "Workshops" | "Services" | "Defence" | "Kingdom" | "Small",
	Order: number,
	Fit: { W: number, D: number, H: number },
	Place: "Deck" | "Cave" | "Any",
	Cost: { [string]: number },
	Coins: number,
	Upkeep: number, -- coins per minute
	People: number, -- how many must have lived here before it can be built
	Tier: ("Settlers" | "Crafters" | "Guildfolk" | "Courtiers")?,
	Workers: number,
	Makes: { Good: string, PerMinute: number, From: ("Sun" | "Rain" | "Wind" | "Motion" | "Heart" | "Dark" | "Water")? }?,
	Uses: { [string]: number }?,
	Serves: string?, -- a service need
	Range: number?, -- in steps along roads and tunnels
	Stock: number?, -- added to every limit
	Mood: number?,
	QuakeGuard: number?,
	FloodDrain: number?,
	Defence: number?,
	Soldiers: number?,
	Fragile: number,
	MaxLevel: number?,
	Decor: boolean?,
	Hangs: boolean?, -- hangs from a cave's ceiling
	-- Wonders: one of each kind, and only for a people who have lived that way (points of KingdomState.Culture)
	Culture: ("Sun" | "Rain" | "Sea" | "Peak" | "Wind" | "Rest")?,
	CulturePoints: number?,
	-- What its next levels cost, from level 2 on (a House rises as PeopleConfig says). Each level adds the building's share
	-- in TownConfig.Kingdom.LevelGain to its Stock, Range, Soldiers and Defence, and its Upkeep once more.
	Levels: { { Cost: { [string]: number }, Coins: number, People: number } }?,
	Finds: { Good: string, PerMinute: number }?, -- now and then, beside what it makes
	OnlyOne: boolean?,
}

local order = 0
local function entry(
	group: any,
	name: string,
	w: number,
	d: number,
	h: number,
	people: number,
	cost: { [string]: number },
	coins: number,
	text: string,
	more: { [string]: any }
): Entry
	order += 1
	local made: { [string]: any } = {
		Group = group,
		Name = name,
		Description = text,
		Order = order,
		Fit = { W = w, D = d, H = h },
		Place = "Any",
		Cost = cost,
		Coins = coins,
		Upkeep = 0,
		People = people,
		Workers = 0,
		Fragile = 0.6,
	}
	for key, value in more do
		made[key] = value
	end
	return made :: any
end

local function makes(good: string, perMinute: number, from: string?): any
	return { Good = good, PerMinute = perMinute, From = from }
end

local CityConfig: { [string]: Entry } = {
	House = entry(
		"Homes",
		"House",
		3,
		3,
		3,
		0,
		{ Wood = 12 },
		0,
		"A home. It rises when its people have all they need.",
		{ MaxLevel = 4 }
	),

	RainBarrel = entry(
		"Raw",
		"Rain Barrel",
		3,
		3,
		3,
		0,
		{ Wood = 8 },
		0,
		"Catches rain. Fills fastest in a storm.",
		{ Place = "Deck", Makes = makes("Water", 14, "Rain"), Tier = "Settlers", Workers = 1 }
	),
	DripWell = entry(
		"Raw",
		"Drip Well",
		3,
		3,
		3,
		0,
		{ Wood = 12 },
		0,
		"Slow, sure water out of the rock.",
		{ Place = "Cave", Makes = makes("Water", 8), Tier = "Settlers", Workers = 1 }
	),
	MushroomCellar = entry(
		"Raw",
		"Mushroom Cellar",
		5,
		3,
		3,
		0,
		{ Wood = 14 },
		0,
		"Mushrooms love the dark.",
		{ Place = "Cave", Makes = makes("Mushrooms", 10, "Dark"), Tier = "Settlers", Workers = 2 }
	),
	TreeNursery = entry(
		"Raw",
		"Tree Nursery",
		5,
		5,
		4,
		0,
		{ Wood = 10 },
		0,
		"Small trees, cut and planted again.",
		{ Place = "Deck", Makes = makes("Wood", 10, "Sun"), Tier = "Settlers", Workers = 2 }
	),
	Quarry = entry(
		"Raw",
		"Quarry",
		5,
		3,
		3,
		6,
		{ Wood = 20 },
		10,
		"Cuts stone out of your own rock.",
		{ Place = "Cave", Makes = makes("Stone", 5), Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	FishingDock = entry(
		"Raw",
		"Fishing Dock",
		3,
		3,
		3,
		8,
		{ Wood = 20 },
		10,
		"Needs painted water beside it.",
		{ Place = "Deck", Makes = makes("Fish", 7, "Water"), Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	Sheepfold = entry(
		"Raw",
		"Sheepfold",
		5,
		5,
		3,
		14,
		{ Wood = 24 },
		20,
		"Woolly, loud and content.",
		{ Place = "Deck", Makes = makes("Wool", 8, "Sun"), Tier = "Settlers", Workers = 1, Upkeep = 1 }
	),
	ClayPit = entry(
		"Raw",
		"Clay Pit",
		5,
		3,
		3,
		18,
		{ Wood = 24 },
		20,
		"Wet clay from between the stones.",
		{ Makes = makes("Clay", 7), Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	GrainFarm = entry(
		"Raw",
		"Grain Farm",
		5,
		5,
		3,
		24,
		{ Wood = 26 },
		25,
		"Gold in the sun.",
		{ Place = "Deck", Makes = makes("Grain", 13, "Sun"), Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	HerbGarden = entry(
		"Raw",
		"Herb Garden",
		3,
		3,
		3,
		30,
		{ Wood = 20 },
		25,
		"Smells of soap and supper.",
		{ Place = "Deck", Makes = makes("Herbs", 7, "Sun"), Tier = "Settlers", Workers = 1, Upkeep = 1 }
	),
	CoalPit = entry(
		"Raw",
		"Coal Pit",
		5,
		3,
		3,
		30,
		{ Wood = 30, Stone = 10 },
		40,
		"Black, dusty and needed.",
		{ Place = "Cave", Makes = makes("Coal", 5), Tier = "Settlers", Workers = 3, Upkeep = 2 }
	),
	OreMine = entry("Raw", "Ore Mine", 5, 3, 4, 45, { Planks = 16, Stone = 20 }, 60, "Works best in the arms.", {
		Place = "Cave",
		Makes = makes("Ore", 4),
		Finds = { Good = "Gems", PerMinute = 0.2 },
		Tier = "Crafters",
		Workers = 3,
		Upkeep = 3,
	}),

	Sawmill = entry(
		"Workshops",
		"Sawmill",
		5,
		3,
		3,
		10,
		{ Wood = 30, Stone = 6 },
		20,
		"Wood in, planks out. Running turns the saw.",
		{ Makes = makes("Planks", 6, "Motion"), Uses = { Wood = 7 }, Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	Weaver = entry(
		"Workshops",
		"Weaver",
		3,
		3,
		3,
		16,
		{ Planks = 12 },
		30,
		"Turns wool into cloth.",
		{ Makes = makes("Cloth", 5), Uses = { Wool = 6 }, Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	Windmill = entry(
		"Workshops",
		"Windmill",
		3,
		3,
		5,
		26,
		{ Planks = 18, Stone = 10 },
		40,
		"Turns with the wind and with you.",
		{
			Place = "Deck",
			Makes = makes("Flour", 11, "Wind"),
			Uses = { Grain = 11 },
			Tier = "Settlers",
			Workers = 1,
			Upkeep = 2,
		}
	),
	Bakery = entry(
		"Workshops",
		"Bakery",
		3,
		3,
		3,
		26,
		{ Planks = 14, Stone = 10 },
		40,
		"The best smell in town.",
		{ Makes = makes("Bread", 9), Uses = { Flour = 7, Water = 3 }, Tier = "Crafters", Workers = 2, Upkeep = 2 }
	),
	Brickworks = entry(
		"Workshops",
		"Brickworks",
		5,
		3,
		3,
		32,
		{ Planks = 16, Stone = 16 },
		50,
		"Clay and fire.",
		{ Makes = makes("Bricks", 5), Uses = { Clay = 6, Coal = 1 }, Tier = "Crafters", Workers = 3, Upkeep = 2 }
	),
	SoapMaker = entry(
		"Workshops",
		"Soap Maker",
		3,
		3,
		3,
		36,
		{ Planks = 14 },
		50,
		"Bubbles all day.",
		{ Makes = makes("Soap", 5), Uses = { Herbs = 3, Water = 4 }, Tier = "Crafters", Workers = 2, Upkeep = 2 }
	),
	HeartForge = entry(
		"Workshops",
		"Heart Forge",
		5,
		3,
		4,
		64,
		{ Bricks = 20, Stone = 20 },
		80,
		"Your heartbeat works the bellows.",
		{
			Place = "Cave",
			Makes = makes("Iron", 4, "Heart"),
			Uses = { Ore = 5, Coal = 2 },
			Tier = "Crafters",
			Workers = 3,
			Upkeep = 3,
		}
	),
	Toolsmith = entry(
		"Workshops",
		"Toolsmith",
		3,
		3,
		3,
		88,
		{ Bricks = 20, Iron = 12 },
		90,
		"Hammers for making hammers.",
		{ Makes = makes("Tools", 3), Uses = { Iron = 2, Planks = 1 }, Tier = "Crafters", Workers = 2, Upkeep = 3 }
	),
	Cookhouse = entry(
		"Workshops",
		"Cookhouse",
		3,
		3,
		3,
		95,
		{ Bricks = 16, Planks = 10 },
		100,
		"One pot, many spoons.",
		{ Makes = makes("Stew", 7), Uses = { Mushrooms = 4, Fish = 3 }, Tier = "Crafters", Workers = 2, Upkeep = 3 }
	),
	Brewery = entry(
		"Workshops",
		"Brewery",
		5,
		3,
		3,
		105,
		{ Bricks = 20, Planks = 12 },
		120,
		"Grain, herbs and patience.",
		{ Makes = makes("Ale", 7), Uses = { Grain = 5, Herbs = 2 }, Tier = "Crafters", Workers = 2, Upkeep = 3 }
	),
	Armory = entry(
		"Workshops",
		"Armory",
		5,
		3,
		3,
		UnlockConfig.Steps.Soldiers.People,
		{ Bricks = 24, Iron = 10 },
		150,
		"Spears, shields and rope.",
		{ Makes = makes("Weapons", 2), Uses = { Iron = 2, Planks = 1 }, Tier = "Guildfolk", Workers = 3, Upkeep = 4 }
	),
	Jeweller = entry(
		"Workshops",
		"Jeweller",
		3,
		3,
		3,
		225,
		{ Bricks = 30, Tools = 10 },
		600,
		"Tiny crowns for tiny heads.",
		{ Makes = makes("Jewels", 1), Uses = { Gems = 1, Iron = 1 }, Tier = "Guildfolk", Workers = 2, Upkeep = 5 }
	),

	Storehouse = entry(
		"Services",
		"Storehouse",
		5,
		3,
		3,
		8,
		{ Wood = 30 },
		10,
		"Room for more, and a place to bring it.",
		{ Stock = 60, Upkeep = 1, Fragile = 0.3 }
	),
	Market = entry(
		"Services",
		"Market",
		5,
		3,
		3,
		10,
		{ Wood = 30 },
		20,
		"Homes nearby get their goods here.",
		{ Serves = "Market", Range = 60, Tier = "Settlers", Workers = 2, Upkeep = 1 }
	),
	Lantern = entry(
		"Services",
		"Great Lantern",
		1,
		1,
		3,
		12,
		{ Wood = 10 },
		5,
		"Light for the night shift.",
		{ Mood = 0.02 }
	),
	WayfarersHall = entry(
		"Services",
		"Wayfarers' Hall",
		5,
		3,
		4,
		UnlockConfig.Steps.Trips.People,
		{ Planks = 14, Stone = 10 },
		40,
		"Sends people out to gather while you rest.",
		{ Upkeep = 1 }
	),
	Tavern = entry(
		"Services",
		"Tavern",
		3,
		3,
		3,
		30,
		{ Planks = 14 },
		50,
		"Songs until late.",
		{ Serves = "Tavern", Range = 60, Tier = "Settlers", Workers = 2, Upkeep = 2, Mood = 0.03 }
	),
	BridgeHouse = entry(
		"Services",
		"Bridge House",
		3,
		3,
		3,
		30,
		{ Planks = 24 },
		40,
		"Opens a bridge to a friend's town.",
		{ Place = "Deck", Tier = "Settlers", Workers = 1, Upkeep = 1 }
	),
	School = entry(
		"Services",
		"School",
		5,
		3,
		3,
		50,
		{ Bricks = 16, Planks = 16 },
		80,
		"Crafters want their children to read.",
		{ Serves = "School", Range = 66, Tier = "Crafters", Workers = 2, Upkeep = 3 }
	),
	Springs = entry(
		"Services",
		"Warm Springs",
		5,
		3,
		3,
		60,
		{ Stone = 40 },
		60,
		"Drains the streets and softens hard landings.",
		{ FloodDrain = 0.03, QuakeGuard = 0.3, Mood = 0.04, Upkeep = 1 }
	),
	Bathhouse = entry(
		"Services",
		"Bathhouse",
		5,
		3,
		3,
		115,
		{ Bricks = 30, Planks = 10 },
		140,
		"Guildfolk like to be clean.",
		{ Serves = "Bathhouse", Range = 70, Uses = { Water = 6, Soap = 1 }, Tier = "Crafters", Workers = 2, Upkeep = 4 }
	),
	EchoHall = entry(
		"Services",
		"Echo Hall",
		5,
		5,
		4,
		130,
		{ Bricks = 40, Planks = 20 },
		220,
		"Music that you can feel in your bones.",
		{ Serves = "EchoHall", Range = 150, Tier = "Guildfolk", Workers = 3, Upkeep = 6, Mood = 0.04 }
	),

	Watchtower = entry(
		"Defence",
		"Watchtower",
		1,
		1,
		4,
		40,
		{ Bricks = 10, Planks = 6 },
		30,
		"Sees them coming.",
		{ Defence = 2, Tier = "Settlers", Workers = 1, Upkeep = 1, Fragile = 0.4 }
	),
	Gatehouse = entry(
		"Defence",
		"Gatehouse",
		3,
		1,
		3,
		64,
		{ Bricks = 20, Iron = 4 },
		60,
		"Stands in a wall, over a road.",
		{ Place = "Deck", Defence = 4, Upkeep = 1, Fragile = 0.3 }
	),
	Barracks = entry(
		"Defence",
		"Barracks",
		5,
		3,
		3,
		UnlockConfig.Steps.Soldiers.People,
		{ Bricks = 30, Weapons = 4 },
		150,
		"Trains the people who stand up for the heart.",
		{ Soldiers = 6, Defence = 2, Upkeep = 5 }
	),

	Keep = entry(
		"Kingdom",
		"Keep",
		7,
		7,
		7,
		UnlockConfig.Steps.Castle.People,
		{ Stone = 160, Bricks = 110 },
		900,
		"The middle of a castle. Give it walls and a moat.",
		{
			Place = "Deck",
			Serves = "Keep",
			Tier = "Guildfolk",
			Workers = 6,
			Range = 150,
			Stock = 80, -- a third more than a Storehouse: its vaults are what the late levels are for
			Defence = 8,
			MaxLevel = 6,
			Upkeep = 8,
			Mood = 0.05,
			Fragile = 0.2,
			OnlyOne = true,
			Levels = {
				{ Cost = { Stone = 120, Bricks = 80, Iron = 20 }, Coins = 2500, People = 240 },
				{ Cost = { Bricks = 120, Tools = 30, Cloth = 30 }, Coins = 6000, People = 270 },
				{ Cost = { Bricks = 160, Tools = 40, Jewels = 10 }, Coins = 15000, People = 400 },
				{ Cost = { Bricks = 240, Tools = 60, Jewels = 16 }, Coins = 30000, People = 700 },
				{ Cost = { Bricks = 320, Tools = 80, Jewels = 24 }, Coins = 60000, People = 1000 },
			},
		}
	),
	SunTemple = entry(
		"Kingdom",
		"Sun Temple",
		5,
		5,
		6,
		120,
		{ Bricks = 60, Stone = 60 },
		1000,
		"For a people who know the light.",
		{
			Place = "Deck",
			Culture = "Sun",
			CulturePoints = 240,
			Tier = "Guildfolk",
			Workers = 4,
			OnlyOne = true,
			Mood = 0.06,
			Upkeep = 4,
		}
	),
	RainOrgan = entry(
		"Kingdom",
		"Rain Organ",
		5,
		5,
		6,
		120,
		{ Planks = 60, Iron = 16 },
		1000,
		"Every storm is a concert.",
		{
			Place = "Deck",
			Culture = "Rain",
			CulturePoints = 200,
			Tier = "Guildfolk",
			Workers = 4,
			OnlyOne = true,
			Mood = 0.06,
			Upkeep = 4,
		}
	),
	CoralPalace = entry("Kingdom", "Coral Palace", 5, 5, 6, 120, { Stone = 80, Gems = 4 }, 1000, "Grown, not built.", {
		Culture = "Sea",
		CulturePoints = 110,
		Tier = "Guildfolk",
		Workers = 4,
		OnlyOne = true,
		Mood = 0.06,
		Upkeep = 4,
	}),
	StarDome = entry("Kingdom", "Star Dome", 5, 5, 6, 120, { Bricks = 50, Tools = 12 }, 1000, "The sky, held still.", {
		Place = "Deck",
		Culture = "Peak",
		CulturePoints = 100,
		Tier = "Guildfolk",
		Workers = 4,
		OnlyOne = true,
		Mood = 0.06,
		Upkeep = 4,
	}),
	KiteTower = entry(
		"Kingdom",
		"Kite Tower",
		5,
		5,
		6,
		120,
		{ Planks = 60, Cloth = 30 },
		1000,
		"It pulls when you run.",
		{
			Place = "Deck",
			Culture = "Wind",
			CulturePoints = 220,
			Tier = "Guildfolk",
			Workers = 4,
			OnlyOne = true,
			Mood = 0.06,
			Upkeep = 4,
		}
	),
	DreamGarden = entry(
		"Kingdom",
		"Dream Garden",
		5,
		5,
		6,
		120,
		{ Wood = 80, Herbs = 30 },
		1000,
		"Quiet enough to hear your heart.",
		{
			Culture = "Rest",
			CulturePoints = 240,
			Tier = "Guildfolk",
			Workers = 4,
			OnlyOne = true,
			Mood = 0.06,
			Upkeep = 4,
		}
	),
}

-- What late coins are for: finer versions of what stands already
local function levels(kind: string, steps: { { Cost: { [string]: number }, Coins: number, People: number } })
	CityConfig[kind].Levels = steps
	CityConfig[kind].MaxLevel = #steps + 1
end
levels("Storehouse", {
	{ Cost = { Bricks = 40, Planks = 30 }, Coins = 1500, People = 220 },
	{ Cost = { Bricks = 80, Iron = 40 }, Coins = 5000, People = 500 },
})
levels("Market", {
	{ Cost = { Bricks = 40, Cloth = 20 }, Coins = 1500, People = 220 },
	{ Cost = { Bricks = 80, Tools = 20 }, Coins = 5000, People = 500 },
})
levels("Tavern", {
	{ Cost = { Bricks = 30, Ale = 20 }, Coins = 1800, People = 220 },
	{ Cost = { Bricks = 60, Tools = 20 }, Coins = 6000, People = 500 },
})
levels("School", {
	{ Cost = { Bricks = 50, Planks = 40 }, Coins = 2000, People = 260 },
	{ Cost = { Bricks = 90, Tools = 25 }, Coins = 7000, People = 550 },
})
levels("Bathhouse", {
	{ Cost = { Bricks = 60, Soap = 30 }, Coins = 2500, People = 300 },
	{ Cost = { Bricks = 100, Iron = 40 }, Coins = 8000, People = 600 },
})
levels("EchoHall", {
	{ Cost = { Bricks = 80, Planks = 60 }, Coins = 4000, People = 350 },
	{ Cost = { Bricks = 140, Tools = 40 }, Coins = 12000, People = 700 },
})
levels("Watchtower", {
	{ Cost = { Bricks = 30, Iron = 10 }, Coins = 1500, People = 250 },
	{ Cost = { Bricks = 60, Iron = 30 }, Coins = 5000, People = 550 },
})
levels("Gatehouse", {
	{ Cost = { Bricks = 40, Iron = 16 }, Coins = 2000, People = 250 },
	{ Cost = { Bricks = 80, Iron = 40 }, Coins = 6000, People = 550 },
})
levels("Barracks", {
	{ Cost = { Bricks = 60, Weapons = 10 }, Coins = 3000, People = 300 },
	{ Cost = { Bricks = 100, Weapons = 20 }, Coins = 9000, People = 600 },
})

local function small(
	id: string,
	name: string,
	w: number,
	h: number,
	place: string,
	cost: { [string]: number },
	people: number,
	text: string,
	hangs: boolean?
)
	CityConfig[id] = entry(
		"Small",
		name,
		w,
		1,
		h,
		people,
		cost,
		0,
		text,
		{ Place = place, Decor = true, Hangs = hangs, Mood = 0.004, Fragile = 0.2 }
	)
end
small("CaveLamp", "Cave Lamp", 1, 1, "Cave", { Wood = 2 }, 0, "Warm light on a hook.", true)
small("GlowCaps", "Glow Caps", 1, 1, "Cave", { Wood = 2 }, 0, "They hum if you listen.")
small("Bunk", "Bunk", 1, 2, "Cave", { Wood = 4 }, 0, "For guests.")
small("Bookshelf", "Bookshelf", 1, 2, "Cave", { Wood = 4 }, 0, "Mostly about you.")
small("LongTable", "Long Table", 3, 1, "Cave", { Wood = 5 }, 0, "Room for everyone.")
small("Pond", "Pond", 3, 1, "Any", { Stone = 6 }, 0, "Still water.")
small("Fern", "Fern", 1, 1, "Any", { Wood = 2 }, 0, "Green and glad.")
small("Tree", "Tree", 1, 3, "Deck", { Wood = 3 }, 0, "Shade for one.")
small("Bench", "Bench", 1, 1, "Any", { Wood = 2 }, 0, "Sit a while.")
small("Flowerbed", "Flowerbed", 1, 1, "Deck", { Wood = 2 }, 0, "Somebody waters it every day.")
small("Banner", "Banner", 1, 2, "Any", { Cloth = 2 }, 16, "Your colours.")
small("Swing", "Swing", 1, 3, "Cave", { Wood = 4 }, 10, "Higher!", true)
small("Statue", "Statue", 1, 3, "Any", { Stone = 12 }, 20, "It looks like you.")
small("Fountain", "Fountain", 3, 3, "Any", { Stone = 24 }, 40, "The place where people meet.")

return table.freeze(CityConfig)
