--!strict
-- PedestalService: placing Sprouts on pedestals, passive coin income, offline earnings, and the
-- take/return hooks StealService uses. Placed Sprouts live in ProfileData.Pedestals keyed by
-- tostring(pedestalIndex). A Sprout being carried by a thief stays in the owner's data (so a crash can
-- never lose it) but is hidden and earns nothing until it is returned or delivered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local SproutModel = require(Shared.SproutModel)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

type Plot = any

local PedestalService = {}

local DataService: any
local PlotService: any
local ShieldService: any
local MonetizationService: any
local StateService: any
local QuestService: any

local models: { [number]: { [number]: Model } } = {} -- plotIndex → pedestalIndex → model
local beingStolen: { [number]: { [number]: Player } } = {} -- plotIndex → pedestalIndex → thief

local function sproutName(record: Types.SproutRecord): string
	local seed = SeedConfig.ById[record.SeedId]
	local name = if seed then seed.DisplayName else record.SeedId
	if record.Mutation then
		return `{MutationConfig[record.Mutation].DisplayName} {name}`
	end
	return name
end

local function hasPass(player: Player, key: string): boolean
	return MonetizationService ~= nil and MonetizationService:HasPass(player, key)
end

local function isUnlocked(player: Player, data: Types.ProfileData, index: number): boolean
	return Economy.IsPedestalUnlocked(index, data.Upgrades, hasPass(player, "ExtraPedestals"))
end

local function isStolen(plot: Plot, index: number): boolean
	local byIndex = beingStolen[plot.Index]
	return byIndex ~= nil and byIndex[index] ~= nil
end

