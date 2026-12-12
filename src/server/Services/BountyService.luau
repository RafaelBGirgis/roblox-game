--!strict
-- BountyService: a price on the head of anyone who steals.
-- * Each delivered steal adds BountyFraction of the Sprout's sell value (at least BountyMin) to the
--   thief's bounty, up to BountyMax. Bounties are per server session and fade by BountyDecayPerMinute.
-- * A "WANTED" tag above the thief shows it to everyone (player attribute "Bounty" for their own HUD).
-- * Whoever lands a Gust on a wanted gardener collects: the coins come out of the thief's own balance
--   (never created), so it can't be farmed between friends for profit, only moved.
-- Bots can be wanted and can be collected from like anyone else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local BountyService = {}

local DataService: any
local AchievementService: any
local BotService: any

local bounties: { [any]: number } = {}

local TAG_COLOR = Color3.fromRGB(255, 96, 96)

local function setTag(player: any, amount: number)
	local character: Model? = player.Character
	local head = character and character:FindFirstChild("Head")
	if head == nil then
		return
	end
	local existing = head:FindFirstChild("BountyTag") :: BillboardGui?
	if amount <= 0 then
		if existing then
			existing:Destroy()
		end
		return
	end
	local gui = existing
	if gui == nil then
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "BountyTag"
		newGui.Size = UDim2.fromOffset(190, 28)
		newGui.StudsOffset = Vector3.new(0, 4.4, 0)
		newGui.MaxDistance = 120
		newGui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = TAG_COLOR
		label.TextStrokeColor3 = Color3.fromRGB(58, 20, 30)
		label.TextStrokeTransparency = 0
		label.Parent = newGui
		newGui.Parent = head
		gui = newGui
	end
	local text = (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
	text.Text = `WANTED  {Format.Number(amount)}`
end

local function set(player: any, amount: number)
	local value = math.floor(amount)
	if value < GameConfig.BountyMin / 2 then
		value = 0 -- too small to bother showing: cleared
	end
	bounties[player] = if value > 0 then value else nil
	player:SetAttribute("Bounty", value)
	setTag(player, value)
end

-- A steal was delivered: the thief's bounty grows.
local function onDelivered(thief: any, _owner: any, record: Types.SproutRecord)
	local add = math.max(GameConfig.BountyMin, math.floor(Economy.SproutSellPrice(record) * GameConfig.BountyFraction))
	local total = math.min(GameConfig.BountyMax, (bounties[thief] or 0) + add)
	set(thief, total)
	Remotes.FireClient(
		"Notify",
		thief,
		`You're WANTED: {Format.Number(total)} bounty. Anyone who Gusts you collects it from your coins!`,
		"Bad"
	)
end

-- CombatService: `attacker` landed a Gust on `target`. Pays out the target's bounty, if any, from the
-- target's own coins. Returns the amount collected.
function BountyService.Collect(_self: any, attacker: any, target: any): number
	local bounty = bounties[target]
	local targetData: Types.ProfileData? = DataService:GetData(target)
	if bounty == nil or targetData == nil or DataService:GetData(attacker) == nil then
		return 0
	end
	local amount = math.floor(math.min(bounty, targetData.Coins))
	set(target, 0)
	if amount <= 0 then
		return 0
	end
	DataService:SpendCoins(target, amount)
	DataService:AddCoins(attacker, amount)
	DataService:MarkDirty(target)
	DataService:MarkDirty(attacker)
	Remotes.FireClient(
		"Notify",
		attacker,
		`Bounty collected: {Format.Number(amount)} coins from {target.DisplayName}!`,
		"Good"
	)
	Remotes.FireClient("Effect", attacker, "Coins")
	Remotes.FireClient(
		"Notify",
		target,
		`{attacker.DisplayName} collected your bounty: -{Format.Number(amount)} coins.`,
		"Bad"
	)
	if AchievementService and typeof(attacker) == "Instance" then
		AchievementService:Track(attacker, "Bounties", 1)
	end
	return amount
end

function BountyService.Get(_self: any, player: any): number
	return bounties[player] or 0
end

function BountyService.Init(_self: any, services: any)
	DataService = services.DataService
	AchievementService = services.AchievementService
	BotService = services.BotService
	services.StealService.Delivered:Connect(onDelivered)
	DataService:OnRelease(function(player: any)
		bounties[player] = nil
	end)
end

function BountyService.Start(_self: any)
	-- Decay, and keep tags on characters that respawned.
	local interval = 5
	local keep = (1 - GameConfig.BountyDecayPerMinute) ^ (interval / 60)
	while true do
		task.wait(interval)
		local everyone: { any } = Players:GetPlayers()
		if BotService then
			for _, bot in BotService:GetBots() do
				table.insert(everyone, bot)
			end
		end
		for _, player in everyone do
			local bounty = bounties[player]
			if bounty then
				set(player, bounty * keep)
			end
		end
	end
end

return BountyService
