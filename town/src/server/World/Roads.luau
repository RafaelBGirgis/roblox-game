--!strict
-- Roads made for people a thumb high. They lead to every region, so they are also the signposts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local IslandConfig = require(ReplicatedStorage.Shared.Config.IslandConfig)

local WIDTH = 4.2

local ROADS: { { Vector2 } } = {
	-- meadow to the rain valley
	{
		Vector2.new(-30, 4),
		Vector2.new(-62, 18),
		Vector2.new(-100, 14),
		Vector2.new(-134, 32),
		Vector2.new(-176, 36),
		Vector2.new(-214, 40),
	},
	-- meadow to the lake and the harbour side
	{ Vector2.new(6, 30), Vector2.new(18, 66), Vector2.new(10, 104), Vector2.new(28, 138), Vector2.new(34, 160) },
	-- meadow, past Old Moss, to the mountain's foot
	{
		Vector2.new(28, -14),
		Vector2.new(74, -18),
		Vector2.new(106, -44),
		Vector2.new(114, -92),
		Vector2.new(102, -140),
		Vector2.new(100, -164),
	},
	-- north: grove and outcrop
	{
		Vector2.new(-10, -30),
		Vector2.new(-24, -74),
		Vector2.new(-50, -110),
		Vector2.new(-42, -160),
		Vector2.new(-32, -214),
	},
	-- to the lighthouse in the east
	{
		Vector2.new(30, 12),
		Vector2.new(80, 32),
		Vector2.new(166, 38),
		Vector2.new(230, 20),
		Vector2.new(330, 10),
		Vector2.new(428, 24),
	},
	-- valley to the west grove
	{ Vector2.new(-134, 32), Vector2.new(-146, 84), Vector2.new(-128, 128), Vector2.new(-126, 156) },
}

local Roads = {}

function Roads.IsOn(at: Vector3, margin: number): boolean
	local point = Vector2.new(at.X, at.Z)
	for _, road in ROADS do
		for index = 1, #road - 1 do
			local from, to = road[index], road[index + 1]
			local line = to - from
			local along = math.clamp((point - from):Dot(line) / line:Dot(line), 0, 1)
			if (from + line * along - point).Magnitude < WIDTH / 2 + margin then
				return true
			end
		end
	end
	return false
end

-- Fences follow both sides of a stretch of road, with a gap here and there.
local function fence(folder: Instance, from: Vector3, to: Vector3, dice: Kit.Dice)
	local direction = (to - from).Unit
	local side = Vector3.new(-direction.Z, 0, direction.X) * (WIDTH / 2 + 1.4)
	local length = (to - from).Magnitude
	for _, sign in { -1, 1 } do
		local at = 3
		while at + 7 < length do
			if dice.Range(0, 1) < 0.5 then
				local a = from + direction * at + side * sign
				local b = a + direction * 7
				Kit.Beam(folder, a, a + Vector3.new(0, 1.7, 0), 0.35, Palette.Fence)
				Kit.Beam(folder, a + Vector3.new(0, 1.25, 0), b + Vector3.new(0, 1.25, 0), 0.24, Palette.Fence)
			end
			at += 7
		end
	end
end

function Roads.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Roads")
	local dice = Kit.Dice(IslandConfig.Seed + 2)
	local props: Kit.Props = { Name = "Road", Material = Enum.Material.Sand }
	for _, road in ROADS do
		for index = 1, #road - 1 do
			local from = Vector3.new(road[index].X, 0, road[index].Y)
			local to = Vector3.new(road[index + 1].X, 0, road[index + 1].Y)
			Kit.Box(
				folder,
				CFrame.lookAt((from + to) / 2, to),
				Vector3.new(WIDTH, 0.8, (to - from).Magnitude),
				Palette.Path,
				props
			)
			Kit.Drum(folder, to - Vector3.new(0, 0.4, 0), WIDTH / 2, 0.79, Palette.Path, props)
			if index <= 3 then
				fence(folder, from, to, dice)
			end
		end
	end
end

return table.freeze(Roads)
