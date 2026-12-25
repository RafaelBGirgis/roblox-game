--!strict
-- What a brush may change and where a building fits, as this player's screen sees it at once: caves with floors ("2") and
-- rock that is only marked for digging. The server has the last word. Where Shared/Grid knows about floors itself, it is asked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool
export type Marked = { [number]: boolean }

local ROCK, OPEN, FLOOR = 48, 49, 50
local KNOWS_FLOORS = (Grid :: any).IsDug ~= nil

local CityLand = {}

function CityLand.IsCave(id: GridId): boolean
	return GridConfig.Grids[id].Kind == "Cave"
end

function CityLand.IsDug(cells: string, cell: number): boolean
	local byte = string.byte(cells, cell)
	return byte ~= nil and byte ~= ROCK
end

-- Digging and its opposite change the list of marks, not the land.
function CityLand.Marks(tool: Tool): boolean
	return tool == "Dig" or tool == "Unmark"
end

-- The character a brush leaves; for "Dig" what is there once the people are done.
function CityLand.Leaves(id: GridId, tool: Tool): string
	if CityLand.IsCave(id) then
		return if tool == "Fill" then "0" elseif tool == "Floor" then "2" else "1"
	end
	return Grid.Leaves(tool)
end

function CityLand.CellsOf(state: State, id: GridId): string
	local land = state.Land[id]
	return if land then land.Cells else Grid.Start(id)
end

-- The state with other land in one grid.
function CityLand.With(state: State, id: GridId, cells: string): State
	local copy = table.clone(state)
	copy.Land = table.clone(state.Land)
	copy.Land[id] = { Cells = cells, Found = if state.Land[id] then state.Land[id].Found else cells }
	return copy
end

function CityLand.Set(state: State, id: GridId): Marked
	local set: Marked = {}
	for _, cell in (state.Marks and state.Marks[id]) or {} do
		set[cell] = true
	end
	return set
end

-- How much is still to be dug, on all of the golem.
function CityLand.Count(state: State): number
	local count = 0
	for _, list in state.Marks or {} do
		count += #list
	end
	return count
end

-- What stands on this rock or hangs from it, and would lose its hold.
local function holds(state: State, id: GridId, cell: number): string?
	local columns, count = Grid.Of(id).Columns, Grid.Count(id)
	local above, below = cell + columns, cell - columns
	local standing = if above <= count then Grid.BuildingAt(id, state.Buildings, above) else nil
	if standing and not CityConfig[standing.Kind].Hangs then
		if string.byte(CityLand.CellsOf(state, id), above) ~= FLOOR then
			return CityConfig[standing.Kind].Name
		end
	end
	local hanging = if below >= 1 then Grid.BuildingAt(id, state.Buildings, below) else nil
	return if hanging and CityConfig[hanging.Kind].Hangs then CityConfig[hanging.Kind].Name else nil
end

-- Whether a stroke may change a cell; if not, why. No reason when there is nothing to change. `marked` saves looking the
-- marks of the grid up for every cell.
function CityLand.CanPaint(state: State, id: GridId, cell: number, tool: Tool, marked: Marked?): (boolean, string?)
	if not CityLand.IsCave(id) then
		if tool == "Unmark" or tool == "Floor" then
			return false, nil
		end
		return Grid.CanPaint(state, id, cell, tool)
	elseif not Grid.IsCell(id, cell) or tool == "Road" or tool == "Water" or tool == "Wall" then
		return false, nil
	elseif state.Open[id] ~= true then
		local grid = GridConfig.Grids[id]
		return false, `The {grid.Name} opens when {grid.People} people live here.`
	end
	local now = string.byte(CityLand.CellsOf(state, id), cell)
	if tool == "Dig" or tool == "Unmark" then
		local waits = (marked or CityLand.Set(state, id))[cell] == true
		if tool == "Unmark" then
			return waits, nil
		elseif waits or now ~= ROCK then
			return false, nil
		end
		local held = holds(state, id, cell)
		return held == nil, if held then `That holds up the {held}.` else nil
	elseif KNOWS_FLOORS then
		return Grid.CanPaint(state, id, cell, tool)
	end
	if tool == "Fill" and now == ROCK or tool == "Floor" and now ~= OPEN or tool == "Clear" and now ~= FLOOR then
		return false, nil
	elseif Grid.IsHeart(id, cell) then
		return false, "Your heart needs that space."
	elseif Grid.IsWay(id, cell) then
		return false, "People need that way."
	end
	local standing = Grid.BuildingAt(id, state.Buildings, cell)
	if standing then
		return false,
			if tool == "Clear"
				then `The {CityConfig[standing.Kind].Name} stands on that.`
				else `The {CityConfig[standing.Kind].Name} is in the way.`
	end
	return true, nil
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
			if string.byte(cells, cell) == OPEN and CityLand.IsDug(cells, cell - Grid.Of(id).Columns) then
				table.insert(list, cell)
			end
		end
	end
	return list
end

function CityLand.Fits(state: State, id: GridId, kind: string, plot: number, turn: number): (boolean, string?)
	local config = CityConfig[kind]
	if KNOWS_FLOORS or not CityLand.IsCave(id) or config.Place == "Deck" or state.Open[id] ~= true then
		return Grid.Fits(state, id, kind, plot, turn)
	end
	local area, cells = CityLand.Bounds(id, kind, plot, turn), CityLand.CellsOf(state, id)
	local columns, rows = Grid.Of(id).Columns, Grid.Of(id).Rows
	if area.Left < 1 or area.Bottom < 1 or area.Right > columns or area.Top > rows then
		return false, "Dig a bigger space for that."
	end
	for row = area.Bottom, area.Top do
		for column = area.Left, area.Right do
			local cell = Grid.Cell(id, column, row)
			if not CityLand.IsDug(cells, cell) then
				return false, "Dig a bigger space for that."
			elseif Grid.IsHeart(id, cell) then
				return false, "Your heart needs that space."
			elseif Grid.IsWay(id, cell) then
				return false, "People need that way."
			elseif Grid.BuildingAt(id, state.Buildings, cell) then
				return false, "Something already stands there."
			end
		end
	end
	if config.Hangs then
		for column = area.Left, area.Right do
			if area.Top < rows and CityLand.IsDug(cells, Grid.Cell(id, column, area.Top + 1)) then
				return false, "That has to hang from the rock."
			end
		end
	elseif #gaps(cells, id, kind, area) > 0 then
		return false, "There is no floor under it."
	end
	return true, nil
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
	return if CityLand.Fits(CityLand.With(state, id, cells), id, kind, plot, 0) then floor else nil
end

-- How many cells have been dug since the golem was born; the hints of the first minutes go by it.
local counted: { [string]: { Cells: string, Count: number } } = {}
local function rockless(id: string, cells: string): number
	local kept = counted[id]
	if kept == nil or kept.Cells ~= cells then
		local _, count = string.gsub(cells, "[12]", "")
		kept = { Cells = cells, Count = count }
		counted[id] = kept
	end
	return kept.Count
end
function CityLand.Dug(state: State): number
	local count = 0
	for _, id in Grid.Ids do
		if CityLand.IsCave(id) and state.Land[id] then
			count += rockless(id, state.Land[id].Cells) - rockless(id .. " start", Grid.Start(id))
		end
	end
	return math.max(0, count)
end

function CityLand.IsLearning(state: State): boolean
	return CityLand.Dug(state) < CityUiConfig.LearnCells
end

return CityLand
