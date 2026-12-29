--!strict
-- The mode Night hordes (WAR.md, HORDES.md): creatures climb out of the mine after dark, cross the meadow and climb the
-- golems for their gemstones. On the ground they are squads and bodies of Sim/War/WarSim; what they do on a golem is in
-- Sim/War/HordesTown. Studs on the ground, cells (GridConfig.Cell) on the golem, seconds.
local BoardingConfig = require(script.Parent.Parent.BoardingConfig)

export type Goal =
	"Heart" -- up the golem and to the gemstone, by the quickest way
	| "Houses" -- up the golem, and breaks what stands nearest
	| "Towers" -- stays below, out of the towers' reach, and spits at them
	| "Legs" -- stays below and rams the golem, so that something above falls over
export type Kind = {
	-- As in WarConfig.Kinds: the pack on the ground, against squads and golems. Health and Damage (a second) are one creature's
	Name: string,
	Text: string,
	Cost: number, -- nobody can call them
	Order: number,
	Health: number,
	Damage: number,
	Reach: number,
	Speed: number,
	Men: number,
	Siege: number,
	Look: "Mode", -- drawn by client/Modes/Hordes
	Heart: boolean, -- false: creatures never run away
	-- On the golem
	Goal: Goal,
	Mob: string, -- of DeepConfig.Mobs: how it looks
	Size: number, -- studs, its height on the ground
	Units: number, -- body units, its height on a golem
	Pace: number, -- cells of road a second
	Bite: number, -- of a blow at a guard
	BiteEvery: number,
	Batter: number, -- of a blow at a building: share of its health, times CityConfig.Fragile
	-- In the waves
	Worth: number, -- of one, in a wave's strength
	From: number, -- the first wave that has them
	Share: number, -- of a wave's strength that goes into them
}

local Kinds: { [string]: Kind } = {
	Gnawer = {
		Name = "Gnawlings",
		Text = "Many, and quick up a golem.",
		Cost = 0,
		Order = 101,
		Health = 30,
		Damage = 5,
		Reach = 7,
		Speed = 17,
		Men = 8,
		Siege = 0.5,
		Look = "Mode",
		Heart = false,
		Goal = "Heart",
		Mob = "Gnawling",
		Size = 7.5,
		Units = 0.32,
		Pace = 2.4,
		Bite = 6,
		BiteEvery = 1,
		Batter = 0,
		Worth = 1,
		From = 1,
		Share = 0.52,
	},
	Spitter = {
		Name = "Spitcaps",
		Text = "They stay below and spit at towers.",
		Cost = 0,
		Order = 102,
		Health = 46,
		Damage = 3.5,
		Reach = 40,
		Speed = 12,
		Men = 3,
		Siege = 0.5,
		Look = "Mode",
		Heart = false,
		Goal = "Towers",
		Mob = "Spitcap",
		Size = 9,
		Units = 0.36,
		Pace = 2,
		Bite = 5,
		BiteEvery = 1.6,
		Batter = 0.16,
		Worth = 2,
		From = 2,
		Share = 0.16,
	},
	Breaker = {
		Name = "Lurkstones",
		Text = "They break houses.",
		Cost = 0,
		Order = 103,
		Health = 105,
		Damage = 7,
		Reach = 8,
		Speed = 11,
		Men = 4,
		Siege = 1,
		Look = "Mode",
		Heart = false,
		Goal = "Houses",
		Mob = "Lurkstone",
		Size = 11,
		Units = 0.44,
		Pace = 1.7,
		Bite = 10,
		BiteEvery = 1.5,
		Batter = 0.3,
		Worth = 3.4,
		From = 2,
		Share = 0.32,
	},
}
for _, kind in Kinds do
	table.freeze(kind)
end

export type Wave = {
	Strength: number, -- in Worth, for a town of TownPeople
	Rams: number,
	King: boolean?, -- the last of the Rams is a King
	Holes: { number }, -- indices of Holes
}

