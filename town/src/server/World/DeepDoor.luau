--!strict
-- The way down to the Deep, on the meadow: a mossy mouth of rock with steps that sink into the dark, a wheel with a
-- rope above it, and lamps that can be seen from where new golems wake up. Only the rock behind the steps is solid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeepConfig = require(ReplicatedStorage.Shared.Config.DeepConfig)
local Kit = require(script.Parent.Kit)

local rgb = Color3.fromRGB
local ROCK, MOSS = rgb(138, 134, 122), rgb(112, 164, 78)
local WOOD, IRON, LAMP = rgb(146, 102, 62), rgb(98, 104, 118), rgb(255, 204, 112)

local DeepDoor = {}

function DeepDoor.Build(parent: Instance)
	local folder = Kit.Folder(parent, "DeepDoor")
	local dice = Kit.Dice(77)
	local at = DeepConfig.Door.Position
	-- Its mouth looks at the middle of the meadow
	local base = CFrame.new(at) * CFrame.Angles(0, math.atan2(at.X, at.Z), 0)
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?, turn: CFrame?)
		return Kit.Box(folder, base * CFrame.new(x, y, z) * (turn or CFrame.identity), size, color, props)
	end
	local stone: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }

	-- The mouth: a horseshoe of rocks around the dark
	box(-19, 16, 12, Vector3.new(13, 34, 26), ROCK, stone, CFrame.Angles(0.04, 0.1, -0.08))
	box(19, 15, 12, Vector3.new(13, 32, 26), Kit.Shade(ROCK, -0.08), stone, CFrame.Angles(0.03, -0.12, 0.09))
	box(0, 36, 12, Vector3.new(50, 12, 27), Kit.Shade(ROCK, 0.08), stone, CFrame.Angles(0.05, 0.03, 0.03))
	box(0, 16, 27, Vector3.new(40, 34, 9), Kit.Shade(ROCK, -0.15), stone)
	for index = 1, 7 do
		local angle = (index - 1) / 6 * math.pi
		local size = dice.Range(9, 15)
		box(
			math.cos(angle) * dice.Range(25, 30),
			size * 0.28,
			14 + math.sin(angle) * 20,
			Vector3.new(size, size * 0.8, size),
			Kit.Shade(ROCK, dice.Range(-0.12, 0.12)),
			{ Material = Enum.Material.Slate },
			CFrame.Angles(dice.Range(-0.3, 0.3), dice.Range(0, 3), dice.Range(-0.3, 0.3))
		)
	end
	box(-4, 43, 13, Vector3.new(38, 3, 25), MOSS, { Material = Enum.Material.Grass }, CFrame.Angles(0.05, 0.05, 0.03))
	box(18, 32.4, 10, Vector3.new(14, 2.4, 24), MOSS, { Material = Enum.Material.Grass }, CFrame.Angles(0, -0.12, 0.1))

	-- Steps that seem to go down: each is darker, and further in
	local dark = rgb(14, 12, 20)
	box(0, 14, 21.6, Vector3.new(27, 30, 2), dark)
	for index = 1, 6 do
		box(
			0,
			1.5 - index * 0.2,
			index * 3.6 - 3,
			Vector3.new(26, 0.5, 3.4),
			Kit.Shade(ROCK, 0.1 - index * 0.14),
			{ Material = Enum.Material.Slate }
		)
	end
	-- A glimmer from below
	box(0, 6, 20.2, Vector3.new(17, 11, 0.6), rgb(116, 74, 190), { Material = Enum.Material.Neon, Transparency = 0.45 })
	for index = 1, 5 do
		local gem = if index % 2 == 0 then rgb(120, 230, 255) else rgb(190, 130, 255)
		box(
			index * 5 - 15,
			2 + index % 3 * 1.5,
			19 - index % 2 * 2,
			Vector3.new(2, 6, 2),
			gem,
			{ Material = Enum.Material.Neon },
			CFrame.Angles(dice.Range(-0.4, 0.2), 0.8, dice.Range(-0.4, 0.4))
		)
	end

	-- The gate of beams, with a wheel on top
	for _, side in { -1, 1 } do
		box(side * 13.4, 14.6, -2.4, Vector3.new(3.4, 29, 3.4), WOOD, { Shadow = true })
		local lamp = Kit.Ball(folder, (base * CFrame.new(side * 13.4, 23, -6)).Position, 2.4, LAMP, {
			Material = Enum.Material.Neon,
		})
		local light = Instance.new("PointLight")
		light.Color = LAMP
		light.Range = 40
		light.Brightness = 1.4
		light.Parent = lamp
		box(side * 13.4, 26.2, -5, Vector3.new(0.8, 0.8, 5), IRON)
	end
	box(0, 29.6, -2.4, Vector3.new(35, 3.6, 4), Kit.Shade(WOOD, 0.1), { Shadow = true })
	Kit.Box(folder, base * CFrame.new(0, 50, 8) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(2, 14, 14), IRON, {
		Shape = Enum.PartType.Cylinder,
	})
	Kit.Box(folder, base * CFrame.new(0, 50, 7.8) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(2.4, 5, 5), LAMP, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
	})
	box(-5, 47, 9.6, Vector3.new(2, 11, 2), WOOD, nil, CFrame.Angles(0, 0, -0.42))
	box(5, 47, 9.6, Vector3.new(2, 11, 2), WOOD, nil, CFrame.Angles(0, 0, 0.42))

	-- A pick crossed with another, as a sign
	for _, side in { -1, 1 } do
		local turn = CFrame.Angles(0, 0, side * 0.75)
		box(0, 30, -5.2 - side * 0.3, Vector3.new(1.1, 15, 0.9), Kit.Shade(WOOD, 0.25), nil, turn)
		box(side * -4.4, 34.8, -5.2 - side * 0.3, Vector3.new(7.4, 1.7, 1.2), IRON, nil, turn)
	end
	-- Stepping stones from the meadow
	for index = 1, 4 do
		Kit.Drum(
			folder,
			(base * CFrame.new(dice.Range(-3, 3), 0, -4 - index * 8)).Position,
			dice.Range(3.4, 4.6),
			0.35,
			Kit.Shade(ROCK, 0.2),
			{ Material = Enum.Material.Slate }
		)
	end
end

return table.freeze(DeepDoor)
