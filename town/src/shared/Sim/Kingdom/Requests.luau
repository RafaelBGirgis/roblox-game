--!strict
-- What the people ask for: always one clear next goal (Config/KingdomRequestConfig).
local BattleConfig = require(script.Parent.Parent.Parent.Config.BattleConfig)
local BattleSim = require(script.Parent.Parent.BattleSim)
local BoardingSim = require(script.Parent.Parent.BoardingSim)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local DeepConfig = require(script.Parent.Parent.Parent.Config.DeepConfig)
local ExpeditionConfig = require(script.Parent.Parent.Parent.Config.ExpeditionConfig)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local KingdomRequestConfig = require(script.Parent.Parent.Parent.Config.KingdomRequestConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local StoreyConfig = require(script.Parent.Parent.Parent.Config.StoreyConfig)
local Storeys = require(script.Parent.Storeys)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)
local Trade = require(script.Parent.Parent.Trade)
local Types = require(script.Parent.Parent.Parent.Types)
local UnlockConfig = require(script.Parent.Parent.Parent.Config.UnlockConfig)
local Unlocks = require(script.Parent.Parent.Parent.Unlocks)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent

local Requests = {}

local requestOrder = Core.Ordered(KingdomRequestConfig)

-- What counts cells painted since they asked
local PAINTED: { [string]: boolean } = { Mark = true, Dig = true, Floor = true, Road = true, Water = true, Wall = true }

type Goal = { Name: string, Argument: string }
local goals: { [string]: Goal } = {}
for kind, request in KingdomRequestConfig do
	local name, argument = string.match(request.Goal, "^(%a+):(%w+)$")
	goals[kind] = { Name = name or request.Goal, Argument = argument or "" }
end

-- How far it is, and whether that is a total (true) or what this step added
local function measure(
	state: KingdomState,
	memory: Core.Memory,
	kind: string,
	sensors: Types.Sensors,
	dt: number
): (number, boolean)
	local goal = goals[kind]
	local name, argument = goal.Name, goal.Argument
	if name == "Build" then
		return Core.Count(state, argument), true
	elseif name == "People" then
		return state.MostPeople, true
	elseif name == "Rank" then
		return math.floor((state.People :: any)[argument] + 1e-6), true
	elseif name == "Rose" then
		local level, count = table.find(Core.Ranks, argument) or 1, 0
		for _, building in state.Buildings do
			count += if building.Kind == "House" and building.Level >= level then 1 else 0
		end
		return count, true
	elseif name == "Raised" then
		local level = 0
		for _, building in state.Buildings do
			level = if building.Kind == argument then math.max(level, building.Level) else level
		end
		return level, true
	elseif name == "Join" then
		return if Grid.Reached(state)[argument :: any] then 1 else 0, true
	elseif name == "Have" then
		return state.Goods[argument] or 0, true
	elseif name == "Castle" then
		return state.Castle.Rank, true
	elseif name == "Walls" then
		return state.Castle.Walls, true
	elseif name == "Moat" then
		return state.Castle.Moat, true
	elseif name == "Keep" then
		local level = 0
		for _, building in state.Buildings do
			level = if building.Kind == "Keep" and building.Progress >= 1 then building.Level else level
		end
		return level, true
	elseif PAINTED[name] then
		return memory.Painted[name] or 0, false
	elseif name == "Gain" then
		return memory.Gained[argument] or 0, false
	elseif name == "Feel" then
		local value = (sensors :: any)[argument]
		return if type(value) == "number" and value > TownConfig.FeelAbove then dt else 0, false
	elseif name == "Rest" then
		return if sensors.StillSeconds > 0 then math.min(dt, sensors.StillSeconds) else 0, false
	elseif name == "Friend" then
		return if sensors.Friend then dt else 0, false
	elseif name == "Sent" then
		return state.Totals.Expeditions + #state.Expeditions, true
	elseif name == "Storey" then
		return if state.Open[argument :: any] then 1 else 0, true
	elseif name == "Deep" then
		return state.Totals.Deepest, true
	elseif name == "Mined" then
		return state.Totals.Mined, true
	elseif name == "Power" then
		local levels = 0
		for _, level in state.Power do
			levels += level
		end
		return levels, true
	elseif name == "Wonder" then
		local count = 0
		for _, building in state.Buildings do
			count += if CityConfig[building.Kind].Culture and building.Progress >= 1 then 1 else 0
		end
		return count, true
	elseif name == "Army" then
		return BoardingSim.ArmySize(state.Army), true
	elseif name == "Traded" then
		return state.Totals.Caravans + #state.Trade.Caravans, true
	elseif name == "Fought" then
		return state.Totals.Fights, true
	elseif name == "Packed" then
		local levels = 0
		for _, level in state.Mass do
			levels += level
		end
		return levels, true
	elseif name == "Depth" then
		return state.Totals.Depth, true
	end
	return 0, false
