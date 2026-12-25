--!strict
-- The little kingdoms (RealmConfig, TRADE.md) as one sees them: a ring of walls with a gate to the road, a hall, a keep and
-- houses, in the colours of their market. Built on this machine when the camera comes near, and only to look at.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared.World.Land)
local Meshes = require(Shared.Meshes)
local Models = require(Shared.Models)
local RealmConfig = require(Shared.Config.RealmConfig)
local TradeConfig = require(Shared.Config.TradeConfig)

local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

local RealmController = { Priority = 93 }

local SET = "WorldRealm"
local EVERY = 0.7 -- seconds between two looks around
local RING = 42 -- studs from the middle to the walls
local SIDES = 26
local TOWER_EVERY = 4
local SLATES = { "House", "SlateHouse", "SmallHouse" }

local folder = Instance.new("Folder")
local standing: { [string]: Folder } = {}

local function build(id: string): Folder
	local realm, color = RealmConfig.Realms[id], TradeConfig.Markets[id].Color
	local made = Instance.new("Folder")
	made.Name = id
	local dice = Random.new(realm.Order * 71)
	local shadow = Settings.Level() ~= "Low"
	local x0, z0 = realm.X, realm.Z
	local function put(name: string, x: number, z: number, turn: number, scale: number?, y: number?, tint: Color3?)
		local foot = Vector3.new(x, y or Land.StandAt(x, z), z)
		local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
		return Models.Place(made, SET, name, frame, scale, { Shadow = shadow, Tint = tint })
	end
	-- Angles count from +X towards +Z; a front looks along -Z of its frame
	local gate = math.atan2(realm.Gate[2] - z0, realm.Gate[1] - x0)
	local function facing(angle: number): number
		return -angle - math.pi / 2
	end
	for side = 1, SIDES - 1 do
		local angle = gate + side / SIDES * math.pi * 2
		local x, z = x0 + RING * math.cos(angle), z0 + RING * math.sin(angle)
		if side % TOWER_EVERY == 2 then
			put("Tower", x, z, side)
		end
		put("Wall", x, z, facing(angle) + math.pi)
	end
	local gx, gz = x0 + RING * math.cos(gate), z0 + RING * math.sin(gate)
	put("Gate", gx, gz, facing(gate))
	local out = CFrame.new(x0, 0, z0) * CFrame.Angles(0, facing(gate), 0)
	local function inside(right: number, ahead: number): (number, number)
		local at = out * Vector3.new(right, 0, -ahead)
		return at.X, at.Z
	end
	local function flag(x: number, z: number, y: number)
		put("FlagPole", x, z, 0, 1, y)
		put("Flag", x, z, facing(gate) + 1, 1, y, color)
	end
	local hallX, hallZ = inside(-2, -11)
	put("Hall", hallX, hallZ, facing(gate) + 0.12)
	local keepX, keepZ = inside(-14, -21)
	put("Keep", keepX, keepZ, 0)
	flag(keepX, keepZ, Land.StandAt(keepX, keepZ) + 52)
	for _, spot in { { 14, -20 }, { -17, 3 } } do
		local x, z = inside(spot[1], spot[2])
		put("TallTower", x, z, spot[1])
	end
	for _, side in { -9.5, 9.5 } do
		local x, z = inside(side, RING)
		flag(x, z, Land.StandAt(x, z) + 13)
	end
	for ring, row in { { 31, 15 }, { 21, 8 } } do
		if ring == 2 and Settings.Level() == "Low" then
			break
		end
		for index = 1, row[2] do
			local angle = gate + (index - 0.5) / row[2] * math.pi * 2
			local x, z = x0 + row[1] * math.cos(angle), z0 + row[1] * math.sin(angle)
			local free = true
			for _, taken in { { hallX, hallZ, 18 }, { keepX, keepZ, 12 } } do
				free = free and (Vector2.new(x, z) - Vector2.new(taken[1], taken[2])).Magnitude > taken[3]
			end
			if free then
				local turn = facing(angle) + math.pi + dice:NextNumber(-0.2, 0.2)
				put(SLATES[dice:NextInteger(1, #SLATES)], x, z, turn, dice:NextNumber(0.85, 1.05))
			end
		end
	end
	made.Parent = folder
	return made
end

local function lookAround()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local at = camera.CFrame.Position
	local nearest: string?, least = nil, TradeConfig.Look.Realm.Show
	for id, realm in RealmConfig.Realms do
		local far = (Vector3.new(realm.X, at.Y * 0.5, realm.Z) - at).Magnitude
		local there = standing[id]
		if there and far > TradeConfig.Look.Realm.Hide then
			standing[id] = nil
			there:Destroy()
		elseif there == nil and far < least then
			nearest, least = id, far
		end
	end
	-- One at a time, so that no frame has to build two
	if nearest then
		standing[nearest] = build(nearest)
	end
end

local function clear()
	for id, there in standing do
		there:Destroy()
		standing[id] = nil
	end
end

function RealmController:Init()
	folder.Name = "Realms"
	folder.Parent = workspace
end

function RealmController:Start()
	Meshes.When(SET, clear) -- the plain shapes make room
	Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			clear()
		end
	end)
	while true do
		lookAround()
		task.wait(EVERY)
	end
end

return RealmController
