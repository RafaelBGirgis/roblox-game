--!strict
-- WorldService: builds the central hub (spawn, Seed Stall, Sell Booth, Upgrade Bench, Rebirth Shrine,
-- leaderboard board and updraft pads) and opens the matching UI panel when a station prompt is used.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Build = require(script.Parent.Parent.Util.Build)
local Decor = require(script.Parent.Parent.Util.Decor)

local WorldService = {
	WorldFolder = nil :: Folder?,
	HubCenter = CFrame.new(0, GameConfig.WorldHeight, 0),
	HubSpawn = nil :: SpawnLocation?,
	LeaderboardSurface = nil :: SurfaceGui?,
	Stations = {} :: { [string]: BasePart },
	-- Island layout for this server, decided in Init from Players.MaxPlayers (see GameConfig).
	PlotCount = GameConfig.MinPlotsPerServer,
	RingRadius = GameConfig.IslandRingRadius,
	Priority = 10, -- builds the world other services attach to
}

local lanternLights: { PointLight } = {}

local STONE = Color3.fromRGB(232, 226, 214)
local TRIM = Color3.fromRGB(120, 200, 190)

local function buildStall(
	parent: Instance,
	name: string,
	position: Vector3,
	color: Color3,
	title: string,
	actionText: string,
	panel: string
)
	local hub = WorldService.HubCenter.Position
	local base = CFrame.lookAt(position, Vector3.new(hub.X, position.Y, hub.Z))
	local model = Instance.new("Model")
	model.Name = name

	local counter = Build.Part({
		Name = "Counter",
		Size = Vector3.new(9, 3.4, 3),
		CFrame = base * CFrame.new(0, 1.7, -1),
		Color = Color3.fromRGB(170, 120, 80),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	for _, x in { -4, 4 } do
		Build.Part({
			Name = "Post",
			Size = Vector3.new(0.6, 8, 0.6),
			CFrame = base * CFrame.new(x, 4, 1),
			Color = Color3.fromRGB(140, 95, 65),
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	-- Striped awning
	for i = 0, 5 do
		Build.Part({
			Name = "Awning",
			Size = Vector3.new(1.6, 0.4, 5),
			CFrame = base * CFrame.new(-4 + 0.8 + i * 1.6 - 0.8, 8.2, -0.5) * CFrame.Angles(math.rad(-12), 0, 0),
			Color = if i % 2 == 0 then color else Color3.new(1, 1, 1),
			CanCollide = false,
			Parent = model,
		})
	end
	Build.Billboard(counter, title, Vector3.new(0, 8.5, 0), UDim2.fromOffset(170, 38), color, 90)
	local prompt = Build.Prompt(counter, {
		ActionText = actionText,
		ObjectText = title,
		MaxActivationDistance = 12,
	})
	prompt.Triggered:Connect(function(player: Player)
		Remotes.FireClient("OpenPanel", player, panel)
	end)
	model.Parent = parent
	WorldService.Stations[name] = counter
end

local function buildShrine(parent: Instance, position: Vector3)
	local model = Instance.new("Model")
	model.Name = "RebirthShrine"
	local base = CFrame.new(position)
	Build.Disc("Plinth", base * CFrame.new(0, 0.75, 0), 8, 1.5, STONE, Enum.Material.Marble, model)
	Build.Disc("Step", base * CFrame.new(0, 1.75, 0), 5.5, 0.5, TRIM, Enum.Material.Marble, model)
	local crystal = Build.Part({
		Name = "Crystal",
		Size = Vector3.new(2.2, 5, 2.2),
		CFrame = base * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.rad(45), math.rad(8)),
		Color = Color3.fromRGB(255, 120, 200),
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		Parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = crystal.Color
	light.Range = 14
	light.Parent = crystal
	Build.Billboard(crystal, "Rebirth Shrine", Vector3.new(0, 5, 0), UDim2.fromOffset(170, 38), crystal.Color, 90)
	local prompt =
		Build.Prompt(crystal, { ActionText = "Rebirth", ObjectText = "Rebirth Shrine", MaxActivationDistance = 12 })
	prompt.Triggered:Connect(function(player: Player)
		Remotes.FireClient("OpenPanel", player, "Rebirth")
	end)
	model.Parent = parent
	WorldService.Stations.RebirthShrine = crystal
end

local function buildLeaderboard(parent: Instance, position: Vector3)
	local hub = WorldService.HubCenter.Position
	local base = CFrame.lookAt(position, Vector3.new(hub.X, position.Y, hub.Z + 30))
	local model = Instance.new("Model")
	model.Name = "Leaderboard"
	for _, x in { -6.5, 6.5 } do
		Build.Part({
			Name = "Leg",
			Size = Vector3.new(0.8, 6, 0.8),
			CFrame = base * CFrame.new(x, 3, 0),
			Color = Color3.fromRGB(140, 95, 65),
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	local board = Build.Part({
		Name = "Board",
		Size = Vector3.new(14, 11, 0.6),
		CFrame = base * CFrame.new(0, 10, 0),
		Color = Color3.fromRGB(45, 60, 80),
		Parent = model,
	})
	local surface = Instance.new("SurfaceGui")
	surface.Name = "LeaderboardGui"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = 0
	surface.Parent = board
	model.Parent = parent
	WorldService.LeaderboardSurface = surface
end

local function buildUpdraft(parent: Instance, cframe: CFrame)
	local pad = Build.Disc(
		"UpdraftPad",
		cframe * CFrame.new(0, 0.15, 0),
		4.6,
		0.3,
		Color3.fromRGB(120, 240, 255),
		Enum.Material.Neon,
		parent
	)
	pad.CanCollide = false
	pad.Transparency = 0.3
	-- Stone ring so the pad reads as a built fixture rather than a glowing blob.
	local ring = Build.Disc(
		"PadRing",
		cframe * CFrame.new(0, 0.08, 0),
		6,
		0.16,
		Color3.fromRGB(190, 184, 172),
		Enum.Material.Slate,
		parent
	)
	ring.CanCollide = false
	ring.CanQuery = false
	local attachment = Instance.new("Attachment")
	attachment.Parent = pad
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "Wind"
	wind.Rate = 12
	wind.Lifetime = NumberRange.new(1, 1.4)
	wind.Speed = NumberRange.new(18, 24)
	wind.EmissionDirection = Enum.NormalId.Right -- the pad's local +X is world up (rotated cylinder)
	wind.SpreadAngle = Vector2.new(10, 10)
	wind.Size = NumberSequence.new(0.5, 0)
	wind.Color = ColorSequence.new(Color3.fromRGB(200, 250, 255))
	wind.LightEmission = 0.6
	wind.Transparency = NumberSequence.new(0.2, 1)
	wind.Parent = attachment
	Build.Billboard(pad, "Updraft", Vector3.new(0, 3, 0), UDim2.fromOffset(96, 24), Color3.fromRGB(180, 245, 255), 28)
	CollectionService:AddTag(pad, "Updraft")
	return pad
end

function WorldService.BuildUpdraft(_self: any, parent: Instance, cframe: CFrame): BasePart
	return buildUpdraft(parent, cframe)
end

function WorldService.Init(_self: any)
	local count = math.clamp(Players.MaxPlayers, GameConfig.MinPlotsPerServer, GameConfig.MaxPlotsPerServer)
	WorldService.PlotCount = count
	-- Distance between neighbouring island centres must be at least two radii plus the gap.
	local needed = (GameConfig.IslandRadius * 2 + GameConfig.IslandGap) / (2 * math.sin(math.pi / count))
	WorldService.RingRadius = math.max(GameConfig.IslandRingRadius, needed)
	local existing = workspace:FindFirstChild("World")
	if existing then
		existing:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "World"
	WorldService.WorldFolder = world

	local hubModel = Instance.new("Model")
	hubModel.Name = "Hub"
	local top = WorldService.HubCenter
	local diameter = GameConfig.HubRadius * 2

	Build.Disc("Platform", top * CFrame.new(0, -2, 0), diameter, 4, STONE, Enum.Material.Marble, hubModel)
	Build.Disc("Rim", top * CFrame.new(0, -2.2, 0), diameter + 3, 3.6, TRIM, Enum.Material.SmoothPlastic, hubModel)
	Build.Disc(
		"Plaza",
		top * CFrame.new(0, 0.05, 0),
		18,
		0.1,
		Color3.fromRGB(210, 200, 185),
		Enum.Material.Cobblestone,
		hubModel
	)
	local rng = Random.new(42)
	Decor.RockyUnderside(top * CFrame.new(0, -1, 0), diameter, rng, hubModel)
	Decor.SkyBits(top, diameter, rng, hubModel)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = top * CFrame.new(0, 0.2, 2)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 235, 170)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Transparency = 1 -- the plaza circle already marks the spawn
	spawn.TopSurface = Enum.SurfaceType.Smooth
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = hubModel
	WorldService.HubSpawn = spawn

	local h = GameConfig.WorldHeight
	buildStall(
		hubModel,
		"SeedStall",
		Vector3.new(-15, h, 4),
		Color3.fromRGB(110, 200, 110),
		"Seed Stall",
		"Browse Seeds",
		"Shop"
	)
	buildStall(
		hubModel,
		"SellBooth",
		Vector3.new(15, h, 4),
		Color3.fromRGB(255, 190, 70),
		"Sell Booth",
		"Sell Sprouts",
		"Sell"
	)
	buildStall(
		hubModel,
		"UpgradeBench",
		Vector3.new(-12, h, 17),
		Color3.fromRGB(110, 170, 255),
		"Upgrades",
		"Upgrade Island",
		"Upgrades"
	)
	buildShrine(hubModel, Vector3.new(12, h, 17))
	buildLeaderboard(hubModel, Vector3.new(0, h, -15))

	-- Trees with little flower beds around the plaza
	for _, angle in { 70, 110, 250, 290 } do
		local r = math.rad(angle)
		local treeAt = top * CFrame.new(math.cos(r) * 26, 0, math.sin(r) * 26)
		Decor.Tree(treeAt, 7, rng, hubModel)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			Decor.Flower(
				treeAt * CFrame.new(math.cos(a) * 2.6, 0, math.sin(a) * 2.6),
				Color3.fromHSV(rng:NextNumber(), 0.45, 1),
				hubModel
			)
		end
	end

	-- Lanterns at the corners of the plaza; brighter at night.
	for _, angle in { 45, 135, 225, 315 } do
		local r = math.rad(angle)
		local at = top * CFrame.new(math.cos(r) * 11, 0, math.sin(r) * 11) * CFrame.Angles(0, -r, 0)
		table.insert(lanternLights, Decor.Lantern(at, hubModel))
	end

	-- One updraft pad pointing at each island
	for i = 1, WorldService.PlotCount do
		local angle = (i - 1) / WorldService.PlotCount * math.pi * 2
		local pos = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (GameConfig.HubRadius - 6)
		buildUpdraft(hubModel, top * CFrame.new(pos))
	end

	hubModel.Parent = world
	world.Parent = workspace
end

-- Lanterns glow brighter at night (WeatherService sets workspace.IsNight).
function WorldService.Start(_self: any)
	local function apply()
		local night = workspace:GetAttribute("IsNight") == true
		for _, light in lanternLights do
			light.Brightness = if night then 2.2 else 0.4
		end
	end
	workspace:GetAttributeChangedSignal("IsNight"):Connect(apply)
	apply()
end

return WorldService