end

-- False when the golem could not do this now, whatever they tried. The list asks for people before what needs them, so
-- this is rarely the case.
local function isPossible(state: KingdomState, memory: Core.Memory, kind: string): boolean
	local request, goal = KingdomRequestConfig[kind], goals[kind]
	if request.Grid and not state.Open[request.Grid] then
		return false
	elseif request.Place and not Unlocks.IsRegionOpen(state, UnlockConfig.Places[request.Place]) then
		return false -- the mist still lies over it
	elseif goal.Name == "Deep" and not Unlocks.IsOpen(state, "Deep") then
		return false
	elseif goal.Name == "Sent" then
		return (Core.Count(state, ExpeditionConfig.Hall)) > 0
	elseif goal.Name == "Army" then
		return (Core.Count(state, "Barracks")) > 0
	elseif goal.Name == "Traded" then
		return (Trade.CanTrade(state))
	elseif goal.Name == "Fought" then
		return Unlocks.IsOpen(state, "Battle") and BattleSim.FinishedCount(state) >= BattleConfig.Rules.MinBuildings
	elseif goal.Name == "Packed" then
		return Unlocks.IsOpen(state, "Mass")
	elseif goal.Name == "Depth" then
		return state.Totals.Deepest >= #DeepConfig.Levels
	elseif goal.Name == "Mined" or goal.Name == "Power" or (goal.Name == "Deep" and request.Amount > 1) then
		-- Whoever let the first way down lie is not asked for more of it
		return state.Totals.Deepest > 0
	elseif goal.Name == "Walls" or goal.Name == "Moat" or goal.Name == "Keep" or goal.Name == "Castle" then
		return (Core.Count(state, "Keep")) > 0
	elseif goal.Name == "Raised" then
		return (Core.Count(state, goal.Argument)) > 0
	elseif goal.Name == "Join" then
		return state.Open[goal.Argument :: any] == true
	elseif goal.Name == "Floor" then
		-- A cavern has no room above another: its floors only cover pools (CAVERNS.md)
		return not Grid.Shape(request.Grid or "Chest").Cavern
	elseif goal.Name == "Storey" then
		if not GridConfig.Caverns or state.MostPeople < StoreyConfig.AskFrom then
			return false
		end
		-- Only where they fit, and once the stores hold what they cost, or everybody would wait for them instead of growing
		local storey = goal.Argument :: any
		local asked = state.Request and state.Request.Kind == kind
		return state.Open[storey] == true
			or Storeys.HasPlace(state, storey) and (asked or (Core.CanPay(state, Storeys.Cost(storey))))
	elseif goal.Name == "Dig" or goal.Name == "Mark" then
		local rock = 0
		for _, id in Grid.Ids do
			if state.Open[id] and Grid.Of(id).Kind ~= "Deck" then
				local _, count = string.gsub(state.Land[id].Cells, "0", "")
				rock += count
			end
		end
		return rock + (memory.Painted.Dig or 0) >= request.Amount * 2
	elseif goal.Name == "Build" then
		local _, total = Core.Count(state, goal.Argument)
		return total >= request.Amount or state.MostPeople >= CityConfig[goal.Argument].People
	end
	return true
