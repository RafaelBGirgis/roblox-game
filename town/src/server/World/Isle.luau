--!strict
-- Battle Isle: the ring where the giants tried their strength, long ago. A floor of worn stone in the sky with a circle of
-- runes round its middle, a stepped mound there and four low ones, four fallen gates to hide behind, and at the edge, over
-- mossy cliffs, what is left of the pillars. Everything a giant can stand on is wide and gently stepped; past the kerb
-- there is only air. What is solid are plain parts; the models of art/world/land.py and marks.py lie over them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local BattleConfig = require(Config.BattleConfig)
local IslandConfig = require(Config.IslandConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local LAND, MARKS = "WorldLand", "WorldMarks"
local FLOOR: Kit.Props = { Name = "IsleGround", Material = Enum.Material.Cobblestone, Collide = true }
local STEP: Kit.Props = { Name = "IsleGround", Material = Enum.Material.Slate, Collide = true }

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
			STEP
		)
	end
end

-- Sectors of a ring, side by side all round the middle
local function around(folder: Instance, center: CFrame, name: string, count: number)
	for index = 1, count do
		Models.Place(folder, LAND, name, center * CFrame.Angles(0, index * 2 * math.pi / count, 0), 1)
	end
end

local function ground(folder: Instance, center: CFrame, at: Place, radius: number)
	local shape = IslandConfig.Isle
	local meadow = radius - shape.Rim
	Kit.Disc(folder, center * CFrame.new(0, -shape.Thick, 0), meadow + 2, shape.Thick, Palette.IsleFloor, FLOOR)
	-- The kerb is the last solid ground: big stones, a pale one and a dark one in turn. Their outer edge is the edge.
	local width = 2 * radius * math.tan(math.pi / shape.RimSegments) + 0.4
	for index = 1, shape.RimSegments do
		local angle = index * 2 * math.pi / shape.RimSegments
		Kit.Box(
			folder,
			at(angle, radius - shape.Rim / 2, -2.85),
			Vector3.new(width, 6, shape.Rim),
			Palette.Rim[index % 2 + 1],
			{ Name = "Rim", Material = Enum.Material.Slate, Collide = true }
		)
	end
	-- Paved rings and the circle of runes, to judge distances by
	around(folder, center, "IsleFloorIn", 12)
	around(folder, center, "IsleRunes", 8)
	around(folder, center, "IsleFloorOut", 16)

	mound(folder, center, shape.Middle.Radius, shape.Middle.Layers)
	local top = shape.Middle.Layers * shape.MoundStep
	Kit.Disc(
		folder,
		center * CFrame.new(0, top - 1.9, 0),
		17,
		2,
		Palette.IsleRockDeep,
		{ Material = Enum.Material.Slate }
	)
	Kit.Disc(
		folder,
		center * CFrame.new(0, top - 1.8, 0),
		15.6,
		2,
		Palette.IsleSand,
		{ Material = Enum.Material.Slate }
	)
	-- The same signs once more in the very middle
	for index = 1, 8 do
		Models.Place(
			folder,
			LAND,
			"IsleRunes",
			center * CFrame.new(0, top + 0.12, 0) * CFrame.Angles(0, index * math.pi / 4, 0),
			Vector3.new(0.2, 0.4, 0.2)
		)
	end
	for index = 1, shape.Mounds.Count do
		local angle = (index - 0.5) * 2 * math.pi / shape.Mounds.Count
		mound(folder, at(angle, shape.Mounds.At, 0), shape.Mounds.Radius, shape.Mounds.Layers)
	end
end

-- Blocks of a fallen gate: they hide a new giant to the shoulders, a grown one to the waist.
local function covers(folder: Instance, at: Place)
	local shape = IslandConfig.Isle.Rocks
	local solid: Kit.Props = { Name = "Cover", Collide = true, Transparency = 1 }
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
			Palette.IsleRock,
			solid
		)
		Kit.Box(
			folder,
			foot * CFrame.new(-9.5, 1.6, -1) * CFrame.Angles(0.1, -0.4, 0.1),
			Vector3.new(7, 7, 7),
			Palette.IsleRock,
			solid
		)
		Models.Place(folder, LAND, "IsleCover", foot, 1, { Shadow = true })
	end
end

