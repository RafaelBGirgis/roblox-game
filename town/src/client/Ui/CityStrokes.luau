--!strict
-- Digging, filling, roads, water and walls as the player sees them: at once. Every stroke is laid over what the server
-- last said, sent in small batches that stay inside the remote's limits, and taken back where the server does not agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local KingdomTypes = require(Shared.KingdomTypes)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local UiConfig = require(Shared.Config.UiConfig)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
type Tool = KingdomTypes.Tool

export type Stroke = {
	Grid: GridId,
	Tool: Tool,
	Cells: { number }, -- changed, in order
	Before: { string }, -- what was there
	Waiting: { number }, -- passed, but could not change yet: rock a stroke crosses before it reaches a cave
	Reason: string?, -- why the first of them could not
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
}

local paint = (RemoteConfig :: any).Paint or {}
local WINDOW = (paint.WindowSeconds or CityUiConfig.PaintWindow) + 0.2
local MAX_CALLS = (paint.MaxCalls or CityUiConfig.PaintCalls) - 1 -- one to spare for uneven networks
local MAX_CELLS = CityUiConfig.BatchCells
local AGAIN_SECONDS = 0.6
-- The tool that puts something back
local TOOL_FOR: { [string]: Tool } =
	{ ["1"] = "Dig", ["0"] = "Fill", r = "Road", w = "Water", ["#"] = "Wall", ["."] = "Clear" }

local CityStrokes = {}

