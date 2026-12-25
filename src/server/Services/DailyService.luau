--!strict
-- DailyService: one reward per UTC day from a 7-day loop (RewardConfig.DailyRewards). Consecutive days
-- advance the streak; a missed day restarts it. Claimed with the ClaimDaily remote from the Daily panel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RewardConfig = require(Shared.Config.RewardConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local DailyService = {}

local DataService: any
local FunnelService: any

local function isClaimable(data: Types.ProfileData): boolean
	return data.Daily.LastClaimDay < Economy.DayNumber(os.time())
end

-- The streak day (1..7 of the loop) the next claim would give.
function DailyService.NextRewardIndex(_self: any, data: Types.ProfileData): number
	local today = Economy.DayNumber(os.time())
	local streak = if data.Daily.LastClaimDay == today - 1 then data.Daily.Streak + 1 else 1
	if not isClaimable(data) then
		streak = data.Daily.Streak + 1
	end
	return (streak - 1) % #RewardConfig.DailyRewards + 1
end

local function claim(player: Player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	if not isClaimable(data) then
		Remotes.FireClient("Notify", player, "You already claimed today's reward. Come back tomorrow!", "Info")
		return
	end
	local today = Economy.DayNumber(os.time())
	local streak = if data.Daily.LastClaimDay == today - 1 then data.Daily.Streak + 1 else 1
	local reward = RewardConfig.DailyRewards[(streak - 1) % #RewardConfig.DailyRewards + 1]
	data.Daily.LastClaimDay = today
	data.Daily.Streak = streak

	local parts = {}
	if reward.Coins then
		local coins = math.floor(reward.Coins * Economy.RebirthMultiplier(data.Rebirths))
		DataService:AddCoins(player, coins)
		table.insert(parts, `{Format.Number(coins)} coins`)
		if FunnelService then
			FunnelService:Economy(player, "Source", coins, "TimedReward", `Daily_{streak}`)
		end
	end
	if reward.Seeds then
		for seedId, count in reward.Seeds do
			data.Seeds[seedId] = (data.Seeds[seedId] or 0) + count
			table.insert(parts, `{count} {SeedConfig.ById[seedId].DisplayName} seed{if count == 1 then "" else "s"}`)
		end
	end
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, `Day {streak} reward: {table.concat(parts, " + ")}!`, "Good")
	Remotes.FireClient("Effect", player, "LevelUp")
end

function DailyService.Init(self: any, services: any)
	DataService = services.DataService
	FunnelService = services.FunnelService

	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			state.Daily = data.Daily
			state.DailyClaimable = isClaimable(data)
			state.NextDailyAt = (Economy.DayNumber(os.time()) + 1) * 86400
			state.DailyRewardIndex = DailyService.NextRewardIndex(self, data)
		end
	end)
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		if data.TutorialDone and isClaimable(data) then
			task.wait(4) -- after the welcome/offline messages
			Remotes.FireClient("Notify", player, "Your daily reward is ready - tap Daily!", "Good")
		end
	end)
end

function DailyService.Start(_self: any)
	Remotes.OnServerEvent("ClaimDaily", function(player: Player)
		claim(player)
	end)
end

return DailyService
