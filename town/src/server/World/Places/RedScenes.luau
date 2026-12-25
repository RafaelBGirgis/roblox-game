--!strict
-- Red Steps, the second helping: flat-topped buttes, steam vents, shadecaps (the plant the tiny people sit under;
-- RedGarden plants them in groves),
-- rock shelves, the coal railway, the clay kilns and the footprints an old giant left in the stone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedCraft = require(World.Places.RedCraft)
local RedThings = require(World.Places.RedThings)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local C = RedThings.Colors
local rgb = Color3.fromRGB
local CAP = { rgb(64, 188, 178), rgb(250, 208, 96), rgb(244, 128, 150) }
local STALK = rgb(246, 226, 190)
local COAL = rgb(52, 48, 58)
local RAIL = rgb(120, 124, 140)
local PRINT = rgb(150, 74, 58)
local GARDEN = rgb(116, 186, 96)
local POOL = rgb(112, 190, 206)

local ROCK: Kit.Props = { Name = "Rock", Material = Enum.Material.Sandstone, Collide = true, Shadow = true }
local STONE: Kit.Props = { Name = "Stone", Material = Enum.Material.Sandstone }
local STEAM: Kit.Props = { Name = "Steam", Transparency = 0.35 }

local RedScenes = {}

local function layer(index: number): Color3
	return C.Layers[(index - 1) % #C.Layers + 1]
end

-- The first dry, flat, free spot on rings around a point, or nil
local function near(spots: RedCraft.Spots, x: number, z: number, from: number, room: number, bumps: number): Vector3?
	for ring = 0, 7 do
		for step = 0, 11 do
			local angle = step * math.pi / 6 + ring * 0.4
			local out = from + ring * 14
			local px, pz = x + math.cos(angle) * out, z + math.sin(angle) * out
			local at = Field.At(px, pz)
			if
				at.Y > WorldConfig.WaterLevel + 2
				and Land.SlopeAt(px, pz) < 0.3
				and math.abs(Field.At(px + room * 0.6, pz).Y - at.Y) < bumps
				and math.abs(Field.At(px - room * 0.6, pz).Y - at.Y) < bumps
				and math.abs(Field.At(px, pz + room * 0.6).Y - at.Y) < bumps
				and math.abs(Field.At(px, pz - room * 0.6).Y - at.Y) < bumps
				and spots.Free(px, pz, room)
			then
				return at
			end
		end
	end
	return nil
end

-- A table mountain in stripes, with somebody's hut on top
function RedScenes.Butte(folder: Instance, foot: Vector3, radius: number, height: number, dice: Kit.Dice)
	local first = math.floor(dice.Range(1, 7))
	local bands = { 0.34, 0.2, 0.28, 0.18 }
	-- Down to the lowest ground under its rim, so that its foot never shows over a slope
	local low = foot.Y
	for step = 0, 11 do
		local angle = step * math.pi / 6
		for _, out in { 0.6, 1.12 } do
			low = math.min(
				low,
				Field.At(foot.X + math.cos(angle) * radius * out, foot.Z + math.sin(angle) * radius * out).Y
			)
		end
	end
	local deep = foot.Y - low + 8
	local y = -deep
	for index, share in bands do
		local tall = (height + deep) * share
		local wide = radius * (1.16 - index * 0.08) * (if index % 2 == 0 then 0.93 else 1)
		Kit.Disc(folder, CFrame.new(foot + Vector3.new(0, y, 0)), wide, tall + 1, layer(first + index), ROCK)
		y += tall
	end
	-- A skirt of fallen rock where the ground drops away, so the wall does not meet the slope in a straight line
	if deep > 20 then
		Kit.Disc(folder, CFrame.new(foot + Vector3.new(0, -deep, 0)), radius * 1.3, deep * 0.45, layer(first), ROCK)
	end
	local top = foot + Vector3.new(dice.Range(-0.3, 0.3) * radius, height, dice.Range(-0.3, 0.3) * radius)
	Kit.Drum(folder, top, 5, 5, C.Carved, STONE)
	Kit.Ball(folder, top + Vector3.new(0, 5.4, 0), 5.6, dice.Pick(C.Cloth), { Name = "Roof" })
	Kit.Beam(folder, top + Vector3.new(9, 0, 2), top + Vector3.new(9, 14, 2), 0.9, C.Wood)
	Kit.Box(folder, CFrame.new(top + Vector3.new(12, 12, 2)), Vector3.new(6, 4, 0.4), dice.Pick(C.Cloth))
end

-- A hole that breathes
function RedScenes.Vent(folder: Instance, at: Vector3, size: number)
	local frame = Field.Frame(at.X, at.Z, 0, 0.6)
	Kit.Disc(folder, frame * CFrame.new(0, -1.5, 0), size, 3.4, C.Dark, STONE)
	local glow = Kit.Disc(
		folder,
		frame * CFrame.new(0, 1.7, 0),
		size * 0.62,
		0.4,
		C.Ember,
		{ Name = "Glow", Material = Enum.Material.Neon }
	)
	RedCraft.Light(glow, C.Ember, 28, 1.1)
	for puff = 1, 3 do
		local props: Kit.Props = table.clone(STEAM)
		props.Transparency = 0.2 + puff * 0.18
		Kit.Ball(
			folder,
			at + Vector3.new(puff * size * 0.22, size * (0.5 + puff * 1.15), puff * size * 0.1),
			size * (0.5 + puff * 0.22),
			C.Smoke,
			props
		)
	end
end

-- Our own plant: a pale bent stalk with a flat, bright cap that throws a round shadow
function RedScenes.Shadecap(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local lean = Vector3.new(dice.Range(-0.2, 0.2), 0, dice.Range(-0.2, 0.2)) * height
	local head = foot + lean + Vector3.new(0, height, 0)
	Kit.Beam(folder, foot - Vector3.new(0, 1.5, 0), head, height * 0.09 + 0.5, STALK, { Name = "Shadecap" })
	local tilt = CFrame.new(head) * CFrame.Angles(lean.Z / height * 0.8, 0, -lean.X / height * 0.8)
	local color = dice.Pick(CAP)
	Kit.Disc(
		folder,
		tilt * CFrame.new(0, -0.4, 0),
		height * 0.46,
		height * 0.1 + 0.4,
		color,
		{ Name = "Shadecap", Shadow = true }
	)
	Kit.Ball(folder, (tilt * CFrame.new(0, height * 0.1, 0)).Position, height * 0.2, Kit.Shade(color, 0.25))
end

-- Low layered rock that the ground lost a bit of
function RedScenes.Shelf(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local first = math.floor(dice.Range(1, 7))
	local frame = Field.Frame(at.X, at.Z, dice.Range(0, 6), 0.7)
	Kit.Disc(folder, frame * CFrame.new(0, -2, 0), size * 1.25, 3.6, layer(first), STONE)
	Kit.Disc(folder, frame * CFrame.new(size * 0.22, 1.4, size * 0.12), size * 0.86, 2.4, layer(first + 2), STONE)
	Kit.Disc(folder, frame * CFrame.new(size * 0.4, 3.6, size * 0.26), size * 0.5, 2, layer(first + 5), STONE)
end

-- Rails in a half ring around the coal, three little wagons, and a hole in a heap where they come from
function RedScenes.Railway(folder: Instance, middle: Vector3, radius: number, dice: Kit.Dice)
	local pieces, from = 9, dice.Range(0, 6)
	local function point(index: number, out: number): Vector3
		local angle = from + index * math.pi / pieces
		return Field.At(middle.X + math.cos(angle) * out, middle.Z + math.sin(angle) * out) + Vector3.new(0, 0.5, 0)
	end
	for index = 0, pieces - 1 do
		Kit.Beam(folder, point(index, radius), point(index + 1, radius), 3.4, C.Wood, { Name = "Sleepers" })
		for _, side in { -1.1, 1.1 } do
			local a, b = point(index, radius + side), point(index + 1, radius + side)
			Kit.Beam(folder, a + Vector3.new(0, 1.6, 0), b + Vector3.new(0, 1.6, 0), 0.6, RAIL, { Name = "Rail" })
		end
		if index % 3 == 1 then
			local a, b = point(index, radius), point(index + 0.4, radius)
			local frame = CFrame.lookAt(a + Vector3.new(0, 3.6, 0), b + Vector3.new(0, 3.6, 0))
			Kit.Box(folder, frame, Vector3.new(3.4, 2.6, 4.6), dice.Pick(C.Cloth), { Name = "Wagon" })
			Kit.Ball(folder, frame.Position + Vector3.new(0, 1.5, 0), 1.7, COAL, { Name = "Coal" })
		end
	end
	local mouth = point(0, radius)
	Kit.Ball(folder, mouth - Vector3.new(0, 2, 0), 9, layer(3), STONE)
	Kit.Ball(
		folder,
		mouth + (point(1, radius) - mouth).Unit * 5.6 + Vector3.new(0, 1, 0),
		4,
		C.Hollow,
		{ Name = "Mouth" }
	)
	local stop = point(pieces, radius)
	Kit.Box(folder, CFrame.new(stop + Vector3.new(0, 2, 0)), Vector3.new(4.4, 3, 4.4), C.Carved, STONE)
	Kit.Ball(folder, stop + Vector3.new(6, 1, 3), 4.5, COAL, { Name = "Coal" })
end

-- Three beehive kilns in a row, one of them hot, and what came out of them
function RedScenes.Kilns(folder: Instance, at: Vector3, dice: Kit.Dice)
	local frame = Field.Frame(at.X, at.Z, dice.Range(0, 6), 0)
	for index = -1, 1 do
		local size = 6 + (index + 1) * 1.2
		local kiln = frame * CFrame.new(index * 15, 0, 0)
		Kit.Ball(
			folder,
			(kiln * CFrame.new(0, size * 0.35, 0)).Position,
			size,
			C.Clay,
			{ Name = "Kiln", Shadow = true }
		)
		Kit.Drum(
			folder,
			(kiln * CFrame.new(0, size * 1.1, 0)).Position,
			size * 0.3,
			size * 0.6,
			C.Dark,
			{ Name = "Kiln" }
		)
		local hot = index == 1
		local door = Kit.Ball(
			folder,
			(kiln * CFrame.new(0, size * 0.3, -size * 0.82)).Position,
			size * 0.36,
			if hot then C.Ember else C.Hollow,
			{ Name = "Door", Material = if hot then Enum.Material.Neon else Enum.Material.SmoothPlastic }
		)
		if hot then
			RedCraft.Light(door, C.Ember, 44, 1.8)
			local puff = kiln * CFrame.new(1, size * 2.2, 0)
			Kit.Ball(folder, puff.Position, size * 0.42, C.Smoke, STEAM)
			Kit.Ball(folder, (puff * CFrame.new(2, size * 0.7, 1)).Position, size * 0.6, C.Smoke, STEAM)
		end
	end
	for pot = 1, 7 do
		local foot = frame * CFrame.new(-21 + pot * 5.2, 0, -13 - (pot % 2) * 3)
		local tall = dice.Range(2.4, 4.4)
		Kit.Drum(folder, foot.Position, tall * 0.42, tall, Kit.Shade(C.Clay, dice.Range(-0.15, 0.3)), { Name = "Pot" })
	end
end

-- Where an old giant stepped when the rock was soft. Rain stays in the heel, so the tiny people garden there.
function RedScenes.Footprint(folder: Instance, at: Vector3, angle: number, left: boolean, dice: Kit.Dice)
	local frame = Field.Frame(at.X, at.Z, angle, 0.5) * CFrame.new(0, -0.5, 0)
	local side = if left then -1 else 1
	local flat: Kit.Props = { Name = "Footprint", Material = Enum.Material.Sandstone }
	Kit.Disc(folder, frame * CFrame.new(0, 0, 12), 9, 1, PRINT, flat)
	Kit.Disc(folder, frame * CFrame.new(side * 1.5, 0, -7), 11.5, 1, PRINT, flat)
	Kit.Box(folder, frame * CFrame.new(side * 0.8, 0.5, 3), Vector3.new(15, 1, 16), PRINT, flat)
	for toe = 0, 3 do
		local out = (toe - 1.5) * 6.4 * -side + side * 1.5
		Kit.Disc(folder, frame * CFrame.new(out, 0, -21.5 + math.abs(toe - 1) * 1.6), 3.3 - toe * 0.3, 1, PRINT, flat)
	end
	Kit.Disc(folder, frame * CFrame.new(0, 0.3, 12.5), 5.6, 1, POOL, { Name = "Pool", Material = Enum.Material.Glass })
	local garden = frame * CFrame.new(side * 2, 1, -7)
	Kit.Disc(folder, garden, 7, 0.5, GARDEN, { Name = "Garden" })
	Kit.Ball(folder, (garden * CFrame.new(-3, 1.6, 2)).Position, 2, Kit.Shade(GARDEN, -0.15))
	Kit.Ball(folder, (garden * CFrame.new(3, 1.3, -2.4)).Position, 1.5, dice.Pick(C.Flowers))
	Kit.Drum(folder, (garden * CFrame.new(1.4, 0, 3)).Position, 1.5, 2, C.Carved, STONE)
	Kit.Ball(folder, (garden * CFrame.new(1.4, 2.1, 3)).Position, 1.7, dice.Pick(C.Cloth), { Name = "Roof" })
end

-- x, z, radius, height
local BUTTES = { { -1180, 2040, 40, 74 }, { -800, 2700, 44, 62 }, { -1400, 2520, 36, 56 }, { -380, 2190, 38, 80 } }
-- Along these the giant walked: x, z, the way in radians
local WALK = { -1010, 2200, 0.5 }

function RedScenes.Build(folder: Folder, spots: RedCraft.Spots, dice: Kit.Dice)
	local coal, clay
	for _, gather in WorldConfig.Gathers do
		if Land.RegionAt(gather.At.X, gather.At.Z) == "RedSteps" then
			if gather.Good == "Coal" then
				coal = gather.At
			elseif gather.Good == "Clay" then
				clay = gather.At
			end
		end
	end
	if coal then
		local radius = WorldConfig.GatherRadius + 22
		RedScenes.Railway(folder, coal, radius, dice)
		spots.Take(coal.X, coal.Z, radius + 8)
	end
	if clay then
		local at = near(spots, clay.X, clay.Z, WorldConfig.GatherRadius + 40, 24, 5)
		if at then
			RedScenes.Kilns(folder, at, dice)
			spots.Take(at.X, at.Z, 30)
		end
	end
	for _, butte in BUTTES do
		local at = near(spots, butte[1], butte[2], 0, butte[3] + 8, 16)
		if at then
			RedScenes.Butte(folder, at, butte[3], butte[4], dice)
			spots.Take(at.X, at.Z, butte[3] * 1.3 + 30)
		end
	end
	local way = Vector3.new(math.cos(WALK[3]), 0, math.sin(WALK[3]))
	local across = Vector3.new(-way.Z, 0, way.X)
	for step = 0, 3 do
		local left = step % 2 == 0
		local want = Vector3.new(WALK[1], 0, WALK[2]) + way * step * 78 + across * (if left then -17 else 17)
		local at = near(spots, want.X, want.Z, 0, 20, 6)
		if at then
			RedScenes.Footprint(folder, at, WALK[3] + math.pi / 2, left, dice)
			spots.Take(at.X, at.Z, 26)
		end
	end

	local vents, shelves = 0, 0
	Field.Scatter("RedSteps", dice, { Apart = 120, Slope = 0.2, From = 20, Radius = 10 }, function(at)
		if vents < 9 and spots.Free(at.X, at.Z, 60) then
			vents += 1
			RedScenes.Vent(folder, at, dice.Range(4.5, 7))
			spots.Take(at.X, at.Z, 60)
		end
	end)
	Field.Scatter("RedSteps", dice, { Apart = 100, Slope = 0.35, From = 2, Radius = 12 }, function(at)
		if shelves < 22 and spots.Free(at.X, at.Z, 40) then
			shelves += 1
			RedScenes.Shelf(folder, at, dice.Range(8, 14), dice)
			spots.Take(at.X, at.Z, 40)
		end
	end)
end

return table.freeze(RedScenes)
