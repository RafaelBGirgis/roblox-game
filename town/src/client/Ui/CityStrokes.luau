--!strict
-- Marks for digging, floors, roads, water and walls as the player sees them: at once. Every stroke is laid over what the
-- server last said, sent in small batches that stay inside the remote's limits, and taken back where the server does not
-- agree. "Dig" and "Unmark" change the list of marks (KingdomState.Marks); all others change the land.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local SendConfig = require(Shared.Config.SendConfig)
local StoreyConfig = require(Shared.Config.StoreyConfig)
local TownConfig = require(Shared.Config.TownConfig)
local UiConfig = require(Shared.Config.UiConfig)

local CityLand = require(script.Parent.CityLand)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool

export type Stroke = {
	Grid: GridId,
	Tool: Tool,
	Cells: { number }, -- changed, in order
	Before: { string }, -- what was there
	Reason: string?, -- why the first of them could not; or why it stopped, which counts for more
	-- It ran out of room for marks or of goods. The server says that also when a part went through (KingdomSim.Paint).
	Stopped: boolean?,
}
type Batch = { Grid: GridId, Tool: Tool, Cells: { number }, Born: number, SentAt: number? }
type Op = {
	Leaves: string,
	Batch: Batch,
	Again: boolean, -- changed twice before the server answered: an old answer may look like the new one
}

export type Actions = {
	Send: (grid: GridId, cells: { number }, tool: Tool) -> (),
	-- Cells changed on screen
	Show: (grid: GridId, cells: { number }, tool: Tool) -> (),
	-- The server never agreed to a stroke, and it is gone again
	Lost: () -> (),
	-- Whether `count` cells the server has not counted yet can be paid for
	Afford: (tool: Tool, count: number) -> (boolean, string?),
	-- A stroke that changed something is done and can be undone: for who keeps one order of undo (CityPlans)
	Kept: ((stroke: Stroke) -> ())?,
}

local paint = (RemoteConfig :: any).Paint or {}
local WINDOW = (paint.WindowSeconds or CityUiConfig.PaintWindow) + 0.2
local MAX_CALLS = (paint.MaxCalls or CityUiConfig.PaintCalls) - 1 -- one to spare for uneven networks
local MAX_CELLS = math.min(CityUiConfig.BatchCells, SendConfig.PaintMostCells)
local MOST_MARKS = TownConfig.Kingdom.Digging.MostMarks
local AGAIN_SECONDS = 0.6
local FILL_PASSES = TownConfig.Kingdom.FillPasses
type Marks = { [GridId]: { number } }

-- The tool that puts something back
local DECK_TOOL: { [string]: Tool } = { r = "Road", w = "Water", ["#"] = "Wall", ["."] = "Clear" }

local CityStrokes = {}

-- No room for more marks, in the server's words (Sim/Kingdom/Digging)
CityStrokes.Plenty = `That's plenty to dig! We'll do these {MOST_MARKS} first.`
CityStrokes.PlentyOfFloor = `That's plenty of floor! We'll lay these {StoreyConfig.MostMarks} first.`

-- What to tell the player about a stroke, as the server would: why nothing of it could be, or why it stopped.
function CityStrokes.Why(stroke: Stroke): string?
	return if #stroke.Cells == 0 or stroke.Stopped then stroke.Reason else nil
end

