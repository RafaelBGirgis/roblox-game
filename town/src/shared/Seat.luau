--!strict
-- How a golem settles where it sits down. On level ground it sits as it stands. Beside a slope the shelves in the rock on
-- its arms (GridConfig, `Pack`) would sink into the ground: then it turns until its arms lie along the slope, and only what
-- that leaves is made up by sitting higher.
local Shared = script.Parent
local BodyConfig = require(Shared.Config.BodyConfig)

local Seat = {}

-- Height of the ground at a place in the world, if there is any
export type Ground = (x: number, z: number) -> number?

-- How low the lowest open shelf on an arm lies under the root, in units, by the level of its rock
function Seat.Low(level: number): number?
	local low: number? = nil
	for _, shelf in BodyConfig.SitShelves do
		if level >= shelf.Level then
			low = shelf.Low
		end
	end
	return low
end

-- Facing `lookX`, `lookZ` (level, length 1): how much higher than on level ground the body has to sit at `at` for its
-- shelves to be clear, and how far its feet hang over the ground or are in it, all in units
local function measure(
	ground: Ground,
	at: Vector3,
	lookX: number,
	lookZ: number,
	scale: number,
	left: number?,
	right: number?
)
	local function rise(out: number, back: number): number?
		local x = at.X + (-lookZ * out - lookX * back) * scale
		local z = at.Z + (lookX * out - lookZ * back) * scale
		local height = ground(x, z)
		return if height then (height - at.Y) / scale else nil
	end
	local raise, hang, sunk = 0, 0, 0
	for side, low in { [-1] = left, [1] = right } :: { [number]: number } do
		for _, spot in BodyConfig.SitSpots do
			local up = rise(side * spot.Out, spot.Back)
			if up then
				raise = math.max(raise, up - low)
			end
		end
	end
	for _, side in { -1, 1 } do
		local foot = rise(side * BodyConfig.SitFeet.Out, BodyConfig.SitFeet.Back)
		if foot then
			hang = math.max(hang, -BodyConfig.SitUnits - foot)
			sunk = math.max(sunk, BodyConfig.SitUnits + foot)
		end
	end
	return raise, hang, sunk
end

-- `at` is where the root is on level ground, `look` where the body faces (level, length 1), `left` and `right` how low the
-- shelves on its arms lie (Seat.Low). Gives the way to face and how much higher to sit, in studs.
function Seat.Settle(
	ground: Ground,
	at: Vector3,
	look: Vector3,
	scale: number,
	left: number?,
	right: number?
): (Vector3, number)
	if left == nil and right == nil then
		return look, 0
	end
	local facing = look
	local raise, _, under = measure(ground, at, look.X, look.Z, scale, left, right)
	if raise > BodyConfig.SitStays or under > BodyConfig.SitSunkStays then
		-- As if all shelves were open, or it would turn again with the next one
		local full = Seat.Low(math.huge)
		local best = math.huge
		local steps = BodyConfig.SitTurns
		for step = 0, steps - 1 do
			local turn = step / steps * 2 * math.pi
			local cos, sin = math.cos(turn), math.sin(turn)
			local x, z = look.X * cos - look.Z * sin, look.X * sin + look.Z * cos
			local up, hang, sunk = measure(ground, at, x, z, scale, full, full)
			local cost = up + hang * BodyConfig.SitHangWeight + sunk * BodyConfig.SitSunkWeight
			if step > 0 then
				cost += BodyConfig.SitTurnWorth + (1 - cos) * BodyConfig.SitTurnWeight
			end
			if cost < best then
				best, facing = cost, if step == 0 then look else Vector3.new(x, 0, z)
			end
		end
		raise = measure(ground, at, facing.X, facing.Z, scale, left, right)
	end
	return facing, math.min(raise, BodyConfig.SitRaise) * scale
end

return Seat
