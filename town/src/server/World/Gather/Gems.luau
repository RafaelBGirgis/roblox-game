--!strict
-- Where gems can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local ROCK = { rgb(112, 114, 140), rgb(94, 96, 124), rgb(132, 134, 158) }
local GEMS = { rgb(172, 112, 255), rgb(92, 142, 255), rgb(206, 140, 255), rgb(76, 196, 255) }
local SNOW = rgb(244, 249, 255)
local FLOOR = rgb(176, 184, 216)

local STONE: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local SOFT: Kit.Props = { Material = Enum.Material.Snow }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local reach = WorldConfig.GatherRadius
	Kit.Drum(folder, at - Vector3.new(0, 2.6, 0), reach, 3, FLOOR, { Material = Enum.Material.Snow, Collide = true })
	Kit.Drum(
		folder,
		at - Vector3.new(0, 2.6, 0),
		reach - 3,
		3.3,
		SNOW,
		{ Material = Enum.Material.Snow, Collide = true }
	)

	-- Three clusters of different size, each bursting from a snowy lump of rock
	local clusters = { { 4, 6, 44, 8 }, { -20, -8, 27, 6 }, { 16, -21, 20, 5 } }
	for _, cluster in clusters do
		local middle = at + Vector3.new(cluster[1], 0, cluster[2])
		local tall = cluster[3]
		for index = 1, 3 do
			local angle = index * 2.1 + dice.Range(0, 0.8)
			local size = tall * dice.Range(0.26, 0.4)
			local foot = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * tall * 0.16
			local turn = CFrame.new(foot + Vector3.new(0, size * 0.2, 0))
				* CFrame.Angles(dice.Range(-0.3, 0.3), dice.Range(0, 3), dice.Range(-0.3, 0.3))
			Kit.Box(folder, turn, Vector3.new(size * 1.2, size, size), dice.Pick(ROCK), STONE)
			if index ~= 2 then
				Kit.Box(
					folder,
					turn * CFrame.new(0, size * 0.52, 0),
					Vector3.new(size * 1.05, size * 0.14, size * 0.85),
					SNOW,
					SOFT
				)
			end
		end
		for index = 1, cluster[4] do
			local angle = index * 2.4
			local share = if index == 1 then 1 else dice.Range(0.45, 0.8)
			local long = tall * share
			local thick = long * dice.Range(0.15, 0.2)
			local color = dice.Pick(GEMS)
			local frame = CFrame.new(middle)
				* CFrame.Angles(0, angle, 0)
				* CFrame.Angles(0, 0, if index == 1 then 0.1 else dice.Range(0.35, 0.8))
				* CFrame.Angles(0, dice.Range(0, 1.5), 0)
			local shine: Kit.Props = {
				Name = "Gem",
				Material = if index % 3 == 1 then Enum.Material.Neon else Enum.Material.Glass,
				Shadow = true,
			}
			Kit.Box(folder, frame * CFrame.new(0, long * 0.44, 0), Vector3.new(thick, long * 0.88, thick), color, shine)
			local tip = Kit.Box(
				folder,
				frame * CFrame.new(0, long * 0.88, 0) * CFrame.Angles(0.62, 0.6, 0.78),
				Vector3.one * thick * 0.72,
				Kit.Shade(color, 0.3),
				shine
			)
			if index == 1 then
				local light = Instance.new("PointLight")
				light.Color = color
				light.Range = tall
				light.Brightness = 2
				light.Parent = tip
			end
		end
	end
	-- Splinters lying about, thicker near the rocks
	for _ = 1, 12 do
		local angle, out = dice.Range(0, 6.28), dice.Range(15, reach - 4)
		local size = dice.Range(1.6, 3.6)
		Kit.Box(
			folder,
			CFrame.new(at + Vector3.new(math.cos(angle) * out, size * 0.4 + 0.5, math.sin(angle) * out))
				* CFrame.Angles(dice.Range(0, 3), dice.Range(0, 3), 0.6),
			Vector3.new(size, size * 1.8, size),
			dice.Pick(GEMS),
			{ Name = "Gem", Material = Enum.Material.Neon }
		)
	end
end
