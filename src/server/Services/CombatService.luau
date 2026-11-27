--!strict
-- CombatService: the Gust - a burst of wind every gardener can use to shove others back.
-- No damage or health: a Gust knocks its targets away, leaves them winded for a moment (no Gust, no
-- stealing), and blows a carried Sprout out of a thief's hands. If the Sprout's owner landed the Gust
-- it flies home; anyone else catches it and becomes the carrier (StealService:Intercept).
--
-- Server-authoritative: the client only asks to gust. The server uses its own view of where everyone is
-- and which way the attacker faces, with a wide cone so it stays forgiving under latency.
-- Protected: anyone in the hub, newcomers under their free join shield, and owners standing on their own
-- shielded island. Characters are simulated by their own client, so knockback for players is sent to the
-- victim's client to apply; bots are server-owned and pushed directly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Knockback = require(Shared.Util.Knockback)

local CombatService = {}

local PlotService: any
local ShieldService: any
local StealService: any
local WorldService: any
local AchievementService: any
local BotService: any
local BountyService: any

local lastGust: { [any]: number } = {}
local lastHit: { [any]: number } = {}
local windedUntil: { [any]: number } = {}

local function everyone(): { any }
	local list: { any } = Players:GetPlayers()
	if BotService then
		for _, bot in BotService:GetBots() do
			table.insert(list, bot)
		end
	end
	return list
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inHub(position: Vector3): boolean
	local hub = WorldService.HubCenter.Position
	return flat(position - hub).Magnitude <= GameConfig.HubRadius + GameConfig.GustHubPadding
		and math.abs(position.Y - hub.Y) < 40
end

local function isProtected(target: any, targetRoot: BasePart): boolean
	if inHub(targetRoot.Position) or ShieldService:IsJoinShielded(target) then
		return true
	end
	local plot = PlotService:GetPlot(target)
	return plot ~= nil and ShieldService:IsPlotShielded(plot) and PlotService:IsOnPlot(plot, targetRoot.Position)
end

local function hit(attacker: any, target: any, targetRoot: BasePart, direction: Vector3)
	local clock = os.clock()
	lastHit[target] = clock
	windedUntil[target] = clock + GameConfig.GustWindedSeconds
	local velocity = direction * GameConfig.GustKnockback + Vector3.new(0, GameConfig.GustLift, 0)
	if typeof(target) == "Instance" then
		Remotes.FireClient("Knockback", target, velocity)
	elseif not targetRoot.Anchored then
		Knockback.Apply(targetRoot, velocity, GameConfig.GustPushSeconds)
	end
	local outcome = StealService:Intercept(target, attacker)
	if BountyService then
		BountyService:Collect(attacker, target)
	end
	if AchievementService and typeof(attacker) == "Instance" then
		AchievementService:Track(attacker, "Gusts", 1)
		if outcome == "returned" then
			AchievementService:Track(attacker, "Rescues", 1)
		elseif outcome == "snatched" then
			AchievementService:Track(attacker, "Snatches", 1)
		end
	end
end

-- True for a short while after being hit: no Gust and no stealing.
function CombatService.IsWinded(_self: any, player: any): boolean
	return (windedUntil[player] or 0) > os.clock()
end

-- Fires a Gust from `attacker` in the direction their character faces. Returns how many were hit, or
-- nil if it could not fire (cooldown, winded, hub, join shield, no character).
function CombatService.Gust(_self: any, attacker: any): number?
	local root: BasePart? = PlotService:CharacterRoot(attacker)
	if root == nil then
		return nil
	end
	local clock = os.clock()
	-- The client waits the full cooldown; the server allows a little latency.
	if clock - (lastGust[attacker] or -math.huge) < GameConfig.GustCooldownSeconds - 0.15 then
		return nil
	end
	if (windedUntil[attacker] or 0) > clock then
		return nil
	end
	if inHub(root.Position) then
		Remotes.FireClient("Notify", attacker, "The hub is a safe zone - no Gusts here.", "Info")
		return nil
	end
	if ShieldService:IsJoinShielded(attacker) then
		Remotes.FireClient("Notify", attacker, "You can Gust once your free shield ends.", "Info")
		return nil
	end
	lastGust[attacker] = clock

	local facing = flat(root.CFrame.LookVector)
	facing = if facing.Magnitude > 0.01 then facing.Unit else Vector3.new(0, 0, -1)
	Remotes.FireAllClients("GustFx", root.Position, facing)

	local hits = 0
	for _, other in everyone() do
		local otherRoot: BasePart? = if other ~= attacker then PlotService:CharacterRoot(other) else nil
		if otherRoot and clock - (lastHit[other] or -math.huge) >= GameConfig.GustHitImmunitySeconds then
			local delta = otherRoot.Position - root.Position
			local flatDelta = flat(delta)
			local distance = delta.Magnitude
			local inCone = distance <= GameConfig.GustPointBlank
				or (flatDelta.Magnitude > 0.01 and flatDelta.Unit:Dot(facing) >= GameConfig.GustConeDot)
			if
				distance <= GameConfig.GustRange
				and math.abs(delta.Y) <= GameConfig.GustHeight
				and inCone
				and not isProtected(other, otherRoot)
			then
				local direction = if flatDelta.Magnitude > 0.5 then flatDelta.Unit else facing
				hit(attacker, other, otherRoot, direction)
				hits += 1
			end
		end
	end
	return hits
end

function CombatService.Init(_self: any, services: any)
	PlotService = services.PlotService
	ShieldService = services.ShieldService
	StealService = services.StealService
	WorldService = services.WorldService
	AchievementService = services.AchievementService
	BotService = services.BotService
	BountyService = services.BountyService
	services.DataService:OnRelease(function(player: any)
		lastGust[player] = nil
		lastHit[player] = nil
		windedUntil[player] = nil
	end)
end

function CombatService.Start(self: any)
	Remotes.OnServerEvent("Gust", function(player: Player)
		CombatService.Gust(self, player)
	end)
end

return CombatService
