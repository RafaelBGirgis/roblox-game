--!strict
-- Digging and filling as the player sees it: at once. Every stroke is laid over what the server last said, sent in
-- small batches that stay inside the remote's limits, and taken back where the server does not agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared.Cave)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

type Building = Types.Building
type DistrictId = Types.DistrictId

export type Stroke = {
	District: DistrictId,
	Fill: boolean,
	Cells: { number }, -- changed, in order
	Waiting: { number }, -- passed, but could not change yet: rock a stroke crosses before it reaches a cave
	Reason: string?, -- why the first of them could not
}
type Batch = { District: DistrictId, Fill: boolean, Cells: { number }, Born: number, SentAt: number? }
type Op = {
	Open: boolean,
	Batch: Batch,
	Again: boolean, -- changed twice before the server answered: an old answer may look like the new one
}

export type Actions = {
	Send: (district: DistrictId, cells: { number }, fill: boolean) -> (),
	-- Cells changed on screen
	Show: (district: DistrictId, cells: { number }, fill: boolean) -> (),
	-- The server never agreed to a stroke, and it is gone again
	Lost: () -> (),
}

local WINDOW = (RemoteConfig.Dig.WindowSeconds or 2) + 0.2
local MAX_CALLS = (RemoteConfig.Dig.MaxCalls or 14) - 1 -- one to spare for uneven networks
local MAX_CELLS = 24
local AGAIN_SECONDS = 0.6

local CaveStrokes = {}