end

-- What one has to leave the town for. Whoever doesn't feel like it is soon asked something else.
local OUTINGS: { [string]: boolean } = {
	Feel = true,
	Gain = true,
	Friend = true,
	Rest = true,
	Sent = true,
	Deep = true,
	Mined = true,
	Power = true,
	Wonder = true,
	Traded = true,
	Fought = true,
	Depth = true,
}

-- The next of the list that is neither done, nor put off, nor out of reach
local function nextNew(state: KingdomState, memory: Core.Memory): string?
	for _, kind in requestOrder do
		if memory.Finished[kind] == nil and not memory.Later[kind] and isPossible(state, memory, kind) then
			return kind
		end
	end
	return nil
end

local function pick(state: KingdomState, memory: Core.Memory): string?
	local new = nextNew(state, memory)
	if new then
		return new
	end
	if memory.RequestWait > -TownConfig.RepeatGapSeconds then
		return nil
	end
	-- Everything new is done or out of reach. First what was put off, then the one they have not asked for the longest
	for _, kind in requestOrder do
		if memory.Finished[kind] == nil and memory.Later[kind] and isPossible(state, memory, kind) then
			return kind
		end
	end
	local best: string? = nil
	local oldest = math.huge
	for _, kind in requestOrder do
		local finished = memory.Finished[kind]
		if finished and KingdomRequestConfig[kind].Repeat and finished < oldest and isPossible(state, memory, kind) then
			best, oldest = kind, finished
		end
	end
	return best
end

function Requests.Step(
	state: KingdomState,
	memory: Core.Memory,
	sensors: Types.Sensors,
	dt: number,
	events: { KingdomEvent }
)
	-- A giant without a player cannot go anywhere, so nobody asks.
	if state.TownId < 0 then
		return
	end
	local open = state.Request
	if open and not isPossible(state, memory, open.Kind) then
		state.Request = nil
		open = nil
	end
	if open == nil then
		memory.RequestWait -= dt
		if memory.RequestWait <= 0 then
			local kind = pick(state, memory)
			if kind then
				memory.RequestAge = 0
				state.Request = { Id = state.NextId, Kind = kind, Progress = 0 }
				state.NextId += 1
				table.insert(events, { Kind = "RequestNew", Id = kind, Text = KingdomRequestConfig[kind].Text })
			end
		end
	else
		local config = KingdomRequestConfig[open.Kind]
		local amount, isTotal = measure(state, memory, open.Kind, sensors, dt)
		open.Progress = Core.Unit((if isTotal then 0 else open.Progress) + amount / config.Amount)
		memory.RequestAge += dt
		if
			(open.Progress < 0.5 or not OUTINGS[goals[open.Kind].Name])
			and memory.RequestAge
				> TownConfig.Kingdom.PutOffSeconds * (if OUTINGS[goals[open.Kind].Name]
					then 1
					else TownConfig.Kingdom.PutOffPatience)
		then
			-- Only if there is something else to ask
			memory.RequestAge = 0
			memory.Later[open.Kind] = true
			if nextNew(state, memory) then
				state.Request = nil
			else
				memory.Later[open.Kind] = nil
			end
		elseif open.Progress >= 1 - 1e-6 then
			memory.Later[open.Kind] = nil
			memory.FinishedCount += 1
			memory.Finished[open.Kind] = memory.FinishedCount
			memory.RequestWait = TownConfig.RequestGapSeconds
			state.Request = nil
			for good, reward in config.Reward do
				state.Goods[good] += reward -- more than the stores hold, if need be: a present is never lost
			end
			state.Coins += config.Coins
			table.insert(events, { Kind = "RequestDone", Id = open.Kind, Text = config.Done })
			if open.Kind == "HoldStill" then
				Core.TellOnce(state, events, "SoupNight", "Soup Night: not one bowl was dropped.")
			end
		end
	end
end

return table.freeze(Requests)
