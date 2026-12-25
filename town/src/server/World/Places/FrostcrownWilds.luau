--!strict
-- Frostcrown, third pass: woods on the lower slopes, shelves of ice, a frozen lake, cave mouths, rope rails along the
-- way up, a giant's ski run that ended badly, a sledge, a snowman, and warm lamps in the cold.
-- Everything looks for its own ground, so nothing stands on ramps, roads or places, and all feet go into the slope.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(World.Places.FrostThings)
local FrostcrownGiants = require(World.Places.FrostcrownGiants)
local Kit = require(World.Kit)
local Land = require(game:GetService("ReplicatedStorage").Shared.World.Land)
local RedCraft = require(World.Places.RedCraft)

local C = FrostThings.Colors
local put, solid = FrostThings.Put, FrostThings.Solid

local Wilds = {}

-- The lowest ground under a thing of this radius: feet that start here never float.
local function lowest(x: number, z: number, radius: number): number
	local low = Land.HeightAt(x, z)
	for index = 0, 5 do
		local angle = index * math.pi / 3
		low = math.min(low, Land.HeightAt(x + math.cos(angle) * radius, z + math.sin(angle) * radius))
	end
	return low
end

local function highest(x: number, z: number, radius: number): number
	local high = Land.HeightAt(x, z)
	for index = 0, 5 do
		local angle = index * math.pi / 3
		high = math.max(high, Land.HeightAt(x + math.cos(angle) * radius, z + math.sin(angle) * radius))
	end
	return high
end

-- Which way is up the hill, flat; nil on level ground.
local function uphill(x: number, z: number): Vector3?
	local dx = Land.HeightAt(x + 5, z) - Land.HeightAt(x - 5, z)
	local dz = Land.HeightAt(x, z + 5) - Land.HeightAt(x, z - 5)
	local way = Vector3.new(dx, 0, dz)
	return if way.Magnitude > 0.05 then way.Unit else nil
end

local function free(spots: RedCraft.Spots, x: number, z: number, room: number): boolean
	return Land.RegionAt(x, z) == "Frostcrown" and Field.IsFree(x, z, room) and spots.Free(x, z, room)
end

-- The free spot nearest to (x, z) whose ground rises at most `rise` studs across `room`, between two heights.
local function near(
	spots: RedCraft.Spots,
	x: number,
	z: number,
	room: number,
	rise: number,
	from: number,
	to: number
): Vector3?
	for ring = 0, 12 do
		for step = 0, math.max(0, ring * 6 - 1) do
			local angle = step / math.max(1, ring * 6) * math.pi * 2 + ring
			local px, pz = x + math.cos(angle) * ring * 16, z + math.sin(angle) * ring * 16
			local at = Field.At(px, pz)
			if
				at.Y >= from
				and at.Y <= to
				and free(spots, px, pz, room)
				and highest(px, pz, room * 0.8) - lowest(px, pz, room * 0.8) <= rise
			then
				return at
			end
		end
	end
	return nil
end

-- A lamp for the cold: a bent post with a warm light under a red hood
function Wilds.Lamp(folder: Instance, at: Vector3, tall: number)
	local lamp = put(folder, "Lamp", CFrame.new(at) * CFrame.Angles(0, at.X, 0), tall / 11, {})
	FrostThings.Shine(lamp, C.Warm, math.min(60, tall * 3), 2.2)
end

-- A wood: firs close together, the tallest in the middle, one lamp at its edge. Returns how many firs stand.
function Wilds.Wood(folder: Instance, spots: RedCraft.Spots, at: Vector3, count: number, dice: Kit.Dice): number
	local reach = dice.Range(8.5, 11) * math.sqrt(count)
	local cold = math.clamp((at.Y - 60) / 200, 0, 1)
	local stand = 0
	for index = 1, count do
		local angle = index * 2.4 + at.X
		local out = reach * math.sqrt((index - 0.7) / count)
		local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
		if foot.Y > 2 and Land.SlopeAt(foot.X, foot.Z) < 1.2 and free(spots, foot.X, foot.Z, 5) then
			FrostThings.Pine(folder, foot, dice.Range(30, 44) * (1.15 - 0.35 * index / count), cold, dice)
			stand += 1
		end
	end
	if stand >= 3 then
		local lamp = Field.At(at.X + reach + 7, at.Z + 5)
		if free(spots, lamp.X, lamp.Z, 4) then
			Wilds.Lamp(folder, lamp, 11)
		end
	end
	spots.Take(at.X, at.Z, reach + 4)
	return stand
