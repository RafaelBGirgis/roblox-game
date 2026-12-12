--!strict
-- GraftService: combine GraftInputCount identical un-mutated Sprouts from the bag into one Sprout with a
-- random mutation (GraftWeights). Expected value stays below selling the inputs (~1.9x vs 3x), so it's a
-- way to upgrade pedestal slots and fill the Index, not to print coins.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local GraftService = {}

local DataService: any
local IndexService: any
local AchievementService: any
local StealService: any
local QuestService: any

local function rollMutation(): string
	local total = 0
	for _, weight in GameConfig.GraftWeights do
		total += weight
	end
	local roll = math.random() * total
	for _, mutationId in { "Starlit", "Gilded", "Frostbitten", "Rainy" } do
		local weight = GameConfig.GraftWeights[mutationId] or 0
		roll -= weight
		if roll <= 0 then
			return mutationId
		end
	end
	return "Rainy"
end

local function graft(player: Player, seedId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	if StealService and StealService:IsCarrying(player) then
		return
	end
	local picked: { number } = {}
	for i, record in data.Inventory do
		if record.SeedId == seedId and record.Mutation == nil then
			table.insert(picked, i)
			if #picked == GameConfig.GraftInputCount then
				break
			end
		end
	end
	if #picked < GameConfig.GraftInputCount then
		Remotes.FireClient("Notify", player, `You need {GameConfig.GraftInputCount} plain Sprouts of that kind.`, "Bad")
		return
	end
	-- Remove from the back so earlier indices stay valid.
	for i = #picked, 1, -1 do
		table.remove(data.Inventory, picked[i])
	end
	local mutationId = rollMutation()
	table.insert(data.Inventory, {
		Id = HttpService:GenerateGUID(false),
		SeedId = seedId,
		Mutation = mutationId,
	})
	DataService:MarkDirty(player)
	if IndexService then
		IndexService:Discover(player, seedId, mutationId)
	end
	if AchievementService then
		AchievementService:Track(player, "Grafts", 1)
	end
	if QuestService then
		QuestService:Add(player, "Graft", 1)
	end
	local mutation = MutationConfig[mutationId]
	local seed = SeedConfig.ById[seedId]
	local rare = mutationId == "Gilded" or mutationId == "Starlit"
	Remotes.FireClient(
		"Notify",
		player,
		`Grafted a {if mutation then mutation.DisplayName else mutationId} {seed.DisplayName}!`
			.. (if rare then " Lucky!" else ""),
		if rare then "Good" else "Info"
	)
	Remotes.FireClient("Effect", player, if rare then "LevelUp" else "Pop")
end

function GraftService.Init(_self: any, services: any)
	DataService = services.DataService
	IndexService = services.IndexService
	AchievementService = services.AchievementService
	StealService = services.StealService
	QuestService = services.QuestService
end

function GraftService.Start(_self: any)
	Remotes.OnServerEvent("Graft", function(player: Player, seedId: unknown)
		if Validate.Key(seedId, SeedConfig.ById) then
			graft(player, seedId :: string)
		end
	end)
end

return GraftService
