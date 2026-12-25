--!strict
-- What an older, tiny people left behind. Every door here is ankle high: that is how you know you are a giant.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local WorldConfig = require(Config.WorldConfig)

local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldMarks"
local SHADOW: Models.Options = { Shadow = true, Name = "Ruin" }

local Ruins = {}

-- A castle that comes up to a giant's knee.
function Ruins.Castle(folder: Instance, center: Vector3, turn: number)
	Models.Place(folder, SET, "Castle", CFrame.new(center) * CFrame.Angles(0, turn, 0), 1, SHADOW)
end

-- A row of arches with a gap where two fell
function Ruins.Arches(folder: Instance, from: Vector3, step: Vector3, count: number)
	local along = Vector3.new(step.X, 0, step.Z).Unit
	local long = step.Magnitude / 7.47
	for index = 0, count do
		local foot = from + step * index
		-- The model's arch springs along its X
		local frame = CFrame.fromMatrix(foot, along, Vector3.yAxis)
		local name = if index == 3 then "Stub" elseif index < count and index ~= 2 then "Arch" else "Pillar"
		local wide = if name == "Arch" then long else 1
		Models.Place(
			folder,
			SET,
			name,
			frame * CFrame.Angles(0, 0, math.sin(index * 2.7) * 0.03),
			Vector3.new(wide, 1 + math.sin(index * 1.9) * 0.05, 1),
			SHADOW
		)
	end
end

function Ruins.Hamlet(folder: Instance, center: Vector3, count: number, dice: Kit.Dice)
	for index = 1, count do
		local angle = index * 2.4
		local at = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (3 + index * 1.7)
		local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0)
		local height = dice.Range(1.8, 2.8)
		local shade = 1 + dice.Range(-0.15, 0.1)
		Models.Place(
			folder,
			SET,
			"Hut",
			frame,
			Vector3.new(1, height / 2.3, 1),
			{ Name = "Hut", Tint = Color3.new(shade, shade, shade) }
		)
		Kit.Box(
			folder,
			frame * CFrame.new(0.4, 0.8, -1.16),
			Vector3.new(0.6, 0.7, 0.1),
			Palette.Glow,
			{ Name = "Window", Material = Enum.Material.Neon }
		)
	end
end

-- A plank pier and moored boats; `out` points over the water.
function Ruins.Harbour(folder: Instance, from: Vector3, out: Vector3)
	local side = Vector3.new(-out.Z, 0, out.X)
	-- The deck lies 0.3 above `from`, as the planks always did
	Models.Place(folder, SET, "Pier", CFrame.lookAt(from, from + out) * CFrame.new(0, 0.3, 0), 1, { Name = "Pier" })
	for index, sign in { -1, 1 } do
		local at = from + out * (14 + index * 7) + side * sign * 5
		local boat = CFrame.lookAt(
			Vector3.new(at.X, WorldConfig.WaterLevel, at.Z),
			at + out * 4 + Vector3.new(0, WorldConfig.WaterLevel - at.Y, 0)
		)
		Models.Place(folder, SET, "Boat", boat * CFrame.Angles(0, 0, sign * 0.06), 1, { Name = "Boat" })
	end
end

-- Small standing stones around the place where giants wake up.
function Ruins.WakingRing(folder: Instance, dice: Kit.Dice)
	Kit.Drum(folder, Vector3.new(0, -1.5, 0), 24, 2, Palette.HillTop, { Material = Enum.Material.Grass })
	Kit.Drum(folder, Vector3.new(0, -1.35, 0), 15, 2, Palette.Path, { Material = Enum.Material.Sand })
	Kit.Drum(folder, Vector3.new(0, -1.2, 0), 13, 2, Palette.Meadow, { Material = Enum.Material.Grass })
	for index = 1, 12 do
		local angle = index * math.pi / 6 + 0.26
		local at = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 27
		local height = dice.Range(3.5, 6)
		-- Every stone looks at the middle
		local frame = CFrame.new(at) * CFrame.Angles(0, math.pi / 2 - angle, dice.Range(-0.1, 0.1))
		Models.Place(
			folder,
			SET,
			"Menhir",
			frame,
			Vector3.new(dice.Range(0.85, 1.1), height / 5, dice.Range(0.9, 1.2)),
			SHADOW
		)
	end
end

return table.freeze(Ruins)
