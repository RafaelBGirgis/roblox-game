--!strict
-- Old Moss and his town. He never moves, so his weather is kind: sun by day, plenty of rest.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownSim = require(ReplicatedStorage.Shared.Sim.TownSim)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local World = script.Parent.Parent.World
local Moss = require(World.Moss)
local MossTown = require(World.MossTown)

local POPULATION = 58

local NpcService = { Priority = 30 }

local services: { [string]: any } = {}
local host: Model
local state: Types.TownState

function NpcService:Init(loaded: { [string]: any })
	services = loaded
	local info = WorldConfig.OldMoss
	state = MossTown.Create(info.TownId, info.Name, Moss.Tier, POPULATION)
	host = Moss.Build(workspace)
	CollectionService:AddTag(host, "TownHost")
end

function NpcService:Start()
	local still = 0
	while true do
		local dt = math.min(task.wait(TownConfig.StepSeconds), 2)
		still += dt
		local events = TownSim.Step(state, {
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
		MossTown.Provide(state, POPULATION)
		if #events > 0 then
			Remotes.FireAllClients("TownEvents", state.TownId, events)
		end
	end
end

function NpcService:GetHost(): Model
	return host
end

-- Sent to clients by TownService together with the players' towns.
function NpcService:GetState(): Types.TownState
	return state
end

return NpcService
