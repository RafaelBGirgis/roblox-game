--!strict
-- Where fish can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
-- Stands in shallow water: `at` is on the bed. A weir of wattle leads the fish into the pound, nets on poles close it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local SET = "WorldShallows"
local FISH = { rgb(140, 148, 146), rgb(118, 124, 112), rgb(150, 142, 124) } -- they all look much alike: silver, olive, brown
local POLES = 12
local WATTLE = 7 -- so many of the sides between two poles are weir, the others net

-- Looks along the frame's -Z.
local function fish(folder: Instance, frame: CFrame, long: number, color: Color3)
	Models.Place(folder, "WorldHomeFolk", "Fish", frame, long / 6, { Tint = color, Name = "Fish" })
end

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local surface = Vector3.new(at.X, WorldConfig.WaterLevel, at.Z)
	local radius = WorldConfig.GatherRadius
	local function around(angle: number, out: number, up: number): Vector3
		return surface + Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
	end
	-- Where the weir stands: from one side of the pound to the other, so that the nets look to the shore
	local turn, driest = 0, -math.huge
	for try = 0, 11 do
		local foot = around(try * math.pi / 6, radius, 0)
		local ground = Land.HeightAt(foot.X, foot.Z)
		if ground > driest then
			turn, driest = try * math.pi / 6, ground
		end
	end
	local feet: { Vector3 } = {}
	for index = 1, POLES do
		local foot = around(turn + (index - 0.5) * 2 * math.pi / POLES, radius, 0)
		feet[index] = Vector3.new(foot.X, math.max(surface.Y, Land.HeightAt(foot.X, foot.Z)), foot.Z)
	end
	for index, foot in feet do
		local after = feet[index % POLES + 1]
		local side = CFrame.lookAt((foot + after) / 2, after) * CFrame.Angles(0, math.pi / 2, 0)
		local long = (after - foot).Magnitude
		local from = (POLES - WATTLE) // 2 + 1
		if index >= from and index < from + WATTLE then
			for half = -1, 1, 2 do
				Models.Place(
					folder,
					"WorldNature",
					"Weir",
					side * CFrame.new(half * long / 4, 0, 0),
					Vector3.new(long / 24, 1, 1),
					{ Name = "Weir" }
				)
			end
			continue
		end
		-- Nets hang in the water, not over the beach
		local dry = Land.HeightAt(foot.X, foot.Z) > surface.Y - 0.5 or Land.HeightAt(after.X, after.Z) > surface.Y - 0.5
		if dry then
			continue
		end
		-- One gap in the nets, to walk in
		if index ~= POLES then
			Models.Place(
				folder,
				SET,
				"Net",
				side * CFrame.new(0, 4.4, 0),
				Vector3.new(long / 13, 0.5, 1),
				{ Name = "Net" }
			)
			local float = around(turn + index * 2 * math.pi / POLES, radius - 2, 0.1)
			if Land.HeightAt(float.X, float.Z) < surface.Y - 0.5 then
				Models.Place(folder, SET, "Float", CFrame.new(float), 0.8)
			end
		end
		for _, pole in { foot, after } do
			-- The model's top is 9.4 above its water line and its foot 22 below
			local frame = CFrame.new(pole) * CFrame.Angles(0, dice.Range(0, 6), 0)
			Models.Place(folder, SET, "NetPost", frame, 0.55, { Name = "Pole" })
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
	for index = 1, 7 do
		local place = wet(turn + index * 2.1, 8 + index * 3.4, -0.9)
		local way = CFrame.Angles(0, dice.Range(0, 6), 0)
		fish(folder, CFrame.new(place) * way, dice.Range(3, 4.6), FISH[index % 3 + 1])
	end
	-- A raft with a rack for drying, and the punt that brings the catch over
	local raft = CFrame.new(wet(turn + 0.5, radius - 13, 0.4)) * CFrame.Angles(0, -turn, 0)
	Models.Place(folder, "WorldElderwood", "Planks", raft * CFrame.new(0, -0.6, 0), Vector3.new(1.5, 0.3, 0.95), {
		Name = "Raft",
		Tint = rgb(188, 176, 160),
	})
	Models.Place(folder, "WorldShallowsFolk", "FishRack", raft * CFrame.new(0, 0.6, 0), 1.1, { Name = "Rack" })
	local punt = CFrame.new(wet(turn - 0.7, radius - 14, 0)) * CFrame.Angles(0, dice.Range(0, 3), 0)
	Models.Place(folder, "WorldFen", "Punt", punt, 1.2, { Name = "Punt", Shadow = true })
end