local Hordes = {
	Kinds = table.freeze(Kinds),
	KindOrder = { "Gnawer", "Spitter", "Breaker" },
	RoomFor = 5, -- studs: creatures taller than this stand further apart than the war's men

	-- The battlefield (WAR.md, Battlefields) looks like the meadow before the mine. Everything below is in studs from its middle
	-- The golem is larger than on other fields: its town is what is fought over
	Field = { Land = { X = -66, Z = 28 }, Night = true, Golem = 9 },
	-- Where the golem stands when the night begins, and how far from there it may go
	Stand = Vector3.new(-60, 0, 0),
	Turn = 55, -- degrees it stands turned away from the mine: the camera behind it sees the mine past its shoulder
	Beside = 48, -- studs between two golems there
	Leash = 170,
	AwaySeconds = 8, -- so long it may be further out, then it is back
	-- Squads that wait inside the golem and march out when they are called
	Troops = { Spears = 4, Archers = 3, Climbers = 2 } :: { [string]: number },
	Back = 0.6, -- of the men who fell, so many are on their feet again after a wave
	-- Where they come out: the mine first, then burrows that break open later in the night. Squads that hold a burrow shut it:
	-- whoever was still to come from there takes the way through the mine
	Holes = {
		{ Name = "the mine", At = Vector3.new(130, 0, 0), Size = 1.8 },
		{ Name = "the north", At = Vector3.new(40, 0, -150), Size = 1 },
		{ Name = "the south", At = Vector3.new(40, 0, 150), Size = 1 },
	},

	Waves = {
		{ Strength = 7, Rams = 0, Holes = { 1 } },
		{ Strength = 12, Rams = 0, Holes = { 1 } },
		{ Strength = 15, Rams = 1, Holes = { 1, 2 } },
		{ Strength = 19, Rams = 1, Holes = { 1, 3 } },
		{ Strength = 22, Rams = 2, King = true, Holes = { 1, 2, 3 } },
	} :: { Wave },
	-- One big creature by itself, a body of WarSim
	Ram = {
		Name = "Grumblehide",
		Mob = "Grumblehide",
		Health = 430,
		Speed = 8.5,
		Damage = 26, -- of a blow at squads
		Every = 3.6,
		Reach = 14,
		Radius = 8,
		Size = 21,
		Batter = 0.55, -- something on an open deck falls over when it rams the golem
		Daze = 0.8, -- all guards, then
	},
	King = { Name = "The Old Grumblehide", Health = 3, Size = 1.55, Batter = 1.4 }, -- times a Ram's
	DuskSeconds = 14, -- before the first wave
	CalmSeconds = 10, -- between two waves
	WaveMost = 60, -- after that the next wave comes, whoever is left of this one
	GapSeconds = { 1.6, 3.4 }, -- between two packs out of the same hole
	MostAlive = 56, -- creatures in all, on the ground and on golems; the others wait below
	MostPacks = 12, -- of WarConfig.Most.Squads
	DawnSeconds = 9, -- the end is shown for so long, then the golem goes home

	-- A bigger town meets more of them: (most people / TownPeople) to this power, within these limits
	TownPeople = 90,
	TownPower = 0.5,
	TownLeast = 0.5,
	TownMost = 2.5,
	-- Every night that was won makes the next one harder
	NightStrength = 0.35,
	NightHealth = 0.1,

	Burrow = { Radius = 16, Seconds = 7, Income = 20 }, -- a ring to take, see WarSim.AddPlace
	-- What packs do: they go for a squad this close, else for the nearest golem; looked at again every so often
	Bothered = 30,
	OrderEvery = 1.4,

	StepSeconds = 0.1, -- of what goes on on a golem

	-- At a golem's feet
	Grab = 1.6, -- body units from its middle: here they begin to climb, and Rams ram
	ClimbEvery = 0.6, -- seconds between two of one pack
	ClimbSeconds = 3.2,
	SpitFrom = 68, -- studs; more than Tower.GroundReach
	SpitEvery = 3.4,
	-- On the golem: seconds a cell takes, times Pace
	Ground = table.freeze({
		Road = 1,
		Ground = 1.4,
		Decor = 1.4,
		Water = 5,
		Wall = 11,
		Gate = 8,
		House = 4,
		CaveHouse = 2,
		Rock = 6,
		Climb = 0.6,
	}) :: BoardingConfig.Ground,
	Reach = 3, -- cells between two who fight there
	BatterReach = 1.6, -- cells from a building's edge

	-- Buildings with CityConfig.Defence shoot, on the golem and from a deck down to the ground too
	Tower = { Reach = 14, GroundReach = 56, Damage = 5.5, Power = 0.7, Every = 1.1 },

	-- Townsfolk and soldiers who guard the town by themselves
	Guards = { Least = 3, PerPeople = 28, Most = 8 },
	RestSeconds = 16, -- knocked out, until they are back

	-- The golem's stomp also shakes whoever is on it; what it does on the ground is the core's
	Stomp = {
		DeckDamage = 13,
		DeckDaze = 1.6,
		CaveDamage = 10, -- inside, on the way to the gemstone and around it
		CaveDaze = 1.3,
		Fall = 0.3, -- chance for each climber to lose its hold, which finishes it
	},

	-- The gemstone
	HoldSeconds = 15,
	HoldPerCastle = 1.5,
	HoldCrowd = 0.12,
	HoldMost = 1.8,
	ReleaseSeconds = 6,
	ContestCells = 4,

	-- What client/Modes/Hordes draws
	Look = {
		Parts = { High = 120, Medium = 84, Low = 40 } :: { [string]: number }, -- of its own beside the packs, all together
		Effects = { High = 26, Medium = 16, Low = 6 } :: { [string]: number }, -- parts of these
		Color = Color3.fromRGB(226, 84, 60), -- signs on the map
		Guard = Color3.fromRGB(58, 122, 206),
		Mine = { Scale = 1.3, Behind = 10 }, -- the giant's head; studs behind the spot where they come out
		-- Creatures on a golem shine through its stone, so that one sees from afar where they are
		Glow = { Fill = Color3.fromRGB(255, 96, 52), Line = Color3.fromRGB(255, 190, 120), Clear = 0.72 },
	},

	MendShare = 0.05, -- of one building a second, between waves

	-- For each wave that was beaten, times the size of the town; Gems only for the whole night
	Spoils = { Stone = 6, Coal = 4, Ore = 3 },
	Won = { Gems = 3, Iron = 4 },
	Coins = { Wave = 30, Night = 90 }, -- times the size of the town too
}

return table.freeze(Hordes)