end

-- Posts and a rope beside each ramp, on its right going up. `ramps` are the ends of the decks.
function Wilds.Rails(folder: Instance, ramps: { { Vector3 } })
	for _, ramp in ramps do
		local from, to = ramp[1], ramp[2]
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Unit
		local side = Vector3.new(-flat.Z, 0, flat.X) * 22
		local last: Vector3? = nil
		for index = 0, 3 do
			local on = from:Lerp(to, index / 3) + side
			local top = Vector3.new(on.X, math.max(on.Y, Land.HeightAt(on.X, on.Z)) + 8, on.Z)
			local foot = lowest(on.X, on.Z, 3) - 3
			put(folder, "Post", CFrame.new(on.X, foot, on.Z), Vector3.new(1.4, (top.Y - foot) / 10, 1.4), {})
			if last then
				FrostThings.Between(folder, "Rope", last - Vector3.new(0, 1, 0), top - Vector3.new(0, 1, 0), 10, 1.2)
			end
			last = top
		end
	end
end

-- Slabs of ice that grew out of a steep wall, like steps, with icicles under the lowest.
function Wilds.Shelf(folder: Instance, at: Vector3, up: Vector3, dice: Kit.Dice)
	local wide = dice.Range(40, 52)
	local face = CFrame.lookAt(at, at - up)
	local size = wide / 46
	put(folder, "Shelf", face, Vector3.new(size, 1, 1), { Shadow = true, Name = "Ice" })
	for step = 0, 2 do
		solid(
			folder,
			face * CFrame.new((step - 1) * 7, 3 + step * 8, 5 + step * 7) * CFrame.Angles(0, (step - 1) * 0.16, 0),
			Vector3.new(wide * (1 - step * 0.22), 5, 36 - step * 6)
		)
	end
end

-- A frozen lake with a pale middle, cracks, and the skate a giant forgot. Golems can walk on it.
function Wilds.Lake(folder: Instance, at: Vector3, radius: number, dice: Kit.Dice)
	local low, high = lowest(at.X, at.Z, radius), highest(at.X, at.Z, radius)
	local top = low + (high - low) * 0.35 + 0.6
	local foot = Vector3.new(at.X, top, at.Z)
	FrostThings.SolidDrum(folder, foot - Vector3.new(0, 24, 0), radius, 24.2)
	put(
		folder,
		"Lake",
		CFrame.new(foot + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0),
		Vector3.new(radius / 48, 1.3, radius / 48),
		{ Name = "Ice" }
	)
	put(
		folder,
		"Skate",
		CFrame.new(foot + Vector3.new(-radius * 0.35, 0, radius * 0.3)) * CFrame.Angles(0, 0.7, 0),
		1.1
	)
	Wilds.Lamp(folder, foot + Vector3.new(radius * 0.8, 0, radius * 0.72), 13)
end

-- The mouth of an ice cave in a wall: dark inside, a warm light and a glint of gems far in.
function Wilds.Cave(folder: Instance, at: Vector3, up: Vector3)
	local face = CFrame.lookAt(at, at - up) -- -Z looks out of the hill
	local cave = put(folder, "Cave", face, 1, { Shadow = true, Name = "Ice" })
	FrostThings.Shine(cave, C.Warm, 46, 2.6)
	for side = -1, 1, 2 do
		solid(folder, face * CFrame.new(side * 19, 6, 0) * CFrame.Angles(0, 0, -side * 0.14), Vector3.new(13, 52, 16))
	end
	solid(folder, face * CFrame.new(0, 31, 1), Vector3.new(56, 11, 19))
end

