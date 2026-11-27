--!strict
-- RebirthService: trade coins, seeds, Sprouts and upgrades for a permanent income multiplier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local PerkConfig = require(Shared.Config.PerkConfig)

local RebirthService = {}

local DataService: any
local FarmService: any
local PedestalService: any
local StealService: any
local FunnelService: any
local TradeService: any
local SnareService: any

local function rebirth(player: Player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	if StealService:IsCarrying(player) then
		Remotes.FireClient("Notify", player, "Finish your steal first!", "Bad")
		return
	end
	local cost = Economy.RebirthCost(data.Rebirths)
	if data.Coins < cost then
		Remotes.FireClient("Notify", player, `You need {Format.Number(cost)} coins to rebirth.`, "Bad")
		Remotes.FireClient("Effect", player, "Error")
		return
	end
	StealService:CancelForOwner(player, "The island was reborn - the Sprout vanished!")
	if TradeService then
		TradeService:Cancel(player, "Trade cancelled - you were reborn.")
	end

	data.Rebirths += 1
	data.LastRebirthAt = os.time()
	data.StarTokens += PerkConfig.StarTokensPerRebirth
	local startCoins = GameConfig.StartingCoins + PerkConfig.Value(data.Perks, "RichStart")
	DataService:AddCoins(player, startCoins - data.Coins)
	data.Seeds = table.clone(GameConfig.StartingSeeds)
	data.Inventory = {}
	data.Soil = {}
	data.Pedestals = {}
	data.Snares = {} -- pedestal upgrades reset, so armed snares would sit on locked pedestals
	data.Upgrades = {
		Soil = 0,
		Pedestals = 0,
		Growth = 0,
		Sprite = 0,
		Courier = 0,
		Porter = 0,
		Cart = 0,
		Land = data.Upgrades.Land or 0, -- the island keeps its size (and the decorations standing on it)
	}

	FarmService:RefreshPlayer(player)
	PedestalService:RefreshPlayer(player)
	if SnareService then
		SnareService:RefreshPlayer(player)
	end
	DataService:MarkDirty(player)
	local multiplier = Economy.RebirthMultiplier(data.Rebirths)
	Remotes.FireClient(
		"Notify",
		player,
		`Reborn! Income is now x{multiplier} forever, and you earned a Star Token for perks.`,
		"Good"
	)
	Remotes.FireClient("Effect", player, "LevelUp")
	if FunnelService then
		FunnelService:Economy(player, "Sink", cost, "Gameplay", `Rebirth_{data.Rebirths}`)
	end
end

function RebirthService.Init(_self: any, services: any)
	DataService = services.DataService
	FarmService = services.FarmService
	PedestalService = services.PedestalService
	StealService = services.StealService
	FunnelService = services.FunnelService
	TradeService = services.TradeService
	SnareService = services.SnareService
end

function RebirthService.Start(_self: any)
	Remotes.OnServerEvent("Rebirth", function(player: Player)
		rebirth(player)
	end)
end

return RebirthService
