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

local function checkPasses(player: Player)
	local result: { [string]: boolean } = {}
	for key, item in MonetizationConfig.GamePasses do
		if item.Id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.Id)
			end)
			result[key] = ok and has == true
		end
	end
	owned[player] = result
	checked[player] = true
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
	if table.find(data.PurchaseIds, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local key = productKeyForId(receipt.ProductId)
	if key == nil or not grantProduct(player, key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.PurchaseIds, purchaseId)
	while #data.PurchaseIds > GameConfig.MaxStoredPurchaseIds do
		table.remove(data.PurchaseIds, 1)
	end
	if not DataService:SaveNow(player) then
		-- Roblox will retry; the purchase id is already recorded so it won't be granted twice.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if FunnelService then
		FunnelService:Economy(player, "Source", 0, "IAP", `Product_{key}`)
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
	local function onPlayer(player: Player)
		checkPasses(player)
		if DataService:GetData(player) then
			PedestalService:RefreshPlayer(player)
			DataService:MarkDirty(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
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
