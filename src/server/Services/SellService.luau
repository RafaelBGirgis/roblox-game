--!strict
-- SellService: the Sell Booth. Sells Sprouts from the bag (not from pedestals) for coins.
-- Must be standing near the booth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local SellService = {}

local DataService: any
local WorldService: any
local PedestalService: any
local FunnelService: any
local QuestService: any

local function nearBooth(player: Player): boolean
	local booth: BasePart? = WorldService.Stations.SellBooth
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if booth == nil or root == nil or (root.Position - booth.Position).Magnitude > 25 then
		Remotes.FireClient("Notify", player, "Walk up to the Sell Booth to sell.", "Bad")
		return false
	end
	return true
end

local function payout(player: Player, total: number, count: number)
	DataService:AddCoins(player, total)
	if QuestService then
		QuestService:Add(player, "Sell", count)
	end
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, `Sold {count} Sprout{if count == 1 then "" else "s"} for {Format.Number(total)} coins!`, "Good")
	Remotes.FireClient("Effect", player, "Coins")
	if FunnelService then
		FunnelService:Economy(player, "Source", total, "Gameplay", "SellSprouts")
	end
end

local function sellOne(player: Player, sproutId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or not nearBooth(player) then
		return
	end
	for i, record in data.Inventory do
		if record.Id == sproutId then
			table.remove(data.Inventory, i)
			payout(player, Economy.SproutSellPrice(record, PedestalService:Multiplier(player)), 1)
			return
		end
	end
end

local function sellAll(player: Player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or not nearBooth(player) then
		return
	end
	local count = #data.Inventory
	if count == 0 then
		Remotes.FireClient("Notify", player, "Your bag is empty.", "Bad")
		return
	end
	local multiplier = PedestalService:Multiplier(player)
	local total = 0
	for _, record in data.Inventory do
		total += Economy.SproutSellPrice(record, multiplier)
	end
	table.clear(data.Inventory)
	payout(player, total, count)
end

function SellService.Init(_self: any, services: any)
	DataService = services.DataService
	WorldService = services.WorldService
	PedestalService = services.PedestalService
	FunnelService = services.FunnelService
	QuestService = services.QuestService
end

function SellService.Start(_self: any)
	Remotes.OnServerEvent("SellSprout", function(player: Player, sproutId: unknown)
		if Validate.String(sproutId, 64) then
			sellOne(player, sproutId :: string)
		end
	end)
	Remotes.OnServerEvent("SellAll", function(player: Player)
		sellAll(player)
	end)
end

return SellService
