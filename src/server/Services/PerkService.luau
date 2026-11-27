--!strict
-- PerkService: spending Star Tokens (earned from rebirths) on permanent perks. The effects are applied
-- by the services that own each mechanic, via PerkConfig.Value(data.Perks, id).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PerkConfig = require(Shared.Config.PerkConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local PerkService = {}

local DataService: any
local FarmService: any

local function buy(player: Player, perkId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	local perk = PerkConfig.ById[perkId]
	if data == nil or perk == nil then
		return
	end
	local level = data.Perks[perkId] or 0
	if level >= perk.MaxLevel then
		Remotes.FireClient("Notify", player, `{perk.Name} is maxed out!`, "Info")
		return
	end
	if data.StarTokens < perk.Cost then
		Remotes.FireClient("Notify", player, `You need {perk.Cost} Star Token(s) - rebirth to earn more.`, "Bad")
		return
	end
	data.StarTokens -= perk.Cost
	data.Perks[perkId] = level + 1
	DataService:MarkDirty(player)
	if FarmService then
		FarmService:RefreshPlayer(player) -- Green Start unlocks a soil tile right away
	end
	Remotes.FireClient("Notify", player, `{perk.Name} is now level {level + 1}!`, "Good")
	Remotes.FireClient("Effect", player, "LevelUp")
end

function PerkService.Init(_self: any, services: any)
	DataService = services.DataService
	FarmService = services.FarmService
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			state.StarTokens = data.StarTokens
			state.Perks = data.Perks
		end
	end)
end

function PerkService.Start(_self: any)
	Remotes.OnServerEvent("BuyPerk", function(player: Player, perkId: unknown)
		if Validate.Key(perkId, PerkConfig.ById) then
			buy(player, perkId :: string)
		end
	end)
end

return PerkService
