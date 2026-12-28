--!strict
-- The round brush of the caverns (CARVING.md) as the player sees it: at once. A stroke is a line of points; what it does
-- is worked out with the server's own rules (KingdomSim.Carve) on a copy of the kingdom, laid over what the server last
-- said, and sent inside the remote's limits. The server's word always wins: what it does not agree to goes away again.
-- TownStore keeps the plain truth; `Foresee` and `Overlay` lay what is on its way over it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Carve = require(Shared.Carve)
local CarveConfig = require(Shared.Config.CarveConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Core = require(Shared.Sim.Kingdom.Core)
local Grid = require(Shared.Grid)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local UiConfig = require(Shared.Config.UiConfig)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.CarveTool
type Lists = { [GridId]: { number } }
type Set = { [number]: boolean }

-- Nooks that a stroke changes: marked to be dug or no longer, to be raised or no longer, and rock again
type Change = { Dig: { number }, NoDig: { number }, Raise: { number }, NoRaise: { number }, Fill: { number } }
type Op = {
	Grid: GridId,
	Tool: Tool,
	Points: { Vector2 },
	Radius: number,
	Change: Change,
	Rock: string, -- before it; "" for an undo
	SentAt: number?,
	Told: boolean?, -- the server will say why not all of it could be, which is no refusal
	Stroke: Stroke?,
}
-- What one key press of undo takes back. A long one goes to the server in several parts.
export type Stroke = { Grid: GridId, Tool: Tool, Radius: number, Parts: { { Vector2 } }, Changes: { Change } }

export type Actions = {
	Send: (grid: GridId, tool: Tool, points: { Vector2 }, radius: number) -> (),
	Show: (grid: GridId, filled: { number }) -> (), -- something looks different now; `filled`: nooks that are rock again
	Lost: () -> (), -- the server never agreed to a stroke, and it is gone again
	Kept: (stroke: Stroke) -> (), -- a stroke is done and can be undone
}

local REMOTE = RemoteConfig.Carve
local WINDOW = (REMOTE.WindowSeconds or 2) + 0.2
local MAX_CALLS = (REMOTE.MaxCalls or 14) - 1 -- one to spare for uneven networks
local ROCK = string.byte("0")
local SETTLE = 0.3 -- so long an undo waits for a word from the server that may be older than itself

local CityCarve = {}

-- The tools that are a free stroke in a cavern
local FREE: { [string]: boolean } = { Dig = true, Raise = true, Fill = true, Unmark = true }
function CityCarve.Takes(grid: GridId, tool: string): boolean
	return FREE[tool] == true and Carve.Is(grid)
end

-- The ground of a building as a line for the smallest brush, there and back through its rows.
function CityCarve.Over(id: GridId, kind: string, plot: number, turn: number): { Vector2 }
	local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
	for _, cell in Grid.Footprint(id, kind, plot, turn) do
		local column, row = Grid.At(id, cell)
		left, right = math.min(left, column), math.max(right, column)
		bottom, top = math.min(bottom, row), math.max(top, row)
	end
	local places = {}
	for row = bottom, top do
		local there, on = Vector2.new(left - 0.5, row - 0.5), Vector2.new(right - 0.5, row - 0.5)
		local back = (row - bottom) % 2 == 1
		table.insert(places, if back then on else there)
		if left ~= right then
			table.insert(places, if back then there else on)
		end
	end
	return places
end

-- Some cells as a line for the smallest brush, row by row.
function CityCarve.Through(id: GridId, cells: { number }): { Vector2 }
	local places: { Vector2 } = {}
	local sorted = table.clone(cells)
	table.sort(sorted)
	for _, cell in sorted do
		local column, row = Grid.At(id, cell)
		table.insert(places, Vector2.new(column - 0.5, row - 0.5))
	end
	return places
end

-- Whether people are to raise the ceiling over all of these cells already.
function CityCarve.Raises(state: State, id: GridId, cells: { number }): boolean
	local waiting: { [number]: boolean } = {}
	for _, nook in if state.Raising then state.Raising[id] or {} else {} do
		waiting[nook] = true
	end
	for _, cell in cells do
		local any = false -- not all of its corners need to be low
		for _, nook in { Carve.NooksOf(id, cell) } do
			any = any or waiting[nook] == true
		end
		if not any then
			return false
		end
	end
	return true
end

-- What is all that a building lacks at a place of a cavern: rock to be dug away, or a higher ceiling; and whether people
-- are to do that already. nil when it stands there as it is, and when more than that is wrong: then the third result says
-- what is in the way besides the rock.
function CityCarve.Room(
	state: State,
	id: GridId,
	kind: string,
	plot: number,
	turn: number,
	level: number
): ("Dig" | "Roof" | nil, boolean, string?)
	if not Carve.Is(id) or state.Open[id] ~= true then
		return nil, false, nil
	end
	local rock = Carve.Rock(id, state.Land[id])
	local needed = Carve.Tall(kind, level)
	local cells = Grid.Footprint(id, kind, plot, turn)
	local dig: { number }, low: { number } = {}, {}
	for _, cell in cells do
		for _, nook in { Carve.NooksOf(id, cell) } do
			local now = Carve.LevelAt(rock, nook)
			if now == 0 then
				table.insert(dig, nook)
			elseif now < needed then
				table.insert(low, nook)
			end
		end
	end
	if #cells == 0 or #dig + #low == 0 then
		return nil, false, nil
	elseif level == 1 then
		-- With the room there, would it stand?
		local copy = table.clone(state)
		copy.Land = table.clone(state.Land)
		local land = table.clone(state.Land[id])
		copy.Land[id] = land
		Carve.Put(id, land, Carve.Lift(id, Carve.Set(rock, dig, needed), cells, needed))
		local fits, reason = Grid.Fits(copy, id, kind, plot, turn)
		if not fits then
			return nil, false, reason
		end
	end
	local lists = if #dig > 0 then state.Carving else state.Raising
	local waiting: { [number]: boolean } = {}
	for _, nook in if lists then lists[id] or {} else {} do
		waiting[nook] = true
	end
	local waits = true
	for _, nook in if #dig > 0 then dig else low do
		waits = waits and waiting[nook] == true
	end
	return if #dig > 0 then "Dig" else "Roof", waits, nil
end

-- What is to be done about the ceiling over a building that wants its next level, on a cavern's own ground or on a floor above
-- it: the cavern whose ceiling can be raised for it, and whether people are to do that already. nil when raising doesn't
-- help, such as under another floor.
function CityCarve.Lifting(
	state: State,
	id: GridId,
	kind: string,
	plot: number,
	turn: number,
	level: number
): (GridId?, boolean)
	local cavern = Carve.CavernOf(id)
	local why, wanted = Carve.TooLow(id, state.Land[id], kind, level, plot, turn, state)
	if cavern == nil or why == nil then
		return nil, false
	end
	local rock = Carve.Rock(cavern, state.Land[cavern])
	local cells = Grid.Footprint(id, kind, plot, turn)
	if why ~= Carve.RaiseFirst(Carve.Lowest(cavern, rock, cells), wanted) then
		return nil, false
	end
	local waiting: { [number]: boolean } = {}
	for _, nook in if state.Raising then state.Raising[cavern] or {} else {} do
		waiting[nook] = true
	end
	for _, cell in cells do
		for _, nook in { Carve.NooksOf(cavern, cell) } do
			if Carve.LevelAt(rock, nook) < wanted and not waiting[nook] then
				return cavern, false
			end
		end
	end
	return cavern, true
end

local function nothing(): Change
	return { Dig = {}, NoDig = {}, Raise = {}, NoRaise = {}, Fill = {} }
end

local function setOf(list: { number }): Set
	local set: Set = {}
	for _, nook in list do
		set[nook] = true
	end
	return set
end

local function listOf(lists: Lists?, id: GridId): { number }
	return if lists then lists[id] or {} else {}
end

-- A copy of the kingdom in which one cavern may be changed.
local function apart(state: State, id: GridId): State
	local copy = table.clone(state)
	copy.Land = table.clone(state.Land)
	copy.Land[id] = table.clone(state.Land[id])
	copy.Marks = if state.Marks then table.clone(state.Marks) else nil
	copy.Carving = if state.Carving then table.clone(state.Carving) else nil
	copy.Raising = if state.Raising then table.clone(state.Raising) else nil
	return copy
end

-- What a stroke would do. Returns the change, how many nooks it is about, and the server's words about it.
local function try(state: State, id: GridId, tool: Tool, points: { Vector2 }, radius: number): (Change, number, string?)
	local copy = apart(state, id)
	local count, reason = KingdomSim.Carve(copy, id, tool, points, radius)
	local kept = Core.Memory(copy).Strokes[id]
	local done = if kept then kept[#kept] else nil
	if count == 0 or done == nil then
		return nothing(), 0, reason
	end
	return {
		Dig = done.Marked,
		NoDig = done.Unmarked,
		Raise = done.Raising,
		NoRaise = done.Lowered,
		Fill = done.Filled,
	},
		count,
		reason
end

-- The lists with a change laid over them. Lists are never changed in place: whoever draws them compares.
local function with(list: { number }, on: { number }, off: { number }, allowed: (nook: number) -> boolean): { number }
	local gone, known, new = setOf(off), {} :: Set, {}
	for _, nook in list do
		if not gone[nook] then
			known[nook] = true
			table.insert(new, nook)
		end
	end
	for _, nook in on do
		if not known[nook] and allowed(nook) then
			known[nook] = true
			table.insert(new, nook)
		end
	end
	return new
end

local function put(lists: Lists?, id: GridId, list: { number }): Lists?
	local copy: Lists = if lists then table.clone(lists) else {}
	copy[id] = (if #list > 0 then list else nil) :: any
	return if next(copy) then copy else nil
end

-- Lays a change over a state whose tables are its own (`apart`).
local function lay(state: State, id: GridId, change: Change, before: string)
	local land = state.Land[id]
	local rock = Carve.Rock(id, land)
	if #change.Fill > 0 then
		local shut: { number } = {}
		for _, nook in change.Fill do
			if string.byte(rock, nook) ~= ROCK then
				table.insert(shut, nook)
			end
		end
		if #shut > 0 then
			Carve.Put(id, land, Carve.Set(rock, shut, 0))
			rock = Carve.Rock(id, land)
		end
	end
	local was = listOf(state.Carving, id)
	if #change.Dig + #change.NoDig > 0 then
		local list = with(was, change.Dig, change.NoDig, function(nook)
			return string.byte(rock, nook) == ROCK
		end)
		state.Carving = put(state.Carving, id, list)
		-- The marked cells follow from the nooks; those of a stroke by cells that is still on its way stay
		local old, cells = setOf(Carve.CellsOf(id, was)), Carve.CellsOf(id, list)
		for _, cell in listOf(state.Marks, id) do
			if not old[cell] then
				table.insert(cells, cell)
			end
		end
		state.Marks = put(state.Marks, id, cells)
	end
	if #change.Raise + #change.NoRaise > 0 then
		state.Raising = put(
			state.Raising,
			id,
			with(listOf(state.Raising, id), change.Raise, change.NoRaise, function(nook)
				local now = Carve.LevelAt(rock, nook)
				return now > 0 and (before == "" or now == Carve.LevelAt(before, nook))
			end)
		)
	end
end

-- The other way round, for a stroke that is taken back. What has been dug by now is filled by the server.
local function back(change: Change): Change
	local dig = table.clone(change.NoDig)
	table.move(change.Fill, 1, #change.Fill, #dig + 1, dig)
	return { Dig = dig, NoDig = change.Dig, Raise = change.NoRaise, NoRaise = change.Raise, Fill = {} }
end

function CityCarve.new(actions: Actions)
	local carve = {}
	local ops: { Op } = {} -- what the server has not said anything about yet, oldest first
	local calls: { number } = {}
	local undo: { Stroke } = {}
	local redo: { Stroke } = {}
	-- The stroke being drawn: its parts that are done, and the line of the one that is not
	local current: Stroke? = nil
	local line: { Vector2 } = {}
	local tail: Vector2? = nil -- where the finger is, if that is too near to the last point to be one of its own
	local drawn: Change = nothing()
	local reason: string? = nil
	local count = 0
	local before = ""

	local function overlay(state: State, id: GridId, drawing: boolean): State
		local copy: State? = nil
		for _, op in ops do
			if op.Grid == id then
				copy = copy or apart(state, id)
				lay(copy :: State, id, op.Change, op.Rock)
			end
		end
		if drawing and current and current.Grid == id then
			copy = copy or apart(state, id)
			lay(copy :: State, id, drawn, before)
		end
		return copy or state
	end

	-- A stroke ------------------------------------------------------------------------------------------------------------

	local function points(): { Vector2 }
		local list = table.clone(line)
		if tail then
			table.insert(list, tail)
		end
		return list
	end

	local function look(state: State)
		local stroke = current
		if stroke == nil then
			return
		end
		local seen = overlay(state, stroke.Grid, false)
		if stroke.Tool == "Fill" then
			-- What may not be filled is only known at the end: asking for every point of a stroke takes too long
			drawn, count, reason = nothing(), 0, nil
			local rock = Carve.Rock(stroke.Grid, seen.Land[stroke.Grid])
			local marked = setOf(listOf(seen.Carving, stroke.Grid))
			for _, nook in Carve.Stroke(stroke.Grid, points(), stroke.Radius) do
				if marked[nook] then
					table.insert(drawn.NoDig, nook)
					count += 1
				elseif string.byte(rock, nook) ~= ROCK then
					count += 1
				end
			end
		else
			drawn, count, reason = try(seen, stroke.Grid, stroke.Tool, points(), stroke.Radius)
		end
		before = Carve.Rock(stroke.Grid, seen.Land[stroke.Grid])
	end

	-- Hands the line so far to the server. Returns how many nooks it changes, and what there is to say about it.
	local function commit(state: State): (number, string?)
		local stroke = current
		if stroke == nil or (#line == 0 and tail == nil) then
			return 0, nil
		end
		local id, list = stroke.Grid, points()
		local seen = overlay(state, id, false)
		local change, changed, why = try(seen, id, stroke.Tool, list, stroke.Radius)
		if changed > 0 then
			table.insert(ops, {
				Grid = id,
				Tool = stroke.Tool,
				Points = list,
				Radius = stroke.Radius,
				Change = change,
				Rock = Carve.Rock(id, seen.Land[id]),
				Told = why ~= nil,
				Stroke = stroke,
			})
			table.insert(stroke.Parts, list)
			table.insert(stroke.Changes, change)
		end
		line, tail, drawn = {}, nil, nothing()
		return changed, why
	end

	function carve.Begin(id: GridId, tool: Tool, radius: number)
		if not Carve.Is(id) then
			return -- only a cavern has rock
		end
		current = { Grid = id, Tool = tool, Radius = radius, Parts = {}, Changes = {} }
		line, tail, drawn, count, reason = {}, nil, nothing(), 0, nil
	end

	function carve.Drawing(): Stroke?
		return current
	end

	-- About how many cells the stroke is about so far, and what is wrong with it.
	function carve.Count(): (number, string?)
		local nooks = count
		local stroke = current
		for _, change in if stroke then stroke.Changes else {} do
			for _, list in change :: any do
				nooks += #list
			end
		end
		return math.ceil(nooks / 4), if nooks == 0 then reason else nil
	end

	-- The nooks that a stroke of "Fill" covers, for who draws them: it is done when the finger goes up.
	function carve.Covered(state: State): { number }
		local stroke = current
		if stroke == nil or stroke.Tool ~= "Fill" then
			return {}
		end
		local rock = Carve.Rock(stroke.Grid, state.Land[stroke.Grid])
		local list = {}
		for _, nook in Carve.Stroke(stroke.Grid, points(), stroke.Radius) do
			if string.byte(rock, nook) ~= ROCK then
				table.insert(list, nook)
			end
		end
		return list
	end

	-- The finger is at a place now, in cells from the grid's corner.
	function carve.To(place: Vector2, state: State)
		local stroke = current
		if stroke == nil then
			return
		end
		local shape = Carve.Shape(stroke.Grid)
		local beyond = CarveConfig.Beyond
		place = Carve.Snap(
			Vector2.new(
				math.clamp(place.X, -beyond, shape.Columns / 2 + beyond),
				math.clamp(place.Y, -beyond, shape.Rows / 2 + beyond)
			)
		)
		if place == (tail or line[#line]) then
			return
		end
		local last = line[#line]
		if last and (place - last).Magnitude < CityUiConfig.Carve.Apart then
			tail = place
		else
			tail = nil
			table.insert(line, place)
		end
		local long = 0
		for index = 2, #line do
			long += (line[index] - line[index - 1]).Magnitude
		end
		if #line >= CarveConfig.MostPoints - 1 or long >= CarveConfig.MostLength * 0.75 then
			commit(state)
			table.insert(line, place) -- the next part goes on where this one ends
		end
		look(state)
		actions.Show(stroke.Grid, {})
	end

	-- The stroke is done. Returns about how many cells it changed, what there is to say about it, and the cells that
	-- are to be dug.
	function carve.End(state: State): (number, string?, { number })
		local stroke = current
		if stroke == nil then
			return 0, nil, {}
		end
		local _, why = commit(state)
		current = nil
		local nooks = 0
		local filled: { number }, dig: { number } = {}, {}
		for _, change in stroke.Changes do
			for _, list in change :: any do
				nooks += #list
			end
			table.move(change.Fill, 1, #change.Fill, #filled + 1, filled)
			table.move(change.Dig, 1, #change.Dig, #dig + 1, dig)
		end
		if nooks > 0 then
			table.clear(redo)
			table.insert(undo, stroke)
			actions.Kept(stroke)
		end
		count, reason = 0, nil -- said: the next look is at a brush that has done nothing yet
		actions.Show(stroke.Grid, filled)
		return math.ceil(nooks / 4), why, Carve.CellsOf(stroke.Grid, dig)
	end

	-- Drops a stroke that was never meant, such as the first finger of a pinch.
	function carve.Cancel()
		local stroke = current
		current, line, tail, drawn, count, reason = nil, {}, nil, nothing(), 0, nil
		if stroke == nil then
			return
		end
		if #stroke.Parts > 0 then
			table.insert(undo, stroke) -- some of it is on its way already
			carve.Undo(stroke.Grid)
			table.remove(redo)
		end
		actions.Show(stroke.Grid, {})
	end

	-- A whole stroke at once, such as the room that a building needs over it.
	function carve.Draw(
		id: GridId,
		tool: Tool,
		places: { Vector2 },
		radius: number,
		state: State
	): (number, string?, { number })
		carve.Begin(id, tool, radius)
		for _, place in places do
			carve.To(place, state)
		end
		return carve.End(state)
	end

	-- Undo --------------------------------------------------------------------------------------------------------------------

	-- The last stroke on a grid that the server still remembers: it keeps so many of each cavern.
	local function lastOn(list: { Stroke }, id: GridId): number?
		local parts = 0
		for index = #list, 1, -1 do
			if list[index].Grid == id then
				return if parts + #list[index].Parts <= CarveConfig.UndoStrokes then index else nil
			end
		end
		return nil
	end

	-- Strokes the server has forgotten can't be taken back here either.
	local function trim(id: GridId)
		local parts = 0
		for index = #undo, 1, -1 do
			if undo[index].Grid == id then
				parts += #undo[index].Parts
				if parts > CarveConfig.UndoStrokes then
					table.remove(undo, index)
				end
			end
		end
	end

	function carve.CanUndo(id: GridId): boolean
		trim(id)
		return lastOn(undo, id) ~= nil
	end

	function carve.CanRedo(id: GridId): boolean
		return lastOn(redo, id) ~= nil
	end

	function carve.Undo(id: GridId): boolean
		trim(id)
		local index = lastOn(undo, id)
		if index == nil then
			return false
		end
		local stroke = table.remove(undo, index) :: Stroke
		for part = #stroke.Parts, 1, -1 do
			table.insert(ops, {
				Grid = id,
				Tool = "Undo" :: Tool,
				Points = {},
				Radius = 1,
				Change = back(stroke.Changes[part]),
				Rock = "",
			})
		end
		table.insert(redo, stroke)
		actions.Show(id, {})
		return true
	end

	function carve.Redo(id: GridId, state: State): boolean
		local index = lastOn(redo, id)
		if index == nil then
			return false
		end
		local stroke = table.remove(redo, index) :: Stroke
		local rest = table.clone(redo)
		carve.Begin(id, stroke.Tool, stroke.Radius)
		for _, part in stroke.Parts do
			line, tail = table.clone(part), nil
			commit(state)
		end
		local cells = carve.End(state)
		redo = rest -- a stroke that is new empties the list, this one does not
		return cells > 0
	end

	-- The server ----------------------------------------------------------------------------------------------------------

	-- Whether what the server says has a change in it. Most of it is enough: people dig on meanwhile.
	local function met(op: Op, state: State): boolean
		local land = state.Land[op.Grid]
		if land == nil then
			return true
		end
		local rock = Carve.Rock(op.Grid, land)
		local dig, raise = setOf(listOf(state.Carving, op.Grid)), setOf(listOf(state.Raising, op.Grid))
		local all, there = 0, 0
		local function see(list: { number }, holds: (nook: number) -> boolean)
			for _, nook in list do
				all += 1
				there += if holds(nook) then 1 else 0
			end
		end
		see(op.Change.Dig, function(nook)
			return dig[nook] or string.byte(rock, nook) ~= ROCK
		end)
		see(op.Change.NoDig, function(nook)
			return not dig[nook]
		end)
		see(op.Change.Raise, function(nook)
			return raise[nook] or op.Rock == "" or Carve.LevelAt(rock, nook) > Carve.LevelAt(op.Rock, nook)
		end)
		see(op.Change.NoRaise, function(nook)
			return not raise[nook]
		end)
		see(op.Change.Fill, function(nook)
			return string.byte(rock, nook) == ROCK
		end)
		return there >= all / 2
	end

	-- The server has spoken: `state` is what it says. What it knows of by now is forgotten here.
	function carve.Meet(state: State)
		local time = os.clock()
		for index = #ops, 1, -1 do
			local op = ops[index]
			local at = op.SentAt
			if at and (op.Tool ~= "Undo" or time - at > SETTLE) and met(op, state) then
				-- It takes them in order: those before this one are done as well
				for _ = 1, index do
					table.remove(ops, 1)
				end
				break
			end
		end
	end

	-- What the player sees of a cavern: the kingdom with all that is on its way, the stroke being drawn as well.
	function carve.Seen(state: State, id: GridId): State
		return overlay(state, id, true)
	end

	-- The same for every cavern, into a copy of the state.
	function carve.Foresee(copy: State)
		local done: { [GridId]: boolean } = {}
		for _, op in ops do
			if not done[op.Grid] then
				done[op.Grid] = true
				local seen = overlay(copy, op.Grid, false)
				copy.Land, copy.Marks, copy.Carving, copy.Raising = seen.Land, seen.Marks, seen.Carving, seen.Raising
			end
		end
	end

	-- What the picture is told when the server's word comes: that, with what is on its way over it.
	function carve.Overlay(state: State, patch: { [string]: any })
		if patch.Carving or patch.Raising or patch.Marks or patch.Land then
			patch.Marks = state.Marks or {} -- the chalk is drawn anew
		end
		local seen = state
		local grids: { [GridId]: boolean } = {}
		local lands: { [string]: any } = patch.Land or {}
		for _, op in ops do
			grids[op.Grid] = true
		end
		if current then
			grids[current.Grid] = true
		end
		for id in grids do
			seen = overlay(seen, id, true)
			if lands[id] then
				lands[id] = seen.Land[id]
			end
		end
		if next(grids) then
			patch.Carving, patch.Raising, patch.Marks = seen.Carving or {}, seen.Raising or {}, seen.Marks or {}
			local cleared = {}
			for _, key in patch.Cleared or {} do
				if key ~= "Carving" and key ~= "Raising" and key ~= "Marks" then
					table.insert(cleared, key)
				end
			end
			patch.Cleared = cleared
		end
	end

	-- When the oldest stroke still without an answer was sent, or nil.
	function carve.OldestSent(): number?
		return if ops[1] then ops[1].SentAt else nil
	end

	local function drop(): Op?
		local op = table.remove(ops, 1)
		if op then
			local index = if op.Stroke then table.find(undo, op.Stroke) else nil
			if index then
				table.remove(undo, index)
			end
			actions.Show(op.Grid, {})
		end
		return op
	end

	-- The server said no to the oldest one.
	function carve.Refused()
		local oldest = ops[1]
		if oldest and oldest.SentAt and not oldest.Told then
			drop()
		end
	end

	function carve.Busy(): boolean
		local last = ops[#ops]
		return last ~= nil and last.SentAt == nil
	end

	function carve.Step()
		local time = os.clock()
		while calls[1] and time - calls[1] > WINDOW do
			table.remove(calls, 1)
		end
		for _, op in ops do
			if op.SentAt == nil then
				if #calls >= MAX_CALLS then
					break
				end
				op.SentAt = time
				table.insert(calls, time)
				actions.Send(op.Grid, op.Tool, op.Points, op.Radius)
			end
		end
		local oldest = carve.OldestSent()
		if oldest and time - oldest > UiConfig.PendingSeconds then
			local op = drop()
			if op and op.Tool ~= "Undo" then
				actions.Lost()
			end
		end
	end

	return carve
end

return CityCarve
