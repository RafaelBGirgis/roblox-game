--!strict
-- Trade (TRADE.md): keeps the towns told where their golems stand, because caravans set out from there, and notices when a
-- golem comes to the gate of a little kingdom for the first time. The orders themselves go through TownService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local IslandConfig = require(Shared.Config.IslandConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local Land = require(Shared.World.Land)
local RealmConfig = require(Shared.Config.RealmConfig)
local Trade = require(Shared.Sim.Trade)
local TradeConfig = require(Shared.Config.TradeConfig)
local Unlocks = require(Shared.Unlocks)

local TradeService = { Priority = 75 }

local EVERY = 1 -- seconds

local services: { [string]: any } = {}

-- Where the golem stands in the overworld; nil in the mine, in a fight, inside itself and high up on somebody
local function spotOf(player: Player, host: Model): Vector3?
	local deep: any, battle: any = services.DeepService, services.BattleService
	local at: Vector3? = services.BodyService:BodyPosition(host)
	if
		at == nil
		or not Land.IsInside(at.X, at.Z)
		or at.Y > IslandConfig.DiscoveryAbove + Land.HeightAt(at.X, at.Z)
		or (deep ~= nil and deep:IsDeep(player))
		or (battle ~= nil and battle:IsFighting(player.UserId))
	then
		return nil
	end
	return at
end

local function look(player: Player)
	local state: KingdomTypes.KingdomState? = services.TownService:GetState(player.UserId)
	local host: Model? = services.BodyService:GetHost(player)
	local at = if state and host then spotOf(player, host) else nil
	if state == nil or host == nil or at == nil then
		return
	end
	KingdomSim.StandAt(state, at.X, at.Z)
	if not Unlocks.IsOpen(state, "Trade") then
		return
	end
	local reach = TradeConfig.MeetWithin + TradeConfig.MeetReach * host:GetScale()
	for id, realm in RealmConfig.Realms do
		if
			not Trade.IsMet(state, id)
			and math.sqrt((realm.Gate[1] - at.X) ^ 2 + (realm.Gate[2] - at.Z) ^ 2) <= reach
		then
			KingdomSim.MeetRealm(state, id)
			services.StateService:Touch(state.TownId)
		end
	end
end

function TradeService:Init(loaded: { [string]: any })
	services = loaded
end

function TradeService:Start()
	while true do
		task.wait(EVERY)
		for _, player in Players:GetPlayers() do
			local ok, problem = pcall(look, player)
			if not ok then
				warn(`[TradeService] {player.Name}: {problem}`)
			end
		end
	end
end

return TradeService
