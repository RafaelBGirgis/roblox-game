--!strict
-- SnareService: Thornvine Snares, a one-shot defense against raids.
-- * Owners arm a snare on one of their pedestals with the SnarePrompt (costs SnareCost coins).
-- * The next player who tries to steal from that pedestal fails, is rooted for SnareRootSeconds and the
--   snare is used up. Armed pedestals are saved (ProfileData.Snares, keyed by pedestal index).
-- * Pedestal columns carry a "Snared" attribute; only the owner's client draws the thorns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local SnareService = {}

local DataService: any
local PlotService: any
local FunnelService: any
local PedestalService: any

local function armedCount(data: Types.ProfileData): number
	local n = 0
	for _ in data.Snares do
		n += 1
	end
	return n
end

local function render(plot: any)
	local owner: Player? = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	for index, column in plot.Pedestals do
		column:SetAttribute("Snared", data ~= nil and data.Snares[tostring(index)] == true)
	end
	-- PedestalService shows the SnarePrompt only on unlocked, un-snared pedestals.
	PedestalService:RefreshPlot(plot)
end

local function arm(player: Player, plot: any, index: number)
	if plot.Owner ~= player then
		return
	end
	local column = plot.Pedestals[index]
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil or column == nil or not PlotService:IsNear(player, column) then
		return
	end
	local key = tostring(index)
	if data.Snares[key] then
		return
	end
	if not PedestalService:IsUnlocked(player, index) then
		Remotes.FireClient("Notify", player, "Unlock this pedestal before setting a snare on it.", "Bad")
		return
	end
	if PedestalService:IsBeingStolen(plot, index) then
		return
	end
	if armedCount(data) >= GameConfig.SnareMaxArmed then
		Remotes.FireClient("Notify", player, `You can arm up to {GameConfig.SnareMaxArmed} snares at once.`, "Bad")
		return
	end
	if data.Coins < GameConfig.SnareCost then
		Remotes.FireClient(
			"Notify",
			player,
			`A Thornvine Snare costs {Format.Number(GameConfig.SnareCost)} coins.`,
			"Bad"
		)
		return
	end
	DataService:AddCoins(player, -GameConfig.SnareCost)
	if FunnelService then
		FunnelService:Economy(player, "Sink", GameConfig.SnareCost, "Shop", "ThornvineSnare")
	end
	data.Snares[key] = true
	DataService:MarkDirty(player)
	render(plot)
	Remotes.FireClient("Notify", player, "Thornvine Snare armed - the next thief here gets tangled!", "Good")
	Remotes.FireClient("Effect", player, "Pop")
end

local function root(thief: Player)
	local character = thief.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or character:GetAttribute("Snared") then
		return
	end
	character:SetAttribute("Snared", true)
	-- Zero both: which one applies depends on the place's CharacterUseJumpPower setting.
	local jumpHeight = humanoid.JumpHeight
	local jumpPower = humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	task.delay(GameConfig.SnareRootSeconds, function()
		if humanoid.Parent then
			humanoid.WalkSpeed = GameConfig.NormalWalkSpeed
			humanoid.JumpHeight = jumpHeight
			humanoid.JumpPower = jumpPower
		end
		if character.Parent then
			character:SetAttribute("Snared", nil)
		end
	end)
end

-- Called by StealService before a steal starts. Returns true if a snare fired (the steal must not start).
function SnareService.TrySpring(_self: any, plot: any, index: number, thief: Player): boolean
	local owner: Player? = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	local key = tostring(index)
	if owner == nil or data == nil or not data.Snares[key] then
		return false
	end
	-- Only spring when there is a Sprout to protect; otherwise a modified client could burn the snare
	-- by triggering the (client-hidden) Steal prompt on an empty pedestal.
	if data.Pedestals[key] == nil or PedestalService:IsBeingStolen(plot, index) then
		return false
	end
	data.Snares[key] = nil
	DataService:MarkDirty(owner)
	render(plot)
	root(thief)
	Remotes.FireClient("Notify", thief, "A Thornvine Snare tangled you up!", "Bad")
	Remotes.FireClient("Effect", thief, "Alarm")
	Remotes.FireClient("Notify", owner, `Your snare caught {thief.DisplayName}!`, "Good")
	Remotes.FireClient("Effect", owner, "Pop")
	return true
end

-- Re-syncs snare visuals/prompts after the player's snares changed elsewhere (rebirth).
function SnareService.RefreshPlayer(_self: any, player: Player)
	local plot = PlotService:GetPlot(player)
	if plot then
		render(plot)
	end
end

function SnareService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FunnelService = services.FunnelService
	PedestalService = services.PedestalService
	PlotService.PlotAssigned:Connect(function(_player: Player, plot: any)
		render(plot)
	end)
	PlotService.PlotReleased:Connect(function(_player: Player, plot: any)
		render(plot)
	end)
end

function SnareService.Start(_self: any)
	for _, plot in PlotService:GetPlots() do
		for index, column in plot.Pedestals do
			local prompt = column:FindFirstChild("SnarePrompt") :: ProximityPrompt
			prompt.Triggered:Connect(function(player: Player)
				arm(player, plot, index)
			end)
		end
		render(plot)
	end
end

return SnareService
