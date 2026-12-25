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

export type Plan = { Id: number, Kind: string, Grid: GridId, Plot: number, Turn: number }
export type Cover = { Homes: { number }, Fresh: number }

-- after the join: KingdomSim, KingdomState, TownConfig.Kingdom.Planning and RemoteConfig know all of this themselves.
-- Then these three casts go, and with them `stateOf`.
local Sim = KingdomSim :: any
local Planning = (TownConfig.Kingdom :: any).Planning :: { MostPlans: number, MostRow: number }
local Limits = RemoteConfig :: any
local function stateOf(state: State): { Plans: { Plan }?, PlansWait: boolean? }
	return state :: any
end

local NONE: { Plan } = {}
table.freeze(NONE)

local CityRules = {}

CityRules.MostPlans = Planning.MostPlans
CityRules.MostRow = Planning.MostRow

-- In the order they were planned.
function CityRules.Plans(state: State): { Plan }
	return stateOf(state).Plans or NONE
end

-- True while plans are only laid out and nothing of them is built.
function CityRules.Waits(state: State): boolean
	return stateOf(state).PlansWait == true
end

-- A copy of the state that shows its plans as sites (CityPlans.Foresee) has them only there.
function CityRules.AsSites(copy: State)
	stateOf(copy).Plans = nil
end

function CityRules.CanPlan(state: State, kind: string, grid: GridId, plot: number, turn: number): (boolean, string?)
	return Sim.CanPlan(state, kind, grid, plot, turn)
end

function CityRules.CanMove(state: State, id: number, grid: GridId, plot: number, turn: number): (boolean, string?)
	return Sim.CanMove(state, id, grid, plot, turn)
end

-- The homes a service would reach from there, and how many of them have none yet.
function CityRules.Cover(state: State, kind: string, grid: GridId, plot: number, turn: number): Cover
	return Sim.Cover(state, kind, grid, plot, turn)
end

-- The services that would reach a house there.
function CityRules.Around(state: State, grid: GridId, plot: number, turn: number): { [string]: boolean }
	return Sim.Around(state, grid, plot, turn)
end

-- How often a remote may be called, and in how many seconds.
function CityRules.Limit(name: string): (number, number)
	local limit = Limits[name] or RemoteConfig.Build
	return limit.MaxCalls or 8, limit.WindowSeconds or 2
end

return CityRules
