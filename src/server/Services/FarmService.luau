--!strict
-- FarmService: planting seeds on soil tiles, growth (a Sprout model that scales up while it grows),
-- harvesting into the inventory, and weather mutations on growing plants.
-- Plant records live in ProfileData.Soil keyed by tostring(tileIndex); times use os.time().
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local SproutModel = require(Shared.SproutModel)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)
local PerkConfig = require(Shared.Config.PerkConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)

type Plot = any

type Visual = {
	Model: Model?,
	SeedId: string?,
	Mutation: string?,
	Scale: number,
}

local FarmService = {}

local DataService: any
local PlotService: any
local FunnelService: any
local IndexService: any
local QuestService: any
local ShieldService: any
local AchievementService: any
local visuals: { [number]: { [number]: Visual } } = {} -- plotIndex → tileIndex → visual

local MIN_SCALE = 0.3
local LOCKED_COLOR = Color3.fromRGB(80, 80, 85)
local SOIL_COLOR = Color3.fromRGB(110, 75, 50)

local function now(): number
	return os.time()
end

local function seedName(seedId: string): string
	local seed = SeedConfig.ById[seedId]
	return if seed then seed.DisplayName else seedId
end

local function displayName(seedId: string, mutation: string?): string
	if mutation then
		return `{MutationConfig[mutation].DisplayName} {seedName(seedId)}`
	end
	return seedName(seedId)
end

local function progressOf(record: Types.PlantRecord, t: number): number
	local total = record.ReadyAt - record.PlantedAt
	if total <= 0 then
		return 1
	end
	return math.clamp((t - record.PlantedAt) / total, 0, 1)
end

