--!strict
-- A tall stone with a light in it. Whoever has found one can travel to it from the map.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local Waystone = {}

local HEIGHT = 86

function Waystone.Build(folder: Folder, base: CFrame, dice: Kit.Dice)
	local stone: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
	Kit.Disc(
		folder,
		base * CFrame.new(0, -3, 0),
		30,
		3.6,
		Palette.RuinDark,
		{ Material = Enum.Material.Slate, Collide = true }
	)
	Kit.Disc(
		folder,
		base * CFrame.new(0, -3, 0),
		25,
		4.2,
		Palette.Ruin,
		{ Material = Enum.Material.Slate, Collide = true }
	)
	-- Two halves that lean on each other, with the light in the gap between
	for _, side in { -1, 1 } do
		for part = 0, 2 do
			local wide = 11 - part * 2
			local tall = HEIGHT / 3 + 3
			Kit.Box(
				folder,
				base
					* CFrame.new(side * (10 - part * 2), part * HEIGHT / 3 + tall / 2 - 2, 0)
					* CFrame.Angles(dice.Range(-0.03, 0.03), dice.Range(-0.12, 0.12), side * 0.07),
				Vector3.new(wide, tall, wide * 0.9),
				Kit.Shade(Palette.RuinDark, dice.Range(-0.12, 0.08)),
				stone
			)
		end
	end
	Kit.Box(
		folder,
		base * CFrame.new(0, HEIGHT - 1, 0) * CFrame.Angles(0, 0.1, 0.05),
		Vector3.new(24, 7, 12),
		Palette.Ruin,
		stone
	)
	Kit.Box(
		folder,
		base * CFrame.new(0, HEIGHT + 3, 0) * CFrame.Angles(0, 0.1, 0.05),
		Vector3.new(22, 2.4, 11),
		Palette.Moss,
		{
			Material = Enum.Material.Grass,
		}
	)
	local gem = Kit.Box(
		folder,
		base * CFrame.new(0, HEIGHT * 0.56, 0) * CFrame.Angles(0.6, 0.78, 0.6),
		Vector3.new(7, 7, 7),
		Palette.Crystals[1],
		{ Name = "WayLight", Material = Enum.Material.Neon }
	)
	local light = Instance.new("PointLight")
	light.Color = Palette.Crystals[1]
	light.Range = 60
	light.Brightness = 2
	light.Parent = gem
	-- Small stones all round, one for each region
	for index = 1, 8 do
		local angle = index * math.pi / 4 + 0.2
		Kit.Box(
			folder,
			base
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 3, 27)
				* CFrame.Angles(dice.Range(-0.1, 0.1), 0, dice.Range(-0.1, 0.1)),
			Vector3.new(4, dice.Range(6, 10), 3),
			Palette.RuinDark,
			{ Material = Enum.Material.Slate }
		)
	end
end

return table.freeze(Waystone)
