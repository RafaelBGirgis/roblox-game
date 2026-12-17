--!strict
-- QuestService: three daily quests per player (QuestConfig). Progress is counted with
-- QuestService:Add(player, stat, amount) from the services that perform the action; coin "Earn" progress
-- comes from DataService.Earned. Completed quests are claimed from the Daily panel; one reroll per day
-- swaps every unfinished quest for new ones.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.QuestConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local QuestService = {}

local DataService: any
local FunnelService: any

local byId: { [string]: QuestConfig.Quest } = {}
for _, quest in QuestConfig.Pool do
	byId[quest.Id] = quest
end

local function goalFor(quest: QuestConfig.Quest, data: Types.ProfileData): number
	if quest.ScaleGoal then
		return math.floor(quest.Goal * Economy.RebirthMultiplier(data.Rebirths))
	end
	return quest.Goal
end

local function rewardFor(quest: QuestConfig.Quest, data: Types.ProfileData): number
	return math.floor(quest.Reward * Economy.RebirthMultiplier(data.Rebirths))
end

local function textFor(quest: QuestConfig.Quest, data: Types.ProfileData): string
	return (string.gsub(quest.Text, "{goal}", Format.Number(goalFor(quest, data))))
end

-- Picks `count` quest ids not in `exclude`, deterministically for this player + day.
local function pick(
	userId: number,
	day: number,
	salt: number,
	exclude: { [string]: boolean },
	count: number
): { string }
	local rng = Random.new(day * 7919 + userId * 31 + salt)
	local candidates: { string } = {}
	for _, quest in QuestConfig.Pool do
		if not exclude[quest.Id] then
			table.insert(candidates, quest.Id)
		end
	end
	local picked: { string } = {}
	while #picked < count and #candidates > 0 do
		table.insert(picked, table.remove(candidates, rng:NextInteger(1, #candidates)) :: string)
	end
	return picked
end

local function ensureToday(player: Player, data: Types.ProfileData): Types.Quests
	local quests = data.Quests
	local today = Economy.DayNumber(os.time())
	if quests.Day ~= today then
		quests.Day = today
		quests.Ids = pick(player.UserId, today, 0, {}, QuestConfig.QuestsPerDay)
		quests.Progress = {}
		quests.Claimed = {}
		quests.Rerolls = 0
	end
	return quests
end

-- Counts progress toward every matching quest.
function QuestService.Add(_self: any, player: Player, stat: string, amount: number)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or amount <= 0 then
		return
	end
	local quests = ensureToday(player, data)
	local changed = false
	for _, id in quests.Ids do
		local quest = byId[id]
		if quest and quest.Stat == stat and not quests.Claimed[id] then
			local goal = goalFor(quest, data)
			local before = quests.Progress[id] or 0
			if before < goal then
				local after = math.min(goal, before + amount)
				quests.Progress[id] = after
				if after >= goal then
					Remotes.FireClient(
						"Notify",
						player,
						`Quest complete: {textFor(quest, data)}! Claim it in Daily.`,
						"Good"
					)
					Remotes.FireClient("Effect", player, "LevelUp")
					changed = true
				elseif stat ~= "Earn" or math.floor(after * 10 / goal) ~= math.floor(before * 10 / goal) then
					-- Coin quests tick every second, so only refresh the client in 10% steps.
					changed = true
				end
			end
		end
	end
	if changed then
		DataService:MarkDirty(player)
	end
end

local function claim(player: Player, id: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	local quest = byId[id]
	if data == nil or quest == nil then
		return
	end
	local quests = ensureToday(player, data)
	if not table.find(quests.Ids, id) or quests.Claimed[id] then
		return
	end
	if (quests.Progress[id] or 0) < goalFor(quest, data) then
		Remotes.FireClient("Notify", player, "That quest isn't finished yet.", "Bad")
		return
	end
	quests.Claimed[id] = true
	local reward = rewardFor(quest, data)
	DataService:AddCoins(player, reward)
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, `Quest reward: {Format.Number(reward)} coins!`, "Good")
	Remotes.FireClient("Effect", player, "Coins")
	if FunnelService then
		FunnelService:Economy(player, "Source", reward, "TimedReward", `Quest_{id}`)
	end
end

local function reroll(player: Player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	local quests = ensureToday(player, data)
	if quests.Rerolls >= QuestConfig.RerollsPerDay then
		Remotes.FireClient("Notify", player, "No rerolls left today.", "Bad")
		return
	end
	local keep, exclude = {}, {}
	for _, id in quests.Ids do
		exclude[id] = true
		local quest = byId[id]
		if quests.Claimed[id] or (quest and (quests.Progress[id] or 0) >= goalFor(quest, data)) then
			table.insert(keep, id)
		end
	end
	if #keep == #quests.Ids then
		Remotes.FireClient("Notify", player, "All of today's quests are already done!", "Info")
		return
	end
	quests.Rerolls += 1
	local fresh = pick(player.UserId, quests.Day, quests.Rerolls, exclude, #quests.Ids - #keep)
	for _, id in fresh do
		table.insert(keep, id)
		quests.Progress[id] = nil
	end
	quests.Ids = keep
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, "New quests rolled!", "Good")
end

function QuestService.Init(_self: any, services: any)
	DataService = services.DataService
	FunnelService = services.FunnelService

	DataService.Earned:Connect(function(player: Player, amount: number)
		QuestService.Add(nil, player, "Earn", amount)
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data == nil then
			return
		end
		local quests = ensureToday(player, data)
		local list = {}
		local claimable = false
		for _, id in quests.Ids do
			local quest = byId[id]
			if quest then
				local goal = goalFor(quest, data)
				local progress = quests.Progress[id] or 0
				local claimed = quests.Claimed[id] == true
				claimable = claimable or (progress >= goal and not claimed)
				table.insert(list, {
					Id = id,
					Text = textFor(quest, data),
					Progress = progress,
					Goal = goal,
					Reward = rewardFor(quest, data),
					Claimed = claimed,
				})
			end
		end
		state.Quests = list
		state.QuestClaimable = claimable
		state.QuestRerollsLeft = QuestConfig.RerollsPerDay - quests.Rerolls
	end)
end

function QuestService.Start(_self: any)
	Remotes.OnServerEvent("ClaimQuest", function(player: Player, id: unknown)
		if Validate.Key(id, byId) then
			claim(player, id :: string)
		end
	end)
	Remotes.OnServerEvent("RerollQuests", function(player: Player)
		reroll(player)
	end)
end

return QuestService
