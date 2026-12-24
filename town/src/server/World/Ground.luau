--!strict
-- Grass, beach, sea bed and the lake's bowl. The ground is rows of slabs because it needs a hole for the lake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

local THICK = 14

local Ground = {}

-- A ring of tilted slabs whose upper surface runs from (radiusA, yA) out to (radiusB, yB).
local function slopeRing(
	parent: Instance,
	center: Vector3,
	radiusA: number,
	yA: number,
	radiusB: number,
	yB: number,
	segments: number,
	color: Color3,
	name: string
)
	local thick = 8
	local half = math.pi / segments
	local outer = math.max(radiusA, radiusB)
	local width = 2 * outer * math.tan(half) + 2
	for index = 1, segments do
		local angle = index * 2 * half
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local a = center + out * radiusA + Vector3.new(0, yA, 0)
		local b = center + out * radiusB + Vector3.new(0, yB, 0)
		local frame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -thick / 2, 0)
		Kit.Box(
			parent,
			frame,
			Vector3.new(width, thick, (b - a).Magnitude + 1),
			color,
			{ Name = name, Material = Enum.Material.Sand, Collide = true }
		)
	end
end

-- A flat ring of slabs, its top just above the grass.
local function lip(parent: Instance, center: Vector3, inner: number, outer: number, segments: number, name: string)
	local half = math.pi / segments
	for index = 1, segments do
		local angle = index * 2 * half
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		Kit.Box(
			parent,
			CFrame.lookAt(center + out * (inner + outer) / 2, center + out * (outer + 1))
				* CFrame.new(0, -THICK / 2 + 0.12 + (index % 2) * 0.03, 0),
			Vector3.new(2 * outer * math.tan(half) + 0.5, THICK, outer - inner),
			Palette.Sand,
			{ Name = name, Material = Enum.Material.Sand, Collide = true }
		)
	end
end

local function rows(parent: Instance)
	-- The rows stop short of both shores; a flat ring covers their stepped ends.
	local radius = IslandConfig.Shore.Top - 1
	local depth = IslandConfig.GroundRow
	local lake = WorldConfig.Lake.Center
	local hole = IslandConfig.LakeRim + 1
	local function slab(fromX: number, toX: number, z: number)
		if toX - fromX > 1 then
			Kit.Box(
				parent,
				CFrame.new((fromX + toX) / 2, -THICK / 2, z),
				Vector3.new(toX - fromX, THICK, depth),
				Palette.Grass,
				{ Name = "Ground", Material = Enum.Material.Grass, Collide = true }
			)
		end
	end
	-- Near the lake the rows are thinner so that its rim is round.
	local z = -radius
	while z < radius do
		local fine = math.abs(z + depth / 2 - lake.Z) < hole + depth
		local step = if fine then depth / 2 else depth
		depth = step
		local middle = z + step / 2
		local reach = math.sqrt(math.max(0, radius ^ 2 - (math.abs(middle) + step / 2) ^ 2))
		local fromLake = math.max(0, math.abs(middle - lake.Z) - step / 2)
		if fromLake < hole then
			local gap = math.sqrt(hole ^ 2 - fromLake ^ 2)
			slab(-reach, lake.X - gap, middle)
			slab(lake.X + gap, reach, middle)
		else
			slab(-reach, reach, middle)
		end
		z += step
		depth = IslandConfig.GroundRow
	end
end

function Ground.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Ground")
	rows(folder)
	local shore = IslandConfig.Shore
	slopeRing(
		folder,
		Vector3.zero,
		shore.Top,
		0.1,
		shore.Foot,
		IslandConfig.SeaBed,
		shore.Segments,
		Palette.Sand,
		"Beach"
	)
	lip(folder, Vector3.zero, shore.Top - 19, shore.Top + 1, shore.Segments, "Beach")
	Kit.Box(
		folder,
		CFrame.new(0, IslandConfig.SeaBed - 2, 0),
		Vector3.new(2040, 4, 2040),
		Palette.SeaBed,
		{ Name = "SeaBed", Material = Enum.Material.Sand, Collide = true }
	)

	local lake = WorldConfig.Lake.Center
	local rim, shelf, floor = IslandConfig.LakeRim, IslandConfig.LakeShelf, IslandConfig.LakeFloor
	local segments = IslandConfig.LakeSegments
	lip(folder, lake, rim - 1, rim + 11, segments, "LakeBeach")
	slopeRing(folder, lake, shelf.Radius, shelf.Y, rim, 0.1, segments, Palette.Sand, "LakeBeach")
	slopeRing(
		folder,
		lake,
		floor.Radius - 3,
		floor.Y - 2,
		shelf.Radius,
		shelf.Y,
		segments,
		Palette.LakeBed,
		"LakeSlope"
	)
	Kit.Drum(
		folder,
		lake + Vector3.new(0, floor.Y - 2, 0),
		floor.Radius + 8,
		2,
		Palette.LakeDeep,
		{ Name = "LakeFloor", Material = Enum.Material.Sand, Collide = true }
	)

	local wall = Kit.Folder(folder, "SeaWall")
	local count = IslandConfig.SeaWallSegments
	for index = 1, count do
		local angle = index * 2 * math.pi / count
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * IslandConfig.SeaWall
		local part = Kit.Box(
			wall,
			CFrame.lookAt(at, Vector3.zero) * CFrame.new(0, 60, 0),
			Vector3.new(2 * IslandConfig.SeaWall * math.tan(math.pi / count) + 4, 240, 4),
			Palette.SeaBed,
			{ Name = "SeaWall", Transparency = 1, Collide = true }
		)
		part.CanQuery = false
	end
end

-- Real Terrain water, because only that gives Humanoids swimming, floating and waves. Nothing else is Terrain.
function Ground.FillWater(terrain: Terrain)
	local level = WorldConfig.WaterLevel
	local cell = 64
	local reach = math.ceil(IslandConfig.SeaReach / cell)
	for x = -reach, reach - 1 do
		for z = -reach, reach - 1 do
			local middle = Vector3.new((x + 0.5) * cell, 0, (z + 0.5) * cell)
			local distance = middle.Magnitude
			if distance > IslandConfig.Shore.Top - 40 then
				local bottom = if distance > IslandConfig.SeaThinFrom + cell then level - 10 else IslandConfig.SeaBed
				terrain:FillBlock(
					CFrame.new(middle.X, (level + bottom) / 2, middle.Z),
					Vector3.new(cell, level - bottom, cell),
					Enum.Material.Water
				)
			end
		end
	end
	local more = IslandConfig.SeaUnderIsle
	local north, south = more.North, -reach * cell
	for x = more.West, more.East - cell, cell do
		terrain:FillBlock(
			CFrame.new(x + cell / 2, level - 5, (north + south) / 2),
			Vector3.new(cell, 10, south - north),
			Enum.Material.Water
		)
	end
	local depth = level - IslandConfig.LakeFloor.Y
	terrain:FillCylinder(
		CFrame.new(WorldConfig.Lake.Center + Vector3.new(0, level - depth / 2, 0)),
		depth,
		WorldConfig.Lake.Radius + 6,
		Enum.Material.Water
	)
	terrain.WaterColor = Color3.fromRGB(64, 176, 206)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.25
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 9
end

return table.freeze(Ground)