local function getLabel(tile: BasePart): TextLabel
	local gui = tile:FindFirstChild("PlantLabel") :: BillboardGui?
	if gui == nil then
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "PlantLabel"
		newGui.Size = UDim2.fromOffset(170, 26)
		newGui.StudsOffset = Vector3.new(0, 6, 0)
		newGui.MaxDistance = 32
		newGui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Parent = newGui
		newGui.Parent = tile
		gui = newGui
	end
	return (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
end

local function setPrompt(tile: BasePart, active: boolean, actionText: string)
	local prompt = tile:FindFirstChild("SoilPrompt") :: ProximityPrompt?
	if prompt then
		prompt:SetAttribute("Active", active)
		prompt.ActionText = actionText
	end
end

local function clearVisual(plotIndex: number, tileIndex: number)
	local byTile = visuals[plotIndex]
	local visual = byTile and byTile[tileIndex]
	if visual and visual.Model then
		visual.Model:Destroy()
	end
	if byTile then
		byTile[tileIndex] = nil
	end
end

-- Brings one tile's model, label and prompt in line with the owner's data.
local function renderTile(plot: Plot, tileIndex: number, data: Types.ProfileData?)
	local tile: BasePart = plot.SoilTiles[tileIndex]
	local label = getLabel(tile)
	local unlocked = data ~= nil and tileIndex <= Economy.UnlockedSoil(data.Upgrades, data.Perks)
	local record = if data and unlocked then data.Soil[tostring(tileIndex)] else nil

	tile.Color = if data == nil or unlocked then SOIL_COLOR else LOCKED_COLOR
	tile.Transparency = if data == nil or unlocked then 0 else 0.5

	if record == nil then
		clearVisual(plot.Index, tileIndex)
		label.Text = ""
		label.TextColor3 = Color3.fromRGB(200, 200, 200)
		setPrompt(tile, unlocked, "Plant")
		return
	end

	local t = now()
	local progress = progressOf(record, t)
	local scale = math.floor((MIN_SCALE + (1 - MIN_SCALE) * progress) * 20 + 0.5) / 20

	visuals[plot.Index] = visuals[plot.Index] or {}
	local visual: Visual? = visuals[plot.Index][tileIndex]
	if visual == nil or visual.SeedId ~= record.SeedId or visual.Mutation ~= record.Mutation or visual.Model == nil then
		clearVisual(plot.Index, tileIndex)
		local model = SproutModel.Build(record.SeedId, record.Mutation)
		model:PivotTo(tile.CFrame * CFrame.new(0, tile.Size.Y / 2, 0))
		model:ScaleTo(scale)
		model.Parent = tile
		local grown: Visual = { Model = model, SeedId = record.SeedId, Mutation = record.Mutation, Scale = scale }
		visuals[plot.Index][tileIndex] = grown
	elseif visual.Scale ~= scale and visual.Model then
		(visual.Model :: Model):ScaleTo(scale)
		visual.Scale = scale
	end

	if progress >= 1 then
		label.Text = `{displayName(record.SeedId, record.Mutation)} - Ready!`
		label.TextColor3 = Color3.fromRGB(140, 255, 140)
		setPrompt(tile, true, "Harvest")
	else
		label.Text = `{displayName(record.SeedId, record.Mutation)} {Format.Time(record.ReadyAt - t)}`
		label.TextColor3 = if record.Mutation then MutationConfig[record.Mutation].Color else Color3.new(1, 1, 1)
		setPrompt(tile, true, "Check")
	end
end

local function renderPlot(plot: Plot)
	local data = if plot.Owner then DataService:GetData(plot.Owner) else nil
	for tileIndex = 1, #plot.SoilTiles do
		renderTile(plot, tileIndex, data)
	end
end

local function ownedSeedTypes(data: Types.ProfileData): { string }
	local owned = {}
	for _, seedId in SeedConfig.Order do
		if (data.Seeds[seedId] or 0) > 0 then
			table.insert(owned, seedId)
		end
	end
	return owned
end

local function plant(player: Player, tileIndex: number, seedId: string, bySprite: boolean?)
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	if data == nil or plot == nil then
		return
	end
	local tile = plot.SoilTiles[tileIndex]
	if tile == nil or (not bySprite and not PlotService:IsNear(player, tile)) then
		return
	end
	if tileIndex > Economy.UnlockedSoil(data.Upgrades, data.Perks) or data.Soil[tostring(tileIndex)] ~= nil then
		return
	end
	local count = data.Seeds[seedId] or 0
	if count <= 0 then
		Remotes.FireClient("Notify", player, "You don't have that seed.", "Bad")
		return
	end
	data.Seeds[seedId] = if count > 1 then count - 1 else nil
	local t = now()
	local growSeconds = Economy.GrowSeconds(seedId, data.Upgrades.Growth)
	if not data.TutorialDone and next(data.Index) == nil then
		growSeconds = math.min(growSeconds, GameConfig.FirstGrowSeconds)
	end
	data.Soil[tostring(tileIndex)] = {
		SeedId = seedId,
		PlantedAt = t,
		ReadyAt = t + growSeconds,
	}
	renderTile(plot, tileIndex, data)
	DataService:MarkDirty(player)
	if not bySprite then
		Remotes.FireClient("Effect", player, "Pop", tile.Position)
	end
	if FunnelService then
		FunnelService:Step(player, "FirstPlant")
	end
	if QuestService then
		QuestService:Add(player, "Plant", 1)
	end
end

-- Returns the harvested plant record, or nil. bySprite = done by the Orchard Sprite (quieter).
local function harvest(
	player: Player,
	plot: Plot,
	tileIndex: number,
	data: Types.ProfileData,
	bySprite: boolean?
): Types.PlantRecord?
	local key = tostring(tileIndex)
	local record = data.Soil[key]
	if record == nil then
		return nil
	end
	if #data.Inventory >= GameConfig.MaxInventory then
		if not bySprite then
			Remotes.FireClient("Notify", player, "Your bag is full! Sell or place some Sprouts first.", "Bad")
		end
		return nil
	end
	data.Soil[key] = nil
	table.insert(data.Inventory, {
		Id = HttpService:GenerateGUID(false),
		SeedId = record.SeedId,
		Mutation = record.Mutation,
	})
	renderTile(plot, tileIndex, data)
	DataService:MarkDirty(player)
	local announced = IndexService ~= nil and IndexService:Discover(player, record.SeedId, record.Mutation)
	if not bySprite then
		if not announced then -- the Index message already names it
			Remotes.FireClient("Notify", player, `Harvested {displayName(record.SeedId, record.Mutation)}!`, "Good")
		end
		local position = plot.SoilTiles[tileIndex].Position
		Remotes.FireClient("Effect", player, "Pop", position)
		Remotes.FireClient("Effect", player, "Harvest", position, record.SeedId, record.Mutation)
	end
	if ShieldService then
		ShieldService:AddCharge(
			player,
			GameConfig.ShieldChargePerHarvest * (1 + PerkConfig.Value(data.Perks, "BloomBattery"))
		)
	end
	if AchievementService then
		AchievementService:Track(player, "Harvests", 1)
		if record.Mutation then
			AchievementService:Track(player, "Mutations", 1)
		end
	end
	if QuestService then
		QuestService:Add(player, "Harvest", 1)
		if record.Mutation then
			QuestService:Add(player, "Mutation", 1)
		end
	end
	if FunnelService then
		FunnelService:Step(player, "FirstHarvest")
	end
	return record
end

-- Orchard Sprite ---------------------------------------------------------------------------------

local SPRITE_HOME = CFrame.new(0, 7, 17) -- island-local: hovering above the soil

local function spritePart(plot: Plot, wanted: boolean): BasePart?
	local existing = plot.Model:FindFirstChild("OrchardSprite") :: BasePart?
	if not wanted then
		if existing then
			existing:Destroy()
		end
		return nil
	end
	if existing then
		return existing
	end
	local sprite = Instance.new("Part")
	sprite.Name = "OrchardSprite"
	sprite.Shape = Enum.PartType.Ball
	sprite.Size = Vector3.one * 1.6
	sprite.Color = Color3.fromRGB(170, 255, 170)
	sprite.Material = Enum.Material.Neon
	sprite.Anchored = true
	sprite.CanCollide = false
	sprite.CanQuery = false
	sprite.CanTouch = false
	sprite.CastShadow = false
	sprite.CFrame = plot.Center * SPRITE_HOME
	local light = Instance.new("PointLight")
	light.Color = sprite.Color
	light.Range = 10
	light.Parent = sprite
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = sprite.Color
	sparkles.Parent = sprite
	for _, side in { -1, 1 } do
		local wing = Instance.new("Part")
		wing.Name = "Wing"
		wing.Size = Vector3.new(1.4, 0.1, 0.8)
		wing.Color = Color3.fromRGB(230, 255, 240)
		wing.Material = Enum.Material.Glass
		wing.Transparency = 0.4
		wing.Anchored = true
		wing.CanCollide = false
		wing.CanQuery = false
		wing.CanTouch = false
		wing.CFrame = sprite.CFrame * CFrame.new(side * 1.1, 0.3, 0) * CFrame.Angles(0, 0, math.rad(side * 20))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = sprite
		weld.Part1 = wing
		weld.Parent = wing
		wing.Anchored = false
		wing.Massless = true
		wing.Parent = sprite
	end
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(140, 26)
	label.StudsOffset = Vector3.new(0, 2, 0)
	label.MaxDistance = 60
	label.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = sprite.Color
	text.TextStrokeTransparency = 0.3
	text.Text = "Orchard Sprite"
	text.Parent = label
	label.Parent = sprite
	sprite.Parent = plot.Model
	return sprite
end

local function flySprite(sprite: BasePart, target: CFrame)
	TweenService:Create(sprite, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { CFrame = target }):Play()
end

-- One sprite action per owned island: harvest the ripest plant and replant the same seed if possible.
local function spriteTick()
	local t = now()
	for _, plot in PlotService:GetPlots() do
		local owner: Player? = plot.Owner
		local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
		local hasSprite = data ~= nil and (data.Upgrades.Sprite or 0) >= 1
		local sprite = spritePart(plot, hasSprite and owner ~= nil)
		if sprite and owner and data then
			local ripeIndex: number? = nil
			for key, record in data.Soil do
				local index = tonumber(key)
				if
					index
					and index <= Economy.UnlockedSoil(data.Upgrades, data.Perks)
					and progressOf(record, t) >= 1
				then
					ripeIndex = index
					break
				end
			end
			if ripeIndex then
				local tile = plot.SoilTiles[ripeIndex]
				flySprite(sprite, CFrame.new(tile.Position + Vector3.new(0, 4, 0)))
				local harvested = harvest(owner, plot, ripeIndex, data, true)
				if harvested then
					local seedId = harvested.SeedId
					-- Seed Courier: out of that seed? Buy one (cheap tiers only, with a fee).
					if (data.Seeds[seedId] or 0) <= 0 and (data.Upgrades.Courier or 0) >= 1 then
						local seed = SeedConfig.ById[seedId]
						local limit = RarityConfig[UpgradeConfig.CourierMaxRarity]
						local rarity = seed and RarityConfig[seed.Rarity]
						if
							seed
							and rarity
							and limit
							and rarity.Order <= limit.Order
							and Economy.SeedInSeason(seedId, os.time())
							and DataService:SpendCoins(
								owner,
								math.ceil(seed.Price * UpgradeConfig.CourierPriceMultiplier)
							)
						then
							data.Seeds[seedId] = 1
						end
					end
					if (data.Seeds[seedId] or 0) > 0 then
						plant(owner, ripeIndex, seedId, true)
					end
				end
			else
				flySprite(sprite, plot.Center * SPRITE_HOME * CFrame.new(0, math.sin(t) * 0.6, 0))
			end
		end
	end
end

local function onSoilPrompt(player: Player, plot: Plot, tileIndex: number)
	if plot.Owner ~= player or not PlotService:IsNear(player, plot.SoilTiles[tileIndex]) then
		return
	end
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or tileIndex > Economy.UnlockedSoil(data.Upgrades, data.Perks) then
		return
	end
	local record = data.Soil[tostring(tileIndex)]
	if record == nil then
		local owned = ownedSeedTypes(data)
		if #owned == 0 then
			Remotes.FireClient("Notify", player, "No seeds! Buy some at the Seed Stall in the hub.", "Bad")
		elseif #owned == 1 then
			plant(player, tileIndex, owned[1])
		else
			Remotes.FireClient("OpenPicker", player, "Plant", tileIndex)
		end
	elseif progressOf(record, now()) >= 1 then
		harvest(player, plot, tileIndex, data)
	else
		Remotes.FireClient(
			"Notify",
			player,
			`{displayName(record.SeedId, record.Mutation)} is still growing ({Format.Time(record.ReadyAt - now())} left).`,
			"Info"
		)
	end
end

-- Public API ------------------------------------------------------------------------------------

-- Bot actions (BotService): the same plant / harvest a player does at a tile they are standing next to.
function FarmService.Plant(_self: any, player: Player, tileIndex: number, seedId: string)
	plant(player, tileIndex, seedId, false)
end

function FarmService.Harvest(_self: any, player: Player, tileIndex: number): boolean
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	if data == nil or plot == nil then
		return false
	end
	local record = data.Soil[tostring(tileIndex)]
	if record == nil or progressOf(record, now()) < 1 then
		return false
	end
	return harvest(player, plot, tileIndex, data, false) ~= nil
end

function FarmService.RefreshPlayer(_self: any, player: Player)
	local plot = PlotService:GetPlot(player)
	if plot then
		renderPlot(plot)
	end
end

-- Every growing, un-mutated plant on every owned island rolls `chance` for `mutationId`.
function FarmService.RollMutations(_self: any, mutationId: string, chance: number)
	local t = now()
	local festival = if workspace:GetAttribute("Festival") then WeatherConfig.FestivalMutationMultiplier else 1
	local seasonEvent = SeasonConfig.ById[workspace:GetAttribute("SeasonEvent") :: any]
	if seasonEvent and seasonEvent.BoostMutation == mutationId then
		festival *= seasonEvent.BoostMultiplier
	end
	for _, plot in PlotService:GetPlots() do
		local owner = plot.Owner
		local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
		if owner and data then
			local changed = false
			for key, record in data.Soil do
				if
					record.Mutation == nil
					and progressOf(record, t) < 1
					and math.random() < chance * festival * (1 + PerkConfig.Value(data.Perks, "LuckySky"))
				then
					record.Mutation = mutationId
					changed = true
					local tileIndex = tonumber(key)
					if tileIndex then
						renderTile(plot, tileIndex, data)
					end
					Remotes.FireClient(
						"Notify",
						owner,
						`Your {seedName(record.SeedId)} turned {MutationConfig[mutationId].DisplayName}! (x{MutationConfig[mutationId].Multiplier})`,
						"Good"
					)
					Remotes.FireClient("Effect", owner, "LevelUp")
				end
			end
			if changed then
				DataService:MarkDirty(owner)
			end
		end
	end
end

-- Lifecycle -------------------------------------------------------------------------------------

function FarmService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FunnelService = services.FunnelService
	IndexService = services.IndexService
	QuestService = services.QuestService
	ShieldService = services.ShieldService
	AchievementService = services.AchievementService

	PlotService.PlotAssigned:Connect(function(_player: Player, plot: Plot)
		renderPlot(plot)
	end)
	PlotService.PlotReleased:Connect(function(_player: Player, plot: Plot)
		spritePart(plot, false)
		for tileIndex = 1, #plot.SoilTiles do
			clearVisual(plot.Index, tileIndex)
		end
		renderPlot(plot)
	end)
end

function FarmService.Start(_self: any)
	for _, plot in PlotService:GetPlots() do
		for tileIndex, tile in plot.SoilTiles do
			local prompt = tile:FindFirstChild("SoilPrompt") :: ProximityPrompt
			prompt.Triggered:Connect(function(player: Player)
				onSoilPrompt(player, plot, tileIndex)
			end)
		end
		renderPlot(plot)
	end

	Remotes.OnServerEvent("PlantSeed", function(player: Player, tileIndex: unknown, seedId: unknown)
		if not Validate.Integer(tileIndex, 1, UpgradeConfig.TotalSoil) or not Validate.Key(seedId, SeedConfig.ById) then
			return
		end
		plant(player, tileIndex :: number, seedId :: string)
	end)

	task.spawn(function()
		while true do
			task.wait(UpgradeConfig.SpriteIntervalSeconds)
			spriteTick()
		end
	end)

	-- Growth visuals
	while true do
		task.wait(0.5)
		for _, plot in PlotService:GetPlots() do
			local owner = plot.Owner
			local data = if owner then DataService:GetData(owner) else nil
			if data then
				for key in data.Soil do
					local tileIndex = tonumber(key)
					if tileIndex and plot.SoilTiles[tileIndex] then
						renderTile(plot, tileIndex, data)
					end
				end
			end
		end
	end
end

return FarmService
