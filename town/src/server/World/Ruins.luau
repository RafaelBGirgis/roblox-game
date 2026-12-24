--!strict
-- What an older, tiny people left behind. Every door here is ankle high: that is how you know you are a giant.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

local STONE: Kit.Props = { Name = "Ruin", Material = Enum.Material.Slate }

local Ruins = {}

local function tower(folder: Instance, foot: Vector3, height: number, roofed: boolean)
	Kit.Drum(folder, foot, 2, height, Palette.Ruin, STONE)
	Kit.Drum(folder, foot + Vector3.new(0, height, 0), 2.5, 0.8, Palette.RuinDark, STONE)
	if roofed then
		for tier = 0, 2 do
			Kit.Drum(folder, foot + Vector3.new(0, height + 0.8 + tier, 0), 2.3 - tier * 0.75, 1, Palette.Roof)
		end
	else
		for tooth = 0, 3 do
			local angle = tooth * math.pi / 2
			Kit.Box(
				folder,
				CFrame.new(foot + Vector3.new(math.cos(angle) * 2, height + 1.2, math.sin(angle) * 2)),
				Vector3.new(0.9, 0.9, 0.9),
				Palette.Ruin,
				STONE
			)
		end
	end
	Kit.Box(folder, CFrame.new(foot + Vector3.new(0, 0.7, -1.9)), Vector3.new(0.9, 1.4, 0.5), Palette.Trunk)
	Kit.Box(
		folder,
		CFrame.new(foot + Vector3.new(0, height * 0.65, -1.9)),
		Vector3.new(0.6, 0.9, 0.4),
		Palette.Glow,
		{ Name = "Window", Material = Enum.Material.Neon }
	)
end

-- A castle that comes up to a giant's knee.
local function castle(folder: Instance, center: Vector3, turn: number)
	local frame = CFrame.new(center) * CFrame.Angles(0, turn, 0)
	local corners = {
		Vector3.new(-9, 0, -7),
		Vector3.new(9, 0, -7),
		Vector3.new(9, 0, 7),
		Vector3.new(-9, 0, 7),
	}
	for index, corner in corners do
		tower(folder, frame * corner, if index == 2 then 4.4 else 7 + index * 0.5, index == 1 or index == 3)
		local following = corners[index % 4 + 1]
		if index ~= 2 then
			local a, b = frame * corner, frame * following
			Kit.Box(
				folder,
				CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 1.7, 0),
				Vector3.new(1, 3.4, (b - a).Magnitude),
				Palette.Ruin,
				STONE
			)
		end
	end
	for index = 1, 5 do
		Kit.Box(
			folder,
			frame * CFrame.new(10.5 + index * 0.8, 0.5, index * 2 - 6) * CFrame.Angles(index, index * 2, 0),
			Vector3.new(1.4, 1.1, 1.2),
			Palette.RuinDark,
			STONE
		)
	end
	Kit.Box(folder, frame * CFrame.new(0, 2.6, 2), Vector3.new(6, 5.2, 4.6), Palette.RuinDark, STONE)
	Kit.Box(folder, frame * CFrame.new(0, 5.8, 2), Vector3.new(6.8, 1.2, 5.2), Palette.Roof)
	Kit.Box(folder, frame * CFrame.new(0, 7, 2), Vector3.new(4.6, 1.2, 3.4), Palette.Roof)
end

local function arches(folder: Instance, from: Vector3, step: Vector3, count: number)
	for index = 0, count do
		local foot = from + step * index
		local height = if index == 3 then 3.2 else 7
		Kit.Beam(folder, foot, foot + Vector3.new(0, height, 0), 1.3, Palette.Ruin, STONE)
		if index < count and index ~= 3 and index ~= 2 then
			Kit.Beam(
				folder,
				foot + Vector3.new(0, 7.3, 0),
				foot + step + Vector3.new(0, 7.3, 0),
				1.2,
				Palette.RuinDark,
				STONE
			)
		end
	end
end

local function hamlet(folder: Instance, center: Vector3, count: number, dice: Kit.Dice)
	for index = 1, count do
		local angle = index * 2.4
		local at = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (3 + index * 1.7)
		local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0)
		local height = dice.Range(1.8, 2.8)
		Kit.Box(folder, frame * CFrame.new(0, height / 2, 0), Vector3.new(2.6, height, 2.2), Palette.Fence)
		for _, side in { -1, 1 } do
			Kit.Box(
				folder,
				frame * CFrame.new(0, height + 0.45, side * 0.7) * CFrame.Angles(side * 0.75, 0, 0),
				Vector3.new(3, 0.3, 2),
				Kit.Shade(Palette.Roof, dice.Range(-0.15, 0.15))
			)
		end
		Kit.Box(
			folder,
			frame * CFrame.new(0.4, 0.8, -1.12),
			Vector3.new(0.6, 0.7, 0.1),
			Palette.Glow,
			{ Name = "Window", Material = Enum.Material.Neon }
		)
	end
end

