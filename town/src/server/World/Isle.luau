--!strict
-- Battle Isle: a round island in the sky with a striped edge, a mound in the middle, four rocks to hide behind and
-- four low mounds. Everything a giant can stand on is wide and gently stepped; past the stripes there is only air.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local BattleConfig = require(Config.BattleConfig)
local IslandConfig = require(Config.IslandConfig)

local GRASS: Kit.Props = { Name = "IsleGround", Material = Enum.Material.Grass, Collide = true }
local ROCK: Kit.Props = { Material = Enum.Material.Slate, Shadow = true }

local Isle = {}

type Place = (angle: number, distance: number, y: number) -> CFrame

local function mound(folder: Instance, foot: CFrame, radius: number, layers: number)
	local rise = IslandConfig.Isle.MoundStep
	for layer = 1, layers do
		-- The lower rings are narrow steps; the top is a floor to fight on
		Kit.Disc(
			folder,
			foot * CFrame.new(0, (layer - 1) * rise - 1, 0),
			radius - (layer - 1) * 3,
			rise + 1,
			Palette.IsleMound[layer % 2 + 1],
			GRASS
		)
	end
end

local function ground(folder: Instance, center: CFrame, at: Place, radius: number)
	local shape = IslandConfig.Isle
	local meadow = radius - shape.Rim
	Kit.Disc(folder, center * CFrame.new(0, -shape.Thick, 0), meadow + 2, shape.Thick, Palette.IsleGrass, GRASS)
	-- The stripes are the last solid ground. Their outer edge is the edge.
	local width = 2 * radius * math.tan(math.pi / shape.RimSegments) + 0.4
	for index = 1, shape.RimSegments do
		local angle = index * 2 * math.pi / shape.RimSegments
		Kit.Box(
			folder,
			at(angle, radius - shape.Rim / 2, -2.85),
			Vector3.new(width, 6, shape.Rim),
			Palette.Rim[index % 2 + 1],
			{ Name = "Rim", Collide = true }
		)
	end
	-- Rings on the grass, to judge distances by
	Kit.Disc(folder, center * CFrame.new(0, -1.9, 0), 112, 2, Palette.IsleMound[1], { Material = Enum.Material.Grass })
	Kit.Disc(folder, center * CFrame.new(0, -1.8, 0), 106, 2, Palette.IsleGrass, { Material = Enum.Material.Grass })

	mound(folder, center, shape.Middle.Radius, shape.Middle.Layers)
	local top = shape.Middle.Layers * shape.MoundStep
	Kit.Disc(folder, center * CFrame.new(0, top - 1.9, 0), 17, 2, Palette.IsleSand, { Material = Enum.Material.Sand })
	Kit.Disc(folder, center * CFrame.new(0, top - 1.8, 0), 13.5, 2, Palette.Rim[1])
	Kit.Disc(folder, center * CFrame.new(0, top - 1.7, 0), 10.5, 2, Palette.IsleSand, { Material = Enum.Material.Sand })
	for index = 1, shape.Mounds.Count do
		local angle = (index - 0.5) * 2 * math.pi / shape.Mounds.Count
		mound(folder, at(angle, shape.Mounds.At, 0), shape.Mounds.Radius, shape.Mounds.Layers)
	end
end

