--!strict
-- LikeService: visitors like other players' islands at the island's Like post.
-- * One like per visitor per island owner per UTC day (ProfileData.LikesGiven).
-- * The owner's lifetime Likes show on their island sign; the first LikeRewardsPerDay likes each day pay
--   LikeRewardCoins (so alt accounts can't farm much).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local LikeService = {}

local DataService: any
local PlotService: any
local AchievementService: any

local function today(): number
	return os.time() // 86400
end

local function refreshSign(plot: any)
	local owner: Player? = plot.Owner
	if owner == nil then
		return
	end
	local data: Types.ProfileData? = DataService:GetData(owner)
	local likes = if data then data.Likes else 0
	plot.SignLabel.Text = if likes > 0
		then `{owner.DisplayName}'s Island  ♥ {likes}`
		else `{owner.DisplayName}'s Island`
end

local function like(visitor: Player, plot: any)
	local owner: Player? = plot.Owner
	if owner == nil or owner == visitor or not PlotService:IsNear(visitor, plot.LikePost) then
		return
	end
	local visitorData: Types.ProfileData? = DataService:GetData(visitor)
	local ownerData: Types.ProfileData? = DataService:GetData(owner)
	if visitorData == nil or ownerData == nil then
		return
	end
	local key = tostring(owner.UserId)
	local day = today()
	if visitorData.LikesGiven[key] == day then
		Remotes.FireClient("Notify", visitor, "You already liked this island today.", "Info")
		return
	end
	visitorData.LikesGiven[key] = day
	-- Keep the table small: forget likes from earlier days.
	for userId, lastDay in visitorData.LikesGiven do
		if lastDay < day then
			visitorData.LikesGiven[userId] = nil
		end
	end
	ownerData.Likes += 1
	if ownerData.LikeRewardDay ~= day then
		ownerData.LikeRewardDay = day
		ownerData.LikeRewardsToday = 0
	end
	local paid = ownerData.LikeRewardsToday < GameConfig.LikeRewardsPerDay
	if paid then
		ownerData.LikeRewardsToday += 1
		DataService:AddCoins(owner, GameConfig.LikeRewardCoins)
	end
	if AchievementService then
		AchievementService:Track(owner, "Likes", 1)
	end
	DataService:MarkDirty(visitor)
	DataService:MarkDirty(owner)
	refreshSign(plot)
	Remotes.FireClient("Notify", visitor, `You liked {owner.DisplayName}'s island!`, "Good")
	Remotes.FireClient(
		"Notify",
		owner,
		`{visitor.DisplayName} liked your island!` .. (if paid then ` +{GameConfig.LikeRewardCoins} coins` else ""),
		"Good"
	)
	Remotes.FireClient("Effect", owner, "Pop")
end

function LikeService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	AchievementService = services.AchievementService
	PlotService.PlotAssigned:Connect(function(_player: Player, plot: any)
		refreshSign(plot)
	end)
end

function LikeService.Start(_self: any)
	for _, plot in PlotService:GetPlots() do
		local prompt = plot.LikePost:FindFirstChild("LikePrompt") :: ProximityPrompt
		prompt.Triggered:Connect(function(player: Player)
			like(player, plot)
		end)
	end
end

return LikeService
