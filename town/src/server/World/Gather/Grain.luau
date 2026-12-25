--!strict
-- Where grain can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local SOIL = rgb(196, 150, 88)
local WHEAT = { rgb(240, 196, 76), rgb(250, 212, 98), rgb(228, 178, 62) }
local STRAW = rgb(246, 220, 138)
local EAR: Kit.Props = { Name = "Wheat", Material = Enum.Material.Grass }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	Kit.Drum(folder, at - Vector3.new(0, 1.7, 0), 40, 2, SOIL, { Material = Enum.Material.Ground })
	-- Rows of wheat, longest in the middle; the wind has pressed its waves into them
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0)
	for row = -4, 4 do
		local z = row * 7.6
		local half = math.sqrt(37 * 37 - z * z)
		local pieces = if math.abs(row) == 4 then 2 else 4
		for piece = 0, pieces - 1 do
			local x = ((piece + 0.5) / pieces * 2 - 1) * half
			-- The middle is trodden flat: that is where the scarecrow stands
			if math.abs(x) < 10 and math.abs(z) < 10 then
				continue
			end
			local tall = 5.4 + math.sin(x * 0.11 + row) * 1.2 + dice.Range(-0.4, 0.4)
			Kit.Box(
				folder,
				frame
					* CFrame.new(x + dice.Range(-1, 1), tall / 2, z)
					* CFrame.Angles(dice.Range(-0.14, 0.02), dice.Range(-0.05, 0.05), 0),
				Vector3.new(half * 2 / pieces - 1.4, tall, 3.8),
				WHEAT[(row + piece) % 3 + 1],
				EAR
			)
		end
	end
	-- Bound sheaves around the rim
	for index = 1, 5 do
		local angle = index * 1.26 + dice.Range(-0.2, 0.2)
		local foot = CFrame.new(at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 37)
			* CFrame.Angles(dice.Range(-0.1, 0.1), 0, dice.Range(-0.12, 0.12))
		Kit.Disc(folder, foot, 2.8, 3.4, WHEAT[1], EAR)
		Kit.Disc(folder, foot * CFrame.new(0, 3.2, 0), 1.9, 1, rgb(176, 110, 66))
		Kit.Disc(folder, foot * CFrame.new(0, 4.1, 0), 3.4, 3.6, STRAW, EAR)
	end
	-- The scarecrow, a head taller than a small golem's belly
	local crow = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0.06)
	local function box(x: number, y: number, z: number, size: Vector3, color: Color3, props: Kit.Props?)
		Kit.Box(folder, crow * CFrame.new(x, y, z), size, color, props)
	end
	box(0, 8, 0, Vector3.new(1.3, 17, 1.3), DownsThings.Colors.Wood, WOOD)
	box(0, 13, 0, Vector3.new(17, 1.1, 1.1), DownsThings.Colors.Wood, WOOD)
	box(0, 11, 0, Vector3.new(6, 6.6, 3.4), rgb(88, 134, 176), { Material = Enum.Material.Fabric })
	box(-5, 12.7, 0, Vector3.new(4.6, 2.6, 2.8), rgb(88, 134, 176), { Material = Enum.Material.Fabric })
	box(5, 12.7, 0, Vector3.new(4.6, 2.6, 2.8), rgb(88, 134, 176), { Material = Enum.Material.Fabric })
	box(1.4, 9.8, -1.75, Vector3.new(2, 2, 0.2), rgb(236, 120, 84))
	Kit.Ball(folder, (crow * CFrame.new(0, 17, 0)).Position, 2.7, STRAW)
	for _, side in { -1, 1 } do
		box(side, 17.4, -2.5, Vector3.new(0.7, 0.9, 0.4), rgb(62, 52, 56))
		box(side * 8.4, 12.6, 0, Vector3.new(1.6, 2.6, 2.6), STRAW, EAR)
	end
	Kit.Disc(folder, crow * CFrame.new(0, 18.6, 0) * CFrame.Angles(0.1, 0, 0.1), 4.6, 0.6, rgb(170, 100, 62))
	Kit.Disc(folder, crow * CFrame.new(0, 19, 0) * CFrame.Angles(0.1, 0, 0.1), 2.5, 2.4, rgb(170, 100, 62))
	-- It does not work: a crow sits on its arm
	Kit.Ball(folder, (crow * CFrame.new(6.4, 14.9, 0)).Position, 1, rgb(62, 58, 74))
	box(6.4, 15.4, -1.1, Vector3.new(0.5, 0.4, 1), rgb(255, 176, 66))
end