function CaveStrokes.new(actions: Actions)
	local strokes = {}
	local truth: { [DistrictId]: string } = {} -- as the server last said
	local shown: { [DistrictId]: string } = {} -- with everything on its way
	local ops: { [DistrictId]: { [number]: Op } } = {}
	local queue: { Batch } = {} -- not sent yet
	local flight: { Batch } = {} -- sent, oldest first
	local sent: { number } = {} -- times of the last calls
	local undo: { Stroke } = {}
	local current: Stroke? = nil

	local function dugOf(district: DistrictId): string
		local known = shown[district]
		if known then
			return known
		end
		local shape = Cave.Shape(district)
		return if shape then Cave.Start(shape) else ""
	end
	strokes.Dug = dugOf

	local function change(district: DistrictId, cell: number, open: boolean)
		shown[district] = Cave.Set(dugOf(district), cell, open)
		local batch: Batch = queue[#queue]
		if batch == nil or batch.District ~= district or batch.Fill == open or #batch.Cells >= MAX_CELLS then
			local fresh: Batch = { District = district, Fill = not open, Cells = {}, Born = os.clock() }
			batch = fresh
			table.insert(queue, fresh)
		end
		table.insert(batch.Cells, cell)
		local list = ops[district] or {}
		ops[district] = list
		list[cell] = { Open = open, Batch = batch, Again = list[cell] ~= nil }
	end

	local function take(stroke: Stroke, cell: number, buildings: { Building }): boolean
		local district = stroke.District
		local shape = Cave.Shape(district) :: Cave.Shape
		local may = if stroke.Fill then Cave.CanFill else Cave.CanDig
		local ok, reason = may(shape, dugOf(district), buildings, district, cell)
		if ok then
			change(district, cell, not stroke.Fill)
			table.insert(stroke.Cells, cell)
			return true
		end
		if reason then
			stroke.Reason = stroke.Reason or reason
			if not stroke.Fill and not table.find(stroke.Waiting, cell) then
				table.insert(stroke.Waiting, cell)
			end
		end
		return false
	end

	-- Takes what can change of `cells`, and the rock passed earlier that this gives a way to. Returns how many.
	local function apply(stroke: Stroke, cells: { number }, buildings: { Building }): number
		local from = #stroke.Cells
		for _, cell in cells do
			if take(stroke, cell, buildings) then
				local before
				repeat
					before = #stroke.Cells
					for index = #stroke.Waiting, 1, -1 do
						local waiting = stroke.Waiting[index]
						if waiting == cell or take(stroke, waiting, buildings) then
							table.remove(stroke.Waiting, index)
						end
					end
				until #stroke.Cells == before
			end
		end
		local count = #stroke.Cells - from
		if count > 0 then
			actions.Show(stroke.District, table.move(stroke.Cells, from + 1, #stroke.Cells, 1, {}), stroke.Fill)
		end
		return count
	end

	local function keep(stroke: Stroke)
		if #stroke.Cells > 0 then
			table.insert(undo, stroke)
			if #undo > UiConfig.UndoStrokes then
				table.remove(undo, 1)
			end
		end
	end

	-- A stroke --------------------------------------------------------------------------------------

	function strokes.Begin(district: DistrictId, fill: boolean)
		strokes.End()
		current = { District = district, Fill = fill, Cells = {}, Waiting = {} }
	end

	function strokes.Current(): Stroke?
		return current
	end

	function strokes.Paint(cells: { number }, buildings: { Building }): number
		return if current then apply(current, cells, buildings) else 0
	end

	-- Returns the stroke that just ended.
	function strokes.End(): Stroke?
		local stroke = current
		current = nil
		if stroke then
			keep(stroke)
		end
		return stroke
	end

	-- A whole stroke at once.
	function strokes.Carve(district: DistrictId, cells: { number }, fill: boolean, buildings: { Building }): number
		strokes.End()
		local stroke: Stroke = { District = district, Fill = fill, Cells = {}, Waiting = {} }
		local count = apply(stroke, cells, buildings)
		keep(stroke)
		return count
	end

	local function reverse(stroke: Stroke, buildings: { Building }): number
		local back: Stroke = { District = stroke.District, Fill = not stroke.Fill, Cells = {}, Waiting = {} }
		local cells = {}
		for index = #stroke.Cells, 1, -1 do
			table.insert(cells, stroke.Cells[index])
		end
		return apply(back, cells, buildings)
	end

	-- Drops a stroke that was never meant, such as the first finger of a pinch.
	function strokes.Cancel(buildings: { Building })
		local stroke = current
		current = nil
		if stroke then
			reverse(stroke, buildings)
		end
	end

	function strokes.CanUndo(district: DistrictId): boolean
		local last = undo[#undo]
		return last ~= nil and last.District == district
	end

	-- Takes back the last stroke that anything is left of. Returns how many cells changed.
	function strokes.Undo(district: DistrictId, buildings: { Building }): number
		strokes.End()
		while strokes.CanUndo(district) do
			local count = reverse(table.remove(undo) :: Stroke, buildings)
			if count > 0 then
				return count
			end
		end
		return 0
	end

	-- The server ------------------------------------------------------------------------------------

	-- Lays what is on its way over a fresh state from the server, whose table it changes.
	function strokes.Meet(state: Types.TownState)
		local time = os.clock()
		local caves = (state :: any).Caves
		if type(caves) ~= "table" then
			return
		end
		for district, cave in caves do
			local shape = Cave.Shape(district)
			if shape == nil or not Cave.Valid(shape, cave.Dug) then
				continue
			end
			truth[district] = cave.Dug
			local dug = cave.Dug
			for cell, op in ops[district] or {} do
				local at = op.Batch.SentAt
				local agreed = (string.byte(dug, cell) == 49) == op.Open
				if agreed and at and (not op.Again or time - at > AGAIN_SECONDS) then
					ops[district][cell] = nil
				else
					dug = Cave.Set(dug, cell, op.Open)
				end
			end
			shown[district] = dug
			caves[district] = { Dug = dug, Found = cave.Found }
		end
	end

	-- Some cells changed on the server, as a "Dug" event says, ahead of the next state.
	function strokes.Heard(district: DistrictId, cells: { number }, open: boolean)
		local dug = truth[district]
		if dug == nil then
			return
		end
		for _, cell in cells do
			dug = Cave.Set(dug, cell, open)
			local list = ops[district] or {}
			local op: Op? = list[cell]
			if op == nil then
				shown[district] = Cave.Set(dugOf(district), cell, open)
			elseif op.Open == open and op.Batch.SentAt then
				(list :: any)[cell] = nil
			end
		end
		truth[district] = dug
	end

	-- Takes back what is left of a batch; true if anything was.
	local function lose(batch: Batch): boolean
		local list, dug = ops[batch.District] or {}, truth[batch.District]
		local lost = {}
		for _, cell in batch.Cells do
			local op = list[cell]
			if op and op.Batch == batch then
				(list :: any)[cell] = nil
				local open = dug ~= nil and string.byte(dug, cell) == 49
				if open ~= op.Open then
					shown[batch.District] = Cave.Set(dugOf(batch.District), cell, open)
					table.insert(lost, cell)
				end
			end
		end
		if #lost > 0 then
			actions.Show(batch.District, lost, not batch.Fill)
		end
		return #lost > 0
	end

	local function answered(batch: Batch): boolean
		for _, op in ops[batch.District] or {} do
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

	-- Cells dug that the server has not counted yet.
	function strokes.Uncounted(district: DistrictId): number
		local count = 0
		for cell, op in ops[district] or {} do
			local dug = truth[district]
			if op.Open and dug and string.byte(dug, cell) == 48 then
				count += 1
			end
		end
		return count
	end

	function strokes.Step()
		local time = os.clock()
		while sent[1] and time - sent[1] > WINDOW do
			table.remove(sent, 1)
		end
		while queue[1] and #sent < MAX_CALLS do
			local batch = queue[1]
			local ripe = #queue > 1 or current == nil or #batch.Cells >= MAX_CELLS
			if not ripe and time - batch.Born < UiConfig.DigSendSeconds then
				break
			end
			table.remove(queue, 1)
			batch.SentAt = time
			table.insert(sent, time)
			table.insert(flight, batch)
			actions.Send(batch.District, batch.Cells, batch.Fill)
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

return CaveStrokes
