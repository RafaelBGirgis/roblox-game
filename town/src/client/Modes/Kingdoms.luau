--!strict
-- What is special about War of the Seven Kingdoms on a player's screen (WAR.md): how many kingdoms are still missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CampaignView = require(script.Parent.Parent:WaitForChild("War").CampaignView)
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Kingdoms)

return CampaignView.New(function(info: any, team: number): (string, number?)
	local ours, theirs = info.Held[team], info.Held[3 - team]
	return `Hold {Config.Rules.Win[team]} kingdoms: you have {ours}, they have {theirs}.`, ours / Config.Rules.Win[team]
end)
