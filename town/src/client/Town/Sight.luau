--!strict
-- Which parts of a body's town can be seen at all. The rooms in the chest are hidden by the body from behind and by the
-- doors in a fight; the terraces on the back are hidden by the body from the front. What cannot be seen is not drawn,
-- so a town with a full chest costs no more than one without. No Roblox services.
local StyleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.StyleConfig)

local SIGHT = StyleConfig.Sight

local Sight = {}

-- Where the eye is as seen from the body: `turn` 0 straight in front of the chest .. 180 behind, `rise` degrees up.
function Sight.Angles(body: CFrame, eye: Vector3): (number, number)
	local at = body:PointToObjectSpace(eye)
	local flat = math.sqrt(at.X * at.X + at.Z * at.Z)
	local turn = math.deg(math.atan2(math.abs(at.X), -at.Z))
	return turn, math.deg(math.atan2(at.Y, flat))
end

-- `door` is how far the doors stand open, in degrees; `before` whether it is drawn now (a border does not flicker).
function Sight.Chest(turn: number, rise: number, door: number, before: boolean): boolean
	if door < SIGHT.DoorShut then
		return false
	end
	local slack = if before then SIGHT.Slack else 0
	local most = if door > SIGHT.DoorWide then SIGHT.ChestWide else SIGHT.ChestAjar
	return turn < most + slack and math.abs(rise) < SIGHT.ChestRise + slack
end

function Sight.Back(turn: number, rise: number, before: boolean): boolean
	local slack = if before then SIGHT.Slack else 0
	return turn > SIGHT.Back - slack or math.abs(rise) > SIGHT.BackRise - slack
end

return table.freeze(Sight)
