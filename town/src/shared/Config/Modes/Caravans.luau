--!strict
-- The caravan war (CARAVANS.md): war wagons on the roads, to be raided and escorted. Distances are studs, times seconds. How squads
-- and golems fight is in WarConfig.
return table.freeze({
	Length = 600, -- of a war
	Goal = 1000, -- gold: who has it first wins at once
	Sides = 2, -- the computer fills up to so many

	-- Each player gets one: beside a road of the meadow, about as far from the markets as the others. x, z
	Depots = table.freeze({ { 27, 89 }, { 123, -216 }, { 69, 355 }, { -81, 92 } }) :: { { number } },
	DepotRadius = 24,
	ComeWithin = 260, -- a golem that is further from its depot is brought there
	ComeTo = 34, -- so many studs beside it

	-- Where convoys may go
	Markets = table.freeze({ "Harrowmead", "Hoarhold", "Thornhallow" }) :: { string }, -- keys of RealmConfig.Realms
	-- The computer's wagons cross the meadow, wherever they go
	Computer = table.freeze({
		Name = "The Tollmaster",
		Color = "Red",
		Supplies = 60, -- at the start
		Home = "Sallowmere",
		Markets = table.freeze({ "Harrowmead", "Hoarhold" }) :: { string },
		Squads = table.freeze({ "Spears", "Climbers", "Archers" }) :: { string },
	}),
	Squads = table.freeze({ "Spears", "Climbers", "Archers" }) :: { string }, -- a player's first ones

	Convoys = 2, -- of one side on the road at once
	LoadSeconds = 6, -- between two that set out
	MarketSeconds = 8,
	Pace = 16,
	Hurry = 1.25, -- times the pace beside one's own golem
	HurryReach = 45,
	Gap = 24, -- between two wagons
	-- Gold on a wagon that comes home: each stud of road, and more on a long one
	PerStud = 0.048,
	PerStudFar = 0.000006,
	OutShare = 0.4, -- of it is in the goods on the way there
	SuppliesPerGold = 0.5, -- for new squads

	Hold = 26, -- a foe so near to a wagon stops the convoy,
	HoldAfter = 1.5, -- and it walks on so long after the last has gone

	Wagons = 3,
	-- Of each wagon, a body of WarSim with a few guards
	Wagon = table.freeze({ Health = 120, Radius = 7, Damage = 3, Reach = 26, Every = 1.5 }),

	-- What falls off a broken wagon lies on the road for whoever stands there alone
	Sack = table.freeze({ Reach = 14, Seconds = 1.5, Stay = 45 }),

	-- The computer's captain
	Think = 2, -- between two looks
	RaidFrom = 40, -- seconds into the war: first the player learns to send wagons
	Bold = 0.6, -- share of its squads that go raiding; the others stay with its own wagons
	LookAhead = 90, -- seconds of road in which its squads look for a place to cut wagons off
	AmbushAt = 0.5, -- share of a road, from the market, where they wait when there is nothing to catch
	Pounce = 60, -- from here on they go for the wagon itself

	Coins = table.freeze({ PerGold = 0.25, Won = 100 }), -- for the town, when the war is over

	-- What one sees
	Look = table.freeze({
		Scale = 2.2, -- of the town's trade wagons, to stand beside the war's soldiers
		Sack = 1.6,
		Wagons = table.freeze({ High = 10, Medium = 7, Low = 4 }) :: { [string]: number }, -- drawn at once, the nearest first
		Sacks = 8, -- drawn at once
		Within = 900, -- studs from the camera
		SignWithin = 700, -- the word over a sack
	}),
})
