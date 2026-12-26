--!strict
--!native
--!optimize 2
-- Free digging in the caverns (CARVING.md), nook by nook: what is marked to be dug and to be raised, where the diggers
-- can get to, what a stroke of each tool does, and taking one back. Kingdom/Digging does the work over time and knows what
-- lies in the rock. Pure.
local CarveConfig = require(script.Parent.Parent.Parent.Config.CarveConfig)
local Carve = require(script.Parent.Parent.Parent.Carve)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Building = KingdomTypes.Building
type Lists = { [GridId]: { number } }
type Set = { [number]: boolean }

local Carving = {}

local ROCK = string.byte("0")
local ROAD, WATER = string.byte("r"), string.byte("w")
local MOST_LEVEL = #CarveConfig.Ceilings
local PLENTY = `That's plenty to dig! We'll do these {TownConfig.Kingdom.Digging.MostMarks} first.`
local PART = 0.25 -- of a cell
Carving.Part = PART

-- The rock of a cavern as it is
function Carving.Rock(state: KingdomState, id: GridId): string
	return Carve.Rock(id, state.Land[id])
end

-- Another rock, and the cells that follow from it
function Carving.Put(state: KingdomState, id: GridId, rock: string, dug: { number }?)
	Carve.Put(id, state.Land[id], rock, dug)
end

-- Marks ----------------------------------------------------------------------------------------------------------------

local function setOf(list: { number }?): Set
	local set: Set = {}
	for _, nook in list or {} :: { number } do
		set[nook] = true
	end
	return set
end

