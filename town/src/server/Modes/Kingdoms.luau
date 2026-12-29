--!strict
-- War of the Seven Kingdoms (WAR.md): two teams with a kingdom each and five free ones between them. Players are shared out between
-- the teams; the warlord leads the one nobody plays. All of it is server/War/CampaignRun with the numbers of Config/Modes/Kingdoms.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Campaign = require(ReplicatedStorage.Shared.Sim.War.Campaign)
local CampaignRun = require(script.Parent.Parent.War.CampaignRun)
local Config = require(ReplicatedStorage.Shared.Config.Modes.Kingdoms)

return CampaignRun.New(Config.Rules, Config.Coins :: any, function(state: Campaign.State): number
	return if Campaign.CountPlayers(state, 2) < Campaign.CountPlayers(state, 1) then 2 else 1
end, function(state: Campaign.State, team: number): boolean
	return Campaign.CountPlayers(state, 3 - team) > 0
end)
