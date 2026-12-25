--!strict
-- Where fish can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
-- Stands in shallow water: `at` is on the bed, poles with a net between them stand around it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local POLE, ROPE = rgb(150, 106, 72), rgb(244, 226, 180)
local FLOAT = { rgb(240, 92, 78), rgb(255, 250, 238) }
local FISH = { rgb(255, 150, 72), rgb(96, 176, 230), rgb(255, 208, 92), rgb(244, 122, 146) }
local FOAM, INK = rgb(236, 250, 255), rgb(48, 48, 60)
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local POLES = 12

-- Looks along the frame's -Z. 4 parts.
local function fish(folder: Instance, frame: CFrame, long: number, color: Color3)
	Kit.Ball(folder, frame.Position, long * 0.27, color)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0, long * 0.16) * CFrame.Angles(math.pi / 4, 0, 0),
		Vector3.new(long * 0.3, long * 0.4, long * 0.4),
		color
	)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0, long * 0.52) * CFrame.Angles(math.pi / 4, 0, 0),
		Vector3.new(long * 0.08, long * 0.36, long * 0.36),
		Kit.Shade(color, 0.35)
	)
	Kit.Box(
		folder,
		frame * CFrame.new(0, long * 0.08, -long * 0.16),
		Vector3.new(long * 0.56, long * 0.09, long * 0.09),
		INK
	)
end

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local surface = Vector3.new(at.X, WorldConfig.WaterLevel, at.Z)
	local radius = WorldConfig.GatherRadius
	local function around(angle: number, out: number, up: number): Vector3
		return surface + Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
	end
	local turn = dice.Range(0, 1)
	local tops: { Vector3 } = {}
	for index = 1, POLES do
		local angle = turn + index * 2 * math.pi / POLES
		local foot = around(angle, radius, 0)
		local ground = Land.HeightAt(foot.X, foot.Z)
		local high = math.max(surface.Y, ground) + dice.Range(6, 9)
		local top = around(angle, radius + dice.Range(-0.8, 1.6), high - surface.Y)
		Kit.Beam(folder, Vector3.new(foot.X, ground - 1, foot.Z), top, 1, POLE, WOOD)
		tops[index] = top
		-- A float between this pole and the next
		local middle = angle + math.pi / POLES
		local float = around(middle, radius - 1, 0.2)
		float = Vector3.new(float.X, math.max(float.Y, Land.HeightAt(float.X, float.Z) + 1.2), float.Z)
		Kit.Ball(folder, float, 1.5, FLOAT[index % 2 + 1])
	end
	for index, top in tops do
		-- One gap in the net, to walk in
		if index ~= 1 then
			local following = tops[index % POLES + 1]
			local drop = Vector3.new(0, 1.2, 0)
			Kit.Beam(folder, top - drop, following - drop, 0.4, ROPE)
		end
	end
	-- Where the beach reaches into the ring, the fish keep to the water
	local function wet(angle: number, out: number, up: number): Vector3
		for try = 0, 5 do
			local spot = around(angle + try, out, up)
			if Land.HeightAt(spot.X, spot.Z) < surface.Y - 1 then
				return spot
			end
		end
		return around(angle, 0, up)
	end
	-- Under the surface, and out of it
	for index = 1, 3 do
		local angle = turn + index * 2.1
		local place = wet(angle, 12 + index * 5, -1.2)
		fish(folder, CFrame.new(place) * CFrame.Angles(0, dice.Range(0, 6), 0), dice.Range(5, 8), FISH[index])
	end
	for index = 1, 3 do
		local angle = turn + 1 + index * 2.1
		local place = wet(angle, 7 + index * 6, 0)
		local long = dice.Range(6, 9)
		fish(
			folder,
			CFrame.new(place + Vector3.new(0, 3.5 + index * 1.6, 0))
				* CFrame.Angles(0, dice.Range(0, 6), 0)
				* CFrame.Angles(0.9 - index * 0.55, 0, 0),
			long,
			FISH[index + 1]
		)
		Kit.Drum(folder, place, long * 0.45, 0.3, FOAM, { Transparency = 0.3 })
	end
	-- A rack for drying, on its own small raft
	local raft = CFrame.new(around(turn + 0.3, radius - 9, 0.4)) * CFrame.Angles(0, dice.Range(0, 3), 0)
	Kit.Box(folder, raft, Vector3.new(16, 1.2, 9), rgb(196, 156, 106), WOOD)
	for _, side in { -1, 1 } do
		Kit.Beam(folder, raft * Vector3.new(side * 6.5, 0, 0), raft * Vector3.new(side * 6, 9, 0), 0.8, POLE, WOOD)
	end
	Kit.Beam(folder, raft * Vector3.new(-7.4, 8.4, 0), raft * Vector3.new(7.4, 8.6, 0), 0.6, POLE, WOOD)
	for index = 1, 4 do
		local hook = raft * CFrame.new(-6.4 + index * 2.55, 5.8, 0)
		Kit.Box(folder, hook, Vector3.new(0.6, 3.4, 1.6), FISH[index])
		Kit.Box(
			folder,
			hook * CFrame.new(0, 2, 0) * CFrame.Angles(math.pi / 4, 0, 0),
			Vector3.new(0.5, 1.3, 1.3),
			Kit.Shade(FISH[index], 0.3)
		)
	end
end
