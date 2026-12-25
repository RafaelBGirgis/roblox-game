--!strict
-- Where fish can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
-- Stands in shallow water: `at` is on the bed, poles with a net between them stand around it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local SET = "WorldShallows"
local FLOAT = { rgb(240, 92, 78), rgb(255, 250, 238) }
local FISH = { rgb(255, 150, 72), rgb(96, 176, 230), rgb(255, 208, 92), rgb(244, 122, 146) }
local FOAM = rgb(236, 250, 255)
local POLES = 12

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
	local turn = dice.Range(0, 1)
	local tops: { Vector3 } = {}
	for index = 1, POLES do
		local angle = turn + index * 2 * math.pi / POLES
		local foot = around(angle, radius, 0)
		local ground = Land.HeightAt(foot.X, foot.Z)
		local high = math.max(surface.Y, ground) + dice.Range(6, 9)
		tops[index] = Vector3.new(foot.X, high, foot.Z)
		-- The model's top is 9.4 above its water line and its foot 22 below
		Models.Place(
			folder,
			SET,
			"NetPost",
			CFrame.new(foot.X, high - 9.4 * 0.7, foot.Z) * CFrame.Angles(0, dice.Range(0, 6), 0),
			0.7,
			{ Name = "Pole" }
		)
		-- A float between this pole and the next
		local middle = angle + math.pi / POLES
		local float = around(middle, radius - 1, 0.2)
		float = Vector3.new(float.X, math.max(float.Y, Land.HeightAt(float.X, float.Z) + 1.2), float.Z)
		Models.Place(folder, SET, "Float", CFrame.new(float), 1.5, { Tint = FLOAT[index % 2 + 1] })
	end
	for index, top in tops do
		-- One gap in the net, to walk in
		if index ~= 1 then
			local drop = Vector3.new(0, 1.2, 0)
			local from, to = top - drop, tops[index % POLES + 1] - drop
			Models.Place(
				folder,
				SET,
				"Net",
				CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0),
				Vector3.new((to - from).Magnitude / 13, 0.6, 1),
				{ Name = "Net" }
			)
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
	Models.Place(folder, "WorldElderwood", "Planks", raft * CFrame.new(0, -0.6, 0), Vector3.new(1.7, 0.4, 0.95), {
		Name = "Raft",
	})
	-- The line hangs from the first post to the second, 10 along its frame's -Z
	for _, side in { -1, 1 } do
		Models.Place(folder, "WorldHome", "WashPole", raft * CFrame.new(side * 6.5, 0.4, 0), 0.8, { Name = "Rack" })
	end
	local line = raft * CFrame.new(-6.5, 8.6, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	Models.Place(folder, "WorldHome", "WashLine", line, Vector3.new(1, 1, 1.3), { Name = "Line" })
	for index = 1, 4 do
		local hook = raft * CFrame.new(-6.4 + index * 2.55, 5.8, 0) * CFrame.Angles(math.pi / 2, 0, 0)
		fish(folder, hook, 3.6, FISH[index])
	end
end
