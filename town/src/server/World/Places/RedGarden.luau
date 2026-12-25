--!strict
-- Red Steps, what grows and glows between the rocks: red grass, blooming cushions, shadecap groves, dry river beds
-- with a boat that waits for rain, rocks the tiny people painted, gardens hanging over the gorge and charcoal heaps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedCraft = require(World.Places.RedCraft)
local RedScenes = require(World.Places.RedScenes)
local RedThings = require(World.Places.RedThings)
local Models = require(ReplicatedStorage.Shared.Models)
local Land = require(ReplicatedStorage.Shared.World.Land)

local C = RedThings.Colors
local rgb = Color3.fromRGB
local GRASS = { rgb(255, 255, 255), rgb(255, 214, 224), rgb(255, 226, 190) }
local SAND = { rgb(255, 226, 172), rgb(255, 212, 158) }
local PEBBLE = { rgb(255, 246, 230), rgb(255, 206, 190), rgb(214, 226, 250) }

local SET = "WorldRedSteps"
local SHADOW: Models.Options = { Shadow = true }

local RedGarden = {}

local function ring(at: Vector3, angle: number, out: number): Vector3
	return Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
end

-- Red grass, `size` in radius: a big patch and `tufts` small ones at its rim
function RedGarden.Grass(folder: Instance, at: Vector3, size: number, tufts: number, dice: Kit.Dice)
	local look: Models.Options = { Name = "Grass", Tint = dice.Pick(GRASS) }
	local big = size * 0.8 / 6
	local frame = Field.Frame(at.X, at.Z, dice.Range(0, 6), 0.95)
	Models.Place(folder, SET, "RedGrass", frame, Vector3.new(big, 0.7 + big * 0.35, big), look)
	for index = 1, tufts do
		local foot = ring(at, index * 2.4 + size, size * dice.Range(0.85, 1.05))
		local small = size * dice.Range(0.055, 0.085)
		Models.Place(
			folder,
			SET,
			"RedGrass",
			Field.Frame(foot.X, foot.Z, index * 2, 0.95),
			Vector3.new(small, 0.7 + small * 0.3, small),
			look
		)
	end
end

-- A round green cushion, half in the ground; the ones that bloom wear a cap of one colour
function RedGarden.Cushion(folder: Instance, foot: Vector3, size: number, bloom: Color3?, dice: Kit.Dice)
	Models.Place(folder, SET, "Cushion", CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0), size / 6, {
		Tint = if bloom then Kit.Shade(bloom, 0.55) else nil,
		Shadow = true,
	})
end

local function meadow(folder: Instance, at: Vector3, dice: Kit.Dice)
	local size = dice.Range(19, 26)
	RedGarden.Grass(folder, at, size, 2, dice)
	local angle = dice.Range(0, 6)
	for index = 1, 2 do
		local foot = ring(at, angle + index * 2.2, size * dice.Range(0.9, 1.2))
		if Land.SlopeAt(foot.X, foot.Z) < 0.3 and Field.IsFree(foot.X, foot.Z, 8) then
			RedGarden.Grass(folder, foot, size * dice.Range(0.55, 0.78), index - 1, dice)
		end
	end
end

local function cushions(folder: Instance, at: Vector3, count: number, dice: Kit.Dice)
	local bloom = dice.Pick(C.Flowers)
	local angle = dice.Range(0, 6)
	for index = 1, count do
		local size = dice.Range(8.5, 10.5) / index ^ 0.45
		local foot = if index == 1 then at else ring(at, angle + index * 1.9, 7 + index * 3.4)
		if index == 1 or (Land.SlopeAt(foot.X, foot.Z) < 0.35 and Field.IsFree(foot.X, foot.Z, 5)) then
			RedGarden.Cushion(folder, foot, size, if index ~= 2 then bloom else nil, dice)
		end
	end
end

