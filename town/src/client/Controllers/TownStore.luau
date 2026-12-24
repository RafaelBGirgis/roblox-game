--!strict
-- The latest state of every town, as the server sends it, and whose body each town lives on.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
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
	-- Set by CaveController: lays strokes the server has not confirmed yet over a fresh state of this player's town
	Predict = nil :: ((state: TownState) -> ())?,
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

-- What has been dug in a cave of a town, "" where there is none.
function TownStore.Dug(state: TownState, district: Types.DistrictId): string
	local caves = (state :: any).Caves
	local cave = if caves then caves[district] else nil
	local shape = Cave.Shape(district)
	return if cave then cave.Dug elseif shape then Cave.Start(shape) else ""
end

-- Changes the picture of this player's own cave, ahead of the server.
function TownStore.SetDug(district: Types.DistrictId, dug: string)
	local state = TownStore.Mine()
	local caves = if state then (state :: any).Caves else nil
	if caves and caves[district] then
		caves[district] = { Dug = dug, Found = caves[district].Found }
	end
end

-- Somebody else's rock changed; the next full state may be a second away.
local function onDug(state: TownState, event: TownEvent)
	local where, cells = event.District, event.Cells
	local caves = (state :: any).Caves
	if where and cells and caves and caves[where] then
		local dug = caves[where].Dug
		for _, cell in cells do
			dug = Cave.Set(dug, cell, event.Amount == 1)
		end
		caves[where] = { Dug = dug, Found = caves[where].Found }
	end
end

function TownStore:Init(loaded: { [string]: any })
	controllers = loaded
end

function TownStore:Start()
	Remotes.OnClientEvent("TownState", function(state: TownState)
		if state.TownId == Players.LocalPlayer.UserId and TownStore.Predict then
			TownStore.Predict(state)
		end
		states[state.TownId] = state
		TownStore.Changed:Fire(state.TownId, state)
	end)
	Remotes.OnClientEvent("TownEvents", function(townId: number, events: { TownEvent })
		local state = states[townId]
		for _, event in events do
			if state and event.Kind == "Dug" and townId ~= Players.LocalPlayer.UserId then
				onDug(state, event)
			end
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
