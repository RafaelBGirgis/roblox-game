--!strict
-- Keeps players out of what has not opened for them yet (UNLOCKS.md). The other services ask Refusal before they let
-- somebody in; land under the mist is watched here, because a client moves its own golem.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local IslandConfig = require(Shared.Config.IslandConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Land = require(Shared.World.Land)
local MistLine = require(Shared.MistLine)
local Remotes = require(Shared.Remotes)
local UnlockConfig = require(Shared.Config.UnlockConfig)
local Unlocks = require(Shared.Unlocks)

local GUARD = UnlockConfig.Guard
local ALL = "OpenAllPlaces" -- attribute of workspace, only listened to in Studio

local UnlockService = { Priority = 65 }

local services: { [string]: any } = {}
local lastOpen: { [Player]: CFrame } = {}

-- Why this player can't have it yet, in words for them; nil when it is open. A town that is not there yet is another
-- service's business.
function UnlockService:Refusal(player: Player, id: string): string?
	local state: KingdomTypes.KingdomState? = services.TownService:GetState(player.UserId)
	return if state then Unlocks.Refusal(state, id) else nil
end

-- Whether the golem is somewhere else than on the overworld's ground
local function isAway(player: Player, at: Vector3): boolean
	local deep: any, battle: any, inside: any = services.DeepService, services.BattleService, services.InsideService
	return (services.ModeService ~= nil and services.ModeService:IsIn(player)) -- a war goes through any mist
		or at.Y > IslandConfig.DiscoveryAbove + Land.HeightAt(at.X, at.Z)
		or (deep ~= nil and deep:IsDeep(player))
		or (battle ~= nil and battle:IsFighting(player.UserId))
		or (inside ~= nil and inside:IsInside(player))
end

local function guard(player: Player)
	local state: KingdomTypes.KingdomState? = services.TownService:GetState(player.UserId)
	local host: Model? = services.BodyService:GetHost(player)
	local at: Vector3? = if host then services.BodyService:BodyPosition(host) else nil
	if state == nil or host == nil or at == nil or isAway(player, at) then
		return
	end
	local function isShut(x: number, z: number): boolean
		return not Unlocks.IsRegionOpen(state, Land.RegionAt(x, z))
	end
	if not isShut(at.X, at.Z) then
		local look = host:GetPivot().LookVector
		local ground = Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
		local ahead = Vector3.new(look.X, 0, look.Z)
		lastOpen[player] = CFrame.lookAt(ground, ground - (if ahead.Magnitude > 0.01 then ahead else Vector3.zAxis))
	elseif MistLine.IsFarIn(isShut, at.X, at.Z, GUARD.Slack) then
		local region = Land.RegionAt(at.X, at.Z)
		local step = if region then Unlocks.OfRegion(region) else nil
		local back = lastOpen[player] or CFrame.new(0, Land.HeightAt(0, 0), 0)
		services.BodyService:Teleport(player, back)
		if step then
			Remotes.FireClient("Notify", player, Unlocks.Refusal(state, step.Id) or "The mist is too thick.", "Info")
		end
	end
end

function UnlockService:Init(loaded: { [string]: any })
	services = loaded
end

function UnlockService:Start()
	if RunService:IsStudio() then
		local function read()
			Unlocks.SetAll(workspace:GetAttribute(ALL) == true)
		end
		workspace:GetAttributeChangedSignal(ALL):Connect(read)
		read()
	else
		workspace:SetAttribute(ALL, false) -- the clients read it as well
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastOpen[player] = nil
	end)
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited < GUARD.Every then
			return
		end
		waited = 0
		for _, player in Players:GetPlayers() do
			local ok, problem = pcall(guard, player)
			if not ok then
				warn(`[UnlockService] {player.Name}: {problem}`)
			end
		end
	end)
end

return UnlockService
