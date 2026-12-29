--!strict
-- Rival warlord (WAR.md): all players together against one who holds three kingdoms, takes others and grows for as long as he is left
-- alone. All of it is server/War/CampaignRun with the numbers of Config/Modes/Warlord.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Campaign = require(ReplicatedStorage.Shared.Sim.War.Campaign)
local CampaignRun = require(script.Parent.Parent.War.CampaignRun)
local Config = require(ReplicatedStorage.Shared.Config.Modes.Warlord)

local OURS, HIS = 1, 2

return CampaignRun.New(Config.Rules, Config.Coins :: any, function(_state: Campaign.State): number
	return OURS
end, function(_state: Campaign.State, team: number): boolean
	return team == HIS
end)
