--!strict
-- What is special about War of the Seven Kingdoms on a player's screen (WAR.md): what to do, and how far it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Kingdoms)
local RealmsGoal = require(script.Parent.Parent:WaitForChild("War").RealmsGoal)

return {
	Update = function(kit: any)
		local info: any, me: any = kit.Info, kit.War.Sides[kit.Me]
		local held: any = info.Held
		if me == nil or held == nil then
			return
		end
		kit.Clock(info.Left)
		local ours, theirs = (held :: any)[me.Team], (held :: any)[3 - me.Team]
		if RealmsGoal.Gem(kit) then
			return
		elseif info.Ahead == me.Team then
			kit.Goal(`You hold {ours} kingdoms. Keep {Config.Win} for {info.WinIn} s!`, 1 - info.WinIn / Config.WinHold)
		elseif info.Ahead ~= 0 then
			kit.Goal(`They hold {theirs} kingdoms. Take one within {info.WinIn} s!`, info.WinIn / Config.WinHold)
		else
			kit.Goal(`Hold {Config.Win} kingdoms: you have {ours}, they have {theirs}.`, ours / Config.Win)
		end
	end,
	Events = RealmsGoal.Events,
}
