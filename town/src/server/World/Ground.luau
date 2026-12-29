--!strict
--!native
-- Writes the ground and the water of the overworld into Terrain, from the numbers of Shared/World/Land. What is near the
-- meadow is there at once, the rest follows over the first seconds of a server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local IslandConfig = require(Config.IslandConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local RegionConfig = require(Config.RegionConfig)
local WorldConfig = require(Config.WorldConfig)

export type Square = { X: number, Z: number, Far: number }

local VOXEL = 4
local CHUNK: number = IslandConfig.Chunk
local COLUMNS = CHUNK / VOXEL
local COARSE = 8 -- heights are asked for this far apart, and are straight lines between
-- Terrain shows solid ground this much higher than it is filled (WorldConfig.TerrainLift), so ground is filled that much
-- lower: what is seen lies at Land.HeightAt, where all things stand. Water shows its surface where it is filled.
local LIFT: number = WorldConfig.TerrainLift
local LEVEL: number = WorldConfig.WaterLevel
local SHORE: number = LEVEL - LIFT -- ground filled lower than this is seen under water
local BED: number = Land.SeaBed - LIFT
local UNDER = 12 -- ground below the lowest point of a square
local AIR, WATER = Enum.Material.Air, Enum.Material.Water

local rgb = Color3.fromRGB
-- Terrain has one colour for each material, so kinds that share a material share the colour. Chosen by eye in Studio: the name
-- of a material says little about how it looks once it is coloured (ice makes good moss, cobblestone and basalt do not).
local GROUNDS: { [Land.Cover]: { Material: Enum.Material, Color: Color3 } } = {
	Grass = { Material = Enum.Material.Grass, Color = rgb(124, 146, 74) },
	Meadow = { Material = Enum.Material.Grass, Color = rgb(124, 146, 74) },
	Lush = { Material = Enum.Material.Grass, Color = rgb(124, 146, 74) },
	Forest = { Material = Enum.Material.LeafyGrass, Color = rgb(100, 118, 68) },
	Short = { Material = Enum.Material.LeafyGrass, Color = rgb(100, 118, 68) },
	Moss = { Material = Enum.Material.Ice, Color = rgb(98, 106, 74) },
	Dry = { Material = Enum.Material.Limestone, Color = rgb(170, 142, 103) },
	Frost = { Material = Enum.Material.Asphalt, Color = rgb(114, 132, 62) },
	Soil = { Material = Enum.Material.Ground, Color = rgb(150, 128, 88) },
	Mud = { Material = Enum.Material.Ground, Color = rgb(150, 128, 88) },
	Road = { Material = Enum.Material.Ground, Color = rgb(150, 128, 88) },
	Sand = { Material = Enum.Material.Sand, Color = rgb(222, 184, 142) },
	Chalk = { Material = Enum.Material.Sand, Color = rgb(222, 184, 142) },
	Snow = { Material = Enum.Material.Snow, Color = rgb(232, 238, 245) },
	Ice = { Material = Enum.Material.Glacier, Color = rgb(168, 204, 226) },
	Red = { Material = Enum.Material.Sandstone, Color = rgb(168, 122, 98) },
	RedRock = { Material = Enum.Material.Sandstone, Color = rgb(168, 122, 98) },
	Rock = { Material = Enum.Material.Rock, Color = rgb(150, 146, 136) },
	Crag = { Material = Enum.Material.Slate, Color = rgb(140, 143, 146) },
	Bed = { Material = Enum.Material.Slate, Color = rgb(140, 143, 146) },
}

local MATERIALS: { [Land.Cover]: Enum.Material } = {}
for cover, ground in GROUNDS do
	MATERIALS[cover] = ground.Material
end

local Ground = { Looks = GROUNDS }

local function isDeepSea(x: number, z: number): boolean
	for ox = 0, CHUNK, CHUNK / 4 do
		for oz = 0, CHUNK, CHUNK / 4 do
			if Land.HeightAt(x + ox, z + oz) - LIFT > BED then
				return false
			end
		end
	end
	return true
end

-- Land that can be written: the overworld (Shared/World/Land), or a battlefield (Shared/World/Battlefield)
export type Shape = {
	HeightAt: (x: number, z: number) -> number,
	GroundAt: (x: number, z: number, height: number, slope: number) -> (any, Land.Cover),
}

-- One square of ground with its corner at (x, z), as the channels that Terrain takes, and the box they fill.
function Ground.Voxels(x: number, z: number, other: Shape?): (Region3, { [string]: any })
	local shape: Shape = other or Land :: any
	local side = CHUNK / COARSE + 2 -- one more on each side, for slopes
	local coarse: { number } = table.create((side + 1) * (side + 1), 0)
	local lowest: number, highest: number = math.huge, LEVEL
	for i = 0, side do
		for k = 0, side do
			local height = shape.HeightAt(x + (i - 1) * COARSE, z + (k - 1) * COARSE) - LIFT
			coarse[i * (side + 1) + k + 1] = height
			lowest, highest = math.min(lowest, height), math.max(highest, height)
		end
	end
	local function heightAt(px: number, pz: number): number -- from the corner
		local fi, fk = px / COARSE + 1, pz / COARSE + 1
		local i, k = math.floor(fi), math.floor(fk)
		local at = i * (side + 1) + k + 1
		local a, b = coarse[at], coarse[at + 1]
		local c, d = coarse[at + side + 1], coarse[at + side + 2]
		local near, far = a + (b - a) * (fk - k), c + (d - c) * (fk - k)
		return near + (far - near) * (fi - i)
	end

	local bottom = math.floor((lowest - UNDER) / VOXEL) * VOXEL
	local top = math.ceil((highest :: any) / VOXEL) * VOXEL + VOXEL
	local layers = ((top - bottom) :: number) / VOXEL
	local materials: { { { Enum.Material } } } = {}
	local solids: { { { number } } } = {}
	local liquids: { { { number } } } = {}
	for i = 1, COLUMNS do
		local material: { { Enum.Material } } = {}
		local solid: { { number } }, liquid: { { number } } = {}, {}
		for layer = 1, layers do
			material[layer] = table.create(COLUMNS, AIR)
			solid[layer] = table.create(COLUMNS, 0)
			liquid[layer] = table.create(COLUMNS, 0)
		end
		for k = 1, COLUMNS do
			local px, pz = (i - 0.5) * VOXEL, (k - 0.5) * VOXEL
			local height = Land.Shore(heightAt(px, pz) + LIFT) - LIFT
			local dx = (heightAt(px + 4, pz) - heightAt(px - 4, pz)) / 8
			local dz = (heightAt(px, pz + 4) - heightAt(px, pz - 4)) / 8
			local _, cover = shape.GroundAt(x + px, z + pz, height + LIFT, math.sqrt(dx * dx + dz * dz))
			local kind = MATERIALS[cover]
			local full = (height - bottom) / VOXEL
			for layer = 1, math.min(layers, math.ceil(full)) do
				material[layer][k] = kind
				solid[layer][k] = math.clamp(full - layer + 1, 0, 1)
			end
			if height < SHORE then
				local wet = (LEVEL - bottom) / VOXEL
				for layer = math.max(1, math.floor(full) + 1), math.ceil(wet) do
					liquid[layer][k] = math.clamp(wet - layer + 1, 0, 1)
				end
			end
		end
		materials[i], solids[i], liquids[i] = material, solid, liquid
	end
	return Region3.new(Vector3.new(x, bottom, z), Vector3.new(x + CHUNK, top, z + CHUNK)),
		{ SolidMaterial = materials, SolidOccupancy = solids, LiquidOccupancy = liquids }
end

local function writeSquare(terrain: Terrain, square: Square)
	if isDeepSea(square.X, square.Z) then
		terrain:FillBlock(
			CFrame.new(square.X + CHUNK / 2, (LEVEL + BED) / 2, square.Z + CHUNK / 2),
			Vector3.new(CHUNK, LEVEL - BED, CHUNK),
			WATER
		)
		return
	end
	local region, channels = Ground.Voxels(square.X, square.Z)
	terrain:WriteVoxelChannels(region, VOXEL, channels)
	-- The underside of the ground is drawn and shaded like its top. Far down it is flat, and seldom in the picture.
	local foot: number? = IslandConfig.GroundFoot
	local bottom = region.CFrame.Position.Y - region.Size.Y / 2
	if foot and foot < bottom then
		terrain:FillBlock(
			CFrame.new(square.X + CHUNK / 2, (foot + bottom) / 2, square.Z + CHUNK / 2),
			Vector3.new(CHUNK, bottom - foot, CHUNK),
			Enum.Material.Rock
		)
	end
end

-- Every square inside the unseen wall, the nearest to the meadow first.
function Ground.Squares(): { Square }
	local land, wall = RegionConfig.Land, RegionConfig.SeaWall
	local list: { Square } = {}
	local function first(from: number): number
		return math.floor(from / CHUNK) * CHUNK
	end
	for x = first(land.X - wall.ReachX), land.X + wall.ReachX, CHUNK do
		for z = first(land.Z - wall.ReachZ), land.Z + wall.ReachZ, CHUNK do
			local mx, mz = x + CHUNK / 2, z + CHUNK / 2
			local out = ((mx - land.X) / (wall.ReachX + CHUNK)) ^ 2 + ((mz - land.Z) / (wall.ReachZ + CHUNK)) ^ 2
			if out < 1 then
				table.insert(list, { X = x, Z = z, Far = math.sqrt(mx * mx + mz * mz) })
			end
		end
	end
	table.sort(list, function(a: Square, b: Square)
		return a.Far < b.Far
	end)
	return list
end

-- The sea outside those squares: a thin skin, in broad blocks.
local function fillSea(terrain: Terrain, squares: { Square })
	local taken: { [number]: boolean } = {}
	for _, square in squares do
		taken[square.X * 100000 + square.Z] = true
	end
	local sea = IslandConfig.Sea
	for x = sea.West, sea.East - CHUNK, CHUNK do
		local from: number? = nil
		for z = sea.North, sea.South, CHUNK do
			local open = z < sea.South and not taken[x * 100000 + z]
			if open and from == nil then
				from = z
			elseif not open and from ~= nil then
				terrain:FillBlock(
					CFrame.new(x + CHUNK / 2, LEVEL - 5, (from + z) / 2),
					Vector3.new(CHUNK, 10, z - from),
					WATER
				)
				from = nil
			end
		end
	end
end

local function seaBedAndWall(parent: Instance)
	local folder = Kit.Folder(parent, "Ground")
	local land, wall = RegionConfig.Land, RegionConfig.SeaWall
	local wide, long = wall.ReachX * 2 + 400, wall.ReachZ * 2 + 400
	for column = 0, 2 do
		for row = 0, 2 do
			Kit.Box(
				folder,
				CFrame.new(land.X + (column - 1) * wide / 3, Land.SeaBed - 2.05, land.Z + (row - 1) * long / 3),
				Vector3.new(wide / 3, 4, long / 3),
				Palette.SeaBed,
				{ Name = "SeaBed", Material = Enum.Material.Sand, Collide = true }
			)
		end
	end
	local walls = Kit.Folder(folder, "SeaWall")
	for index = 1, wall.Segments do
		local function corner(turn: number): Vector3
			local angle = turn * 2 * math.pi / wall.Segments
			return Vector3.new(land.X + math.cos(angle) * wall.ReachX, 0, land.Z + math.sin(angle) * wall.ReachZ)
		end
		local a, b = corner(index), corner(index + 1)
		local part = Kit.Box(
			walls,
			CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, wall.Height / 2 - 60, 0),
			Vector3.new(4, wall.Height, (b - a).Magnitude + 6),
			Palette.SeaBed,
			{ Name = "SeaWall", Transparency = 1, Collide = true }
		)
		part.CanQuery = false
	end
end

-- What must be there before the first golem wakes up. Returns what is left for Ground.Finish.
function Ground.Build(parent: Instance, terrain: Terrain): { Square }
	seaBedAndWall(parent)
	for _, ground in GROUNDS do
		terrain:SetMaterialColor(ground.Material, ground.Color)
	end
	terrain.WaterColor = rgb(18, 86, 96)
	terrain.WaterTransparency = 0.12 -- clearer than this, sand under shallow water turns it grey
	terrain.WaterReflectance = 0.1
	terrain.WaterWaveSize = 0.1
	terrain.WaterWaveSpeed = 7

	local squares = Ground.Squares()
	fillSea(terrain, squares)
	local left: { Square } = {}
	for _, square in squares do
		if square.Far < IslandConfig.FirstReach then
			writeSquare(terrain, square)
		else
			table.insert(left, square)
		end
	end
	return left
end

-- The rest of the ground, a little in every frame. Yields.
function Ground.Finish(terrain: Terrain, squares: { Square })
	local since = os.clock()
	for _, square in squares do
		writeSquare(terrain, square)
		if os.clock() - since > IslandConfig.WriteShare then
			task.wait()
			since = os.clock()
		end
	end
end

return table.freeze(Ground)