local function spawnPads(folder: Instance)
	local shape = IslandConfig.Isle
	for index = 1, shape.Spawns do
		-- Layout knows the grown isle; everything here is still small
		local isle, spawnAt = BattleConfig.Rules.Isle, Layout.IsleSpawn(index)
		local foot = spawnAt.Rotation + isle.Center + (spawnAt.Position - isle.Center) / isle.Grow
		Kit.Disc(folder, foot * CFrame.new(0, -1.8, 0), shape.SpawnRadius, 2, Palette.IsleRockDeep, {
			Name = "SpawnPad",
			Material = Enum.Material.Slate,
		})
		Kit.Disc(
			folder,
			foot * CFrame.new(0, -1.7, 0),
			shape.SpawnRadius - 1.2,
			2,
			Palette.IsleSand,
			{ Material = Enum.Material.Slate }
		)
		-- An arrow to the middle, cut into the stone
		for _, side in { -1, 1 } do
			Kit.Box(
				folder,
				foot * CFrame.new(side * 1.9, 0.33, -1) * CFrame.Angles(0, side * 0.8, 0),
				Vector3.new(1.3, 0.1, 6.4),
				Palette.IsleRockDeep
			)
		end
	end
end

local function underside(folder: Instance, center: CFrame, at: Place, radius: number, dice: Kit.Dice)
	-- Behind the cliffs, so that nobody looks through between them
	local y = -IslandConfig.Isle.Thick
	for index, layer in { { 0.94, 12 }, { 0.8, 14 }, { 0.6, 16 }, { 0.36, 18 } } do
		y -= layer[2]
		Kit.Disc(
			folder,
			center * CFrame.new(index * 1.5, y, index * -1.2),
			radius * layer[1],
			layer[2] + 1,
			Palette.IsleRock:Lerp(Palette.IsleRockDeep, index / 4),
			{ Material = Enum.Material.Slate }
		)
	end
	-- Mossy cliffs all round, the kerb lies on them
	local count = 26
	for index = 1, count do
		local out = at(index * 2 * math.pi / count + dice.Range(-0.03, 0.03), radius - 8, -26.5)
			* CFrame.Angles(0, math.pi, 0)
		local name = if index % 3 == 0 then "CliffProw" elseif index % 3 == 1 then "CliffWall" else "CliffSteps"
		local size = Vector3.new(if name == "CliffProw" then 2 else 1.5, if name == "CliffProw" then 0.9 else 1.15, 1.3)
		Models.Place(folder, LAND, name, out, size * dice.Range(0.94, 1.06))
	end
	-- And crags that hang from it, the longest in the middle
	for index = 1, 9 do
		local inner = index % 3 == 0
		Models.Place(
			folder,
			LAND,
			"IsleRoot",
			at(index * 2 * math.pi / 9, if inner then 62 else 122, if inner then -52 else -36)
				* CFrame.Angles(0, dice.Range(-0.5, 0.5), 0),
			if inner then 1.5 else dice.Range(0.85, 1.1)
		)
	end
end

-- What is left of the ring of pillars. It stands on the shoulders of the cliffs, outside the kerb: nobody bumps into it.
local function pillars(folder: Instance, at: Place, radius: number, dice: Kit.Dice)
	local kinds = { "Pillar", "Menhir", "Stub", "Menhir2", "Pillar", "MenhirBroken", "Stub", "Menhir" }
	for index = 1, 16 do
		local name = kinds[(index - 1) % #kinds + 1]
		local tall = Models.Data(MARKS, name).Size.Y
		local goal = if name == "Stub" or name == "MenhirBroken" then dice.Range(13, 18) else dice.Range(30, 40)
		local foot = at((index + 0.5) * 2 * math.pi / 16, radius + 7, -8)
		-- Its own crag under it
		Models.Place(folder, LAND, "IsleRoot", foot * CFrame.new(0, -1, 0), Vector3.new(0.4, 0.42, 0.44))
		local lean = CFrame.Angles(dice.Range(-0.05, 0.08), dice.Range(-0.3, 0.3), dice.Range(-0.06, 0.06))
		Models.Place(folder, MARKS, name, foot * lean, goal / tall, { Shadow = true })
	end
	-- Pieces of the ring that broke away and never fell: something old still holds them
	for index = 1, 5 do
		local foot = at((index + 0.2) * math.pi * 2 / 5, 218 + (index % 2) * 14, 2 + (index % 3) * 9)
		Models.Place(folder, LAND, "IsleRoot", foot, 0.55)
		Models.Place(
			folder,
			MARKS,
			if index % 2 == 0 then "Arch" else "Pillar",
			foot * CFrame.new(0, 3, 0),
			if index % 2 == 0 then 2.6 else 3.4
		)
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
	covers(folder, at)
	spawnPads(folder)
	underside(folder, center, at, radius, dice)
	pillars(folder, at, radius, dice)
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