-- Two tracks down the slope in long bends, and at their end a heap of snow with skis, a hat and one pole.
function Wilds.SkiRun(folder: Instance, spots: RedCraft.Spots, start: Vector3): boolean
	local points = { start }
	local at = start
	for step = 1, 9 do
		local up = uphill(at.X, at.Z)
		if not up then
			break
		end
		local side = Vector3.new(-up.Z, 0, up.X) * math.sin(step * 0.9) * 9
		local nextAt = Field.At(at.X - up.X * 24 + side.X, at.Z - up.Z * 24 + side.Z)
		if nextAt.Y > at.Y - 1 or not free(spots, nextAt.X, nextAt.Z, 12) then
			break
		end
		table.insert(points, nextAt)
		at = nextAt
	end
	if #points < 5 then
		return false
	end
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		FrostThings.Between(folder, "Track", from + Vector3.new(0, 0.5, 0), to + Vector3.new(0, 0.5, 0), 24)
		spots.Take(from.X, from.Z, 12)
	end
	local last = points[#points]
	local heap = CFrame.lookAt(last, Vector3.new(points[#points - 1].X, last.Y, points[#points - 1].Z))
	put(folder, "SkiHeap", heap)
	spots.Take(last.X, last.Z, 30)
	return true
end

-- All of it. `ramps` are the ends of the decks of the way up.
function Wilds.Build(folder: Instance, spots: RedCraft.Spots, ramps: { { Vector3 } }, dice: Kit.Dice)
	Wilds.Rails(folder, ramps)

	-- By the road in, where everybody comes past
	local snowman = near(spots, 800, 120, 20, 9, 4, 400)
	if snowman then
		FrostcrownGiants.Snowman(folder, snowman, 2.2)
		spots.Take(snowman.X, snowman.Z, 24)
	end
	local sledge = near(spots, 1046, -196, 28, 12, 60, 400)
	if sledge then
		FrostcrownGiants.Sledge(folder, sledge, 0.9)
		spots.Take(sledge.X, sledge.Z, 32)
	end
	local lake = near(spots, 1180, 420, 56, 16, 150, 330)
		or near(spots, 1130, 470, 56, 16, 30, 260)
		or near(spots, 1500, 120, 56, 18, 30, 400)
	if lake then
		Wilds.Lake(folder, lake, 50, dice)
		spots.Take(lake.X, lake.Z, 62)
	end

	-- Ski runs, cave mouths and shelves want steep ground: look once, hand out the best
	local runs: { Vector3 } = {}
	local walls: { Vector3 } = {}
	Field.Scatter("Frostcrown", dice, { Apart = 64, From = 120, Slope = 1.6, Radius = 26 }, function(at, slope)
		if slope > 0.25 and slope < 0.8 and at.Y > 170 then
			table.insert(runs, at)
		end
		if slope > 0.7 then
			table.insert(walls, at)
		end
	end)
	local ran: { Vector3 } = {}
	for _, at in runs do
		local apart = true
		for _, other in ran do
			apart = apart and (other - at).Magnitude > 420
		end
		if #ran < 2 and apart and spots.Free(at.X, at.Z, 30) and Wilds.SkiRun(folder, spots, at) then
			table.insert(ran, at)
		end
	end
	local taken: { Vector3 } = {}
	for _, at in walls do
		local up = uphill(at.X, at.Z)
		local apart = true
		for _, other in taken do
			apart = apart and (other - at).Magnitude > 230
		end
		if not up or not apart or #taken >= 7 or not spots.Free(at.X, at.Z, 44) then
			continue
		end
		local rise = Land.HeightAt(at.X + up.X * 22, at.Z + up.Z * 22) - at.Y
		if rise < 20 then
			continue
		end
		if #taken % 3 == 0 and rise > 24 then
			Wilds.Cave(folder, at - Vector3.new(0, 3, 0), up)
		else
			Wilds.Shelf(folder, at, up, dice)
		end
		table.insert(taken, at)
		spots.Take(at.X, at.Z, 40)
	end

	-- Woods in a ring round the foot of the mountain, thick where the road comes in
	local firs = 0
	for index = 0, 9 do
		local angle = index * 0.63 + 0.2
		local far = 470 + (index % 3) * 70
		local at = near(spots, 1290 + math.cos(angle) * far, 90 + math.sin(angle) * far, 30, 26, 8, 235)
		if at and firs < 62 then
			firs += Wilds.Wood(folder, spots, at, if index % 2 == 0 then 8 else 6, dice)
		end
	end
end

return table.freeze(Wilds)
