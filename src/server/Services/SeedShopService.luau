--!strict
-- SeedShopService: the Seed Stall. The Sky Merchant's airship docks above the stall every
-- RestockSeconds with new stock for the whole server; each
-- player may buy up to an item's Stock from each restock. Purchases go through the BuySeed remote and
-- only work while standing near the stall.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)
local Decor = require(script.Parent.Parent.Util.Decor)

local SeedShopService = {}

local DataService: any
local WorldService: any
local FunnelService: any
local AchievementService: any

local stock: Types.ShopStock = { RestockId = 0, NextRestockAt = 0, Items = {} }
local bought: { [number]: { [string]: number } } = {} -- UserId → seedId → bought this restock (survives rejoins)

-- The Sky Merchant's airship flies in, docks above the Seed Stall, then leaves.
local function flyMerchant()
	local stall: BasePart? = WorldService.Stations.SeedStall
	if stall == nil then
		return
	end
	local dock = CFrame.new(stall.Position + Vector3.new(0, 26, -6)) * CFrame.Angles(0, math.rad(90), 0)
	local arrive = dock * CFrame.new(-420, 70, 0)
	local leave = dock * CFrame.new(460, 60, 0)
	local ship = Decor.Airship(WorldService.WorldFolder)
	local driver = Instance.new("CFrameValue")
	driver.Value = arrive
	ship:PivotTo(arrive)
	driver.Changed:Connect(function(value: CFrame)
		ship:PivotTo(value)
	end)
	local inbound =
		TweenService:Create(driver, TweenInfo.new(7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = dock })
	inbound:Play()
	inbound.Completed:Wait()
	-- Gentle bob while docked
	local docked = os.clock()
	while os.clock() - docked < GameConfig.MerchantDockSeconds and ship.Parent do
		driver.Value = dock * CFrame.new(0, math.sin((os.clock() - docked) * 1.2) * 0.8, 0)
		task.wait(0.1)
	end
	local outbound =
		TweenService:Create(driver, TweenInfo.new(8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = leave })
	outbound:Play()
	outbound.Completed:Wait()
	ship:Destroy()
	driver:Destroy()
end

-- The Merchant's Special: one in-season Legendary or Mythic seed per visit.
local function rollSpecial(now: number): string?
	local total = 0
	for _, weight in GameConfig.MerchantSpecialWeights do
		total += weight
	end
	local roll = math.random() * total
	local rarityName = "Legendary"
	for name, weight in GameConfig.MerchantSpecialWeights do
		roll -= weight
		if roll <= 0 then
			rarityName = name
			break
		end
	end
	local options: { string } = {}
	for _, seedId in SeedConfig.Order do
		local seed = SeedConfig.ById[seedId]
		if seed.Rarity == rarityName and Economy.SeedInSeason(seedId, now) then
			table.insert(options, seedId)
		end
	end
	return if #options > 0 then options[math.random(1, #options)] else nil
end

local function rollStock()
	local items: { Types.ShopItem } = {}
	local rare: string? = nil
	local now = os.time()
	local specialId = rollSpecial(now)
	for _, seedId in SeedConfig.Order do
		local seed = SeedConfig.ById[seedId]
		local rarity = RarityConfig[seed.Rarity]
		local seasonal = seed.Season ~= nil
		if seasonal and not Economy.SeedInSeason(seedId, now) then
			continue
		end
		-- The cheapest seed is always available so nobody gets stuck; in-season limited seeds always are too.
		if seedId == specialId then
			table.insert(items, { SeedId = seedId, Stock = 1, Special = true })
		elseif seedId == SeedConfig.Order[1] or seasonal or math.random() < rarity.StockChance then
			table.insert(items, { SeedId = seedId, Stock = math.random(rarity.StockMin, rarity.StockMax) })
			if rarity.Order >= RarityConfig.Legendary.Order then
				rare = seed.DisplayName
			end
		end
	end
	stock = {
		RestockId = stock.RestockId + 1,
		NextRestockAt = workspace:GetServerTimeNow() + GameConfig.RestockSeconds,
		Items = items,
	}
	table.clear(bought)
	Remotes.FireAllClients("ShopStock", stock)
	task.spawn(flyMerchant)
	if stock.RestockId > 1 then
		local special = specialId and SeedConfig.ById[specialId]
		local message = if special
			then `The Sky Merchant docked! Today's special: a {special.Rarity} {special.DisplayName} seed!`
			elseif rare then `The Sky Merchant docked with a {rare} seed!`
			else "The Sky Merchant's airship docked with fresh seeds!"
		Remotes.FireAllClients("Notify", message, "Good")
	end
	for _, player in Players:GetPlayers() do
		if DataService:GetData(player) then
			DataService:MarkDirty(player)
		end
	end
