--!strict
-- AutomationService: the expensive farm helpers bought as upgrades (UpgradeConfig).
-- * Seed Courier - handled in FarmService's sprite tick (buys the seed to replant).
-- * Pedestal Porter - moves harvested Sprouts onto pedestals (PedestalService:AutoStock).
-- * Market Cart - once every pedestal is filled, sells plain bag Sprouts that earn no more than the
--   weakest placed one. Mutated Sprouts are always kept.
-- Sales are announced in one summary every CART_REPORT_SECONDS rather than per Sprout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local AutomationService = {}

local DataService: any
local PlotService: any
local PedestalService: any
local QuestService: any
local FunnelService: any

local CART_REPORT_SECONDS = 30

type Tally = { Count: number, Coins: number, ReportAt: number }
local tallies: { [any]: Tally } = {}

local function runCart(player: Player, data: Types.ProfileData)
	local weakest = PedestalService:WeakestIncome(player)
	if weakest == nil then
		return -- a pedestal is still free: nothing is "spare" yet
	end
	local sold, coins = 0, 0
	for i = #data.Inventory, 1, -1 do
		if sold >= UpgradeConfig.CartSalesPerTick then
			break
		end
		local record = data.Inventory[i]
		if record.Mutation == nil and Economy.SproutIncome(record) <= weakest then
			table.remove(data.Inventory, i)
			coins += Economy.SproutSellPrice(record, data.Perks)
			sold += 1
		end
	end
	if sold == 0 then
		return
	end
	DataService:AddCoins(player, coins)
	DataService:MarkDirty(player)
	if QuestService then
		QuestService:Add(player, "Sell", sold)
	end
	if FunnelService then
		FunnelService:Economy(player, "Source", coins, "Gameplay", "MarketCart")
	end
	local tally = tallies[player]
	if tally == nil then
		tally = { Count = 0, Coins = 0, ReportAt = os.clock() + CART_REPORT_SECONDS }
		tallies[player] = tally
	end
	tally.Count += sold
	tally.Coins += coins
end

local function report()
	local clock = os.clock()
	for player, tally in tallies do
		if clock >= tally.ReportAt then
			tallies[player] = nil
			if tally.Count > 0 then
				Remotes.FireClient(
					"Notify",
					player,
					`Market Cart sold {tally.Count} spare Sprout{if tally.Count == 1 then "" else "s"} for {Format.Number(
						tally.Coins
					)} coins.`,
					"Good"
				)
			end
		end
	end
end

local function tick()
	for _, plot in PlotService:GetPlots() do
		local owner = plot.Owner
		local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
		if owner and data then
			if (data.Upgrades.Porter or 0) >= 1 then
				PedestalService:AutoStock(owner)
			end
			if (data.Upgrades.Cart or 0) >= 1 then
				runCart(owner, data)
			end
		end
	end
	report()
end

function AutomationService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	PedestalService = services.PedestalService
	QuestService = services.QuestService
	FunnelService = services.FunnelService
	DataService:OnRelease(function(player: Player)
		tallies[player] = nil
	end)
end

function AutomationService.Start(_self: any)
	while true do
		task.wait(UpgradeConfig.AutomationIntervalSeconds)
		local ok, err = pcall(tick)
		if not ok then
			warn(`[AutomationService] {err}`)
		end
	end
end

return AutomationService
