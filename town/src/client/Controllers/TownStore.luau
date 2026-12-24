--!strict
-- The latest state of every town, as the server sends it, and whose body each town lives on.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)

type TownState = Types.TownState
type TownEvent = Types.TownEvent

local HOST_TAG = "TownHost"

local TownStore = {
	Priority = 10,
	Changed = Signal.new(), -- (townId: number, state: TownState)
	Event = Signal.new(), -- (townId: number, event: TownEvent)
	Removed = Signal.new(), -- (townId: number)
}

local states: { [number]: TownState } = {}
local controllers: { [string]: any } = {}

function TownStore.Get(townId: number): TownState?
	return states[townId]
end

function TownStore.Mine(): TownState?
	return states[Players.LocalPlayer.UserId]
end

function TownStore.All(): { [number]: TownState }
	return states
end

-- The body a town lives on, while it is in the world. Asked for anew each time, so it is right after a respawn.
function TownStore.HostOf(townId: number): Model?
	for _, host in CollectionService:GetTagged(HOST_TAG) do
		if host:IsA("Model") and host:GetAttribute("TownId") == townId and host:IsDescendantOf(workspace) then
			return host
		end
	end
	return nil
end

function TownStore.MyHost(): Model?
	return TownStore.HostOf(Players.LocalPlayer.UserId)
end

-- Whether this player is on Battle Isle. False when there is no fighting mode.
function TownStore.IsFighting(): boolean
	local ask: (() -> boolean)? = controllers.BattleController and controllers.BattleController.IsFighting
	return ask ~= nil and ask() == true
end

-- How near a town is to being allowed a wonder, 0..1. 1 for ordinary buildings.
function TownStore.WonderProgress(state: TownState, kind: string): number
	local config = BuildingConfig[kind]
	if config.Culture == nil then
		return 1
	end
	local measure: ((TownState, string) -> number)? = (TownSim :: any).CultureProgress
	if measure then
		return math.clamp(measure(state, kind), 0, 1)
	end
	return math.clamp((state.Culture[config.Culture] or 0) / math.max(1, config.CulturePoints or 1), 0, 1)
end

-- Whether a building of this kind stands or is being built.
function TownStore.Has(state: TownState, kind: string): boolean
	for _, building in state.Buildings do
		if building.Kind == kind then
			return true
		end
	end
	return false
end

function TownStore:Init(loaded: { [string]: any })
	controllers = loaded
end

function TownStore:Start()
	Remotes.OnClientEvent("TownState", function(state: TownState)
		states[state.TownId] = state
		TownStore.Changed:Fire(state.TownId, state)
	end)
	Remotes.OnClientEvent("TownEvents", function(townId: number, events: { TownEvent })
		for _, event in events do
			TownStore.Event:Fire(townId, event)
		end
	end)
	Remotes.OnClientEvent("TownRemoved", function(townId: number)
		if states[townId] then
			states[townId] = nil
			TownStore.Removed:Fire(townId)
		end
	end)
	Remotes.FireServer("Ready")
end

return TownStore
