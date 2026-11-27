--!strict
-- AchievementService: lifetime stats (ProfileData.Stats), achievement unlocks with coin rewards, and
-- equippable titles shown above the player's head to everyone.
-- Other services call AchievementService:Track(player, stat, amount). Derived stats (Index entries,
-- rebirths, lifetime coins) are re-checked periodically. Wind Ring passes come from the client
-- (RingPassed) and are only counted when the server sees the player gliding next to a real ring.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AchievementConfig = require(Shared.Config.AchievementConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local AchievementService = {}

local DataService: any
local PlotService: any
local FunnelService: any
local QuestService: any

local TITLE_COLOR = Color3.fromRGB(255, 215, 110)

local function statValue(data: Types.ProfileData, stat: string): number
	if stat == "IndexCount" then
		local count = 0
		for _ in data.Index do
			count += 1
		end
		return count
	elseif stat == "Rebirths" then
		return data.Rebirths
	elseif stat == "Earned" then
		return data.TotalEarned
	end
	return data.Stats[stat] or 0
end

local function check(player: Player, data: Types.ProfileData, stat: string?)
	for _, achievement in AchievementConfig.List do
		if (stat == nil or achievement.Stat == stat) and not data.Achievements[achievement.Id] then
			if statValue(data, achievement.Stat) >= achievement.Goal then
				data.Achievements[achievement.Id] = true
				if achievement.Reward > 0 then
					DataService:AddCoins(player, achievement.Reward)
					if FunnelService then
						FunnelService:Economy(
							player,
							"Source",
							achievement.Reward,
							"Gameplay",
							`Achievement_{achievement.Id}`
						)
					end
				end
				local reward = if achievement.Reward > 0 then ` +{Format.Number(achievement.Reward)} coins` else ""
				Remotes.FireClient(
					"Notify",
					player,
					`Achievement: {achievement.Name}!{reward} Title "{achievement.Title}" unlocked.`,
					"Good"
				)
				Remotes.FireClient("Effect", player, "LevelUp")
				DataService:MarkDirty(player)
			end
		end
	end
end

-- Title billboard above the head (everyone sees it).
local function applyTitle(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if head == nil then
		return
	end
	local existing = head:FindFirstChild("TitleTag")
	local data: Types.ProfileData? = DataService:GetData(player)
	local achievement = data and AchievementConfig.ById[data.EquippedTitle]
	if achievement == nil then
		if existing then
			existing:Destroy()
		end
		return
	end
	local gui = existing :: BillboardGui?
	if gui == nil then
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "TitleTag"
		newGui.Size = UDim2.fromOffset(180, 26)
		newGui.StudsOffset = Vector3.new(0, 2.6, 0)
		newGui.MaxDistance = 80
		newGui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = TITLE_COLOR
		label.TextStrokeTransparency = 0.25
		label.Parent = newGui
		newGui.Parent = head
		gui = newGui
	end
	local label = (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
	label.Text = achievement.Title
end

function AchievementService.Track(_self: any, player: Player, stat: string, amount: number)
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or amount <= 0 or AchievementConfig.Derived[stat] then
		return
	end
	data.Stats[stat] = (data.Stats[stat] or 0) + amount
	check(player, data, stat)
end

function AchievementService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FunnelService = services.FunnelService
	QuestService = services.QuestService

	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			local progress = {}
			for _, achievement in AchievementConfig.List do
				progress[achievement.Id] = statValue(data, achievement.Stat)
			end
			state.Achievements = data.Achievements
			state.AchievementProgress = progress
			state.EquippedTitle = data.EquippedTitle
		end
	end)
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		check(player, data, nil)
		applyTitle(player)
	end)
end

function AchievementService.Start(self: any)
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			applyTitle(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	Remotes.OnServerEvent("EquipTitle", function(player: Player, achievementId: unknown)
		local data: Types.ProfileData? = DataService:GetData(player)
		if data == nil then
			return
		end
		if achievementId == "" then
			data.EquippedTitle = ""
		elseif Validate.Key(achievementId, AchievementConfig.ById) and data.Achievements[achievementId :: string] then
			data.EquippedTitle = achievementId :: string
		else
			return
		end
		applyTitle(player)
		DataService:MarkDirty(player)
	end)

	Remotes.OnServerEvent("RingPassed", function(player: Player)
		local character = player.Character
		local root = PlotService:CharacterRoot(player)
		if character == nil or root == nil or character:FindFirstChild("Glider") == nil then
			return
		end
		for _, ring in CollectionService:GetTagged("WindRing") do
			local core = ring:IsA("Model") and ring.PrimaryPart
			if core and (core.Position - root.Position).Magnitude < 25 then
				AchievementService.Track(self, player, "Rings", 1)
				if QuestService then
					QuestService:Add(player, "Rings", 1)
				end
				return
			end
		end
	end)

	-- Derived stats (Index, rebirths, lifetime coins) change in many places; re-check them periodically.
	while true do
		task.wait(10)
		for player, data in DataService:LoadedPlayers() do
			for stat in AchievementConfig.Derived do
				check(player, data, stat)
			end
		end
	end
end

return AchievementService