-- A big boulder with a smaller one leaning on it: hides a new giant to the shoulders, a grown one to the waist.
local function rocks(folder: Instance, at: Place)
	local shape = IslandConfig.Isle.Rocks
	local solid: Kit.Props = { Name = "Cover", Material = Enum.Material.Slate, Collide = true, Shadow = true }
	for index = 1, shape.Count do
		local foot = at((index - 1) * 2 * math.pi / shape.Count, shape.At, 0)
		Kit.Box(
			folder,
			foot * CFrame.new(0, 6.5, 0) * CFrame.Angles(0, 0.12, 0.05),
			Vector3.new(17, 17, 9),
			Palette.IsleRock,
			solid
		)
		Kit.Box(
			folder,
			foot * CFrame.new(10.5, 3.4, 1) * CFrame.Angles(0, 0.5, -0.16),
			Vector3.new(9, 11, 8),
			Kit.Shade(Palette.IsleRock, 0.08),
			solid
		)
		Kit.Box(
			folder,
			foot * CFrame.new(-9.5, 1.6, -1) * CFrame.Angles(0.1, -0.4, 0.1),
			Vector3.new(7, 7, 7),
			Kit.Shade(Palette.IsleRock, -0.08),
			solid
		)
		Kit.Box(
			folder,
			foot * CFrame.new(0, 15.2, 0) * CFrame.Angles(0, 0.12, 0.05),
			Vector3.new(17.8, 1.6, 9.8),
			Palette.IsleMound[2],
			{ Material = Enum.Material.Grass }
		)
		Kit.Box(
			folder,
			foot * CFrame.new(10.6, 9.2, 1) * CFrame.Angles(0, 0.5, -0.16),
			Vector3.new(9.6, 1.4, 8.6),
			Palette.IsleMound[1],
			{ Material = Enum.Material.Grass }
		)
	end
end