local function grove(folder: Instance, at: Vector3, dice: Kit.Dice)
	RedGarden.Grass(folder, at, dice.Range(13, 17), 0, dice)
	RedScenes.Shadecap(folder, at, dice.Range(20, 27), dice)
	local angle = dice.Range(0, 6)
	for index = 1, 2 do
		local foot = ring(at, angle + index * 2.5, dice.Range(11, 16))
		if Field.IsFree(foot.X, foot.Z, 5) then
			RedScenes.Shadecap(folder, foot, dice.Range(9, 15), dice)
		end
	end
	RedGarden.Cushion(folder, ring(at, angle + 0.9, 12), dice.Range(4, 5.5), dice.Pick(C.Flowers), dice)
end

-- A boulder with rings of paint, the pot it came out of, and a small one that got the rest
function RedGarden.Painted(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	Models.Place(folder, SET, "Painted", CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0), size / 6, SHADOW)
end

-- A charcoal heap that burns slowly under its crust: embers in the cracks, a breath of smoke, a glow at night
function RedGarden.Charcoal(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0)
	RedCraft.Shine(Models.Place(folder, SET, "Charcoal", frame, size / 6, SHADOW), C.Ember, 34, 1.5)
	RedScenes.Puff(folder, at + Vector3.new(1.5, size * 1.25, 0.5), size * 0.36, 0.4)
end

