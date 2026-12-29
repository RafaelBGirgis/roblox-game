--!strict
-- How far the small life of the regions is seen (client/Controllers/LifeController). Pure; the numbers are in Config/LifeConfig.
local LifeConfig = require(script.Parent.Config.LifeConfig)

local LifeRules = {}

-- What the distances are multiplied with: 1 for a small golem with the camera close, more for a big one or a far camera.
function LifeRules.Stretch(scale: number, camera: number): number
	local more = math.max(scale - LifeConfig.StretchFrom, 0) / LifeConfig.StretchScale
		+ math.max(camera, 0) / LifeConfig.StretchCamera
	return if more ~= more then 1 else math.min(1 + more, LifeConfig.StretchMost)
end

-- Whether a creature `distance` from the golem stays. In view it keeps until `away`; out of view it makes room for nearer
-- ones a little beyond `reach`, where new ones begin.
function LifeRules.Keeps(distance: number, reach: number, away: number, seen: boolean): boolean
	return distance <= (if seen then away else math.min(reach * 1.1, away))
end

return table.freeze(LifeRules)
