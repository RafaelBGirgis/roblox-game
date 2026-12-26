--!strict
-- Old Moss and his kingdom. He never moves, so his weather is kind: sun by day, plenty of rest.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KingdomMaker = require(ReplicatedStorage.Shared.Sim.KingdomMaker)
local KingdomSim = require(ReplicatedStorage.Shared.Sim.KingdomSim)
local KingdomTypes = require(ReplicatedStorage.Shared.KingdomTypes)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local World = script.Parent.Parent.World
local Moss = require(World.Moss)

local NpcService = { Priority = 30 }

local services: { [string]: any } = {}
local host: Model
local state: KingdomTypes.KingdomState

function NpcService:Init(loaded: { [string]: any })
	services = loaded
	local info = WorldConfig.OldMoss
	state = KingdomMaker.OldMoss(info.TownId, info.Name, Moss.Tier)
	host = Moss.Build(workspace)
	CollectionService:AddTag(host, "TownHost")
end

function NpcService:Start()
	services.StateService:Show(state)
	local still = 0
	while true do
		local dt = math.min(task.wait(TownConfig.StepSeconds), 2)
		still += dt
		local events = KingdomSim.Step(state, {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = services.WorldService:SunAt(WorldConfig.OldMoss.Position),
			Cold = 0,
			Submerged = 0,
			StillSeconds = still,
			Night = services.WorldService:IsNight(),
			Gathering = nil,
			Friend = services.BridgeService:IsOpen(state.TownId),
		}, dt)
		KingdomMaker.Provide(state)
		services.StateService:Report(state.TownId, events)
	end
end

function NpcService:GetHost(): Model
	return host
end

function NpcService:GetState(): KingdomTypes.KingdomState
	return state
end

return NpcService
