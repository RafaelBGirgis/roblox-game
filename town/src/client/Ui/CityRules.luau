--!strict
-- The rules of city planning as the screens ask for them: plans, moving, and what a place is worth (KINGDOM.md, "City
-- planning"). Everything the rules and the screens were written apart for goes through here, and nowhere else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local TownConfig = require(Shared.Config.TownConfig)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

export type Plan = KingdomTypes.Plan
export type Cover = { Homes: { number }, Fresh: number }

local NONE: { Plan } = {}
table.freeze(NONE)

local CityRules = {}

CityRules.MostPlans = TownConfig.Kingdom.Planning.MostPlans
CityRules.MostRow = TownConfig.Kingdom.Planning.MostRow

-- In the order they were planned.
function CityRules.Plans(state: State): { Plan }
	return state.Plans or NONE
end

-- True while plans are only laid out and nothing of them is built.
function CityRules.Waits(state: State): boolean
	return state.PlansWait == true
end

-- A copy of the state that shows its plans as sites (CityPlans.Foresee) has them only there.
function CityRules.AsSites(copy: State)
	copy.Plans = nil
end

function CityRules.CanPlan(state: State, kind: string, grid: GridId, plot: number, turn: number): (boolean, string?)
	return KingdomSim.CanPlan(state, kind, grid, plot, turn)
end

function CityRules.CanMove(state: State, id: number, grid: GridId, plot: number, turn: number): (boolean, string?)
	return KingdomSim.CanMove(state, id, grid, plot, turn)
end

-- The homes a service would reach from there, and how many of them have none yet. `moving` is the building in
-- the hand, which serves nobody from where it stood.
function CityRules.Cover(state: State, kind: string, grid: GridId, plot: number, turn: number, moving: number?): Cover
	return KingdomSim.Cover(state, kind, grid, plot, turn, moving)
end

-- The services that would reach a house there.
function CityRules.Around(state: State, grid: GridId, plot: number, turn: number): { [string]: boolean }
	return KingdomSim.Around(state, grid, plot, turn)
end

-- How often a remote may be called, and in how many seconds.
function CityRules.Limit(name: string): (number, number)
	local limit = (RemoteConfig :: any)[name] or RemoteConfig.Build
	return limit.MaxCalls or 8, limit.WindowSeconds or 2
end

return CityRules
