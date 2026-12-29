--!strict
-- The numbers of the battle for Harrowmead (WAR.md, "Battlefields"): players storm the castle, the warlord holds it.
local Captain = require(script.Parent.Parent.Parent.Sim.War.Captain)

return table.freeze({
	Realm = "Harrowmead",
	Seconds = 12 * 60, -- then the castle has held
	-- Who waits inside each player's golem, in squads
	Troops = table.freeze({ Spears = 4, Archers = 3, Climbers = 3, Hammers = 1 }) :: { [string]: number },
	Lord = table.freeze({
		Name = "Warlord Grimstone",
		Stone = "Ember",
		Buildings = 60,
		Scale = 8,
		Squads = table.freeze({}) :: { string },
		Health = 1350,
		Supplies = 0,
		Extra = 0,
		Mind = table.freeze({ ThinkEvery = 8, Dare = 1.6, Speed = 20, Rest = 0.35, Aim = 20, Pause = 10 }),
		Captain = table.freeze({
			ThinkEvery = 2.5,
			Out = 6,
			Wait = 20,
			Dare = 0.4,
			Speed = 20,
			Aim = 6,
			Pause = 4,
			Golems = 0.3,
			Forms = false,
		}) :: Captain.Numbers,
		Troops = table.freeze({ Spears = 4, Reapers = 4, Archers = 4 }) :: { [string]: number },
	}),
	MorePerPlayer = 0.7, -- share of his troops and courage for each player after the first
	Coins = table.freeze({ Won = 250, Lost = 60 }),
})
