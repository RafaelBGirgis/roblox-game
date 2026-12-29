--!strict
-- The second battle of a fight: tiny soldiers who cross to the other golem and go for the gemstone in its chest.
-- Distances on the grid are cells (GridConfig.Cell), times are seconds. The rules are in Sim/BoardingSim, the look in client/Boarding.
export type Kind = {
	Name: string,
	Text: string, -- under about 60 characters
	Health: number,
	Damage: number,
	Every: number, -- seconds between two blows
	Reach: number,
	Shoots: boolean?, -- over the heads of others; anybody else fights only where there is room for it
	Speed: number, -- cells of road per second
	Order: number,
	Cost: { [string]: number }?, -- goods; nil cannot be trained
	Coins: number,
}

-- Seconds a cell takes, times the speed of the one who walks
export type Ground = {
	Road: number, -- and tunnels
	Ground: number,
	Decor: number,
	Water: number,
	Wall: number,
	Gate: number,
	House: number, -- on a deck: through the front door and out at the back
	CaveHouse: number, -- in a cave there is room to squeeze past
	Rock: number,
	Climb: number, -- added when a step in a cave goes up or down
}

local BoardingConfig = {
	Kinds = {
		Spears = {
			Name = "Spears",
			Text = "Sturdy. They hold a tunnel, or clear one.",
			Health = 60,
			Damage = 9,
			Every = 0.9,
			Reach = 3.2,
			Speed = 2.8,
			Order = 1,
			Cost = { Weapons = 2, Bread = 6 },
			Coins = 30,
		},
		Archers = {
			Name = "Archers",
			Text = "Shoot along roads and tunnels. Weak up close.",
			Health = 34,
			Damage = 8,
			Every = 1.3,
			Reach = 10,
			Shoots = true,
			Speed = 2.8,
			Order = 2,
			Cost = { Weapons = 3, Bread = 6 },
			Coins = 40,
		},
		Climbers = {
			Name = "Climbers",
			Text = "Quick over walls, water and rock.",
			Health = 40,
			Damage = 7,
			Every = 0.8,
			Reach = 3.2,
			Speed = 3.8,
			Order = 3,
			Cost = { Weapons = 2, Cloth = 4, Bread = 6 },
			Coins = 40,
		},
		-- Bakers and grandmothers. Every town has a few; they never leave home.
		Militia = {
			Name = "Townsfolk",
			Text = "Pans, brooms and a lot of courage.",
			Health = 34,
			Damage = 5,
			Every = 1,
			Reach = 3.2,
			Speed = 2.8,
			Order = 4,
			Cost = nil,
			Coins = 0,
		},
	} :: { [string]: Kind },
	Trained = { "Spears", "Archers", "Climbers" }, -- in this order on every screen
	MostSoldiers = 24, -- however many barracks there are
	Militia = { Least = 3, PerPeople = 30, Most = 8 },
	-- A small army fights at home with more heart: (their army + Even) / (own army + Even), to the Power, up to Most
	Underdog = { Even = 4, Power = 0.5, Most = 1.8 },

	Ground = {
		Road = 1,
		Ground = 1.5,
		Decor = 1.5,
		Water = 4,
		Wall = 9,
		Gate = 6,
		House = 5,
		CaveHouse = 2,
		Rock = 6,
		Climb = 0.6,
	} :: Ground,
	ClimberGround = {
		Road = 1,
		Ground = 1.2,
		Decor = 1.2,
		Water = 2,
		Wall = 3,
		Gate = 4,
		House = 3,
		CaveHouse = 1.5,
		Rock = 3.5,
		Climb = 0.1,
	} :: Ground,
	HomeMost = 1.5, -- nobody is slower than this on their own golem

	-- Going over
	WaveSize = 8,
	WaveSeconds = 14, -- between two waves of the same golem
	AfterSeconds = 12, -- after the start of a round
	ReachUnits = 7, -- body units between the two golems: from here ropes are thrown
	SnapUnits = 11, -- ropes tear when they get further apart than this while soldiers are on them
	CrossSeconds = 1.6,
	ReturnSeconds = 2.5, -- called home
	-- Where a wave lands: the open district whose side faces the attacker best. X right, Y up, Z back of the one boarded.
	Landings = {
		LeftShoulder = { X = -0.9, Y = 0.1, Z = -0.3 },
		RightShoulder = { X = 0.9, Y = 0.1, Z = -0.3 },
		Back = { X = 0, Y = 0, Z = 1 },
		LeftLeg = { X = -0.35, Y = -0.2, Z = -0.9 },
		RightLeg = { X = 0.35, Y = -0.2, Z = -0.9 },
	} :: { [string]: { X: number, Y: number, Z: number } },

	-- Fighting
	StepSeconds = 0.1,
	LookSeconds = 0.6, -- between two looks for new ways after something broke
	ChasedCells = 24, -- a defender rather goes this much further than after a boarder whom another already chases
	Gang = 3, -- so many can strike one soldier at the same time; in a tunnel numbers count for less
	HealPerSecond = 4, -- at home, while nobody is aboard
	RestSeconds = { Raider = 15, Defender = 28 }, -- knocked out, until they are back at home
	-- Working buildings with CityConfig.Defence shoot at boarders (barracks don't)
	Tower = { Reach = 14, Damage = 3, Every = 1.2 }, -- Damage per point of Defence, to the power of 0.7

	-- What the golems do to the soldiers on them
	Stomp = { Damage = 12, DeckDaze = 1.2, CaveDaze = 0.4 }, -- one's own stomp, on boarders; Damage on decks only
	-- Shares of a golem's hit that its own soldiers and the boarders on that district feel; Daze for its own only
	Hit = { Share = 0.4, BoarderShare = 0.1, Daze = 0.3 },

	-- The gemstone
	HoldSeconds = 9,
	HoldPerCastle = 1.2, -- more for each castle rank
	HoldCrowd = 0.15, -- faster with each further soldier on it,
	HoldMost = 1.6, -- up to this
	ReleaseSeconds = 6, -- until a gem that nobody holds is free again
	ContestCells = 4, -- a defender this close to a boarder in the heart stops the clock

	-- Stone giants bring an army that fits their town, and use it
	Rivals = {
		PerBuildings = 2.5,
		Least = 2,
		Fewer = 4, -- soldiers fewer than the players there have on average: a first small army meets a smaller one
		Most = 14,
		LeastWave = 2, -- nobody goes alone
		StompChance = 0.35, -- each time they think, while enemies are aboard
		CloseUnits = 5, -- how near they walk up to throw ropes
		PauseSeconds = 9, -- on top of WaveSeconds
		HomeFrom = 0.35, -- call everybody home when their own gem is held this far
	},

	SendSeconds = 0.2, -- how often clients hear where everybody is
}

return table.freeze(BoardingConfig)
