--!strict
-- The sculpted look of the land: rock faces and ledges that sit in steep slopes, boulders at their feet, rounded rocks
-- on hill tops, grassy lips and stones along rivers and lakes, stepping stones. The ground itself stays smooth Terrain;
-- these are single meshes laid into it. Nothing here is solid, so no golem is ever stopped by one.
-- (No waterfalls: all rivers of the island lie as high as the sea, none of them falls.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bridges = require(script.Parent.Bridges)
local Field = require(script.Parent.Field)
local Kit = require(script.Parent.Kit)
local Config = ReplicatedStorage.Shared.Config
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local RegionConfig = require(Config.RegionConfig)
local WorldConfig = require(Config.WorldConfig)

type RegionId = RegionConfig.RegionId
type Look = {
	Cliffs: { string }, -- models of WorldLand
	Tint: Color3?, -- for the beige pieces
	Turf: Color3?, -- for the grassy lips of the banks; none where snow lies
	Most: number, -- pieces in the whole region; fewer where the region is near its budget of parts
}
type Spot = { At: Vector3, Slope: number }

local rgb = Color3.fromRGB
local LEVEL = WorldConfig.WaterLevel
local SET = "WorldLand"
local BEIGE = { "CliffWall", "CliffProw", "CliffSteps", "CliffBand", "CliffTeeth" }
local STEEP, SHELF = 0.6, 0.42 -- rise over run: rock faces from the first on, ledges from the second
local DEPTH = 7 -- from the middle of a cliff piece to its front, at scale 1
local SHARE = { Cliffs = 0.52, Boulders = 0.12, Crests = 0.08, Banks = 0.28 }

local LOOKS: { [RegionId]: Look } = {
	Home = { Cliffs = BEIGE, Most = 88 },
	Rest = { Cliffs = BEIGE, Turf = rgb(226, 222, 206), Most = 76 },
	Downs = { Cliffs = BEIGE, Most = 12 },
	Frostcrown = {
		Cliffs = { "FrostWall", "FrostProw", "FrostTeeth", "FrostWall" },
		Tint = rgb(206, 224, 250),
		Most = 84,
	},
	RedSteps = { Cliffs = { "RedWall", "RedSteps", "RedBand", "RedSteps" }, Tint = rgb(255, 178, 142), Most = 84 },
	Elderwood = { Cliffs = BEIGE, Tint = rgb(232, 244, 214), Turf = rgb(206, 218, 180), Most = 88 },
	Fen = { Cliffs = BEIGE, Tint = rgb(236, 242, 226), Turf = rgb(206, 214, 176), Most = 34 },
	Shallows = {
		Cliffs = { "CliffBand", "CliffWall", "CliffBand", "CliffSteps" },
		Tint = rgb(236, 226, 200),
		Most = 48,
	}, -- sea stone
}

local Outcrops = {}

-- The way down the slope, flat and one stud long.
local function downhill(x: number, z: number): Vector3
	local dx = Land.HeightAt(x + 4, z) - Land.HeightAt(x - 4, z)
	local dz = Land.HeightAt(x, z + 4) - Land.HeightAt(x, z - 4)
	local way = Vector3.new(-dx, 0, -dz)
	return if way.Magnitude > 1e-4 then way.Unit else Vector3.xAxis
end

local function nearWater(x: number, z: number): boolean
	for _, lake in RegionConfig.Lakes do
		if math.sqrt((x - lake.X) ^ 2 + (z - lake.Z) ^ 2) < lake.Radius + 60 then
			return true
		end
	end
	for _, river in RegionConfig.Rivers do
		local reach = river.Half + RegionConfig.RiverWind * 1.5 + 50
		for index = 1, #river.Points - 1 do
			local a, b = river.Points[index], river.Points[index + 1]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local along = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			if math.sqrt((x - a[1] - dx * along) ^ 2 + (z - a[2] - dz * along) ^ 2) < reach then
				return true
			end
		end
	end
	return false
end

-- Leaves out some everywhere when there are too many.
local function thinned<T>(all: { T }, most: number): { T }
	if #all <= most then
		return all
	end
	local kept: { T } = {}
	for index = 1, most do
		table.insert(kept, all[math.floor((index - 0.5) * #all / most) + 1])
	end
	return kept
end

local function shaded(dice: Kit.Dice, tint: Color3?): Color3
	local light = dice.Range(0.94, 1)
	local color = tint or Color3.new(1, 1, 1)
	return Color3.new(color.R * light, color.G * light, color.B * light)
end

-- A frame whose front looks along `way`, leaning back into the hill a little.
local function facing(at: Vector3, way: Vector3, lean: number): CFrame
	return CFrame.lookAt(at, at + way) * CFrame.Angles(lean, 0, 0)
end

function Outcrops.Build(folder: Instance, id: RegionId, dice: Kit.Dice): number
	Bridges.Build(folder, id)
	local look = LOOKS[id]
	local into = Kit.Folder(folder, "Outcrops")
	local count = 0
	local function put(name: string, frame: CFrame, scale: number | Vector3, tint: Color3?, set: string?)
		if count < look.Most then
			Models.Place(into, set or SET, name, frame, scale, { Shadow = true, Tint = tint, Name = name })
			count += 1
		end
	end

	-- Rock faces and ledges in what is steep
	local steep: { Spot } = {}
	Field.Scatter(id, dice, { Apart = 44, Radius = 20, Slope = math.huge, From = LEVEL + 4 }, function(at, slope)
		if slope >= SHELF then
			table.insert(steep, { At = at, Slope = slope })
		end
	end)
	local feet: { Vector3 } = {}
	for index, spot in thinned(steep, math.floor(look.Most * SHARE.Cliffs * 0.62)) do
		local at = spot.At
		local way = downhill(at.X, at.Z)
		local turned = (CFrame.Angles(0, dice.Range(-0.3, 0.3), 0) * way) :: Vector3
		if spot.Slope < STEEP then
			local scale = dice.Range(0.9, 1.7)
			local front = at + way * 3 * scale
			local foot = Vector3.new(at.X, Land.HeightAt(front.X, front.Z) + 0.6 * scale, at.Z)
			put("Ledge", facing(foot, turned, dice.Range(0, 0.12)), scale, shaded(dice, look.Tint))
		else
			-- A big face, sunk into the slope and leaning with it, and a smaller one that runs on from it a little lower
			local size = dice.Range(0.85, 1.35) * math.clamp(spot.Slope / 0.8, 0.85, 1.35)
			local lean = dice.Range(0.12, 0.24)
			local aside = way:Cross(Vector3.yAxis) * (if dice.Range(0, 1) < 0.5 then -1 else 1)
			for step = 0, 1 do
				local name = dice.Pick(look.Cliffs)
				local scale = size * (if step == 0 then 1 else 0.62)
				local spread = aside * step * 21 * size + way * step * 4 * size
				local x, z = at.X + spread.X, at.Z + spread.Z
				if step == 1 and (Land.SlopeAt(x, z) < SHELF or not Field.IsFree(x, z, 12)) then
					break
				end
				local down = downhill(x, z)
				local foot = Vector3.new(x, Land.HeightAt(x + down.X * DEPTH * scale, z + down.Z * DEPTH * scale), z)
					- Vector3.new(0, 2.6 * scale, 0)
				local look_ = (CFrame.Angles(0, dice.Range(-0.2, 0.2), 0) * down) :: Vector3
				local own = string.sub(name, 1, 5) ~= "Cliff"
				put(
					name,
					facing(foot, look_, lean),
					Vector3.new(1.2, 1, 1) * scale,
					shaded(dice, if own then nil else look.Tint)
				)
			end
		end
		if index % 3 == 0 then
			-- Where this slope runs out
			local x, z = at.X, at.Z
			for _ = 1, 12 do
				local down = downhill(x, z)
				x, z = x + down.X * 9, z + down.Z * 9
				if Land.SlopeAt(x, z) < 0.3 then
					table.insert(feet, Field.At(x + dice.Range(-8, 8), z + dice.Range(-8, 8)))
					break
				end
			end
		end
	end

	-- Boulders that came down
	for _, at in thinned(feet, math.floor(look.Most * SHARE.Boulders)) do
		if at.Y > LEVEL + 1.5 and Land.RegionAt(at.X, at.Z) == id and Field.IsFree(at.X, at.Z, 9) then
			local frame = Field.Frame(at.X, at.Z, dice.Range(0, math.pi * 2), 0.6) * CFrame.new(0, -0.6, 0)
			put("BigRock", frame, dice.Range(0.7, 1.7), shaded(dice, look.Tint), "WorldNature")
		end
	end

	-- Rounded rocks on the tops of hills
	local tops: { Vector3 } = {}
	Field.Scatter(id, dice, { Apart = 70, Radius = 12, Slope = 0.3, From = LEVEL + 18 }, function(at)
		for turn = 0, 7 do
			local angle = turn * math.pi / 4
			if Land.HeightAt(at.X + math.cos(angle) * 30, at.Z + math.sin(angle) * 30) > at.Y + 0.3 then
				return
			end
		end
		table.insert(tops, at)
	end)
	for _, at in thinned(tops, math.floor(look.Most * SHARE.Crests)) do
		local frame = Field.Frame(at.X, at.Z, dice.Range(0, math.pi * 2), 0.5) * CFrame.new(0, -0.5, 0)
		put("Crest", frame, dice.Range(0.9, 1.8), shaded(dice, look.Tint))
	end

	-- Banks of rivers and lakes: from dry ground near them down to the water's edge
	local banks: { Spot } = {}
	Field.Scatter(id, dice, { Apart = 34, Radius = 6, Slope = math.huge, To = LEVEL + 16 }, function(at)
		if not nearWater(at.X, at.Z) then
			return
		end
		local x, z = at.X, at.Z
		for _ = 1, 30 do
			local down = downhill(x, z)
			local nx, nz = x + down.X * 2, z + down.Z * 2
			if Land.HeightAt(nx, nz) < LEVEL + 0.5 then
				if Field.IsFree(x, z, 8) and Land.RegionAt(x, z) == id then
					table.insert(banks, { At = Vector3.new(x, LEVEL, z), Slope = 0 })
				end
				return
			end
			x, z = nx, nz
		end
	end)
	local most = math.floor(look.Most * SHARE.Banks)
	local crossed = false
	for index, spot in thinned(banks, most) do
		local at = spot.At
		local way = downhill(at.X, at.Z)
		if not crossed and most >= 8 and index > 1 then
			-- Stepping stones, where the other bank is near enough
			local stones: { Vector3 } = {}
			for step = 1, 9 do
				local stone = at + way * (4 + step * 9)
				if Land.WaterAt(stone.X, stone.Z) == nil then
					break
				end
				table.insert(stones, stone)
			end
			local far = at + way * (4 + (#stones + 1) * 9)
			if #stones >= 3 and #stones <= 7 and Land.WaterAt(far.X, far.Z) == nil then
				crossed = true
				for _, stone in stones do
					local aside = way:Cross(Vector3.yAxis) * dice.Range(-2, 2)
					local frame = CFrame.new(stone + aside) * CFrame.Angles(0, dice.Range(0, 6.28), 0)
					put("StepStone", frame, dice.Range(0.85, 1.15), shaded(dice, nil))
				end
				continue
			end
		end
		if index % 3 == 0 or id == "Frostcrown" then
			local frame = CFrame.new(at + way * 5 - Vector3.yAxis * 0.3) * CFrame.Angles(0, dice.Range(0, 6.28), 0)
			put("RiverStones", frame, dice.Range(0.9, 1.6), shaded(dice, nil))
		else
			local long = dice.Range(0.9, 1.5)
			put("BankLip", facing(at - way * 1.5, way, 0), Vector3.new(long, 1, 1), shaded(dice, look.Turf))
		end
	end
	return count
end

return table.freeze(Outcrops)
