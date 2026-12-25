--!strict
-- Where herbs can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local Kit = require(World.Kit)
local WorldConfig = require(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local FLOOR, SOIL = rgb(168, 206, 118), rgb(140, 102, 76)
type Herb = { Leaf: Color3, Bloom: Color3, Kind: "Spike" | "Ball" | "Star" }
local HERBS: { Herb } = {
	{ Leaf = rgb(126, 168, 124), Bloom = rgb(160, 122, 232), Kind = "Spike" },
	{ Leaf = rgb(94, 172, 92), Bloom = rgb(255, 248, 232), Kind = "Star" },
	{ Leaf = rgb(148, 188, 86), Bloom = rgb(255, 196, 72), Kind = "Ball" },
	{ Leaf = rgb(76, 150, 110), Bloom = rgb(250, 126, 158), Kind = "Star" },
	{ Leaf = rgb(108, 178, 116), Bloom = rgb(112, 168, 244), Kind = "Spike" },
	{ Leaf = rgb(164, 196, 104), Bloom = rgb(240, 104, 82), Kind = "Ball" },
}
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

-- 2 or 3 parts
local function plant(folder: Instance, foot: CFrame, herb: Herb, size: number)
	Kit.Ball(folder, foot * Vector3.new(0, size * 0.25, 0), size, herb.Leaf, LEAF)
	if herb.Kind == "Spike" then
		Kit.Box(
			folder,
			foot * CFrame.new(0, size * 1.9, 0) * CFrame.Angles(0.12, 0.7, 0.1),
			Vector3.new(size * 0.55, size * 2.2, size * 0.55),
			herb.Bloom
		)
	elseif herb.Kind == "Ball" then
		Kit.Ball(folder, foot * Vector3.new(size * 0.2, size * 1.35, 0), size * 0.6, herb.Bloom)
	else
		Kit.Disc(
			folder,
			foot * CFrame.new(0, size * 1.1, 0) * CFrame.Angles(0.3, 0, 0.2),
			size * 0.85,
			size * 0.2,
			herb.Bloom
		)
		Kit.Ball(folder, foot * Vector3.new(0.05 * size, size * 1.35, 0.05 * size), size * 0.28, rgb(255, 200, 80))
	end
end

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Kit.Drum(folder, at - Vector3.new(0, 1.7, 0), radius, 2, FLOOR, LEAF)
	local frame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi), 0)
	-- Beds, a little crooked, one herb in each
	for row = 1, 6 do
		local x = -31 + row * 9
		local half = math.sqrt((radius - 5) ^ 2 - x * x)
		local bed = frame * CFrame.new(x, 0, dice.Range(-2, 2)) * CFrame.Angles(0, dice.Range(-0.05, 0.05), 0)
		Kit.Box(folder, bed, Vector3.new(4.6, 1.3, half * 1.9), SOIL, { Material = Enum.Material.Ground })
		local herb = HERBS[row]
		local count = if herb.Kind == "Star" then 3 else 4
		for index = 1, count do
			local z = ((index - 0.5) / count * 2 - 1) * half * 0.86 + dice.Range(-2, 2)
			plant(folder, bed * CFrame.new(dice.Range(-0.7, 0.7), 0.6, z), herb, dice.Range(2, 3.4))
		end
	end
	-- A drying line with bunches, and a basket
	local line = frame * CFrame.new(32, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	for _, side in { -1, 1 } do
		Kit.Beam(
			folder,
			line * Vector3.new(side * 9, 0, 0),
			line * Vector3.new(side * 8.4, 10, 0),
			0.8,
			rgb(150, 106, 72),
			WOOD
		)
	end
	Kit.Beam(folder, line * Vector3.new(-9, 9.5, 0), line * Vector3.new(9, 9.2, 0), 0.4, rgb(236, 218, 170))
	for index = 1, 4 do
		local hook = line * CFrame.new(-8.5 + index * 3.4, 7.4, 0)
		Kit.Box(folder, hook, Vector3.new(1.7, 3.4, 1.7), HERBS[index].Leaf, LEAF)
		Kit.Box(
			folder,
			hook * CFrame.new(0, -2, 0) * CFrame.Angles(0, 0.6, 0),
			Vector3.new(2, 1, 2),
			HERBS[index].Bloom
		)
	end
	local basket = frame * CFrame.new(28, 0, 17)
	Kit.Disc(folder, basket, 3, 3.6, rgb(206, 162, 100), { Material = Enum.Material.Wood, Shadow = true })
	Kit.Ball(folder, basket * Vector3.new(0, 3.2, 0), 2.6, HERBS[2].Leaf, LEAF)
end