function CityStrokes.new(actions: Actions)
	local strokes = {}
	local truth: { [GridId]: string } = {} -- as the server last said
	local shown: { [GridId]: string } = {} -- with everything on its way
	local ops: { [GridId]: { [number]: Op } } = {}
	local queue: { Batch } = {} -- not sent yet
	local flight: { Batch } = {} -- sent, oldest first
	local sent: { number } = {} -- times of the last calls
	local undo: { Stroke } = {}
	local current: Stroke? = nil

	local function cellsOf(id: GridId): string
		return shown[id] or Grid.Start(id)
	end
	strokes.Cells = cellsOf

	-- The state as this player sees it: `look` borrows everything but the land.
	local function seen(state: State, id: GridId): State
		local copy = table.clone(state)
		copy.Land = table.clone(state.Land)
		copy.Land[id] = { Cells = cellsOf(id), Found = if state.Land[id] then state.Land[id].Found else "" }
		return copy
	end

	-- Cells painted with a tool that the server has not counted yet.
	local function unpaid(tool: Tool): number
		local count, leaves = 0, Grid.Leaves(tool)
		for id, list in ops do
			for cell, op in list do
				if
					op.Leaves == leaves
					and op.Batch.Tool == tool
					and string.sub(truth[id] or "", cell, cell) ~= leaves
				then
					count += 1
				end
			end
		end
		return count
	end
	strokes.Unpaid = unpaid

	local function change(id: GridId, cell: number, tool: Tool)
		local leaves = Grid.Leaves(tool)
		shown[id] = Grid.Set(cellsOf(id), cell, leaves)
		local batch: Batch = queue[#queue]
		if batch == nil or batch.Grid ~= id or batch.Tool ~= tool or #batch.Cells >= MAX_CELLS then
			local fresh: Batch = { Grid = id, Tool = tool, Cells = {}, Born = os.clock() }
			batch = fresh
			table.insert(queue, fresh)
		end
		table.insert(batch.Cells, cell)
		local list = ops[id] or {}
		ops[id] = list
		list[cell] = { Leaves = leaves, Batch = batch, Again = list[cell] ~= nil }
	end

	-- `look` is kept up to date so that the next cell sees this one.
	local function take(stroke: Stroke, cell: number, look: State): boolean
		local ok, reason = Grid.CanPaint(look, stroke.Grid, cell, stroke.Tool)
		if ok then
			local pays, short = actions.Afford(stroke.Tool, unpaid(stroke.Tool) + 1)
			if not pays then
				stroke.Reason = stroke.Reason or short
				return false
			end
			local before = string.sub(cellsOf(stroke.Grid), cell, cell)
			change(stroke.Grid, cell, stroke.Tool)
			look.Land[stroke.Grid] = { Cells = cellsOf(stroke.Grid), Found = look.Land[stroke.Grid].Found }
			table.insert(stroke.Cells, cell)
			table.insert(stroke.Before, before)
			return true
		end
		if reason then
			stroke.Reason = stroke.Reason or reason
			if stroke.Tool == "Dig" and not table.find(stroke.Waiting, cell) then
				table.insert(stroke.Waiting, cell)
			end
		end
		return false
	end

	-- Takes what can change of `cells`, and the rock passed earlier that this gives a way to. Returns how many.
	local function apply(stroke: Stroke, cells: { number }, state: State): number
		local from = #stroke.Cells
		local look = seen(state, stroke.Grid)
		for _, cell in cells do
			if take(stroke, cell, look) and #stroke.Waiting > 0 then
				local before
				repeat
					before = #stroke.Cells
					for index = #stroke.Waiting, 1, -1 do
						local waiting = stroke.Waiting[index]
						if waiting == cell or take(stroke, waiting, look) then
							table.remove(stroke.Waiting, index)
						end
					end
				until #stroke.Cells == before
			end
		end
		local count = #stroke.Cells - from
		if count > 0 then
			actions.Show(stroke.Grid, table.move(stroke.Cells, from + 1, #stroke.Cells, 1, {}), stroke.Tool)
		end
		return count
	end

	local function keep(stroke: Stroke)
		if #stroke.Cells > 0 then
			table.insert(undo, stroke)
			if #undo > CityUiConfig.UndoStrokes then
				table.remove(undo, 1)
			end
		end
	end

	local function fresh(id: GridId, tool: Tool): Stroke
		return { Grid = id, Tool = tool, Cells = {}, Before = {}, Waiting = {} }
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

	-- A whole stroke at once.
	function strokes.Carve(id: GridId, cells: { number }, tool: Tool, state: State): number
		strokes.End()
		local stroke = fresh(id, tool)
		local count = apply(stroke, cells, state)
		keep(stroke)
		return count
	end

	local function reverse(stroke: Stroke, state: State): number
		local count = 0
		local run: { number }, tool: Tool? = {}, nil
		local function flush()
			if tool and #run > 0 then
				count += apply(fresh(stroke.Grid, tool), run, state)
			end
			run = {}
		end
		for index = #stroke.Cells, 1, -1 do
			local back = TOOL_FOR[stroke.Before[index]]
			if back ~= tool then
				flush()
				tool = back
			end
			table.insert(run, stroke.Cells[index])
		end
		flush()
		return count
	end

	-- Drops a stroke that was never meant, such as the first finger of a pinch.
	function strokes.Cancel(state: State)
		local stroke = current
		current = nil
		if stroke then
			reverse(stroke, state)
		end
	end

	function strokes.CanUndo(id: GridId): boolean
		local last = undo[#undo]
		return last ~= nil and last.Grid == id
	end

	-- Takes back the last stroke that anything is left of. Returns how many cells changed.
	function strokes.Undo(id: GridId, state: State): number
		strokes.End()
		while strokes.CanUndo(id) do
			local count = reverse(table.remove(undo) :: Stroke, state)
			if count > 0 then
				return count
			end
		end
		return 0
	end

	-- The server ------------------------------------------------------------------------------------

	-- Lays what is on its way over the land the server sent, inside `state`. `changed` names the grids that are fresh from
	-- the server; nil means all of them.
	function strokes.Meet(state: State, changed: { [string]: any }?)
		local time = os.clock()
		for id, land in state.Land do
			if (changed == nil or changed[id]) and Grid.Valid(id, land.Cells) then
				truth[id] = land.Cells
			end
			local said = truth[id]
			if said == nil then
				continue
			end
			local cells = said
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
				state.Land[id] = { Cells = cells, Found = land.Found }
			end
		end
	end

	-- Takes back what is left of a batch; true if anything was.
	local function lose(batch: Batch): boolean
		local list, said = ops[batch.Grid] or {}, truth[batch.Grid]
		local lost = {}
		for _, cell in batch.Cells do
			local op = list[cell]
			if op and op.Batch == batch then
				(list :: any)[cell] = nil
				local now = if said then string.sub(said, cell, cell) else op.Leaves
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
		for _, op in ops[batch.Grid] or {} do
			if op.Batch == batch then
				return false
			end
		end
		return true
	end

	-- When the oldest stroke still without an answer was sent, or nil.
	function strokes.OldestSent(): number?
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
