--!strict
-- IndexService: the Sprout Index (collection book). The first time a player owns each seed × mutation
-- combination it is recorded in ProfileData.Index and pays a one-time coin bonus.
-- Other services call IndexService:Discover whenever a Sprout enters a player's bag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RewardConfig = require(Shared.Config.RewardConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local IndexService = {}

local DataService: any
local FunnelService: any

-- Returns true if this was new and the player was told about it.
function IndexService.Discover(_self: any, player: Player, seedId: string, mutation: string?): boolean
	local data: Types.ProfileData? = DataService:GetData(player)
	local seed = SeedConfig.ById[seedId]
	if data == nil or seed == nil then
		return false
	end
	local key = Economy.IndexKey(seedId, mutation)
	if data.Index[key] then
		return false
	end
	data.Index[key] = true
	local bonus =
		math.max(1, math.floor(seed.Price * Economy.MutationMultiplier(mutation) * RewardConfig.IndexBonusMultiplier))
	DataService:AddCoins(player, bonus)
	DataService:MarkDirty(player)
	local name = if mutation then `{MutationConfig[mutation].DisplayName} {seed.DisplayName}` else seed.DisplayName
	Remotes.FireClient("Notify", player, `New Index entry: {name}! +{Format.Number(bonus)} coins`, "Good")
	if FunnelService then
		FunnelService:Economy(player, "Source", bonus, "Gameplay", `Index_{key}`)
	end
	return true
end

function IndexService.Init(_self: any, services: any)
	DataService = services.DataService
	FunnelService = services.FunnelService

	-- Sprouts owned before the Index existed count as discovered (no bonus).
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		local changed = false
		local function mark(record: Types.SproutRecord)
			local key = Economy.IndexKey(record.SeedId, record.Mutation)
			if not data.Index[key] then
				data.Index[key] = true
				changed = true
			end
		end
		for _, record in data.Inventory do
			mark(record)
		end
		for _, record in data.Pedestals do
			mark(record)
		end
		if changed then
			DataService:MarkDirty(player)
		end
	end)
end

return IndexService