end

local function findItem(seedId: string): Types.ShopItem?
	for _, item in stock.Items do
		if item.SeedId == seedId then
			return item
		end
	end
	return nil
end

local function buy(player: Player, seedId: string)
	local stall: BasePart? = WorldService.Stations.SeedStall
	if stall == nil or not DataService:GetData(player) then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or (root.Position - stall.Position).Magnitude > GameConfig.StationReach then
		Remotes.FireClient("Notify", player, "Walk up to the Seed Stall to buy seeds.", "Bad")
		return
	end
	local item = findItem(seedId)
	if item == nil then
		Remotes.FireClient("Notify", player, "That seed isn't in stock right now.", "Bad")
		return
	end
	local playerBought = bought[player.UserId] or {}
	bought[player.UserId] = playerBought
	if (playerBought[seedId] or 0) >= item.Stock then
		Remotes.FireClient("Notify", player, "Sold out for you - wait for the next restock!", "Bad")
		return
	end
	local seed = SeedConfig.ById[seedId]
	if not DataService:SpendCoins(player, seed.Price) then
		Remotes.FireClient("Notify", player, "Not enough coins!", "Bad")
		Remotes.FireClient("Effect", player, "Error")
		return
	end
	local data: Types.ProfileData = DataService:GetData(player)
	data.Seeds[seedId] = (data.Seeds[seedId] or 0) + 1
	playerBought[seedId] = (playerBought[seedId] or 0) + 1
	DataService:MarkDirty(player)
	Remotes.FireClient("Effect", player, "Coins")
	if AchievementService then
		AchievementService:Track(player, "SeedsBought", 1)
	end
	if FunnelService then
		FunnelService:Economy(player, "Sink", seed.Price, "Shop", `Seed_{seedId}`)
	end
end

-- Public API ------------------------------------------------------------------------------------

function SeedShopService.GetStock(_self: any): Types.ShopStock
	return stock
end

-- Personal restock (dev product): the player can buy the full stock again.
function SeedShopService.ResetPlayer(_self: any, player: Player)
	-- The Merchant's Special stays one per visit, so keep its purchase count.
	local previous = bought[player.UserId]
	local kept: { [string]: number } = {}
	if previous then
		for _, item in stock.Items do
			if item.Special and previous[item.SeedId] then
				kept[item.SeedId] = previous[item.SeedId]
			end
		end
	end
	bought[player.UserId] = if next(kept) then kept else nil
	DataService:MarkDirty(player)
end

function SeedShopService.SendStock(_self: any, player: Player)
	Remotes.FireClient("ShopStock", player, stock)
end

-- Lifecycle -------------------------------------------------------------------------------------

function SeedShopService.Init(self: any, services: any)
	DataService = services.DataService
	WorldService = services.WorldService
	FunnelService = services.FunnelService
	AchievementService = services.AchievementService

	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		state.ShopBought = bought[player.UserId] or {}
		state.RestockId = stock.RestockId
	end)
	services.StateService.ClientReady:Connect(function(player: Player)
		SeedShopService.SendStock(self, player)
	end)
	DataService.ProfileLoaded:Connect(function(player: Player)
		SeedShopService.SendStock(self, player)
	end)
	-- Purchases are kept by UserId until the next restock (rollStock clears them), so leaving and
	-- rejoining doesn't reset your stock limit.
end

function SeedShopService.Start(_self: any)
	Remotes.OnServerEvent("BuySeed", function(player: Player, seedId: unknown)
		if not Validate.Key(seedId, SeedConfig.ById) then
			return
		end
		buy(player, seedId :: string)
	end)
	rollStock()
	while true do
		task.wait(1)
		if workspace:GetServerTimeNow() >= stock.NextRestockAt then
			rollStock()
		end
	end
end

return SeedShopService