local function lighthouse(folder: Instance, foot: Vector3)
	Kit.Drum(folder, foot, 6, 2.4, Palette.Rock, STONE)
	for band = 0, 4 do
		Kit.Drum(
			folder,
			foot + Vector3.new(0, 2.4 + band * 4, 0),
			3.1 - band * 0.3,
			4,
			if band % 2 == 0 then Palette.Snow else Palette.Roof,
			{ Shadow = true, Collide = band < 3 }
		)
	end
	local lamp = Kit.Drum(
		folder,
		foot + Vector3.new(0, 22.4, 0),
		1.3,
		2.4,
		Palette.Glow,
		{ Name = "Lamp", Material = Enum.Material.Neon }
	)
	Kit.Drum(folder, foot + Vector3.new(0, 24.8, 0), 2.2, 1, Palette.Roof)
	Kit.Drum(folder, foot + Vector3.new(0, 25.8, 0), 1.2, 1, Palette.Roof)
	local light = Instance.new("PointLight")
	light.Color = Palette.Glow
	light.Range = 60
	light.Brightness = 2
	light.Parent = lamp
end

-- A plank pier and moored boats; `out` points over the water.
local function harbour(folder: Instance, from: Vector3, out: Vector3)
	local side = Vector3.new(-out.Z, 0, out.X)
	local wood: Kit.Props = { Material = Enum.Material.Wood }
	local deck = CFrame.lookAt(from + out * 14, from + out * 30)
	Kit.Box(folder, deck, Vector3.new(4, 0.6, 32), Palette.Path, wood)
	for index = 0, 4 do
		for _, sign in { -1, 1 } do
			local at = from + out * (index * 7) + side * sign * 2
			Kit.Beam(folder, at + Vector3.new(0, -9, 0), at + Vector3.new(0, 1.4, 0), 0.6, Palette.Trunk, wood)
		end
	end
	for index, sign in { -1, 1 } do
		local at = from + out * (14 + index * 7) + side * sign * 5
		local boat = CFrame.lookAt(
			Vector3.new(at.X, WorldConfig.WaterLevel, at.Z),
			at + out * 4 + Vector3.new(0, WorldConfig.WaterLevel - at.Y, 0)
		)
		Kit.Box(folder, boat * CFrame.new(0, 0.5, 0), Vector3.new(2.4, 1.2, 5.4), Palette.Trunk, wood)
		Kit.Box(folder, boat * CFrame.new(0, 3.6, 0), Vector3.new(0.3, 5.4, 0.3), Palette.Fence, wood)
		Kit.Box(folder, boat * CFrame.new(0, 3.9, 1.2), Vector3.new(0.15, 3.6, 2.4), Palette.Snow)
	end
end

-- Small standing stones around the place where giants wake up.
local function wakingRing(folder: Instance, dice: Kit.Dice)
	Kit.Drum(folder, Vector3.new(0, -1.5, 0), 24, 2, Palette.HillTop, { Material = Enum.Material.Grass })
	Kit.Drum(folder, Vector3.new(0, -1.35, 0), 15, 2, Palette.Path, { Material = Enum.Material.Sand })
	Kit.Drum(folder, Vector3.new(0, -1.2, 0), 13, 2, Palette.Meadow, { Material = Enum.Material.Grass })
	for index = 1, 12 do
		local angle = index * math.pi / 6 + 0.26
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 27
		local height = dice.Range(3.5, 6)
		local frame = CFrame.new(at) * CFrame.Angles(0, -angle, dice.Range(-0.1, 0.1))
		Kit.Box(folder, frame * CFrame.new(0, height / 2, 0), Vector3.new(1.5, height, 2.4), Palette.RuinDark, STONE)
		Kit.Box(folder, frame * CFrame.new(0, height, 0), Vector3.new(1.8, 0.6, 2.7), Palette.Moss, {
			Material = Enum.Material.Grass,
		})
	end
end

function Ruins.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Ruins")
	local dice = Kit.Dice(IslandConfig.Seed + 3)
	wakingRing(folder, dice)
	castle(folder, Vector3.new(-66, 0, 72), 0.5)
	castle(folder, Vector3.new(196, 0, 156), 2.2)
	arches(folder, Vector3.new(-150, 0, -40), Vector3.new(6.5, 0, -5), 7)
	arches(folder, Vector3.new(150, 0, 0), Vector3.new(8, 0, 2), 5)
	hamlet(folder, Vector3.new(96, 0, 108), 7, dice)
	hamlet(folder, Vector3.new(-78, 0, -20), 6, dice)
	hamlet(folder, Vector3.new(406, 0, 48), 6, dice)
	hamlet(folder, Vector3.new(-196, 0, -46), 5, dice)
	lighthouse(folder, Vector3.new(440, 0, 20))
	harbour(folder, Vector3.new(461, 0.6, 50), Vector3.new(461, 0, 50).Unit)
	local lake = WorldConfig.Lake.Center
	harbour(folder, Vector3.new(lake.X, 0.4, lake.Z - IslandConfig.LakeRim + 4), Vector3.new(0, 0, 1))
end

return table.freeze(Ruins)
