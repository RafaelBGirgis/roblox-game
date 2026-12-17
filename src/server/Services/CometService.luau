--!strict
-- CometService: "Comet Showers". Every CometIntervalMin..Max seconds a comet falls onto a random island or
-- the hub. Everyone is warned; the first player to hold the Grab prompt wins a random seed (weighted by
-- CometRarityWeights, in-season seeds only). Unclaimed comets fizzle after CometLifetimeSeconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Build = require(script.Parent.Parent.Util.Build)

local CometService = {}

local DataService: any
local PlotService: any
local WorldService: any
local AchievementService: any

local active: Model? = nil

local COMET_COLOR = Color3.fromRGB(140, 220, 255)

local function rollSeed(): string?
	local total = 0
	for _, weight in GameConfig.CometRarityWeights do
		total += weight
	end
	local roll = math.random() * total
	local rarity = "Rare"
	for name, weight in GameConfig.CometRarityWeights do
		roll -= weight
		if roll <= 0 then
			rarity = name
			break
		end
	end
	local options: { string } = {}
	for _, seedId in SeedConfig.Order do
		local seed = SeedConfig.ById[seedId]
		if seed.Rarity == rarity and Economy.SeedInSeason(seedId, os.time()) then
			table.insert(options, seedId)
		end
	end
	return if #options > 0 then options[math.random(1, #options)] else nil
end

-- A random walkable spot: on a random island (any, owned or free) or the hub. Returns position + label.
local function pickLanding(): (Vector3, string)
	local plots = PlotService:GetPlots()
	local choice = math.random(0, #plots)
	if choice == 0 then
		local hub = WorldService.HubCenter.Position
		local angle = math.random() * math.pi * 2
		return hub + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (GameConfig.HubRadius - 10), "the hub"
	end
	local plot = plots[choice]
	local angle = math.random() * math.pi * 2
	local radius = math.random(6, GameConfig.IslandRadius - 8)
	local position = (plot.Center * CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)).Position
	local label = if plot.Owner then `{plot.Owner.DisplayName}'s island` else "an empty island"
	return position, label
end

local function clear()
	if active then
		active:Destroy()
		active = nil
	end
end

local function grant(player: Player, comet: Model)
	if active ~= comet then
		return
	end
	local data: Types.ProfileData? = DataService:GetData(player)
	local root = PlotService:CharacterRoot(player)
	local core = comet:FindFirstChild("Core") :: BasePart?
	if
		data == nil
		or root == nil
		or core == nil
		or (root.Position - core.Position).Magnitude > GameConfig.CometGrabRadius
	then
		return
	end
	local seedId = rollSeed()
	if seedId == nil then
		return
	end
	clear()
	data.Seeds[seedId] = (data.Seeds[seedId] or 0) + 1
	DataService:MarkDirty(player)
	local seed = SeedConfig.ById[seedId]
	Remotes.FireAllClients(
		"Notify",
		`{player.DisplayName} grabbed the comet: a {seed.Rarity} {seed.DisplayName} seed!`,
		"Good"
	)
	Remotes.FireClient("Effect", player, "LevelUp")
	if AchievementService then
		AchievementService:Track(player, "Comets", 1)
	end
end

local function spawnComet()
	clear()
	local landing, label = pickLanding()
	local model = Instance.new("Model")
	model.Name = "Comet"
	active = model

	local core = Build.Part({
		Name = "Core",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 4,
		CFrame = CFrame.new(landing + Vector3.new(120, 260, 60)),
		Color = COMET_COLOR,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = COMET_COLOR
	light.Range = 24
	light.Brightness = 3
	light.Parent = core
	local fire = Instance.new("Fire")
	fire.Color = COMET_COLOR
	fire.SecondaryColor = Color3.fromRGB(255, 255, 255)
	fire.Size = 8
	fire.Heat = 12
	fire.Parent = core

	-- Marker visible across the map.
	local marker = Instance.new("BillboardGui")
	marker.Name = "Marker"
	marker.Size = UDim2.fromOffset(160, 40)
	marker.StudsOffset = Vector3.new(0, 8, 0)
	-- AlwaysOnTop billboards didn't render in Studio captures; a normal billboard is reliably drawn.
	marker.AlwaysOnTop = false
	marker.MaxDistance = 1000
	marker.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = COMET_COLOR
	text.TextStrokeTransparency = 0.2
	text.Text = "COMET!"
	text.Parent = marker
	marker.Parent = core

	model.Parent = WorldService.WorldFolder
	Remotes.FireAllClients("Notify", `A comet is falling toward {label}! First to grab it wins a seed!`, "Good")
	for _, player in Players:GetPlayers() do
		Remotes.FireClient("Effect", player, "Whoosh")
	end

	local fall = TweenService:Create(
		core,
		TweenInfo.new(GameConfig.CometFallSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = CFrame.new(landing + Vector3.new(0, 1.2, 0)) }
	)
	fall:Play()
	fall.Completed:Wait()
	if active ~= model then
		return
	end

	-- Crater ring + grab prompt
	Build.Disc(
		"Crater",
		CFrame.new(landing + Vector3.new(0, 0.1, 0)),
		9,
		0.2,
		Color3.fromRGB(70, 60, 80),
		Enum.Material.Basalt,
		model
	)
	fire.Size = 4
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = COMET_COLOR
	sparkles.Parent = core
	local prompt = Build.Prompt(core, {
		Name = "GrabPrompt",
		ActionText = "Grab Comet",
		ObjectText = "Comet",
		HoldDuration = GameConfig.CometGrabHoldSeconds,
		MaxActivationDistance = 10,
	})
	prompt.Triggered:Connect(function(player: Player)
		grant(player, model)
	end)

	task.delay(GameConfig.CometLifetimeSeconds, function()
		if active == model then
			clear()
			Remotes.FireAllClients("Notify", "The comet fizzled out.", "Info")
		end
	end)
end

-- Starts a comet now (handy from tests).
function CometService.Spawn(_self: any)
	task.spawn(spawnComet)
end

function CometService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	WorldService = services.WorldService
	AchievementService = services.AchievementService
end

function CometService.Start(_self: any)
	while true do
		task.wait(math.random(GameConfig.CometIntervalMin, GameConfig.CometIntervalMax))
		-- Never replace a comet that is still waiting to be grabbed.
		if #Players:GetPlayers() > 0 and active == nil then
			spawnComet()
		end
	end
end

return CometService
