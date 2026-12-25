--!strict
-- PurchaseService: grants developer products exactly once.
-- The game registers what each product gives: PurchaseService:Register(productId, function(player, data) ... end).
-- A grant only changes `data` and must not yield, so the goods and the receipt's id always land in the same save. A
-- grant that errors or yields is undone, or every new delivery of the receipt would hand out the first half again.
-- Roblox is told "granted" only once that save is stored; until then it sends the receipt again.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitConfig = require(Shared.Config.KitConfig)
local ProfileTemplate = require(Shared.ProfileTemplate)

export type Grant = (player: Player, data: ProfileTemplate.ProfileData) -> ()

local PurchaseService = {}

local ProfileService: any
local grants: { [number]: Grant } = {}

local function copy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

-- Runs a grant completely or not at all.
local function runGrant(grant: Grant, player: Player, data: ProfileTemplate.ProfileData): (boolean, string?)
	local before = copy(data)
	local thread = coroutine.create(grant)
	local ok, err = coroutine.resume(thread, player, data)
	if ok and coroutine.status(thread) == "dead" then
		return true, nil
	end
	if ok then
		task.cancel(thread)
		err = "the grant yielded"
	end
	local live = data :: any
	table.clear(live)
	for key, value in before do
		live[key] = value
	end
	return false, tostring(err)
end

function PurchaseService.Register(_self: any, productId: number, grant: Grant)
	assert(grants[productId] == nil, `product {productId} is registered twice`)
	grants[productId] = grant
end

function PurchaseService.ProcessReceipt(_self: any, receipt: any): Enum.ProductPurchaseDecision
	local notYet = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		return notYet
	end
	-- Unfinished receipts are sent again as soon as the buyer joins, often before their save has loaded.
	local data = ProfileService:WaitForData(player, KitConfig.ReceiptWaitSeconds)
	if data == nil then
		return notYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(data.PurchaseIds, purchaseId) == nil then
		local grant = grants[receipt.ProductId]
		if grant == nil then
			warn(`[PurchaseService] product {receipt.ProductId} was bought but nothing is registered for it`)
			return notYet
		end
		local ok, err = runGrant(grant, player, data)
		if not ok then
			warn(`[PurchaseService] granting product {receipt.ProductId} failed: {err}`)
			return notYet
		end
		table.insert(data.PurchaseIds, purchaseId)
		while #data.PurchaseIds > KitConfig.MaxStoredPurchaseIds do
			table.remove(data.PurchaseIds, 1)
		end
	end
	-- Also for a receipt seen before: it comes back exactly when its first save wasn't confirmed.
	return if ProfileService:Save(player) then Enum.ProductPurchaseDecision.PurchaseGranted else notYet
end

function PurchaseService.Init(_self: any, services: any)
	ProfileService = services.ProfileService
end

function PurchaseService.Start(self: any)
	MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
		return PurchaseService.ProcessReceipt(self, receipt)
	end
end

return PurchaseService