local function put(all: Lists?, id: GridId, list: { number }): Lists?
	local lists: Lists = all or {}
	lists[id] = (if #list > 0 then list else nil) :: any
	return if next(lists) then lists else nil
end

-- What is marked to be dug; the marked cells, which all that knows no nooks goes by, follow from it.
local function setCarving(state: KingdomState, id: GridId, list: { number })
	state.Carving = put(state.Carving, id, list)
	state.Marks = put(state.Marks, id, Carve.CellsOf(id, list))
end

local function setRaising(state: KingdomState, id: GridId, list: { number })
	state.Raising = put(state.Raising, id, list)
end

local NONE: { number } = table.freeze({} :: { number }) :: any

function Carving.Marked(state: KingdomState, id: GridId): { number }
	return (if state.Carving then state.Carving[id] else nil) or NONE
end

function Carving.Raised(state: KingdomState, id: GridId): { number }
	return (if state.Raising then state.Raising[id] else nil) or NONE
end

-- Whether anything waits in the caverns
function Carving.Waits(state: KingdomState): boolean
	return state.Carving ~= nil or state.Raising ~= nil
end

local function countMarks(state: KingdomState): number
	local count = 0
	for _, lists in { state.Carving or {}, state.Raising or {} } :: { Lists } do
		for _, list in lists do
			count += #list
		end
	end
	return count
end

-- Adds nooks to a list of marks, as many as there may be. Returns those that are new, and whether there was no room for all.
local function add(state: KingdomState, list: { number }, nooks: { number }): ({ number }, { number }, boolean)
	local known = setOf(list)
	local room = CarveConfig.MostMarks - countMarks(state)
	local all, new = table.clone(list), {}
	for _, nook in nooks do
		if not known[nook] then
			if #new >= room then
				return all, new, true
			end
			known[nook] = true
			table.insert(all, nook)
			table.insert(new, nook)
		end
	end
	return all, new, false
end

local function without(list: { number }, gone: Set): ({ number }, { number })
	local kept: { number }, taken: { number } = {}, {}
	for _, nook in list do
		table.insert(if gone[nook] then taken else kept, nook)
	end
	return kept, taken
end

-- Marks nooks of rock; what is no rock is left out. Returns the new ones, and why not all of them.
function Carving.Mark(state: KingdomState, id: GridId, nooks: { number }): ({ number }, string?)
	if state.Open[id] ~= true then
		local config = GridConfig.Grids[id]
		return {}, `The {config.Name} opens when {config.People} people live here.`
	end
	local rock = Carving.Rock(state, id)
	local wanted: { number } = {}
	for _, nook in nooks do
		if string.byte(rock, nook) == ROCK then
			table.insert(wanted, nook)
		end
	end
	local all, new, full = add(state, Carving.Marked(state, id), wanted)
	if #new > 0 then
		setCarving(state, id, all)
	end
	return new, if full then PLENTY else nil
end

-- Marks open nooks to be raised by one level
function Carving.MarkRaise(state: KingdomState, id: GridId, nooks: { number }): ({ number }, string?)
	if state.Open[id] ~= true then
		local config = GridConfig.Grids[id]
		return {}, `The {config.Name} opens when {config.People} people live here.`
	end
	local rock = Carving.Rock(state, id)
	local wanted: { number } = {}
	local reason: string? = nil
	for _, nook in nooks do
		local level = Carve.LevelAt(rock, nook)
		if level == 0 then
			reason = reason or "Dig there first."
		elseif level >= MOST_LEVEL then
			reason = "The ceiling is as high as it goes here."
		else
			table.insert(wanted, nook)
		end
	end
	local all, new, full = add(state, Carving.Raised(state, id), wanted)
	if #new > 0 then
		setRaising(state, id, all)
	end
	return new, if full then PLENTY elseif #new == 0 then reason else nil
end

-- Takes marks away. Returns the nooks that were marked to be dug and those to be raised.
function Carving.Unmark(state: KingdomState, id: GridId, nooks: { number }, raising: boolean): ({ number }, { number })
	local gone = setOf(nooks)
	local kept, dig = without(Carving.Marked(state, id), gone)
	if #dig > 0 then
		setCarving(state, id, kept)
	end
	local raise: { number } = {}
	if raising then
		kept, raise = without(Carving.Raised(state, id), gone)
		if #raise > 0 then
			setRaising(state, id, kept)
		end
	end
	local at = state.Digging
	if at and at.Grid == id and at.Nook and gone[at.Nook] and (raising or not at.Raise) then
		state.Digging = nil
	end
	return dig, raise
end

-- After the land was changed by other means: no mark to dig what is open, none to raise what is rock.
function Carving.Tidy(state: KingdomState, id: GridId)
	local rock = Carving.Rock(state, id)
	state.Land[id].Rock = rock
	local gone: { number } = {}
	for _, nook in Carving.Marked(state, id) do
		if string.byte(rock, nook) ~= ROCK then
			table.insert(gone, nook)
		end
	end
	for _, nook in Carving.Raised(state, id) do
		if string.byte(rock, nook) == ROCK then
			table.insert(gone, nook)
		end
	end
	if #gone > 0 then
		Carving.Unmark(state, id, gone, true)
	end
end

-- Work -----------------------------------------------------------------------------------------------------------------

-- Where the diggers get to: every open nook that is joined, side by side, to a way or to the heart. Kept while the rock
-- is the same.
type Trodden = { Rock: string, Reach: buffer }
local trodden: { [KingdomState]: { [GridId]: Trodden } } = setmetatable({}, { __mode = "k" }) :: any
local tread: { number } = {}

local sources: { [GridId]: { number } } = {}
local function sourcesOf(id: GridId): { number }
	local known = sources[id]
	if known == nil then
		known = {}
		for cell = 1, Grid.Count(id) do
			if Grid.IsWay(id, cell) or Grid.IsHeart(id, cell) then
				for _, nook in { Carve.NooksOf(id, cell) } do
					table.insert(known, nook)
				end
			end
		end
		sources[id] = known
	end
	return known
end

-- Marks all that can be walked to from the `tail` nooks in `tread`, which are marked already
local function spread(field: buffer, reach: buffer, columns: number, count: number, tail: number)
	local head = 0
	while head < tail do
		head += 1
		local nook = tread[head]
		local column = (nook - 1) % columns
		for side = 1, 4 do
			local next = if side == 1
				then (if column > 0 then nook - 1 else 0)
				elseif side == 2 then (if column < columns - 1 then nook + 1 else 0)
				elseif side == 3 then nook - columns
				else nook + columns
			if
				next >= 1
				and next <= count
				and buffer.readu8(reach, next) == 0
				and buffer.readu8(field, next - 1) ~= ROCK
			then
				buffer.writeu8(reach, next, 1)
				tail += 1
				tread[tail] = next
			end
		end
	end
end

local function reachOf(state: KingdomState, id: GridId, rock: string, field: buffer): buffer
	local all = trodden[state]
	if all == nil then
		all = {}
		trodden[state] = all
	end
	local known = all[id]
	if known and known.Rock == rock then
		return known.Reach
	end
	local shape = Carve.Shape(id)
	local reach = buffer.create(shape.Count + 1)
	local tail = 0
	for _, nook in sourcesOf(id) do
		if buffer.readu8(field, nook - 1) ~= ROCK then
			buffer.writeu8(reach, nook, 1)
			tail += 1
			tread[tail] = nook
		end
	end
	spread(field, reach, shape.Columns, shape.Count, tail)
	all[id] = { Rock = rock, Reach = reach }
	return reach
end

-- Whether the diggers get to an open nook
function Carving.IsTrodden(state: KingdomState, id: GridId, nook: number): boolean
	local rock = Carving.Rock(state, id)
	return buffer.readu8(reachOf(state, id, rock, buffer.fromstring(rock)), nook) == 1
end

-- Lists of marks of which nothing could be done: not looked through again before they, or the rock, are others. A list is
-- never changed, only another one put in its place.
local idle: { [{ number }]: { Rock: string, Raise: { number } } } = setmetatable({}, { __mode = "k" }) :: any

export type Done = {
	Dug: { number }, -- nooks that are open now
	Raised: { number },
	Spent: number, -- work, in cells of plain digging
	Next: number?, -- the nook that comes next, if the work was used up before the marks were
	Raise: boolean, -- whether that one is raised
}

-- Digs and raises for this much work, the first marks first: ceilings before rock, since a building waits for them. A
-- nook that can't be got at yet may be once others are gone. Changes rock, cells and marks.
function Carving.Work(state: KingdomState, id: GridId, dig: { number }, raise: { number }, work: number): Done
	local done: Done = { Dug = {}, Raised = {}, Spent = 0, Next = nil, Raise = false }
	if state.Open[id] ~= true or (#dig == 0 and #raise == 0) then
		return done
	end
	local rock = Carving.Rock(state, id)
	local known = idle[dig]
	if known and known.Rock == rock and known.Raise == raise then
		return done
	end
	local shape = Carve.Shape(id)
	local columns, count = shape.Columns, shape.Count
	local field = buffer.fromstring(rock)
	local reach = reachOf(state, id, rock, field)
	work += 1e-6
	for _, nook in raise do
		local level = buffer.readu8(field, nook - 1) - ROCK
		if level < 1 or level >= MOST_LEVEL or buffer.readu8(reach, nook) == 0 then
			continue
		end
		local cost = PART * CarveConfig.RaiseToil[level + 1]
		if done.Spent + cost > work then
			done.Next, done.Raise = nook, true
			break
		end
		done.Spent += cost
		buffer.writeu8(field, nook - 1, ROCK + level + 1)
		table.insert(done.Raised, nook)
	end
	-- As long as something opens, those before it in the list may have become reachable
	local before = -1
	while done.Next == nil and #done.Dug > before do
		before = #done.Dug
		for _, nook in dig do
			if buffer.readu8(field, nook - 1) ~= ROCK then
				continue
			end
			local column = (nook - 1) % columns
			if
				(column > 0 and buffer.readu8(reach, nook - 1) == 1)
				or (column < columns - 1 and buffer.readu8(reach, nook + 1) == 1)
				or (nook > columns and buffer.readu8(reach, nook - columns) == 1)
				or (nook + columns <= count and buffer.readu8(reach, nook + columns) == 1)
			then
				if done.Spent + PART > work then
					done.Next = nook
					break
				end
				done.Spent += PART
				buffer.writeu8(field, nook - 1, ROCK + 1)
				buffer.writeu8(reach, nook, 1)
				tread[1] = nook
				spread(field, reach, columns, count, 1)
				table.insert(done.Dug, nook)
			end
		end
	end
	if done.Next == nil and #done.Dug == 0 and #done.Raised == 0 then
		idle[dig] = { Rock = rock, Raise = raise }
	end
	if #done.Dug > 0 or #done.Raised > 0 then
		rock = buffer.tostring(field)
		trodden[state][id] = { Rock = rock, Reach = reach }
		Carving.Put(state, id, rock, done.Dug)
		if #done.Dug > 0 then
			local kept: { number } = {}
			for _, nook in Carving.Marked(state, id) do
				if buffer.readu8(field, nook - 1) == ROCK then
					table.insert(kept, nook)
				end
			end
			setCarving(state, id, kept)
		end
		if #done.Raised > 0 then
			setRaising(state, id, (without(Carving.Raised(state, id), setOf(done.Raised))))
		end
	end
	return done
end

-- Opens all of these cells at once with the ceiling at least at a level: an old chamber. Returns the nooks that were rock.
function Carving.Open(state: KingdomState, id: GridId, cells: { number }, level: number): { number }
	local rock = Carving.Rock(state, id)
	local opened: { number } = {}
	for _, cell in cells do
		for _, nook in { Carve.NooksOf(id, cell) } do
			if string.byte(rock, nook) == ROCK then
				table.insert(opened, nook)
			end
		end
	end
	rock = Carve.Lift(id, Carve.Set(rock, opened, level), cells, level)
	Carving.Put(state, id, rock)
	Carving.Tidy(state, id)
	return opened
end

-- Filling --------------------------------------------------------------------------------------------------------------

-- Why rock may not come back into an open nook; nil when it may. `held` tells whose ground a nook is, or lies beside.
local function whyNot(
	state: KingdomState,
	id: GridId,
	cells: string,
	held: { [number]: Building },
	nook: number
): string?
	local cell = Carve.CellOf(id, nook)
	if Grid.IsHeart(id, cell) then
		return "Your heart needs that space."
	elseif Grid.IsWay(id, cell) then
		return "People need that way."
	end
	local stairs = Grid.StairsAt(id, cell)
	if stairs and state.Open[stairs] then
		return "The stairs stand there."
	elseif Grid.FloorOver(state, id, cell) then
		return "That holds up the floor above."
	end
	local now = string.byte(cells, cell)
	if now == ROAD then
		return "Clear the road first."
	elseif now == WATER then
		return "Lay a floor over the pool first."
	end
	local building = held[nook]
	return if building then `The {CityConfig[building.Kind].Name} is in the way.` else nil
end

-- The nooks under and right beside every building of a cavern
local function heldIn(state: KingdomState, id: GridId): { [number]: Building }
	local held: { [number]: Building } = {}
	local shape = Carve.Shape(id)
	for _, building in state.Buildings do
		if building.Grid ~= id then
			continue
		end
		local cells = Grid.Footprint(id, building.Kind, building.Plot, building.Turn)
		if #cells > 0 then
			local left, bottom = Carve.At(id, (Carve.NooksOf(id, cells[1])))
			local _, _, _, corner = Carve.NooksOf(id, cells[#cells])
			local right, top = Carve.At(id, corner)
			for row = math.max(1, bottom - 1), math.min(shape.Rows, top + 1) do
				for column = math.max(1, left - 1), math.min(shape.Columns, right + 1) do
					held[Carve.Nook(id, column, row)] = building
				end
			end
		end
	end
	return held
end

-- Leaves out the nooks whose cells must stay open: nobody and nothing may be walled in (Grid.CanPaint). A cell shuts with its
-- first nook, so they are asked for cell by cell, each with those before it shut; and again from the other end, so that a
-- tunnel can be filled from either side.
local function keepWays(state: KingdomState, id: GridId, nooks: { number }, reason: string?): ({ number }, string?)
	local land = state.Land[id]
	local before = land.Cells
	local waiting: { number } = {}
	for _, cell in Carve.CellsOf(id, nooks) do
		if string.byte(before, cell) ~= ROCK then
			table.insert(waiting, cell)
		end
	end
	local why: string? = nil
	for _ = 0, TownConfig.Kingdom.FillPasses do
		local still: { number } = {}
		for index = #waiting, 1, -1 do
			local cell = waiting[index]
			local allowed, problem = Grid.CanPaint(state, id, cell, "Fill")
			if allowed then
				land.Cells = Grid.Set(land.Cells, cell, "0")
			else
				why = problem
				table.insert(still, cell)
			end
		end
		if #still == 0 or #still == #waiting then
			waiting = still
			break
		end
		waiting = still
	end
	land.Cells = before
	if #waiting == 0 then
		return nooks, reason
	end
	local open: { [number]: boolean } = {}
	for _, cell in waiting do
		open[cell] = true
	end
	local kept: { number } = {}
	for _, nook in nooks do
		if not open[Carve.CellOf(id, nook)] then
			table.insert(kept, nook)
		end
	end
	return kept, reason or why
end

-- Puts rock back into open nooks. Returns those that changed, the cells that are no longer open, and the first reason why
-- one could not.
function Carving.Fill(state: KingdomState, id: GridId, nooks: { number }): ({ number }, { number }, string?)
	local land = state.Land[id]
	local rock, cells = Carving.Rock(state, id), land.Cells
	local held = heldIn(state, id)
	local filled: { number } = {}
	local reason: string? = nil
	for _, nook in nooks do
		if string.byte(rock, nook) ~= ROCK then
			local why = whyNot(state, id, cells, held, nook)
			if why then
				reason = reason or why
			else
				table.insert(filled, nook)
			end
		end
	end
	filled, reason = keepWays(state, id, filled, reason)
	if #filled == 0 then
		return filled, {}, reason
	end
	Carving.Put(state, id, Carve.Set(rock, filled, 0))
	Carving.Tidy(state, id)
	local shut: { number } = {}
	for _, cell in Carve.CellsOf(id, filled) do
		if string.byte(cells, cell) ~= ROCK then
			table.insert(shut, cell)
		end
	end
	return filled, shut, reason
end

-- Strokes --------------------------------------------------------------------------------------------------------------

local function tell(state: KingdomState, id: GridId, tool: string, nooks: { number }, cells: { number })
	local memory = Core.Memory(state)
	table.insert(memory.Pending, { Kind = "Carved", Grid = id, Nooks = nooks, Id = tool })
	if #cells > 0 then
		table.insert(memory.Pending, { Kind = "Painted", Grid = id, Cells = cells, Id = tool })
		memory.Painted[tool] = (memory.Painted[tool] or 0) + #cells
	end
end

-- Only takes marks away where there are any: a mark is rubbed out before rock comes back
local function fill(state: KingdomState, id: GridId, nooks: { number }): ({ number }, { number }, { number }, string?)
	local dig, raise = Carving.Unmark(state, id, nooks, true)
	local marked = setOf(raise)
	local open: { number } = {}
	for _, nook in nooks do
		if not marked[nook] then
			table.insert(open, nook)
		end
	end
	local filled, cells, reason = Carving.Fill(state, id, open)
	if #filled > 0 then
		tell(state, id, "Fill", filled, cells)
	end
	return filled, dig, raise, reason
end

-- Takes back the last stroke on a cavern. What was marked is marked no longer; what is dug already is filled in again as
-- far as it may be; what was filled is marked to be dug; marks that were taken away come back. A ceiling stays raised.
local function undo(state: KingdomState, id: GridId): (number, string?)
	local strokes = Core.Memory(state).Strokes[id]
	local stroke = if strokes then table.remove(strokes) else nil
	if stroke == nil then
		return 0, "Nothing to take back."
	end
	local count = 0
	local reason: string? = nil
	if #stroke.Marked > 0 then
		local dig = Carving.Unmark(state, id, stroke.Marked, false)
		local filled, cells, why = Carving.Fill(state, id, (without(stroke.Marked, setOf(dig))))
		if #filled > 0 then
			tell(state, id, "Fill", filled, cells)
		end
		count += #dig + #filled
		reason = why
	end
	if #stroke.Raising > 0 then
		local kept, raise = without(Carving.Raised(state, id), setOf(stroke.Raising))
		if #raise > 0 then
			setRaising(state, id, kept)
			local at = state.Digging
			if at and at.Grid == id and at.Raise and table.find(raise, at.Nook :: number) then
				state.Digging = nil
			end
		end
		count += #raise
	end
	for _, gone in { stroke.Filled, stroke.Unmarked } do
		local new, why = Carving.Mark(state, id, gone)
		count += #new
		if reason == nil then
			reason = why
		end
	end
	if #stroke.Lowered > 0 then
		local new, why = Carving.MarkRaise(state, id, stroke.Lowered)
		count += #new
		if reason == nil then
			reason = why
		end
	end
	if count == 0 and reason == nil then
		reason = "Nothing to take back."
	end
	return count, reason
end

-- What a stroke does. Returns how many nooks changed, were marked or are marked no longer; and a reason when none did, or
-- when there was no room for all marks.
function Carving.Stroke(
	state: KingdomState,
	id: GridId,
	tool: string,
	points: { Vector2 },
	radius: number
): (number, string?)
	if tool == "Undo" then
		return undo(state, id)
	end
	local nooks = Carve.Stroke(id, points, radius)
	local memory = Core.Memory(state)
	local stroke: Core.Stroke = { Marked = {}, Raising = {}, Filled = {}, Unmarked = {}, Lowered = {} }
	local count = 0
	local reason: string? = nil
	if tool == "Dig" then
		stroke.Marked, reason = Carving.Mark(state, id, nooks)
		count = #stroke.Marked
		memory.Painted.Mark = (memory.Painted.Mark or 0) + count * PART
	elseif tool == "Raise" then
		stroke.Raising, reason = Carving.MarkRaise(state, id, nooks)
		count = #stroke.Raising
	elseif tool == "Unmark" then
		stroke.Unmarked, stroke.Lowered = Carving.Unmark(state, id, nooks, true)
		count = #stroke.Unmarked + #stroke.Lowered
	elseif tool == "Fill" then
		stroke.Filled, stroke.Unmarked, stroke.Lowered, reason = fill(state, id, nooks)
		count = #stroke.Filled + #stroke.Unmarked + #stroke.Lowered
		reason = if count == 0 then reason else nil
	end
	if count > 0 then
		local strokes = memory.Strokes[id] or {}
		memory.Strokes[id] = strokes
		table.insert(strokes, stroke)
		if #strokes > CarveConfig.UndoStrokes then
			table.remove(strokes, 1)
		end
	end
	return count, reason
end

return table.freeze(Carving)