local function getLabel(column: BasePart): TextLabel
	local gui = column:FindFirstChild("SproutLabel") :: BillboardGui?
	if gui == nil then
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "SproutLabel"
		newGui.Size = UDim2.fromOffset(190, 52)
		newGui.StudsOffset = Vector3.new(0, 7, 0)
		newGui.MaxDistance = 60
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
		newGui.Parent = column
		gui = newGui
	end
	return (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
end

local function renderPedestal(plot: Plot, index: number)
	local column: BasePart = plot.Pedestals[index]
	local owner: Player? = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	local unlocked = owner ~= nil and data ~= nil and isUnlocked(owner, data, index)
	local record = if data and unlocked then data.Pedestals[tostring(index)] else nil
	local stolen = isStolen(plot, index)
	local shielded = ShieldService ~= nil and ShieldService:IsPlotShielded(plot)

	-- Locked pedestals are ghosted (every part of the plinth except the display ring).
	column.Transparency = if data == nil or unlocked then 0 else 0.6
	for _, trim in column:GetChildren() do
		if trim:IsA("BasePart") and trim.Name ~= "Glow" then
			trim.Transparency = column.Transparency
		end
	end

	models[plot.Index] = models[plot.Index] or {}
	local existing = models[plot.Index][index]
	local wanted = record ~= nil and not stolen
	local currentKey = existing and existing:GetAttribute("SproutId")
	if existing and (not wanted or currentKey ~= (record :: Types.SproutRecord).Id) then
		existing:Destroy()
		models[plot.Index][index] = nil
		existing = nil
	end
	if wanted and existing == nil then
		local sprout = record :: Types.SproutRecord
		local model = SproutModel.Build(sprout.SeedId, sprout.Mutation)
		model:SetAttribute("SproutId", sprout.Id)
		model:PivotTo(CFrame.new(column.Position) * plot.Center.Rotation * CFrame.new(0, column.Size.X / 2 + 0.4, 0))
		model:ScaleTo(0.8)
		model.Parent = column
		models[plot.Index][index] = model
	end

	local label = getLabel(column)
	if record and not stolen and owner then
		local seed = SeedConfig.ById[record.SeedId]
		local rarity = seed and RarityConfig[seed.Rarity]
		local income = Economy.SproutIncome(record) * PedestalService.Multiplier(nil, owner)
		label.Text = `{sproutName(record)}\n+{Format.Number(income)}/s`
		label.TextColor3 = if record.Mutation
			then MutationConfig[record.Mutation].Color
			elseif rarity then rarity.Color
			else Color3.new(1, 1, 1)
	elseif stolen then
		label.Text = "Being stolen!"
		label.TextColor3 = Color3.fromRGB(255, 110, 110)
	else
		label.Text = ""
		label.TextColor3 = Color3.fromRGB(200, 200, 200)
	end

	-- Display ring: the Sprout's rarity (or mutation) colour; brighter, lit and sparkling for the rare
	-- ones; red while the Sprout is being stolen; a faint invitation on an empty unlocked pedestal.
	local glow = column:FindFirstChild("Glow") :: BasePart?
	if glow then
		local light = glow:FindFirstChild("Light") :: PointLight?
		local sparkle = glow:FindFirstChild("Sparkle") :: ParticleEmitter?
		local color = Color3.fromRGB(240, 236, 228)
		local transparency = 1
		local brightness = 0
		local sparkling = false
		if stolen then
			color = Color3.fromRGB(255, 80, 80)
			transparency = 0.1
			brightness = 1.6
		elseif record then
			local seed = SeedConfig.ById[record.SeedId]
			local rarity = seed and RarityConfig[seed.Rarity]
			local order = if rarity then rarity.Order else 1
			color = if record.Mutation
				then MutationConfig[record.Mutation].Color
				elseif rarity then rarity.Color
				else color
			transparency = math.max(0.1, 0.55 - order * 0.08)
			if order >= RarityConfig.Epic.Order or record.Mutation ~= nil then
				brightness = 0.6 + order * 0.2
			end
			sparkling = order >= RarityConfig.Legendary.Order or record.Mutation ~= nil
		elseif unlocked then
			transparency = 0.88
		end
		glow.Color = color
		glow.Transparency = transparency
		if light then
			light.Color = color
			light.Brightness = brightness
			light.Enabled = brightness > 0
		end
		if sparkle then
			sparkle.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.4))
			sparkle.Enabled = sparkling
		end
	end

	local ownerPrompt = column:FindFirstChild("OwnerPrompt") :: ProximityPrompt
	ownerPrompt:SetAttribute("Active", unlocked and not stolen)
	ownerPrompt.ActionText = if record then "Pick Up" else "Place Sprout"
	local stealPrompt = column:FindFirstChild("StealPrompt") :: ProximityPrompt
	stealPrompt:SetAttribute("Active", record ~= nil and not stolen and not shielded)
	-- Thornvine Snares (SnareService sets the column's "Snared" attribute)
	local snarePrompt = column:FindFirstChild("SnarePrompt") :: ProximityPrompt?
	if snarePrompt then
		snarePrompt:SetAttribute("Active", unlocked and column:GetAttribute("Snared") ~= true)
	end
end

local function renderPlot(plot: Plot)
	for index = 1, #plot.Pedestals do
		renderPedestal(plot, index)
	end
end

local function takeFromInventory(data: Types.ProfileData, sproutId: string): Types.SproutRecord?
	for i, record in data.Inventory do
		if record.Id == sproutId then
			table.remove(data.Inventory, i)
			return record
		end
	end
	return nil
end

local function onOwnerPrompt(player: Player, plot: Plot, index: number)
	if plot.Owner ~= player or isStolen(plot, index) or not PlotService:IsNear(player, plot.Pedestals[index]) then
		return
	end
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or not isUnlocked(player, data, index) then
		return
	end
	local key = tostring(index)
	local record = data.Pedestals[key]
	if record then
		if #data.Inventory >= GameConfig.MaxInventory then
			Remotes.FireClient("Notify", player, "Your bag is full!", "Bad")
			return
		end
		data.Pedestals[key] = nil
		table.insert(data.Inventory, record)
		renderPedestal(plot, index)
		DataService:MarkDirty(player)
		Remotes.FireClient("Effect", player, "Pop", plot.Pedestals[index].Position)
	elseif #data.Inventory == 0 then
		Remotes.FireClient("Notify", player, "No Sprouts in your bag. Harvest some first!", "Bad")
	else
		Remotes.FireClient("OpenPicker", player, "Place", index)
	end
end

local function place(player: Player, index: number, sproutId: string)
	local plot = PlotService:GetPlot(player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if plot == nil or data == nil or isStolen(plot, index) then
		return
	end
	local column = plot.Pedestals[index]
	if column == nil or not PlotService:IsNear(player, column) or not isUnlocked(player, data, index) then
		return
	end
	if data.Pedestals[tostring(index)] ~= nil then
		return
	end
	local record = takeFromInventory(data, sproutId)
	if record == nil then
		return
	end
	data.Pedestals[tostring(index)] = record
	renderPedestal(plot, index)
	DataService:MarkDirty(player)
	if QuestService then
		QuestService:Add(player, "Place", 1)
	end
	Remotes.FireClient("Effect", player, "Pop", column.Position)
end

-- Public API ------------------------------------------------------------------------------------

-- The player's income multiplier from rebirths and passes.
-- Bot action (BotService): place a Sprout from the bag on a pedestal the bot is standing next to.
function PedestalService.Place(_self: any, player: Player, index: number, sproutId: string)
	place(player, index, sproutId)
end

-- Pedestal Porter (AutomationService): move the best Sprout from the bag onto a free pedestal, or swap
-- it for the weakest placed Sprout when it earns more. Returns true if something moved.
function PedestalService.AutoStock(_self: any, player: Player): boolean
	local plot = PlotService:GetPlot(player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if plot == nil or data == nil or #data.Inventory == 0 then
		return false
	end
	local bestSlot, bestIncome = 0, -1
	for i, record in data.Inventory do
		local income = Economy.SproutIncome(record)
		if income > bestIncome then
			bestSlot, bestIncome = i, income
		end
	end
	local weakestIndex: number? = nil
	local weakestIncome = math.huge
	for index = 1, UpgradeConfig.TotalPedestals do
		if isUnlocked(player, data, index) and not isStolen(plot, index) then
			local placed = data.Pedestals[tostring(index)]
			if placed == nil then
				data.Pedestals[tostring(index)] = table.remove(data.Inventory, bestSlot)
				renderPedestal(plot, index)
				DataService:MarkDirty(player)
				return true
			end
			local income = Economy.SproutIncome(placed)
			if income < weakestIncome then
				weakestIndex, weakestIncome = index, income
			end
		end
	end
	if weakestIndex and bestIncome > weakestIncome then
		local key = tostring(weakestIndex)
		local old = data.Pedestals[key]
		data.Pedestals[key] = table.remove(data.Inventory, bestSlot)
		table.insert(data.Inventory, old)
		renderPedestal(plot, weakestIndex)
		DataService:MarkDirty(player)
		return true
	end
	return false
end

-- Income of the weakest placed Sprout when every unlocked pedestal is filled; nil if one is free.
function PedestalService.WeakestIncome(_self: any, player: Player): number?
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return nil
	end
	local weakest = math.huge
	for index = 1, UpgradeConfig.TotalPedestals do
		if isUnlocked(player, data, index) then
			local placed = data.Pedestals[tostring(index)]
			if placed == nil then
				return nil
			end
			weakest = math.min(weakest, Economy.SproutIncome(placed))
		end
	end
	return if weakest == math.huge then nil else weakest
end

-- StealService: the carried Sprout changed hands (a Gust snatch).
function PedestalService.TransferSteal(_self: any, plot: Plot, index: number, thief: Player)
	local byIndex = beingStolen[plot.Index]
	if byIndex and byIndex[index] ~= nil then
		byIndex[index] = thief
	end
end

function PedestalService.IsBeingStolen(_self: any, plot: Plot, index: number): boolean
	return isStolen(plot, index)
end

function PedestalService.IsUnlocked(_self: any, player: Player, index: number): boolean
	local data: Types.ProfileData? = DataService:GetData(player)
	return data ~= nil and isUnlocked(player, data, index)
end

function PedestalService.Multiplier(_self: any, player: Player): number
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return 1
	end
	local multiplier = Economy.RebirthMultiplier(data.Rebirths)
	if hasPass(player, "IncomeBoost") then
		multiplier *= MonetizationConfig.IncomeBoostMultiplier
	end
	return multiplier
end

-- Coins per second the player's pedestals currently earn.
function PedestalService.IncomePerSecond(self: any, player: Player): number
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	if data == nil then
		return 0
	end
	local total = 0
	for key, record in data.Pedestals do
		local index = tonumber(key)
		if index and isUnlocked(player, data, index) and not (plot and isStolen(plot, index)) then
			total += Economy.SproutIncome(record)
		end
	end
	return total * PedestalService.Multiplier(self, player)
end

function PedestalService.RefreshPlayer(_self: any, player: Player)
	local plot = PlotService:GetPlot(player)
	if plot then
		renderPlot(plot)
	end
end

function PedestalService.RefreshPlot(_self: any, plot: Plot)
	renderPlot(plot)
end

-- StealService: start carrying the Sprout on plot's pedestal. Returns the record or nil.
function PedestalService.BeginSteal(_self: any, plot: Plot, index: number, thief: Player): Types.SproutRecord?
	local owner = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	if owner == nil or data == nil or isStolen(plot, index) or not isUnlocked(owner, data, index) then
		return nil
	end
	local record = data.Pedestals[tostring(index)]
	if record == nil then
		return nil
	end
	beingStolen[plot.Index] = beingStolen[plot.Index] or {}
	beingStolen[plot.Index][index] = thief
	renderPedestal(plot, index)
	return record
end

-- StealService: the steal ended. delivered = true removes the Sprout from the owner and returns it.
function PedestalService.EndSteal(_self: any, plot: Plot, index: number, delivered: boolean): Types.SproutRecord?
	local byIndex = beingStolen[plot.Index]
	if byIndex then
		byIndex[index] = nil
	end
	local owner = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	local record: Types.SproutRecord? = nil
	if delivered and owner and data then
		local key = tostring(index)
		record = data.Pedestals[key]
		data.Pedestals[key] = nil
		DataService:MarkDirty(owner)
	end
	renderPedestal(plot, index)
	return record
end

-- Lifecycle -------------------------------------------------------------------------------------

function PedestalService.Init(self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	ShieldService = services.ShieldService
	MonetizationService = services.MonetizationService
	StateService = services.StateService
	QuestService = services.QuestService

	PlotService.PlotAssigned:Connect(function(_player: Player, plot: Plot)
		renderPlot(plot)
	end)
	PlotService.PlotReleased:Connect(function(_player: Player, plot: Plot)
		beingStolen[plot.Index] = nil
		renderPlot(plot)
	end)

	-- Offline earnings: income at the moment of joining × time away (capped).
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		local lastOnline = data.LastOnline
		if lastOnline <= 0 then
			return
		end
		if MonetizationService then
			MonetizationService:WaitForPasses(player)
		end
		local away = math.min(os.time() - lastOnline, GameConfig.OfflineCapSeconds)
		if away < GameConfig.OfflineMinSeconds then
			return
		end
		local earned = math.floor(PedestalService.IncomePerSecond(self, player) * away)
		if earned > 0 then
			DataService:AddCoins(player, earned)
			Remotes.FireClient(
				"Notify",
				player,
				`Welcome back! Your Sprouts earned {Format.Number(earned)} coins while you were away.`,
				"Good"
			)
			Remotes.FireClient("Effect", player, "Coins")
		end
	end)

	if StateService then
		StateService:AddProvider(function(player: Player, state: { [string]: any })
			state.Multiplier = PedestalService.Multiplier(self, player)
			state.IncomePerSecond = PedestalService.IncomePerSecond(self, player)
		end)
	end
end

function PedestalService.Start(self: any)
	for _, plot in PlotService:GetPlots() do
		for index, column in plot.Pedestals do
			local ownerPrompt = column:FindFirstChild("OwnerPrompt") :: ProximityPrompt
			ownerPrompt.Triggered:Connect(function(player: Player)
				onOwnerPrompt(player, plot, index)
			end)
		end
		renderPlot(plot)
	end

	Remotes.OnServerEvent("PlaceSprout", function(player: Player, index: unknown, sproutId: unknown)
		if not Validate.Integer(index, 1, UpgradeConfig.TotalPedestals) or not Validate.String(sproutId, 64) then
			return
		end
		place(player, index :: number, sproutId :: string)
	end)

	-- Income tick
	while true do
		task.wait(GameConfig.IncomeTickSeconds)
		for player in DataService:LoadedPlayers() do
			local income = PedestalService.IncomePerSecond(self, player)
			player:SetAttribute("IncomePerSecond", income)
			if income > 0 then
				DataService:AddCoins(player, income * GameConfig.IncomeTickSeconds)
			end
		end
	end
end

return PedestalService
