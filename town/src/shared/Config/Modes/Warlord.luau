--!strict
-- The numbers of Rival warlord (WAR.md): everybody together against one who holds three kingdoms and grows.
local CampaignConfig = require(script.Parent.Parent.CampaignConfig)

local Rules: CampaignConfig.Rules = {
	Owners = { Harrowmead = 1, Rustgate = 2, Larkmoor = 2, Saltmere = 2 },
	Homes = { "Harrowmead", "Rustgate" },
	Win = { 0, 6 }, -- he has to be beaten; six kingdoms in his hand, and nobody can stop him
	WinHold = 45,
	Seconds = nil,
	Lord = {
		Name = "Warlord Grimstone",
		Stone = "Ember",
		Buildings = 140,
		Health = 850,
		HealthPerRealm = 90,
		HealthPerPlayer = 0.6,
		Troops = { Spears = 3, Archers = 3, Climbers = 2, Hammers = 1 },
		Most = 9,
		Muster = 1.1,
		MusterPerMinute = 0.06,
		MusterMost = 1.8,
		ThinkEvery = 3,
		From = 25,
		Dare = 1.2,
		Least = 5,
		Captain = {
			ThinkEvery = 2.5,
			Out = 7,
			Wait = 16,
			Dare = 0.4,
			Speed = 21,
			Aim = 11,
			Pause = 6,
			Duel = 0.4,
			Forms = true,
		},
	},
}

return table.freeze({
	Rules = Rules,
	Coins = table.freeze({ Won = 400, Lost = 60, PerKingdom = 40 }),
})
