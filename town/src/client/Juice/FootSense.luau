--!strict
-- Tells when a foot comes down, from how high it is under the body frame by frame. It learns how far this body lifts its
-- feet, so any animation and any size will do.
export type Foot = { Low: number, High: number, Up: boolean, Since: number }

local LEAST_LIFT = 0.12 -- units of BodyScale; less is only breathing
local FORGET = 0.6 -- share of the range forgotten in a second

local FootSense = {}

function FootSense.new(): Foot
	return { Low = math.huge, High = -math.huge, Up = false, Since = math.huge }
end

-- `height` of the foot in units of BodyScale, on the body's own up axis. True in the frame it comes down.
function FootSense.Step(foot: Foot, height: number, dt: number, rest: number): boolean
	foot.Since += dt
	if foot.Low > foot.High then
		foot.Low, foot.High = height, height
		return false
	end
	local range = foot.High - foot.Low
	foot.Low = math.min(height, foot.Low + range * FORGET * dt)
	foot.High = math.max(height, foot.High - range * FORGET * dt)
	range = foot.High - foot.Low
	if range < LEAST_LIFT then
		foot.Up = false
		return false
	end
	local share = (height - foot.Low) / range
	if share > 0.5 then
		foot.Up = true
	elseif foot.Up and share < 0.2 then
		foot.Up = false
		if foot.Since >= rest then
			foot.Since = 0
			return true
		end
	end
	return false
end

return table.freeze(FootSense)
