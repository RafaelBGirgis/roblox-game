--!strict
-- Where things are in a battle seen from above (WAR.md, "Seen from above"): the camera, how far the ground moves under a finger, and
-- the small round map, which is turned like the picture. Pure numbers, so tests/above_test.luau can ask it as well.
local ABOVE = require(script.Parent.Config.FieldConfig).Above

export type Aim = { X: number, Z: number, Far: number } -- the middle of the picture, and studs from there to the camera

local AboveMath = {}

local turn, slope = math.rad(ABOVE.Yaw), math.rad(ABOVE.Pitch)
-- On the ground: up in the picture, and to its right
local aheadX, aheadZ = math.sin(turn), -math.cos(turn)
local rightX, rightZ = -aheadZ, aheadX
local HALF = math.tan(math.rad(ABOVE.Lens) / 2)

function AboveMath.Frame(aim: Aim, height: number): CFrame
	local at = Vector3.new(aim.X, height, aim.Z)
	local look = Vector3.new(aheadX * math.cos(slope), -math.sin(slope), aheadZ * math.cos(slope))
	return CFrame.lookAt(at - look * aim.Far, at)
end

-- Studs of ground for a pixel in the middle of a picture so many pixels high
function AboveMath.PerPixel(far: number, high: number): number
	return 2 * HALF * far / math.max(1, high)
end

-- The ground that lies so many pixels to the right and down
function AboveMath.Ground(right: number, down: number, far: number, high: number): (number, number)
	local each = AboveMath.PerPixel(far, high)
	local x, y = right * each, -down * each / math.sin(slope)
	return rightX * x + aheadX * y, rightZ * x + aheadZ * y
end

function AboveMath.Clamp(aim: Aim, middleX: number, middleZ: number): Aim
	local dx, dz = aim.X - middleX, aim.Z - middleZ
	local share = math.min(1, ABOVE.Room / math.max(1, math.sqrt(dx * dx + dz * dz)))
	return {
		X = middleX + dx * share,
		Z = middleZ + dz * share,
		Far = math.clamp(aim.Far, ABOVE.Least, ABOVE.Most),
	}
end

-- Nearer or further, and the spot under the pointer stays there
function AboveMath.Zoom(aim: Aim, times: number, x: number, z: number): Aim
	local far = math.clamp(aim.Far * times, ABOVE.Least, ABOVE.Most)
	local share = far / aim.Far
	return { X = x + (aim.X - x) * share, Z = z + (aim.Z - z) * share, Far = far }
end

-- On the round map: -1..1 to the right and down, from its middle
function AboveMath.OnMap(dx: number, dz: number, radius: number): (number, number)
	return (dx * rightX + dz * rightZ) / radius, -(dx * aheadX + dz * aheadZ) / radius
end

function AboveMath.FromMap(right: number, down: number, radius: number): (number, number)
	return (rightX * right - aheadX * down) * radius, (rightZ * right - aheadZ * down) * radius
end

-- Half the width and height of what the picture shows, on the map
function AboveMath.Seen(far: number, wide: number, high: number, radius: number): (number, number)
	return HALF * far * wide / math.max(1, high) / radius, HALF * far / math.sin(slope) / radius
end

-- How far away it begins: near, but on an upright screen so far that the army fits between the sides
function AboveMath.First(wide: number, high: number): number
	local fits = ABOVE.FirstWide / (2 * HALF) * high / math.max(1, wide)
	return math.clamp(fits, ABOVE.First, ABOVE.Most)
end

-- Whether the way from one point to another goes through a box round 0,0,0
function AboveMath.Crosses(from: Vector3, to: Vector3, half: Vector3): boolean
	local enter: number, leave: number = 0, 1
	local starts, ends, halves = { from.X, from.Y, from.Z }, { to.X, to.Y, to.Z }, { half.X, half.Y, half.Z }
	for axis = 1, 3 do
		local start, way, reach = starts[axis], ends[axis] - starts[axis], halves[axis]
		if math.abs(way) < 1e-6 then
			if math.abs(start) > reach then
				return false
			end
		else
			local one, other = (-reach - start) / way, (reach - start) / way
			enter = math.max(enter, math.min(one, other))
			leave = math.min(leave, math.max(one, other))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

-- Whether a golem that stands at X, Y, Z covers a spot: it is about as wide as its radius, and a little more than twice as high
function AboveMath.BehindGolem(
	at: Vector3,
	eye: Vector3,
	golem: { X: number, Y: number, Z: number, Radius: number }
): boolean
	local wide = golem.Radius * 0.8
	local wayX, wayZ = eye.X - at.X, eye.Z - at.Z
	local flat = wayX * wayX + wayZ * wayZ
	if flat < 0.01 then
		return false
	end
	local share = math.clamp(((golem.X - at.X) * wayX + (golem.Z - at.Z) * wayZ) / flat, 0, 1)
	local x, z = at.X + wayX * share - golem.X, at.Z + wayZ * share - golem.Z
	local y = at.Y + (eye.Y - at.Y) * share - golem.Y
	return share > 0 and x * x + z * z < wide * wide and y < golem.Radius * 2.2
end

-- A model that one can walk through is no box: its parts, as shares of the model's box from its middle (X, Y, Z, then half sizes)
local OPEN: { [string]: { { number } } } = {
	-- Two towers, and what lies over the way between them
	Gatehouse = {
		{ -0.353, 0, -0.144, 0.12, 0.5, 0.28 },
		{ 0.353, 0, -0.144, 0.12, 0.5, 0.28 },
		{ 0, 0.36, -0.144, 0.24, 0.14, 0.2 },
	},
	-- The light of the torches beside the gate hides nobody
	Glow = {},
}
function AboveMath.Boxes(name: string): { { number } }?
	return OPEN[name]
end

return table.freeze(AboveMath)
