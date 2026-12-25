--!strict
-- The sea goes on to the horizon: four flat sheets around the golem, where the server's water is not sent any more
-- (IslandConfig.FarSea). They only live on this client.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandConfig = require(Shared.Config.IslandConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Settings = require(script.Parent.Parent.Ui.Settings)

local LOOK = IslandConfig.FarSea
-- Water shows its surface where it is filled, which is TerrainLift lower than WaterLevel (World/Ground)
local HEIGHT = WorldConfig.WaterLevel - WorldConfig.TerrainLift - LOOK.Below
local BIGGEST = 2048 -- studs a part can be long; its mesh is drawn larger than that

-- Of each sheet: which way it lies from the golem. Those to the east and west only fill what the others leave.
local WAYS = { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0) }

local player = Players.LocalPlayer

local SeaController = { Priority = 62 }

local sheets: { { Part: Part, Mesh: SpecialMesh, Way: Vector3 } } = {}
local shownInner = 0
local shownAt: Vector3? = nil
local wait = 0

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "FarSea"
	for _, way in WAYS do
		local part = Instance.new("Part")
		part.Name = "Sheet"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = LOOK.Color
		part.Size = Vector3.new(BIGGEST, 1, BIGGEST)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Parent = part
		part.Parent = folder
		table.insert(sheets, { Part = part, Mesh = mesh, Way = way })
	end
	folder.Parent = workspace
end

local function place(center: Vector3, inner: number)
	local deep = LOOK.Outer - inner
	for _, sheet in sheets do
		local way = sheet.Way
		local wide, long = if way.X == 0 then LOOK.Outer * 2 else deep, if way.X == 0 then deep else inner * 2
		sheet.Mesh.Scale = Vector3.new(wide / BIGGEST, LOOK.Thick, long / BIGGEST)
		sheet.Part.CFrame = CFrame.new(center + way * (inner + deep / 2))
	end
end

-- As bright as the water beside it at this time of day
local function tint()
	local sun = LOOK.Sun
	local high = math.max(Lighting:GetSunDirection().Y, 0)
	local more = 1 + (sun.Water / (sun.Shade + sun.Light * high) - 1) * math.min(high * sun.Full, 1)
	local share = more ^ (1 / 2.2)
	local base = LOOK.Color
	local color = Color3.new(base.R * share, base.G * share, base.B * share)
	for _, sheet in sheets do
		sheet.Part.Color = color
	end
end

local function step(dt: number)
	wait -= dt
	if wait <= 0 then
		wait = LOOK.SunSeconds
		tint()
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local inner = if Settings.Level() == "Low" then LOOK.InnerLow else LOOK.Inner
	local at = root.Position
	local center =
		Vector3.new(math.round(at.X / LOOK.Move) * LOOK.Move, HEIGHT, math.round(at.Z / LOOK.Move) * LOOK.Move)
	if center ~= shownAt or inner ~= shownInner then
		shownAt, shownInner = center, inner
		place(center, inner)
	end
end

function SeaController:Init()
	build()
end

function SeaController:Start()
	RunService.Heartbeat:Connect(step)
end

return SeaController