-- A river that is not there: pale sand, round stones, and the tiny people's boat and bridge that wait for rain
function RedGarden.DryRiver(folder: Instance, spots: RedCraft.Spots, way: { { number } }, dice: Kit.Dice)
	local pieces: { Vector3 } = {}
	for index = 1, #way - 1 do
		local from = Vector3.new(way[index][1], 0, way[index][2])
		local to = Vector3.new(way[index + 1][1], 0, way[index + 1][2])
		local across = Vector3.new(-(to - from).Unit.Z, 0, (to - from).Unit.X)
		local count = math.ceil((to - from).Magnitude / 17)
		for step = 0, count - 1 do
			local flat = from:Lerp(to, step / count) + across * math.sin(#pieces * 1.3) * 6
			if Land.SlopeAt(flat.X, flat.Z) < 0.4 and spots.Free(flat.X, flat.Z, 7) then
				table.insert(pieces, Field.At(flat.X, flat.Z))
			end
		end
	end
	for index, at in pieces do
		local size = dice.Range(10, 14)
		Models.Place(
			folder,
			SET,
			"Patch",
			Field.Frame(at.X, at.Z, index, 0.95),
			Vector3.new(size / 11, 1, size / 11),
			{ Name = "Sand", Tint = SAND[index % 2 + 1] }
		)
		if index % 2 == 0 then
			local foot = ring(at, dice.Range(0, 6), size * 0.4)
			Models.Place(
				folder,
				"WorldNature",
				"Pebbles",
				Field.Frame(foot.X, foot.Z, index * 2, 1),
				dice.Range(2, 3.2),
				{ Tint = dice.Pick(PEBBLE) }
			)
		end
		spots.Take(at.X, at.Z, 12)
	end
	if #pieces < 4 then
		return
	end
	-- The boat lies on its side in the middle, the bridge crosses nothing two pieces on
	local boat = CFrame.new(pieces[2] + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0.42)
	Models.Place(folder, "WorldHome", "Boat", boat, 1.4, SHADOW)
	local from, to = pieces[3], pieces[4]
	local mid = (from + to) / 2
	local across = Vector3.new(-(to - from).Unit.Z, 0, (to - from).Unit.X)
	local a, b =
		Field.At(mid.X + across.X * 14, mid.Z + across.Z * 14), Field.At(mid.X - across.X * 14, mid.Z - across.Z * 14)
	local size = Vector3.new(0.6, 0.6, (b - a).Magnitude / 40)
	Models.Place(folder, "WorldHome", "Bridge", CFrame.lookAt(a, b), size, SHADOW)
end

-- A ledge in the wall of the gorge with a garden that hangs down from it, a door behind and a lamp for the night.
-- `side` -1 is the western wall, 1 the eastern.
function RedGarden.Hanging(folder: Instance, z: number, side: number, dice: Kit.Dice)
	local river, lowest = -760, math.huge
	for x = -850, -670, 4 do
		local height = Land.HeightAt(x, z)
		if height < lowest then
			river, lowest = x, height
		end
	end
	local face: number? = nil
	for step = 1, 45 do
		if Land.HeightAt(river + side * step * 2, z) > 44 then
			face = river + side * step * 2
			break
		end
	end
	if not face then
		return
	end
	local y = dice.Range(46, 54)
	local out = Vector3.new(-side, 0, 0)
	local center = Vector3.new(face, y, z) + out * 5
	local ledge = center + Vector3.new(0, 2.6, 0)
	local garden = Models.Place(folder, SET, "Hanging", CFrame.lookAt(ledge, ledge + out), 1.05, SHADOW)
	RedCraft.Shine(garden, C.Warm, 30, 1.2)
end

-- z, wall: the bridge crosses at z 2326, so two of them are seen from it
local HANGING = { { 2196, 1 }, { 2262, -1 }, { 2282, 1 }, { 2384, -1 }, { 2404, 1 }, { 2470, -1 } }
local RIVERS = {
	{ { -1078, 2452 }, { -1034, 2474 }, { -984, 2488 }, { -940, 2494 } },
	{ { -432, 2418 }, { -408, 2476 }, { -426, 2540 } },
	{ { -606, 2166 }, { -548, 2190 }, { -482, 2172 } },
}
-- Charcoal heaps in twos: by the coal, by the kilns, on the high ground in the east and the bowl in the west
local HEAPS = { { -1186, 2336 }, { -866, 2742 }, { -548, 2452 }, { -1262, 2212 } }

local function settle(spots: RedCraft.Spots, x: number, z: number, room: number): Vector3?
	for try = 0, 12 do
		local out = if try == 0 then 0 else 14 + math.floor((try - 1) / 6) * 16
		local px, pz = x + math.cos(try * 1.05) * out, z + math.sin(try * 1.05) * out
		if Land.SlopeAt(px, pz) < 0.25 and Land.HeightAt(px, pz) > 2 and spots.Free(px, pz, room) then
			return Field.At(px, pz)
		end
	end
	return nil
end

function RedGarden.Build(folder: Folder, spots: RedCraft.Spots, dice: Kit.Dice)
	for _, garden in HANGING do
		RedGarden.Hanging(folder, garden[1], garden[2], dice)
	end
	for _, way in RIVERS do
		RedGarden.DryRiver(folder, spots, way, dice)
	end
	for _, heap in HEAPS do
		local at = settle(spots, heap[1], heap[2], 16)
		if at then
			RedGarden.Charcoal(folder, at, dice.Range(6, 7.5), dice)
			local second = ring(at, dice.Range(0, 6), 14)
			if Land.SlopeAt(second.X, second.Z) < 0.3 and spots.Free(second.X, second.Z, 4) then
				RedGarden.Charcoal(folder, second, dice.Range(3.8, 4.8), dice)
			end
			spots.Take(at.X, at.Z, 26)
		end
	end

	-- Soft clusters with quiet rock between: meadows of red grass, beds of cushions, groves of shadecaps
	local meadows, beds, groves, painted, turn = 0, 0, 0, 0, 0
	Field.Scatter("RedSteps", dice, { Apart = 112, Slope = 0.22, From = 2, Radius = 14 }, function(at)
		if not spots.Free(at.X, at.Z, 14) then
			return
		end
		turn += 1
		local kind = turn % 4
		if kind == 1 and groves < 7 then
			groves += 1
			grove(folder, at, dice)
		elseif kind == 3 and beds < 7 then
			beds += 1
			cushions(folder, at, 4, dice)
			if painted < 4 then
				local rock = settle(spots, at.X + 26, at.Z + 10, 8)
				if rock then
					painted += 1
					RedGarden.Painted(folder, rock, dice.Range(5, 7), dice)
					spots.Take(rock.X, rock.Z, 12)
				end
			end
		elseif meadows < 11 then
			meadows += 1
			meadow(folder, at, dice)
			if meadows % 3 == 0 then
				cushions(folder, ring(at, dice.Range(0, 6), 20), 2, dice)
			end
		else
			return
		end
		spots.Take(at.X, at.Z, 46)
	end)
end

return table.freeze(RedGarden)