function CityStrokes.new(actions: Actions)
	local strokes = {}
	local truth: { [GridId]: string } = {} -- as the server last said
	local shown: { [GridId]: string } = {} -- with everything on its way
	local ops: { [GridId]: { [number]: Op } } = {}
	local marks: Marks = {} -- as shown, in the order they were made
	local marked: { [GridId]: { [number]: boolean } } = {} -- the same, to look up
	local said: { [GridId]: { number } } = {} -- as the server last said
	local saidSet: { [GridId]: { [number]: boolean } } = {}
	local markOps: { [GridId]: { [number]: Op } } = {} -- Leaves is "+" or "-"
	local queue: { Batch } = {} -- not sent yet
	local flight: { Batch } = {} -- sent, oldest first
	local sent: { number } = {} -- times of the last calls
	local undo: { Stroke } = {}
	local redo: { Stroke } = {}
	local current: Stroke? = nil

	local function cellsOf(id: GridId): string
		return shown[id] or Grid.Start(id)
	end
	strokes.Cells = cellsOf

	-- What waits to be dug, for a state; nil when nothing does.
	function strokes.Marks(): Marks?
		return if next(marks) then marks else nil
	end

	local function markSet(id: GridId): { [number]: boolean }
		local set = marked[id] or {}
		marked[id] = set
		return set
	end

	-- A new list each time: others keep the old one and compare.
	local function setMarks(id: GridId, list: { number })
		local copy: Marks = table.clone(marks)
		copy[id] = if #list > 0 then list else nil
		marks = copy
		local set = {}
		for _, cell in list do
			set[cell] = true
		end
		marked[id] = set
	end

	-- How many more cells can be marked on a grid: rock to dig and floor to lay have a limit each.
	local function roomFor(id: GridId): number
		local storey = CityLand.IsStorey(id)
		local room = if storey then StoreyConfig.MostMarks else MOST_MARKS
		for other, list in marks do
			room -= if CityLand.IsStorey(other) == storey then #list else 0
		end
		return room
	end

	-- The state as this player sees it: `look` borrows everything but the land and the marks.
	local function seen(state: State, id: GridId): State
		local copy = CityLand.With(state, id, cellsOf(id))
		copy.Marks = marks
		return copy
	end

	-- Cells painted with a tool that the server has not counted yet; of a brush with a price, those that have to be paid for.
	local function unpaid(tool: Tool): number
		local count = 0
		if CityLand.Marks(tool) then
			for _, list in markOps do
				for _, op in list do
					count += if op.Batch.Tool == tool then 1 else 0
				end
			end
			return count
		end
		for id, list in ops do
			local leaves = Grid.Leaves(tool, id)
			for cell, op in list do
				if
					op.Leaves == leaves
					and op.Batch.Tool == tool
					and string.sub(truth[id] or "", cell, cell) ~= leaves
					and (next(KingdomSim.PaintCost(tool)) == nil or next(KingdomSim.PaintCost(tool, id, cell)) ~= nil)
				then
					count += 1
				end
			end
		end
		return count
	end
	strokes.Unpaid = unpaid

	-- The goods that come back for what the strokes on their way take up or paint over, and that the server has not
	-- counted yet: the price of what it last said lay there (KingdomSim.PaintBack). Whether the stores have room for them
	-- is the server's to say.
	function strokes.Back(): { [string]: number }
		local back: { [string]: number } = {}
		for id, list in ops do
			local real = truth[id] or Grid.Start(id)
			for cell, op in list do
				local was = string.sub(real, cell, cell)
				for good, amount in if was ~= op.Leaves then KingdomSim.PaintBack(id, cell, was) else {} do
					back[good] = (back[good] or 0) + amount
				end
			end
		end
		return back
	end

	local function change(id: GridId, cell: number, tool: Tool, look: State)
		local batch: Batch = queue[#queue]
		if batch == nil or batch.Grid ~= id or batch.Tool ~= tool or #batch.Cells >= MAX_CELLS then
			local fresh: Batch = { Grid = id, Tool = tool, Cells = {}, Born = os.clock() }
			batch = fresh
			table.insert(queue, fresh)
		end
		table.insert(batch.Cells, cell)
		local all, leaves = markOps, if tool == "Unmark" then "-" else "+"
		if not CityLand.Marks(tool, id) then
			-- What is cleared inside depends on what lay there: a road goes first and the floor under it after
			local clears = tool == "Clear" and CityLand.HasLayers(id)
			all, leaves = ops, if clears then Grid.Paints(look, id, cell, tool) else Grid.Leaves(tool, id) :: string
			shown[id] = Grid.Set(cellsOf(id), cell, leaves)
		end
		local list = all[id] or {}
		all[id] = list
		list[cell] = { Leaves = leaves, Batch = batch, Again = list[cell] ~= nil }
	end

	-- `look` is kept up to date so that the next cell sees this one. What the server would do with the cell
	-- (KingdomSim.Paint), a stroke at a time: a cell that may not change is left out and the stroke goes on; without room
	-- for another mark or without goods it stops, and says so whatever was said before.
	local function take(stroke: Stroke, cell: number, look: State, room: number): boolean
		local id, tool = stroke.Grid, stroke.Tool
		if tool == "Clear" and CityLand.IsStorey(id) and markSet(id)[cell] then
			tool = "Unmark" -- floor they haven't laid yet
		end
		if tool == "Clear" and CityLand.HasLayers(id) and table.find(stroke.Cells, cell) then
			return false -- one layer at a time, also when a stroke crosses itself
		end
		local adds = CityLand.Marks(tool, id) and tool ~= "Unmark"
		local ok, reason = CityLand.CanPaint(look, id, cell, tool, markSet(id))
		local stopped = false
		if ok and adds and room <= 0 then
			ok, reason, stopped = false, if tool == "Dig" then CityStrokes.Plenty else CityStrokes.PlentyOfFloor, true
		end
		if ok and not CityLand.Marks(tool, id) and next(KingdomSim.PaintCost(tool, id, cell)) ~= nil then
			local pays, short = actions.Afford(tool, unpaid(tool) + 1)
			ok, reason, stopped = pays, short, not pays
		end
		if not ok then
			if stopped and not stroke.Stopped then
				stroke.Reason, stroke.Stopped = reason, true
			else
				stroke.Reason = stroke.Reason or reason
			end
			return false
		end
		local before = string.sub(cellsOf(id), cell, cell)
		change(id, cell, tool, look)
		if CityLand.Marks(tool, id) then
			markSet(id)[cell] = if adds then true else nil
		else
			look.Land[id] = { Cells = cellsOf(id), Found = look.Land[id].Found, Rock = look.Land[id].Rock }
		end
		table.insert(stroke.Cells, cell)
		table.insert(stroke.Before, before)
		return true
	end

	-- Takes what can change of `cells`. Returns how many.
	local function apply(stroke: Stroke, cells: { number }, state: State): number
		local from, id = #stroke.Cells, stroke.Grid
		local look = seen(state, id)
		local room = if CityLand.Marks(stroke.Tool, id) then roomFor(id) else math.huge
		local left: { number } = {}
		for _, cell in cells do
			if take(stroke, cell, look, room) then
				room -= 1
			else
				table.insert(left, cell)
			end
		end
		-- Rock that would have walled something in (Grid.CanPaint) may come once the cells behind it are rock: the rest
		-- again from the other end, as KingdomSim.Paint does it
		-- Floor that other floor hangs on goes the same way
		local again = stroke.Tool == "Fill" or (stroke.Tool == "Clear" and CityLand.IsStorey(id))
		for _ = 1, if again and not stroke.Stopped then FILL_PASSES else 0 do
			local still: { number } = {}
			for index = #left, 1, -1 do
				if not take(stroke, left[index], look, room) then
					table.insert(still, left[index])
				end
			end
			if #still == #left then
				break
			end
			left = still
		end
		local count = #stroke.Cells - from
		if count > 0 then
			local changed = table.move(stroke.Cells, from + 1, #stroke.Cells, 1, {})
			if stroke.Tool ~= "Unmark" and CityLand.Marks(stroke.Tool, id) then
				local list = table.clone(marks[id] or {})
				table.move(changed, 1, count, #list + 1, list)
				setMarks(id, list)
			elseif stroke.Tool == "Unmark" or CityLand.IsStorey(id) then
				local list, set = {}, markSet(id)
				for _, cell in marks[id] or {} do
					if set[cell] then
						table.insert(list, cell)
					end
				end
				if #list < #(marks[id] or {}) then
					setMarks(id, list)
					if stroke.Tool ~= "Unmark" then
						actions.Show(id, changed, "Unmark")
					end
				end
			end
			actions.Show(id, changed, stroke.Tool)
		end
		return count
	end

	local function keep(stroke: Stroke)
		if #stroke.Cells > 0 then
			table.clear(redo)
			table.insert(undo, stroke)
			if #undo > CityUiConfig.UndoStrokes then
				table.remove(undo, 1)
			end
			if actions.Kept then
				actions.Kept(stroke)
			end
		end
	end

	local function fresh(id: GridId, tool: Tool): Stroke
		return { Grid = id, Tool = tool, Cells = {}, Before = {} }
	end

	-- A stroke --------------------------------------------------------------------------------------

	-- Returns the stroke that just ended.
	function strokes.End(): Stroke?
		local stroke = current
		current = nil
		if stroke then
			keep(stroke)
		end
		return stroke
	end

	function strokes.Begin(id: GridId, tool: Tool)
		strokes.End()
		current = fresh(id, tool)
	end

	function strokes.Current(): Stroke?
		return current
	end

	function strokes.Paint(cells: { number }, state: State): number
		return if current then apply(current, cells, state) else 0
	end

	-- A whole stroke at once. Returns how many cells changed, what there is to say about it (CityStrokes.Why), and why
	-- the first cell that did not change could not, for who needs all of them.
	function strokes.Carve(id: GridId, cells: { number }, tool: Tool, state: State): (number, string?, string?)
		strokes.End()
		local stroke = fresh(id, tool)
		local count = apply(stroke, cells, state)
		keep(stroke)
		return count, CityStrokes.Why(stroke), stroke.Reason
	end

	-- The brush that takes a stroke back from one cell: rock they have not come to yet is only no longer marked.
	local function backFrom(stroke: Stroke, index: number): Tool?
		local tool, before, id = stroke.Tool, stroke.Before[index], stroke.Grid
		if tool == "Dig" then
			return if markSet(id)[stroke.Cells[index]] then "Unmark" else "Fill"
		elseif tool == "Unmark" then
			return if CityLand.IsStorey(id) then "Floor" else "Dig"
		elseif CityLand.IsStorey(id) then
			if tool == "Floor" then
				return if markSet(id)[stroke.Cells[index]] then "Unmark" else "Clear"
			end
			return if tool == "Road" then "Clear" elseif before == "r" then "Road" else "Floor"
		elseif CityLand.IsCave(id) then
			return if tool == "Fill" then "Dig" elseif before == "2" then "Floor" else "Clear"
		elseif tool == "Fill" then
			return "Dig" -- a cavern
		end
		return DECK_TOOL[before]
	end

	-- Returns how many cells changed, and why the first of the others could not.
	local function reverse(stroke: Stroke, state: State): (number, string?)
		local count, reason = 0, nil :: string?
		local run: { number }, tool: Tool? = {}, nil
		local function flush()
			if tool and #run > 0 then
				local back = fresh(stroke.Grid, tool :: Tool)
				count += apply(back, run, state)
				reason = reason or back.Reason
			end
			run = {}
		end
		for index = #stroke.Cells, 1, -1 do
			local back = backFrom(stroke, index)
			if back ~= tool then
				flush()
				tool = back
			end
			table.insert(run, stroke.Cells[index])
		end
		flush()
		return count, reason
	end

	-- Drops a stroke that was never meant, such as the first finger of a pinch.
	function strokes.Cancel(state: State)
		local stroke = current
		current = nil
		if stroke then
			reverse(stroke, state)
		end
	end

	-- The last stroke on a grid: every part of the golem has its own order.
	local function lastOn(list: { Stroke }, id: GridId): number?
		for index = #list, 1, -1 do
			if list[index].Grid == id then
				return index
			end
		end
		return nil
	end

	function strokes.CanUndo(id: GridId): boolean
		return lastOn(undo, id) ~= nil
	end

	function strokes.CanRedo(id: GridId): boolean
		return lastOn(redo, id) ~= nil
	end

	-- Takes back the last stroke on a grid, and only that one: never an older one in its place. What buildings stand on
	-- stays, and so does what keeps the way to them open. Returns how many cells changed, and why the first of the others
	-- could not.
	function strokes.Undo(id: GridId, state: State): (number, string?)
		strokes.End()
		local index = lastOn(undo, id)
		if index == nil then
			return 0, nil
		end
		local stroke = table.remove(undo, index) :: Stroke
		local count, reason = reverse(stroke, state)
		if count > 0 then
			table.insert(redo, stroke)
		end
		return count, reason
	end

	-- Does again what was taken back last on a grid.
	function strokes.Redo(id: GridId, state: State): number
		strokes.End()
		local index = lastOn(redo, id)
		if index == nil then
			return 0
		end
		local stroke = table.remove(redo, index) :: Stroke
		local again = fresh(id, stroke.Tool)
		local count = apply(again, stroke.Cells, state)
		if count > 0 then
			table.insert(undo, again)
		end
		return count
	end

	-- The server ------------------------------------------------------------------------------------

	-- Forgets the marks of this player that the server knows about by now.
	local function agree(id: GridId, time: number)
		local set = saidSet[id] or {}
		for cell, op in markOps[id] or {} do
			local on, at = op.Leaves == "+", op.Batch.SentAt
			local agreed = (set[cell] == true) == on or (on and Grid.IsDug(truth[id] or Grid.Start(id), cell)) -- dug already
			if agreed and at and (not op.Again or time - at > AGAIN_SECONDS) then
				markOps[id][cell] = nil
			end
		end
	end

	-- What the server said, with the marks still on their way laid over it.
	local function layMarks(id: GridId)
		local list, set = table.clone(said[id] or {}), saidSet[id] or {}
		for cell, op in markOps[id] or {} do
			if op.Leaves == "+" and not set[cell] and not Grid.IsDug(cellsOf(id), cell) then
				table.insert(list, cell)
			elseif op.Leaves == "-" and set[cell] then
				table.remove(list, table.find(list, cell))
			end
		end
		if #list > 0 or marks[id] then
			setMarks(id, list)
		end
	end

	local function meetMarks(state: State, time: number)
		for _, id in Grid.Ids do
			local list: { number } = (state.Marks and state.Marks[id]) or {}
			said[id], saidSet[id] = list, CityLand.Set(state, id)
			agree(id, time)
			layMarks(id)
		end
		state.Marks = strokes.Marks()
	end

	-- Lays what is on its way over the land the server sent, inside `state`. `changed` names the grids that are fresh from
	-- the server; nil means all of them. `state.Marks` has to be what the server said.
	function strokes.Meet(state: State, changed: { [string]: any }?)
		local time = os.clock()
		for id, land in state.Land do
			if (changed == nil or changed[id]) and Grid.Valid(id, land.Cells) then
				truth[id] = land.Cells
			end
			local real = truth[id]
			if real == nil then
				continue
			end
			local cells = real
			for cell, op in ops[id] or {} do
				local at = op.Batch.SentAt
				local agreed = string.sub(cells, cell, cell) == op.Leaves
				if agreed and at and (not op.Again or time - at > AGAIN_SECONDS) then
					ops[id][cell] = nil
				else
					cells = Grid.Set(cells, cell, op.Leaves)
				end
			end
			shown[id] = cells
			if land.Cells ~= cells then
				state.Land[id] = { Cells = cells, Found = land.Found, Rock = land.Rock }
			end
		end
		meetMarks(state, time)
	end

	-- Takes back what is left of a batch; true if anything was.
	local function lose(batch: Batch): boolean
		if CityLand.Marks(batch.Tool, batch.Grid) then
			local back = {}
			for _, cell in batch.Cells do
				local op = (markOps[batch.Grid] or {})[cell]
				if op and op.Batch == batch then
					markOps[batch.Grid][cell] = nil
					table.insert(back, cell)
				end
			end
			if #back > 0 then
				layMarks(batch.Grid)
				actions.Show(batch.Grid, back, batch.Tool)
			end
			return #back > 0
		end
		local list, real = ops[batch.Grid] or {}, truth[batch.Grid]
		local lost = {}
		for _, cell in batch.Cells do
			local op = list[cell]
			if op and op.Batch == batch then
				(list :: any)[cell] = nil
				local now = if real then string.sub(real, cell, cell) else op.Leaves
				if now ~= op.Leaves then
					shown[batch.Grid] = Grid.Set(cellsOf(batch.Grid), cell, now)
					table.insert(lost, cell)
				end
			end
		end
		if #lost > 0 then
			actions.Show(batch.Grid, lost, batch.Tool)
		end
		return #lost > 0
	end

	local function answered(batch: Batch): boolean
		for _, op in (if CityLand.Marks(batch.Tool, batch.Grid) then markOps else ops)[batch.Grid] or {} do
			if op.Batch == batch then
				return false
			end
		end
		return true
	end

	-- When the oldest stroke still without an answer was sent, or nil.
	function strokes.OldestSent(): number?
		for id, list in markOps do
			if next(list) then
				agree(id, os.clock())
			end
		end
		while flight[1] and answered(flight[1]) do
			table.remove(flight, 1)
		end
		return if flight[1] then flight[1].SentAt else nil
	end

	-- The server said no to the oldest one.
	function strokes.Refused()
		if strokes.OldestSent() then
			lose(table.remove(flight, 1) :: Batch)
		end
	end

	-- True while something waits to be sent; a building in the new room has to wait for it.
	function strokes.Busy(): boolean
		return #queue > 0
	end

	function strokes.Step()
		local time = os.clock()
		while sent[1] and time - sent[1] > WINDOW do
			table.remove(sent, 1)
		end
		while queue[1] and #sent < MAX_CALLS do
			local batch = queue[1]
			local ripe = #queue > 1 or current == nil or #batch.Cells >= MAX_CELLS
			if not ripe and time - batch.Born < CityUiConfig.SendSeconds then
				break
			end
			table.remove(queue, 1)
			batch.SentAt = time
			table.insert(sent, time)
			table.insert(flight, batch)
			actions.Send(batch.Grid, batch.Cells, batch.Tool)
		end
		local oldest = strokes.OldestSent()
		if oldest and time - oldest > UiConfig.PendingSeconds then
			if lose(table.remove(flight, 1) :: Batch) then
				actions.Lost()
			end
		end
	end

	return strokes
end

return CityStrokes
