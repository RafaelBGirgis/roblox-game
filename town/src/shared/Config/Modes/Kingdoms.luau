--!strict
-- The numbers of War of the Seven Kingdoms (WAR.md).
local RealmConfig = require(script.Parent.Parent.RealmConfig)
local Warlord = require(script.Parent.Parent.Parent.Sim.War.Warlord)

export type Realm = { Income: number, Unit: string, Guards: { string }, Men: number }

return table.freeze({
	-- What holding a kingdom brings, and who stands in it at the start
	Realms = table.freeze({
		Harrowmead = { Income = 30, Unit = "Reapers", Guards = { "Spears" }, Men = 6 },
		Hoarhold = { Income = 35, Unit = "Shieldwall", Guards = { "Shieldwall" }, Men = 8 },
		Sallowmere = { Income = 25, Unit = "Reedrunners", Guards = { "Climbers", "Archers" }, Men = 7 },
		Thornhallow = { Income = 30, Unit = "Longbows", Guards = { "Longbows", "Spears" }, Men = 7 },
		Larkmoor = { Income = 25, Unit = "Slingers", Guards = { "Slingers", "Spears" }, Men = 8 },
		Rustgate = { Income = 35, Unit = "Hammers", Guards = { "Hammers", "Spears" }, Men = 8 },
		Saltmere = { Income = 35, Unit = "Harpooners", Guards = { "Harpooners", "Spears" }, Men = 8 },
	}) :: { [string]: Realm },
	Radius = RealmConfig.Room + 8, -- of the ring round a kingdom

	-- Holding so many for so long wins
	Win = 4,
	WinHold = 60,
	Seconds = 20 * 60, -- then whoever holds more has won
	-- A golem that is down: its gemstone lies open until it gets up
	Gem = table.freeze({ Radius = 34, Seconds = 11 }),

	-- Where the two teams begin: x, z of the ground and where they look
	Starts = table.freeze({
		table.freeze({ X = 175, Z = 110, LookX = 366, LookZ = 21 }), -- the home meadow, 200 studs from Harrowmead
		table.freeze({ X = -1200, Z = 2230, LookX = -1130, LookZ = 2020 }), -- as far from Rustgate, on level ground
	}),
	Apart = 44, -- between players of a team

	-- The golem that takes the place nobody plays
	Lord = table.freeze({
		Name = "Warlord Grimstone",
		Stone = "Ember",
		Buildings = 60,
		Scale = 11,
		Squads = table.freeze({ "Spears", "Archers", "Climbers" }),
		Health = 900,
		Supplies = 60,
		Extra = 0, -- supplies a minute on top of what everybody gets
		-- Slow and careful enough that somebody who plays for the first time beats him more often than not
		Mind = table.freeze({ ThinkEvery = 8, Dare = 1.6, Speed = 24, Rest = 0.35, Aim = 26, Pause = 10 }) :: Warlord.Numbers,
	}),

	Coins = table.freeze({ Won = 300, Lost = 80, PerKingdom = 30 }),
})
