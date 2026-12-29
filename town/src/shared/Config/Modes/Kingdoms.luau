--!strict
-- The numbers of War of the Seven Kingdoms (WAR.md): two teams, one kingdom each, five free ones between them.
local CampaignConfig = require(script.Parent.Parent.CampaignConfig)

local Rules: CampaignConfig.Rules = {
	Owners = { Harrowmead = 1, Rustgate = 2 },
	Homes = { "Harrowmead", "Rustgate" },
	Win = { 4, 4 },
	WinHold = 60,
	Seconds = 15 * 60,
	-- He takes the place nobody plays, slow enough that somebody who plays for the first time can beat him
	Lord = {
		Name = "Warlord Grimstone",
		Stone = "Ember",
		Buildings = 60,
		Health = 750,
		HealthPerRealm = 60,
		HealthPerPlayer = 0.6,
		Troops = { Spears = 3, Archers = 2, Climbers = 1 },
		Most = 8,
		Muster = 1,
		MusterPerMinute = 0.03,
		MusterMost = 1.4,
		ThinkEvery = 4,
		From = 12,
		Dare = 1.3,
		Least = 4,
		Captain = {
			ThinkEvery = 2.5,
			Out = 6,
			Wait = 14,
			Dare = 0.4,
			Speed = 21,
			Aim = 14,
			Pause = 7,
			Duel = 0.5,
			Forms = false,
		},
	},
}

return table.freeze({
	Rules = Rules,
	Coins = table.freeze({ Won = 300, Lost = 80, PerKingdom = 30 }),
})
