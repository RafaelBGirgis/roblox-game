--!strict
-- The latest state of every kingdom, as the server sends it, and whose body each lives on. A kingdom comes whole once and
-- in patches after that (Shared/KingdomPatch); its table stays the same one and is changed in place.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KingdomPatch = require(Shared.KingdomPatch)
local KingdomTypes = require(Shared.KingdomTypes)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Patch = KingdomPatch.Patch

local HOST_TAG = "TownHost"

local TownStore = {
	Priority = 10,
	Changed = Signal.new(), -- (townId: number, state: KingdomState, patch: Patch?): without a patch all of it is new
	Event = Signal.new(), -- (townId: number, event: KingdomEvent)
	Removed = Signal.new(), -- (townId: number)
	-- Set by CityController: lays strokes the server has not confirmed yet over this player's own land. `changed` are the
	-- grids that are fresh from the server, nil for all.
	-- What whoever draws this player's town is told besides: strokes of the round brush on their way (Ui/CityCarve)
	Overlay = nil :: ((state: KingdomState, patch: { [string]: any }) -> ())?,
	Predict = nil :: ((state: KingdomState, changed: { [string]: any }?) -> ())?,
}

local states: { [number]: KingdomState } = {}
local saidMarks: any = nil -- KingdomState.Marks of this player as the server last said, without strokes on their way
local controllers: { [string]: any } = {}

-- The callers of the old towns read other fields than the new ones; `any` until all of them are gone
function TownStore.Get(townId: number): any
	return states[townId]
end

function TownStore.Mine(): any
	return states[Players.LocalPlayer.UserId]
end

function TownStore.All(): { [number]: any }
	return states
end

-- Whether this player is a hero now, inside their golem or in the mine: their character is not the golem then.
function TownStore.IsHero(): boolean
	local hero, deep = controllers.InsideController, controllers.DeepController
	return (hero ~= nil and hero.IsInside() == true) or (deep ~= nil and deep.IsDeep() == true)
end

local function tagged(townId: number): Model?
	for _, host in CollectionService:GetTagged(HOST_TAG) do
		if host:IsA("Model") and host:GetAttribute("TownId") == townId and host:IsDescendantOf(workspace) then
			return host
		end
	end
	return nil
end

-- This player's golem out in the world: their character, or while they walk inside, the golem that sleeps there. For
-- whatever is about where the golem is: rain, the map, bridges.
function TownStore.Golem(): Model?
	local player = Players.LocalPlayer
	return if TownStore.IsHero() then tagged(player.UserId) else player.Character
end

-- The body a town stands on in the world; HostOf, but never the stage.
function TownStore.BodyOf(townId: number): Model?
	return tagged(townId)
end

-- The body a town lives on, while it is in the world. Asked for anew each time, so it is right after a respawn.
function TownStore.HostOf(townId: number): Model?
	-- The hero's game (HERO.md): while this player walks inside, their own kingdom stands on the stage there
	local hero = controllers.InsideController
	if hero and townId == Players.LocalPlayer.UserId and hero.IsInside() then
		local stage: Model? = hero.Host()
		if stage then
			return stage
		end
	end
	return tagged(townId)
end

function TownStore.MyHost(): Model?
	return TownStore.HostOf(Players.LocalPlayer.UserId)
end

-- Whether this player is on Battle Isle. False when there is no fighting mode.
function TownStore.IsFighting(): boolean
	if controllers.DeepController and controllers.DeepController.IsDeep() then
		return true -- the same screens hide underground as in a fight
	elseif controllers.ModeController and controllers.ModeController.IsOn() then
		return true -- and in a war (WAR.md)
	end
	local ask: (() -> boolean)? = controllers.BattleController and controllers.BattleController.IsFighting
	return ask ~= nil and ask() == true
end

-- Changes the picture of this player's own land, ahead of the server.
function TownStore.SetCells(grid: KingdomTypes.GridId, cells: string)
	local state = states[Players.LocalPlayer.UserId]
	local land = if state then state.Land[grid] else nil
	if state and land and land.Cells ~= cells then
		state.Land[grid] = { Cells = cells, Found = land.Found, Rock = land.Rock }
	end
end

function TownStore.SetMarks(marks: any)
	local state = states[Players.LocalPlayer.UserId]
	if state then
		state.Marks = marks
	end
end

function TownStore:Init(loaded: { [string]: any })
	controllers = loaded
end

function TownStore:Start()
	local me = Players.LocalPlayer.UserId
	Remotes.OnClientEvent("TownState", function(state: KingdomState)
		if type(state) ~= "table" or state.Land == nil then
			return
		end
		KingdomPatch.Fill(state)
		if state.TownId == me then
			saidMarks = state.Marks
			if TownStore.Predict then
				TownStore.Predict(state)
			end
		end
		states[state.TownId] = state
		TownStore.Changed:Fire(state.TownId, state)
	end)
	Remotes.OnClientEvent("TownChange", function(townId: number, patch: Patch)
		local state = states[townId]
		if state == nil then
			return -- the whole of it is still on its way
		end
		if townId ~= me then
			KingdomPatch.Apply(state, patch)
		else
			state.Marks = saidMarks
			KingdomPatch.Apply(state, patch)
			saidMarks = state.Marks
			if TownStore.Predict then
				TownStore.Predict(state, patch.Land or {})
				for id in patch.Land or {} do
					(patch.Land :: any)[id] = state.Land[id :: any]
				end
				-- Whoever draws the marks hears of all of them, strokes on their way and all; none left is news as well.
				-- With new land too: a cell that was dug is no longer marked, and the patch has no word for that.
				if patch.Marks or patch.Land then
					(patch :: any).Marks = state.Marks or {}
				end
			end
			if TownStore.Overlay then
				TownStore.Overlay(state, patch :: any)
			end
		end
		TownStore.Changed:Fire(townId, state, patch)
	end)
	Remotes.OnClientEvent("TownEvents", function(townId: number, events: { KingdomEvent })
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
