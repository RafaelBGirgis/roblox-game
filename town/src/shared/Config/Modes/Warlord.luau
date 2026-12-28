--!strict
-- The numbers of Rival warlord (WAR.md). What the kingdoms bring, and gemstones, are those of War of the Seven Kingdoms.
local Warlord = require(script.Parent.Parent.Parent.Sim.War.Warlord)

return table.freeze({
	Holds = table.freeze({ "Rustgate", "Larkmoor", "Saltmere" }), -- his from the start
	Loses = 6, -- so many kingdoms in his hand and the war is lost
	LosesHold = 45,
	Lord = table.freeze({
		Name = "Warlord Grimstone",
		Stone = "Ember",
		Buildings = 140,
		Scale = 15,
		Squads = table.freeze({ "Spears", "Archers", "Climbers", "Hammers", "Shieldwall" }),
		Health = 1900,
		Supplies = 60,
		Extra = -20, -- supplies a minute on top of what everybody gets: he starts slowly
		Mind = table.freeze({ ThinkEvery = 3, Dare = 1.3, Speed = 26, Rest = 0.3, Aim = 24, Pause = 5.5 }) :: Warlord.Numbers,
	}),
	-- and grows for as long as he is left alone
	Growth = 7, -- supplies a minute, more every minute
	GrowthMost = 90,
	PerPlayer = 22, -- for each player after the first
	HealthPerPlayer = 0.35, -- share of his courage, likewise
	Coins = table.freeze({ Won = 400, Lost = 60, PerMinute = 10 }), -- PerMinute: for holding out, up to PerMinuteMost
	PerMinuteMost = 200,
})
