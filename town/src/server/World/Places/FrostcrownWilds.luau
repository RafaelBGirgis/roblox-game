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
local Palette = require(World.Palette)
local RedCraft = require(World.Places.RedCraft)

local C = FrostThings.Colors
local rgb = Color3.fromRGB
local TRACK = rgb(188, 208, 234)
local DARK = rgb(34, 44, 72)

local SNOW: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local ICE: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Transparency = 0.2 }
local SHELF: Kit.Props =
	{ Name = "Ice", Material = Enum.Material.Ice, Transparency = 0.12, Collide = true, Shadow = true }
local FLOOR: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Collide = true }
local GLOW: Kit.Props = { Name = "Light", Material = Enum.Material.Neon }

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

-- A lamp for the cold: a post with a warm ball that shines. 3 parts.
function Wilds.Lamp(folder: Instance, at: Vector3, tall: number)
	local top = at + Vector3.new(0, tall, 0)
	Kit.Beam(folder, at - Vector3.new(0, 3, 0), top, tall * 0.09, C.WoodDark, WOOD)
	Kit.Box(folder, CFrame.new(top + Vector3.new(0, tall * 0.2, 0)), Vector3.new(1, 0.3, 1) * tall * 0.3, C.Roofs[1])
	local ball = Kit.Ball(folder, top + Vector3.new(0, tall * 0.07, 0), tall * 0.11, C.Warm, GLOW)
	RedCraft.Light(ball, C.Warm, math.min(60, tall * 3), 2.2)
end

