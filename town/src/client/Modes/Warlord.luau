--!strict
-- What is special about Rival warlord on a player's screen (WAR.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Warlord)
local RealmsGoal = require(script.Parent.Parent:WaitForChild("War").RealmsGoal)

return {
	Update = function(kit: any)
		local info = kit.Info
		if info.Held == nil or RealmsGoal.Gem(kit) then
			return
		elseif info.Ahead ~= 0 then
			kit.Goal(`He holds {info.Held[2]} kingdoms. Take one within {info.WinIn} s!`, info.WinIn / Config.LosesHold)
			return
		end
		-- How much courage he has left
		for _, body in kit.War.Bodies do
			local side = kit.War.Sides[body.Side]
			if body.Kind == "Golem" and side and side.Team == 2 then
				kit.Goal(
					`Bring the warlord down and take his gemstone. He holds {info.Held[2]} kingdoms, you {info.Held[1]}.`,
					body.Health / body.Most
				)
			end
		end
	end,
	Events = RealmsGoal.Events,
}
