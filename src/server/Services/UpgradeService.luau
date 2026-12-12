--!strict
-- UpgradeService: buying island upgrades (more soil, more pedestals, faster growth).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local UpgradeService = {}

local DataService: any
local FarmService: any
local PedestalService: any
local PlotService: any
local FunnelService: any

local function buy(player: Player, upgradeId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	local levels = data.Upgrades :: any
	local level: number = levels[upgradeId] or 0
	local cost = Economy.UpgradeCost(upgradeId, level)
	-- With the Green Start perk every tile can be unlocked before the last Soil levels: don't sell those.
	if upgradeId == "Soil" and Economy.UnlockedSoil(data.Upgrades, data.Perks) >= UpgradeConfig.TotalSoil then
		cost = nil
	end
	if cost == nil then
		Remotes.FireClient("Notify", player, "That upgrade is maxed out!", "Info")
		return
	end
	if not DataService:SpendCoins(player, cost) then
		Remotes.FireClient("Notify", player, "Not enough coins!", "Bad")
		Remotes.FireClient("Effect", player, "Error")
		return
	end
	levels[upgradeId] = level + 1
	if upgradeId == "Land" then
		PlotService:RefreshLand(player)
	end
	FarmService:RefreshPlayer(player)
	PedestalService:RefreshPlayer(player)
	DataService:MarkDirty(player)
	local def = UpgradeConfig.Upgrades[upgradeId]
	Remotes.FireClient("Notify", player, `{def.DisplayName} upgraded to level {level + 1}!`, "Good")
	Remotes.FireClient("Effect", player, "LevelUp")
	if FunnelService then
		FunnelService:Economy(player, "Sink", cost, "Shop", `Upgrade_{upgradeId}_{level + 1}`)
	end
end

function UpgradeService.Init(_self: any, services: any)
	DataService = services.DataService
	FarmService = services.FarmService
	PedestalService = services.PedestalService
	PlotService = services.PlotService
	FunnelService = services.FunnelService
end

function UpgradeService.Start(_self: any)
	Remotes.OnServerEvent("BuyUpgrade", function(player: Player, upgradeId: unknown)
		if Validate.Key(upgradeId, UpgradeConfig.Upgrades) then
			buy(player, upgradeId :: string)
		end
	end)
end

return UpgradeService
