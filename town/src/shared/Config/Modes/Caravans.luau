--!strict
-- The caravan war (CARAVANS.md): wagons and golems travel on the war map, and where a golem catches a convoy they fight on a field
-- of its own. Distances are studs, times seconds; the clock of the map stands still while they fight.
return table.freeze({
	Length = 360, -- of a war, on the map's clock
	Goal = 1000, -- gold: the team that has it first wins at once

	-- Where the wagons of a team set out, and where they may go: keys of RealmConfig.Realms
	Depots = table.freeze({
		table.freeze({
			X = 27,
			Z = 89,
			Markets = table.freeze({ "Harrowmead", "Hoarhold", "Thornhallow" }) :: { string },
		}),
		-- At the gate of Sallowmere. Its wagons cross the meadow, wherever they go
		table.freeze({ X = -743, Z = 225, Markets = table.freeze({ "Harrowmead", "Hoarhold" }) :: { string } }),
	}) :: { { X: number, Z: number, Markets: { string } } },
	Teams = table.freeze({ "The Blue Company", "The Red Company" }) :: { string }, -- their names, with players on both sides

	-- On the map
	Convoys = 2, -- of one team on the road at once
	Wagons = 3, -- in each
	LoadSeconds = 5, -- between two that set out
	MarketSeconds = 4,
	Pace = 40, -- of wagons
	Hurry = 1.25, -- times that, with a golem of their own beside them
	Speed = 62, -- of a golem with its troops
	-- Gold on a wagon that comes home: each stud of road, and more on a long one
	PerStud = 0.048,
	PerStudFar = 0.000006,
	OutShare = 0.4, -- of it is in the goods on the way there

	Catch = 34, -- so near to a convoy a golem has caught it
	Near = 170, -- a golem so near to that fights as well, with its troops
	RaidSeconds = 14, -- raiders whom no player is near to need so long for one wagon: time to come and help
	Safe = 14, -- so long nobody can catch the same convoy again
	Rest = 10, -- so long a golem catches its breath after a raid
	Muster = 14, -- so long until a lost squad has been replaced
	First = 3, -- of them march out by themselves when a raid begins
	Troops = table.freeze({ Spears = 3, Archers = 2, Climbers = 2 }) :: { [string]: number }, -- of each golem

	-- The computer, when nobody plays for a team
	Computer = table.freeze({
		Name = "The Tollmaster",
		Think = 1.5, -- between two looks
		RaidFrom = 35, -- seconds into the war: first the player learns to send wagons
		Troops = table.freeze({ Spears = 2, Archers = 1, Climbers = 1 }) :: { [string]: number }, -- fewer than a player: guards help it
		Least = 3, -- squads: with fewer it goes home to muster
		LookAhead = 40, -- seconds of road in which it looks for a place to cut wagons off
		-- Its golem in a raid: server/War/LordGolem. Its soldiers are the band's Troops
		Golem = table.freeze({
			Name = "The Tollmaster",
			Stone = "Ember",
			Buildings = 40,
			Scale = 8,
			Squads = table.freeze({}) :: { string },
			Health = 700,
			Supplies = 0,
			Extra = 0,
			Mind = table.freeze({ ThinkEvery = 8, Dare = 1.6, Speed = 24, Rest = 0.35, Aim = 26, Pause = 10 }),
			Captain = table.freeze({
				ThinkEvery = 2,
				Out = 4,
				Wait = 3, -- the wagons don't wait
				Dare = 0.7,
				Speed = 24,
				Aim = 24,
				Pause = 8,
				Forms = true,
			}),
		}),
	}),

	-- The fight. The road goes through the middle of the field, from north to south
	Raid = table.freeze({
		Flat = 240,
		Seconds = 170, -- at most; what still rolls then has got through
		First = -40, -- z of the first wagon at the start
		Apart = 42, -- between two wagons
		Through = 215, -- z: here they are out of it
		Pace = 4.5,
		Hold = 30, -- a foe so near to a wagon stops all that come behind it too,
		HoldAfter = 1.5, -- and it rolls on so long after the last has gone
		Guards = table.freeze({ "Spears", "Archers" }) :: { string }, -- squads that walk with every convoy
		-- Of each wagon, a body of WarSim with a few guards
		Wagon = table.freeze({ Health = 600, Radius = 9, Damage = 8, Reach = 30, Every = 1.5 }),
		-- What falls off a broken wagon lies on the road for whoever stands there alone
		Sack = table.freeze({ Reach = 26, Seconds = 1.5, Stay = 40 }),
	}),

	Coins = table.freeze({ PerGold = 0.25, Won = 100 }), -- for the town, when the war is over

	-- What one sees on the field
	Look = table.freeze({
		Road = table.freeze({ Wide = 26, Rut = 3, Out = 330, Step = 30 }), -- Out: studs from the middle to its ends
		Scale = 2.8, -- of the town's trade wagons, to stand beside the war's soldiers
		Sack = 1.8,
		SignWithin = 700, -- the word over a sack
	}),
})
