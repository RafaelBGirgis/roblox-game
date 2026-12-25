--!strict
-- Where wool can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local CLOTH: Kit.Props = { Material = Enum.Material.Fabric }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local FENCE = rgb(236, 220, 188)
local WOOL = rgb(252, 248, 238)

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	Kit.Drum(folder, at - Vector3.new(0, 1.7, 0), 40, 2, rgb(152, 196, 92), { Material = Enum.Material.Grass })
	-- A fence around it, with a gap that is wide enough for a golem
	local count = 13
	local step = math.pi * 2 / 16
	local start = dice.Range(0, 6)
	for index = 0, count do
		local angle = start + index * step
		local post = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 38.6
		Kit.Box(folder, CFrame.new(post + Vector3.new(0, 2.6, 0)), Vector3.new(1.2, 6, 1.2), FENCE, WOOD)
		if index < count then
			local other = at + Vector3.new(math.cos(angle + step), 0, math.sin(angle + step)) * 38.6
			local slip = dice.Range(-0.5, 0.5)
			Kit.Beam(folder, post + Vector3.new(0, 4 + slip, 0), other + Vector3.new(0, 4 - slip, 0), 0.8, FENCE, WOOD)
		end
	end
	for index = 1, 7 do
		local angle, out = index * 2.4, 5 + index * 3
		local foot = at + Vector3.new(math.cos(angle) * out, 0.3, math.sin(angle) * out)
		DownsThings.Sheep(folder, CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0), dice.Range(1.7, 2.5), dice)
	end
	-- Sacks so full that they do not close, and shears of a size for golems
	local heap = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0) * CFrame.new(0, 0.2, -28)
	for index, spot in { { -5, 0, 3.2 }, { 1.6, -1, 3.8 }, { 7.4, 1.4, 2.8 } } do
		local sack = heap * CFrame.new(spot[1], 0, spot[2]) * CFrame.Angles(0, index, (index - 2) * 0.08)
		Kit.Disc(folder, sack, spot[3], spot[3] * 1.9, rgb(206, 168, 116), CLOTH)
		Kit.Ball(folder, (sack * CFrame.new(0, spot[3] * 2.1, 0)).Position, spot[3] * 1.05, WOOL, {
			Material = Enum.Material.Grass,
		})
	end
	Kit.Ball(folder, (heap * CFrame.new(-2, 1.6, -6)).Position, 1.9, WOOL, { Material = Enum.Material.Grass })
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			heap * CFrame.new(9 + side * 0.9, 0.5, 7) * CFrame.Angles(0, side * 0.2, 0),
			Vector3.new(0.9, 0.4, 7),
			rgb(196, 206, 214),
			{ Material = Enum.Material.Metal }
		)
	end
end
