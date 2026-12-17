--!strict
-- MonetizationService: game passes (checked on join and on purchase) and developer products
-- (ProcessReceipt with per-profile purchase-id de-duplication). Items with Id 0 in MonetizationConfig
-- are placeholders and are ignored.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local MonetizationService = {}

local DataService: any
local PedestalService: any
local ShieldService: any
local SeedShopService: any
local FunnelService: any

local owned: { [Player]: { [string]: boolean } } = {}
local checked: { [Player]: boolean } = {}

local function passKeyForId(id: number): string?
	for key, item in MonetizationConfig.GamePasses do
		if item.Id ~= 0 and item.Id == id then
			return key
		end
	end
	return nil
end

local function productKeyForId(id: number): string?
	for key, item in MonetizationConfig.Products do
		if item.Id ~= 0 and item.Id == id then
			return key
		end
	end
	return nil
end

local function refresh(player: Player)
	if DataService:GetData(player) then
		PedestalService:RefreshPlayer(player)
		DataService:MarkDirty(player)
	end
end

-- Asks Roblox which passes the player owns. A failed request means "unknown", not "does not own it": a player who
-- paid must not lose their pass for the whole visit because one request failed, so unanswered ones are retried.
local function checkPasses(player: Player)
	local passes: { [string]: boolean } = {}
	owned[player] = passes
	local unanswered: { [string]: MonetizationConfig.Item } = {}
	local function ask(key: string, item: MonetizationConfig.Item)
		local ok, has = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.Id)
		end)
		if ok and has then
			passes[key] = true
		end
		unanswered[key] = if ok then nil else item
	end
	for key, item in MonetizationConfig.GamePasses do
		if item.Id ~= 0 then
			ask(key, item)
		end
	end
	checked[player] = true
	refresh(player)
	for attempt = 1, GameConfig.PassCheckRetries do
		if next(unanswered) == nil then
			return
		end
		task.wait(GameConfig.PassCheckRetryDelay * attempt)
		if player.Parent == nil then
			return
		end
		for key, item in table.clone(unanswered) do
			ask(key, item)
		end
		refresh(player)
	end
	warn(`[MonetizationService] could not check every game pass for {player.Name}`)
end

local function grantProduct(player: Player, key: string): boolean
	if key == "SeedRestock" then
		SeedShopService:ResetPlayer(player)
		Remotes.FireClient("Notify", player, "Your Seed Stall stock was refilled!", "Good")
		return true
	elseif key == "InstantShield" then
		return ShieldService:Activate(player, true)
	end
	return false
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(data.PurchaseIds, purchaseId) == nil then
		local key = productKeyForId(receipt.ProductId)
		if key == nil or not grantProduct(player, key) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(data.PurchaseIds, purchaseId)
		while #data.PurchaseIds > GameConfig.MaxStoredPurchaseIds do
			table.remove(data.PurchaseIds, 1)
		end
		if FunnelService then
			FunnelService:Economy(player, "Source", 0, "IAP", `Product_{key}`)
		end
	end
	-- The grant and its id are only in memory until this save lands. Confirming earlier (also on a repeated receipt)
	-- would lose a paid item if the server died, because Roblox never sends a confirmed receipt again.
	if not DataService:SaveNow(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- The receipt handler, callable from server code so tests can feed it a simulated receipt
-- ({ PlayerId, ProductId, PurchaseId }) without a real purchase.
function MonetizationService.ProcessReceipt(_self: any, receipt: any): Enum.ProductPurchaseDecision
	return processReceipt(receipt)
end

function MonetizationService.HasPass(_self: any, player: Player, key: string): boolean
	local passes = owned[player]
	return passes ~= nil and passes[key] == true
end

-- Yields (up to 10s) until the player's passes have been checked.
function MonetizationService.WaitForPasses(_self: any, player: Player)
	local deadline = os.clock() + 10
	while not checked[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
end

function MonetizationService.Init(_self: any, services: any)
	DataService = services.DataService
	PedestalService = services.PedestalService
	ShieldService = services.ShieldService
	SeedShopService = services.SeedShopService
	FunnelService = services.FunnelService

	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		state.Passes = owned[player] or {}
	end)
end

function MonetizationService.Start(_self: any)
	Players.PlayerAdded:Connect(checkPasses)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPasses, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		owned[player] = nil
		checked[player] = nil
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			local key = passKeyForId(passId)
			if not purchased or key == nil then
				return
			end
			owned[player] = owned[player] or {}
			owned[player][key] = true
			PedestalService:RefreshPlayer(player)
			DataService:MarkDirty(player)
			Remotes.FireClient(
				"Notify",
				player,
				`Thanks for buying {MonetizationConfig.GamePasses[key].DisplayName}!`,
				"Good"
			)
			Remotes.FireClient("Effect", player, "LevelUp")
		end
	)

	MarketplaceService.ProcessReceipt = processReceipt
end

return MonetizationService
