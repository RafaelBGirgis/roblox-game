--!strict
-- What a brush may change and where a building fits, as this player's screen sees it at once. The rules are those of
-- Shared/Grid, which the server uses too; what is added here is what the screen knows ahead of the server: marks for
-- digging that are still on their way. The server has the last word.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomRequestConfig = require(Shared.Config.KingdomRequestConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool
export type Marked = { [number]: boolean }

local OPEN = string.byte("1")

local CityLand = {}

function CityLand.IsCave(id: GridId): boolean
	return GridConfig.Grids[id].Kind == "Cave"
end

-- A timber floor over a cavern (STOREYS.md): nothing at first, and floor is laid there cell by cell.
function CityLand.IsStorey(id: GridId): boolean
	return (GridConfig.Grids[id] :: any).Kind == "Storey"
end

-- Rock that people dig: a cave seen from the front, or a cavern seen from above.
function CityLand.IsRock(id: GridId): boolean
	return GridConfig.Grids[id].Kind ~= "Deck" and not CityLand.IsStorey(id)
end

-- Ground where Clear leaves what lies underneath: a cavern's pools, or a storey's floor under its roads.
function CityLand.HasLayers(id: GridId): boolean
	return CityLand.IsStorey(id) or (GridConfig.Grids[id] :: any).Kind == "Cavern"
end

-- Digging and its opposite change the list of marks, not the land; so does the floor of a storey, which people lay.
function CityLand.Marks(tool: Tool, id: GridId?): boolean
	return tool == "Dig" or tool == "Unmark" or (tool == "Floor" and id ~= nil and CityLand.IsStorey(id))
end

function CityLand.CellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else Grid.Start(id)
end

-- The state with other land in one grid.
function CityLand.With(state: State, id: GridId, cells: string): State
	local copy = table.clone(state)
	copy.Land = table.clone(state.Land)
	local land = state.Land[id]
	copy.Land[id] =
		{ Cells = cells, Found = if land then land.Found else cells, Rock = if land then land.Rock else nil }
	return copy
end

function CityLand.Set(state: State, id: GridId): Marked
	local set: Marked = {}
	for _, cell in (state.Marks and state.Marks[id]) or {} do
		set[cell] = true
	end
	return set
end

-- Whether a stroke may change a cell; if not, why. No reason when there is nothing to change. As KingdomSim.CanPaint
-- without the price, and with the marks as the screen shows them: `marked` are those of the grid with every stroke that is
-- on its way, so that a stroke leaves its own cells alone. Without it the marks of the state count.
function CityLand.CanPaint(state: State, id: GridId, cell: number, tool: Tool, marked: Marked?): (boolean, string?)
	if not CityLand.Marks(tool, id) then
		return Grid.CanPaint(state, id, cell, tool)
	end
	local waits = (marked or CityLand.Set(state, id))[cell] == true
	if tool == "Unmark" then
		return waits, nil
	elseif waits or (tool == "Dig" and CityLand.IsStorey(id)) then
		return false, nil
	end
	return Grid.CanMark(state, id, cell)
end

type Area = { Left: number, Right: number, Bottom: number, Top: number }

-- First and last column, lowest and highest row that a building takes; may lie outside the grid.
function CityLand.Bounds(id: GridId, kind: string, plot: number, turn: number): Area
	local column, row = Grid.At(id, plot)
	local fit, hangs = CityConfig[kind].Fit, CityConfig[kind].Hangs
	if CityLand.IsCave(id) then
		local reach = (fit.W - 1) // 2
		local bottom = if hangs then row - fit.H + 1 else row
		return { Left = column - reach, Right = column + reach, Bottom = bottom, Top = bottom + fit.H - 1 }
	end
	local wide, deep = (fit.W - 1) // 2, (fit.D - 1) // 2
	if turn % 2 == 1 then
		wide, deep = deep, wide
	end
	return { Left = column - wide, Right = column + wide, Bottom = row - deep, Top = row + deep }
end

-- The cells of its bottom row that hang over nothing. Empty when it stands firmly, and for what hangs.
local function gaps(cells: string, id: GridId, kind: string, area: Area): { number }
	local list = {}
	if not CityConfig[kind].Hangs and area.Bottom > 1 then
		for column = area.Left, area.Right do
			local cell = Grid.Cell(id, column, area.Bottom)
			if string.byte(cells, cell) == OPEN and Grid.IsDug(cells, cell - Grid.Of(id).Columns) then
				table.insert(list, cell)
			end
		end
	end
	return list
end

-- The floor that is all a building lacks here, or nil when more than that is wrong.
function CityLand.FloorFor(state: State, id: GridId, kind: string, plot: number): { number }?
	if not CityLand.IsCave(id) or CityConfig[kind].Hangs or CityConfig[kind].Place == "Deck" then
		return nil
	end
	local area, cells = CityLand.Bounds(id, kind, plot, 0), CityLand.CellsOf(state, id)
	if area.Left < 1 or area.Bottom < 1 or area.Right > Grid.Of(id).Columns or area.Top > Grid.Of(id).Rows then
		return nil
	end
	local floor = gaps(cells, id, kind, area)
	if #floor == 0 then
		return nil
	end
	for _, cell in floor do
		cells = Grid.Set(cells, cell, "2")
	end
	return if Grid.Fits(CityLand.With(state, id, cells), id, kind, plot, 0) then floor else nil
end

-- How many cells have been dug since the golem was born; the hints of the first minutes go by it.
local counted: { [string]: { Cells: string, Count: number } } = {}
local function rockless(id: string, cells: string): number
	local kept = counted[id]
	if kept == nil or kept.Cells ~= cells then
		local _, count = string.gsub(cells, "[^0]", "")
		kept = { Cells = cells, Count = count }
		counted[id] = kept
	end
	return kept.Count
end
function CityLand.Dug(state: State): number
	local count = 0
	for _, id in Grid.Ids do
		if CityLand.IsRock(id) and state.Land[id] then
			count += rockless(id, state.Land[id].Cells) - rockless(id .. " start", Grid.Start(id))
		end
	end
	return math.max(0, count)
end

function CityLand.IsLearning(state: State): boolean
	return CityLand.Dug(state) < CityUiConfig.LearnCells
end

-- What the people ask for now stands outside
local function asksOutside(state: State): boolean
	local asked = if state.Request then KingdomRequestConfig[state.Request.Kind] else nil
	return asked ~= nil and asked.Grid ~= nil and not CityLand.IsRock(asked.Grid)
end

local function hasHouse(state: State): boolean
	for _, building in state.Buildings do
		if building.Kind == "House" and building.Progress >= 1 then
			return true
		end
	end
	return false
end

-- Whether the key "Outside" glows instead: until the first house stands
function CityLand.ShowsWayOut(state: State): boolean
	return asksOutside(state) and not hasHouse(state)
end

-- Whether the hint at the key "Inside" is still needed: the first house stands in a cave its player dug, so whoever has
-- one knows the way in. It rests while the people ask for something outside. `doorOffered`: "Go down" shows at the stair to
-- the Deep, right where the hint is, and goes first.
function CityLand.ShowsWayIn(state: State, doorOffered: boolean): boolean
	return not doorOffered and CityLand.IsLearning(state) and not asksOutside(state) and not hasHouse(state)
end

return CityLand