-- A fir of three parts: thick below, white on top where it is cold.
local function fir(folder: Instance, foot: Vector3, height: number, cold: number, dice: Kit.Dice)
	local color = dice.Pick(C.Needles)
	local turn = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 3), 0)
	Kit.Disc(folder, turn * CFrame.new(0, -4, 0), height * 0.05, height * 0.3 + 4, C.WoodDark, WOOD)
	Kit.Box(
		folder,
		turn * CFrame.new(0, height * 0.44, 0),
		Vector3.new(height * 0.5, height * 0.44, height * 0.5),
		color:Lerp(Palette.Snow, cold * 0.25),
		{ Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
	)
	Kit.Box(
		folder,
		turn * CFrame.new(0, height * 0.8, 0) * CFrame.Angles(0, 0.7, 0),
		Vector3.new(height * 0.3, height * 0.36, height * 0.3),
		Kit.Shade(color, 0.08):Lerp(Palette.Snow, math.clamp(0.25 + cold, 0, 1)),
		{ Name = "Leaves", Material = Enum.Material.Grass }
	)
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
			fir(folder, foot, dice.Range(30, 44) * (1.15 - 0.35 * index / count), cold, dice)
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
			Kit.Beam(folder, Vector3.new(on.X, lowest(on.X, on.Z, 3) - 3, on.Z), top, 1.6, C.Wood, WOOD)
			if last then
				Kit.Beam(folder, last - Vector3.new(0, 1.5, 0), top - Vector3.new(0, 1.5, 0), 0.5, C.Rope)
			end
			last = top
		end
		if last then
			Kit.Ball(folder, last + Vector3.new(0, 1, 0), 1.6, C.Flags[1])
		end
	end
end

-- Slabs of ice that grew out of a steep wall, like steps, with icicles under the lowest. 5 parts.
function Wilds.Shelf(folder: Instance, at: Vector3, up: Vector3, dice: Kit.Dice)
	local wide = dice.Range(40, 52)
	local face = CFrame.lookAt(at, at - up)
	for step = 0, 2 do
		local size = Vector3.new(wide * (1 - step * 0.22), 5, 36 - step * 6)
		Kit.Box(
			folder,
			face * CFrame.new((step - 1) * 7, 3 + step * 8, 5 + step * 7) * CFrame.Angles(0, (step - 1) * 0.16, 0),
			size,
			if step == 1 then C.IcePale else C.Ice,
			SHELF
		)
	end
	for index = -1, 1, 2 do
		local long = dice.Range(8, 13)
		Kit.Box(
			folder,
			face * CFrame.new(index * wide * 0.3 - 7, -0.5 - long / 2, -5),
			Vector3.new(2.6, long, 2.6),
			C.IcePale,
			ICE
		)
	end
end

-- A frozen lake with a pale middle, cracks, and the skate a giant forgot. Golems can walk on it.
function Wilds.Lake(folder: Instance, at: Vector3, radius: number, dice: Kit.Dice)
	local low, high = lowest(at.X, at.Z, radius), highest(at.X, at.Z, radius)
	local top = low + (high - low) * 0.35 + 0.6
	local foot = Vector3.new(at.X, top, at.Z)
	Kit.Drum(folder, foot - Vector3.new(0, 24, 0), radius, 24, C.IceDeep, FLOOR)
	Kit.Drum(folder, foot - Vector3.new(0, 5.8, 0), radius * 0.72, 6, C.Ice, FLOOR)
	Kit.Drum(folder, foot + Vector3.new(radius * 0.2, -5.6, -radius * 0.1), radius * 0.38, 6, C.IcePale, FLOOR)
	for index = 1, 3 do
		local angle = index * 2.3 + dice.Range(0, 0.6)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = foot + way * radius * 0.15 + Vector3.new(0, 0.45, 0)
		Kit.Box(
			folder,
			CFrame.lookAt(from + way * radius * 0.3, from + way * radius),
			Vector3.new(0.9, 0.2, radius * 0.6),
			Palette.Snow
		)
	end
	-- Snow banks on the shore, and the skate
	for index = 1, 7 do
		local angle = index * 0.9 + 0.4
		local bank = foot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * 0.98
		local size = dice.Range(11, 17)
		Kit.Ball(
			folder,
			Vector3.new(bank.X, math.max(top, Land.HeightAt(bank.X, bank.Z)) - size * 0.5, bank.Z),
			size,
			Palette.Snow,
			SNOW
		)
	end
	local skate = CFrame.new(foot + Vector3.new(-radius * 0.35, 0, radius * 0.3)) * CFrame.Angles(0, 0.7, 0)
	Kit.Box(
		folder,
		skate * CFrame.new(0, 0.9, 0),
		Vector3.new(1.2, 1.8, 24),
		rgb(206, 214, 226),
		{ Material = Enum.Material.Metal }
	)
	Kit.Box(folder, skate * CFrame.new(0, 4.6, 0), Vector3.new(7, 5.6, 20), C.Flags[1], { Shadow = true })
	Kit.Box(folder, skate * CFrame.new(0, 10.4, 5.5), Vector3.new(7, 7, 8), C.Flags[1])
	Kit.Box(folder, skate * CFrame.new(0, 14.4, 5.5), Vector3.new(8, 1.6, 9), C.Flags[5], SNOW)
	Wilds.Lamp(folder, foot + Vector3.new(radius * 0.8, 0, radius * 0.72), 13)
end

-- The mouth of an ice cave in a wall: dark inside, a warm light and a glint of gems far in. 12 parts.
function Wilds.Cave(folder: Instance, at: Vector3, up: Vector3, dice: Kit.Dice)
	local face = CFrame.lookAt(at, at - up) -- -Z looks out of the hill
	Kit.Box(folder, face * CFrame.new(0, 9, 7), Vector3.new(30, 34, 16), DARK)
	for side = -1, 1, 2 do
		Kit.Box(
			folder,
			face * CFrame.new(side * 19, 6, 0) * CFrame.Angles(0, 0, -side * 0.14),
			Vector3.new(13, 52, 16),
			if side == 1 then C.Ice else C.IceDeep,
			SHELF
		)
		Kit.Box(
			folder,
			face * CFrame.new(side * 7, 22 - dice.Range(3, 6), -2),
			Vector3.new(2.4, 11, 2.4),
			C.IcePale,
			ICE
		)
	end
	Kit.Box(folder, face * CFrame.new(0, 31, 1) * CFrame.Angles(0, 0, 0.05), Vector3.new(56, 11, 19), C.IcePale, SHELF)
	Kit.Box(folder, face * CFrame.new(-2, 37.5, 1), Vector3.new(46, 4, 17), Palette.Snow, SNOW)
	Kit.Box(folder, face * CFrame.new(1, 23, -3), Vector3.new(2.8, 8, 2.8), C.Ice, ICE)
	local lamp = Kit.Ball(folder, (face * CFrame.new(-5, 5, 0)).Position, 1.5, C.Warm, GLOW)
	RedCraft.Light(lamp, C.Warm, 46, 2.6)
	for index = 1, 2 do
		Kit.Box(
			folder,
			face * CFrame.new(index * 6 - 4, 2 + index * 1.5, 0.5) * CFrame.Angles(0.7, index, 0.7),
			Vector3.one * (1.6 + index * 0.6),
			Palette.Crystals[index],
			GLOW
		)
	end
	-- Tiny rope posts that lead in
	Kit.Box(folder, face * CFrame.new(-11, 0.5, -14), Vector3.new(0.7, 5, 0.7), C.Wood, WOOD)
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
		local way = CFrame.lookAt((from + to) / 2 + Vector3.new(0, 0.5, 0), to + Vector3.new(0, 0.5, 0))
		for side = -1, 1, 2 do
			Kit.Box(
				folder,
				way * CFrame.new(side * 6, 0, 0),
				Vector3.new(4, 1.2, (to - from).Magnitude + 3),
				TRACK,
				SNOW
			)
		end
		spots.Take(from.X, from.Z, 12)
	end
	local last = points[#points]
	local heap = CFrame.lookAt(last, Vector3.new(points[#points - 1].X, last.Y, points[#points - 1].Z))
	Kit.Ball(folder, last - Vector3.new(0, 6, 0), 17, Palette.Snow, SNOW)
	Kit.Ball(folder, (heap * CFrame.new(11, -5, 6)).Position, 10, Kit.Shade(Palette.Snow, -0.04), SNOW)
	for side = -1, 1, 2 do
		local ski = heap * CFrame.new(side * 5, 12, 2) * CFrame.Angles(-1.0 + side * 0.25, side * 0.3, side * 0.2)
		Kit.Box(folder, ski, Vector3.new(4.4, 1.2, 50), C.Flags[1], { Shadow = true })
		Kit.Box(
			folder,
			ski * CFrame.new(0, 1.6, -25.4) * CFrame.Angles(0.6, 0, 0),
			Vector3.new(4.4, 1.2, 6),
			C.Flags[2]
		)
	end
	Kit.Drum(folder, (heap * CFrame.new(-2, 9.5, -4)).Position, 6.2, 6.5, C.Flags[3])
	Kit.Drum(folder, (heap * CFrame.new(-2, 9, -4)).Position, 6.9, 2.2, C.Flags[5])
	Kit.Ball(folder, (heap * CFrame.new(-2, 18, -4)).Position, 2.8, C.Flags[5])
	local pole = heap * CFrame.new(-24, 0, 10) * CFrame.Angles(0.2, 0, 0.3)
	Kit.Box(folder, pole * CFrame.new(0, 16, 0), Vector3.new(1.1, 40, 1.1), C.WoodDark, WOOD)
	Kit.Disc(folder, pole * CFrame.new(0, 5, 0), 3.4, 0.6, C.Flags[2])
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
			Wilds.Cave(folder, at - Vector3.new(0, 3, 0), up, dice)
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