local function spawnPads(folder: Instance)
	local shape = IslandConfig.Isle
	for index = 1, shape.Spawns do
		-- Layout knows the grown isle; everything here is still small
		local isle, spawnAt = BattleConfig.Rules.Isle, Layout.IsleSpawn(index)
		local foot = spawnAt.Rotation + isle.Center + (spawnAt.Position - isle.Center) / isle.Grow
		Kit.Disc(folder, foot * CFrame.new(0, -1.8, 0), shape.SpawnRadius, 2, Palette.IsleSand, {
			Name = "SpawnPad",
			Material = Enum.Material.Sand,
		})
		Kit.Disc(
			folder,
			foot * CFrame.new(0, -1.7, 0),
			shape.SpawnRadius - 2.4,
			2,
			Palette.Flowers[(index - 1) % #Palette.Flowers + 1]
		)
		-- An arrow to the middle
		for _, side in { -1, 1 } do
			Kit.Box(
				folder,
				foot * CFrame.new(side * 1.9, 0.33, -1) * CFrame.Angles(0, side * 0.8, 0),
				Vector3.new(1.6, 0.1, 6.4),
				Palette.Snow
			)
		end
	end
end

local function underside(folder: Instance, center: CFrame, at: Place, radius: number, dice: Kit.Dice)
	local y = -IslandConfig.Isle.Thick
	Kit.Disc(
		folder,
		center * CFrame.new(0, y + 6, 0),
		radius - 3,
		4,
		Palette.IsleRock,
		{ Material = Enum.Material.Slate }
	)
	local layers = { { 0.94, 12 }, { 0.78, 14 }, { 0.58, 16 }, { 0.36, 18 }, { 0.17, 18 } }
	for index, layer in layers do
		y -= layer[2]
		Kit.Disc(
			folder,
			center * CFrame.new(index * 1.5, y, index * -1.2),
			radius * layer[1],
			layer[2] + 1,
			Palette.IsleRock:Lerp(Palette.IsleRockDeep, index / #layers),
			{ Material = Enum.Material.Slate }
		)
	end
	-- Broken rock hanging down around it, a crystal here and there
	for index = 1, 26 do
		local far = if index % 2 == 0 then dice.Range(142, 158) else dice.Range(96, 126)
		local depth = if index % 2 == 0 then -26 else -42
		local foot = at(index * 2 * math.pi / 26, far, depth)
		local length = dice.Range(18, 34)
		Kit.Box(
			folder,
			foot * CFrame.Angles(dice.Range(-0.2, 0.05), dice.Range(-0.4, 0.4), dice.Range(-0.15, 0.15)),
			Vector3.new(dice.Range(16, 26), length, dice.Range(12, 20)),
			Palette.IsleRock:Lerp(Palette.IsleRockDeep, dice.Range(0, 1)),
			{ Material = Enum.Material.Slate }
		)
		if index % 4 == 0 then
			Kit.Box(
				folder,
				foot * CFrame.new(0, -length * 0.5, -9) * CFrame.Angles(0.5, 0, 0.3),
				Vector3.new(3.4, 15, 3.4),
				Palette.Crystals[index % 8 // 4 + 1],
				{ Name = "Crystal", Material = Enum.Material.Neon }
			)
		end
	end
end

-- Little islands around the arena where tiny people came to watch. Out of reach, and nothing to land on.
local function spectators(folder: Instance, at: Place, dice: Kit.Dice)
	for index = 1, 5 do
		local foot = at((index + 0.2) * math.pi * 2 / 5, 214 + (index % 2) * 14, 6 + (index % 3) * 9)
		Kit.Disc(folder, foot * CFrame.new(0, -2, 0), 13, 2, Palette.IsleGrass, { Material = Enum.Material.Grass })
		Kit.Disc(folder, foot * CFrame.new(0, -7, 0), 9.5, 5.2, Palette.IsleRock, ROCK)
		Kit.Disc(folder, foot * CFrame.new(0.6, -13, 0), 5, 6.4, Palette.IsleRockDeep, ROCK)
		-- Benches like stairs, each row full of heads
		for row = 0, 2 do
			Kit.Box(
				folder,
				foot * CFrame.new(0, 0.8 + row * 0.9, 1 + row * 2.4),
				Vector3.new(16, 1.6 + row * 1.8, 2.4),
				Palette.Fence,
				{ Material = Enum.Material.Wood }
			)
			for head = 1, 4 do
				local spot = foot * CFrame.new(head * 3.8 - 9.5 + dice.Range(-0.7, 0.7), 2.4 + row * 1.8, 1 + row * 2.4)
				Kit.Box(folder, spot, Vector3.new(1, 1.8, 0.9), dice.Pick(Palette.Flowers))
				if (head + row) % 2 == 0 then
					Kit.Ball(folder, (spot * CFrame.new(0, 1.4, 0)).Position, 0.7, Palette.Lace)
				end
			end
		end
		local color = Palette.Flowers[(index - 1) % #Palette.Flowers + 1]
		for _, side in { -1, 1 } do
			Kit.Box(folder, foot * CFrame.new(side * 9.6, 6, 3), Vector3.new(0.6, 12, 0.6), Palette.Trunk)
			Kit.Box(folder, foot * CFrame.new(side * 9.6, 10.4, 5), Vector3.new(0.3, 3, 4), color)
		end
	end
end

-- Heaps of cloud under the edge, close together and flat, so that a fall ends in something soft.
local function clouds(folder: Instance, at: Place, dice: Kit.Dice)
	local isle = BattleConfig.Rules.Isle
	local y = (isle.CloudsAt - isle.Center.Y) / isle.Grow
	local heaps = 9
	for heap = 1, heaps do
		local angle = heap * 2 * math.pi / heaps
		local far = 178 + (heap % 3) * 26
		for puff = -1, 2 do
			local radius = if puff == 0 then 38 else dice.Range(20, 29)
			local frame = at(angle + puff * 0.17, far + (puff % 2) * 16, y + radius * 0.35 + (heap % 2) * 8)
			Kit.Ball(folder, frame.Position, radius, Palette.Cloud, { Name = "Cloud" })
		end
	end
end

function Isle.Build(parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "BattleIsle"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- fighters see all of it at once
	folder.Parent = parent
	local grow = BattleConfig.Rules.Isle.Grow
	local radius = BattleConfig.Rules.Isle.Radius / grow
	local center = CFrame.new(BattleConfig.Rules.Isle.Center)
	local dice = Kit.Dice(IslandConfig.Seed + 5)
	-- A frame at that angle and distance from the middle, looking at the middle
	local function at(angle: number, distance: number, y: number): CFrame
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local spot = center.Position + Vector3.new(0, y, 0)
		return CFrame.lookAt(spot + out * distance, spot)
	end
	ground(folder, center, at, radius)
	rocks(folder, at)
	spawnPads(folder)
	underside(folder, center, at, radius, dice)
	spectators(folder, at, dice)
	clouds(folder, at, dice)
	for _, item in folder:GetDescendants() do
		if item:IsA("BasePart") then
			local place = item.CFrame
			item.Size *= grow
			item.CFrame = place.Rotation + center.Position + (place.Position - center.Position) * grow
		end
	end
end

return table.freeze(Isle)
