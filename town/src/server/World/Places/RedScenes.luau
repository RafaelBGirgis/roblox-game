--!strict
-- Red Steps, the second helping: flat-topped buttes, steam vents, shadecaps (the plant the tiny people sit under;
-- RedGarden plants them in groves),
-- rock shelves, the coal railway, the clay kilns and the footprints an old giant left in the stone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RedCraft = require(World.Places.RedCraft)
local RedThings = require(World.Places.RedThings)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local C = RedThings.Colors
local rgb = Color3.fromRGB
local CAP = { rgb(96, 226, 214), rgb(255, 220, 110), rgb(255, 160, 180) }
local COAL = rgb(112, 100, 124)
local POOL = rgb(96, 210, 236)

local SET = "WorldRedSteps"
local SHADOW: Models.Options = { Shadow = true }

local RedScenes = {}

-- A cloud of steam or smoke, `radius` in radius
function RedScenes.Puff(folder: Instance, at: Vector3, radius: number, clear: number, name: string?): BasePart
	local frame = CFrame.new(at) * CFrame.Angles(0, at.X + at.Y, 0)
	return Models.Place(folder, SET, "Puff", frame, radius / 2, { Name = name or "Steam", Transparency = clear })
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
	local deep = foot.Y - low
	local sink = math.max(0, deep + 1 - height * 0.2) -- the model reaches that much below its foot
	Models.Place(
		folder,
		SET,
		"Butte",
		CFrame.new(foot - Vector3.new(0, sink, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0),
		Vector3.new(radius / 40, (height + sink) / 74, radius / 40),
		SHADOW
	)
	local solid: Kit.Props = { Name = "Rock", Collide = true, Transparency = 1 }
	local half = (height + deep) / 2
	Kit.Drum(folder, foot - Vector3.new(0, deep + 4, 0), radius * 1.08, half + 4, C.Dark, solid)
	Kit.Drum(folder, foot + Vector3.new(0, half - deep, 0), radius * 0.88, half, C.Dark, solid)
end

-- A hole that breathes
function RedScenes.Vent(folder: Instance, at: Vector3, size: number)
	local vent = Models.Place(folder, SET, "Vent", Field.Frame(at.X, at.Z, size * 9, 0.6), size / 4.6, SHADOW)
	RedCraft.Shine(vent, C.Ember, 28, 1.1)
	for puff = 1, 2 do
		RedScenes.Puff(
			folder,
			at + Vector3.new(puff * size * 0.3, size * (0.3 + puff * 1.5), puff * size * 0.12),
			size * (0.45 + puff * 0.3),
			0.2 + puff * 0.2
		)
	end
end

-- Our own plant: a pale bent stalk with a flat, bright cap that throws a round shadow
function RedScenes.Shadecap(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local frame = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(folder, SET, "Shadecap", frame, height / 22, { Tint = dice.Pick(CAP), Shadow = true })
end

-- Low layered rock that the ground lost a bit of
function RedScenes.Shelf(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	Models.Place(folder, SET, "Shelf", Field.Frame(at.X, at.Z, dice.Range(0, 6), 0.7), size / 9.6, SHADOW)
end

-- Rails in a half ring around the coal, three little wagons, and the mine they come from
function RedScenes.Railway(folder: Instance, middle: Vector3, radius: number, dice: Kit.Dice)
	local pieces, from = 9, dice.Range(0, 6)
	local function point(index: number): Vector3
		local angle = from + index * math.pi / pieces
		return Field.At(middle.X + math.cos(angle) * radius, middle.Z + math.sin(angle) * radius)
			+ Vector3.new(0, 0.5, 0)
	end
	for index = 0, pieces - 1 do
		local a, b = point(index), point(index + 1)
		-- Three lengths of rail in each piece, so that the sleepers keep their distance
		local way = b - a
		local count = math.max(1, math.floor(way.Magnitude / 13 + 0.5))
		for step = 0, count - 1 do
			local size = Vector3.new(1.3, 1.3, way.Magnitude / count / 10)
			Models.Place(folder, SET, "Track", CFrame.lookAt(a + way * (step / count), b + way), size)
		end
		if index % 3 == 1 then
			local frame = CFrame.lookAt(a:Lerp(b, 0.4) + Vector3.new(0, 1.2, 0), b + Vector3.new(0, 1.2, 0))
			Models.Place(folder, "WorldHomeFolk", "OreCart", frame, 1.35, { Name = "Wagon", Shadow = true })
		end
	end
	local mouth, first = point(0), point(1)
	local out = Vector3.new(first.X - mouth.X, 0, first.Z - mouth.Z).Unit
	RedThings.Doorway(folder, CFrame.lookAt(mouth, mouth + out), 13)
	local stop = point(pieces)
	Models.Place(folder, "WorldHomeFolk", "Stall", CFrame.lookAt(stop, middle), 1.5, SHADOW)
	for lump = 1, 2 do
		Models.Place(
			folder,
			"WorldNature",
			"Rock",
			CFrame.new(stop + Vector3.new(2 + lump * 4, -0.5, lump * 3)) * CFrame.Angles(0, lump * 2, 0),
			1.4 + lump * 0.5,
			{ Name = "Coal", Tint = COAL }
		)
	end
end

-- Three beehive kilns in a row, one of them hot, and what came out of them
function RedScenes.Kilns(folder: Instance, at: Vector3, dice: Kit.Dice)
	local frame = Field.Frame(at.X, at.Z, dice.Range(0, 6), 0)
	for index = -1, 1 do
		local size = 6 + (index + 1) * 1.2
		local kiln = frame * CFrame.new(index * 15, 0, 0) * CFrame.Angles(0, index * -0.15, 0)
		Models.Place(folder, SET, "Kiln", kiln, size / 6, SHADOW)
		if index == 1 then
			local fire = Models.Place(folder, SET, "Embers", kiln * CFrame.new(0, 0, -size * 1.3), 1.2)
			RedCraft.Shine(fire, C.Ember, 44, 1.8)
			local puff = (kiln * CFrame.new(1, size * 2.2, 0)).Position
			RedScenes.Puff(folder, puff, size * 0.42, 0.25)
			RedScenes.Puff(folder, puff + Vector3.new(2, size * 0.8, 1), size * 0.6, 0.45)
		end
	end
	for side = -1, 1, 2 do
		local pots = frame * CFrame.new(side * 10, 0, -14 + side) * CFrame.Angles(0, side * 0.2, 0)
		Models.Place(folder, SET, "Pots", pots, dice.Range(0.9, 1.15), SHADOW)
	end
end

-- Where an old giant stepped when the rock was soft. Rain stays in the heel, so the tiny people garden there.
function RedScenes.Footprint(folder: Instance, at: Vector3, angle: number, left: boolean, dice: Kit.Dice)
	local frame = Field.Frame(at.X, at.Z, angle, 0.7)
	local side = if left then -1 else 1
	Models.Place(folder, "WorldHome", "Footprint", frame, Vector3.new(1.5, 1.5, 1.6), {
		Tint = rgb(255, 190, 150),
	})
	Kit.Disc(folder, frame * CFrame.new(0, 0.1, 12), 5.4, 0.6, POOL, { Name = "Pool", Material = Enum.Material.Glass })
	local garden = frame * CFrame.new(side * 2, 0.3, -7)
	Models.Place(folder, SET, "Cushion", garden * CFrame.new(-3.5, 0, 2), 0.45)
	Models.Place(folder, SET, "Cushion", garden * CFrame.new(3.6, 0, -3), 0.32, { Tint = dice.Pick(C.Flowers) })
	Models.Place(folder, "WorldMarks", "Hut", garden * CFrame.new(1.4, 0, 3), 1.2, SHADOW)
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
