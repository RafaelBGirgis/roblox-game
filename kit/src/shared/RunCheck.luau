--!strict
-- Decides whether a score could have come from an honest run. It catches impossible scores, not careful cheating:
-- where the server can see the scoring happen, count points there instead (RoundService:AddPoints).
local KitConfig = require(script.Parent.Config.KitConfig)
local Validate = require(script.Parent.Util.Validate)

local RunCheck = {}

-- Returns true, or false and a short reason for the logs.
function RunCheck.Claimed(score: unknown, seconds: number, rules: KitConfig.RunRules?): (boolean, string?)
	if rules == nil then
		return false, "KitConfig.RunRules is not set"
	end
	if not Validate.Integer(score, 0) then
		return false, "not a whole number of points"
	end
	local points = score :: number
	if seconds < rules.MinSeconds then
		return false, "finished too quickly"
	elseif points < rules.MinScore then
		return false, "below the lowest possible score"
	elseif points > rules.MaxScore then
		return false, "above the highest possible score"
	elseif points > rules.StartAllowance + rules.MaxPointsPerSecond * seconds then
		return false, "scored too fast"
	end
	return true, nil
end

function RunCheck.IsBetter(score: number, best: number?, lowerIsBetter: boolean): boolean
	if best == nil then
		return true
	end
	return if lowerIsBetter then score < best else score > best
end

return table.freeze(RunCheck)
