--!strict
-- What is special about Rival warlord on a player's screen (WAR.md): his kingdoms first, then he.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CampaignView = require(script.Parent.Parent:WaitForChild("War").CampaignView)
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Warlord)

local loses = Config.Rules.Win[2]

return CampaignView.New(function(info: any, team: number): (string, number?)
	local his = info.Held[3 - team]
	if his == 0 then
		return "He has no kingdom left. Beat him once more, and it is over!", 1
	end
	return `Take the warlord's kingdoms, then beat him. He holds {his}, and with {loses} he wins.`, 1 - his / loses
end)
