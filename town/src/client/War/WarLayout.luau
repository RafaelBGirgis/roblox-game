--!strict
-- Where everything on the war screen goes, as plain numbers (see Ui/Layout). The squads stand along the foot of the screen, the
-- golem's moves beside Roblox's jump button, and a column at the left stays free for the mode (kit.Free).
local Layout = require(script.Parent.Parent:WaitForChild("Ui").Layout)

type Rect = Layout.Rect

export type War = {
	Supplies: Rect,
	Goal: Rect,
	Leave: Rect,
	Free: Rect,
	Message: Rect,
	Bar: Rect, -- the squads
	Chip: { W: number, H: number },
	Orders: { Rect }, -- With me, Hold, Call, Map
	Moves: { Rect }, -- Stomp, Throw, then four of the mode
	Confirm: Rect,
	Round: boolean, -- for thumbs
	Small: boolean,
	Map: Rect, -- the small map of a battle seen from above
}
export type Sheet = { Panel: Rect, List: Rect, Row: number }
export type Map = { Panel: Rect, Map: Rect, Title: Rect, Close: Rect, Bar: Rect, Orders: Rect }

local WarLayout = {}

local EDGE = 8
local GAP = 6
local TOP = 44
local FREE_W, FREE_H = 172, 176
local BOARD_TOP = 118 -- what the mode shows over the war map on an upright screen
WarLayout.Orders = 4
WarLayout.Moves = 6

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- Keys that grow out of the lower right corner, two in a row; on a low screen a second pair goes further left instead
local function moves(right: number, bottom: number, size: number, low: boolean): { Rect }
	local each = size + (if size < 60 then 4 else 8)
	local list: { Rect } = {}
	for index = 0, WarLayout.Moves - 1 do
		local column, row = index % 2, math.floor(index / 2)
		if low and row == 2 then
			column, row = column + 2, 0
		end
		local x, y = right - size - column * each, bottom - size - row * each
		if row > 0 and y < EDGE + TOP + 4 then
			x -= TOP + GAP -- beside the key for leaving, not under it
		end
		table.insert(list, rect(x, y, size, size))
	end
	return list
end

-- `above`: a battle seen from above, where nobody walks or jumps by thumb, and a small map stands in the corner
function WarLayout.War(w: number, h: number, touch: boolean, above: boolean?): War
	local jump = if above then nil else Layout.Hud(w, h, touch).Jump
	local small = math.min(w, h) <= 500
	local short = h < 430 and w >= 540 -- a phone on its side
	local narrow = w < 610 and not short

	local supplies = rect(EDGE, EDGE, FREE_W, 60)
	local leave = rect(w - EDGE - TOP, EDGE, TOP, TOP)
	local goal: Rect
	if narrow then
		goal = rect(EDGE, supplies.Y + supplies.H + GAP, w - EDGE * 2, 48)
	else
		local width = math.min(420, w - (EDGE + FREE_W + GAP) * 2)
		goal = rect((w - width) / 2, EDGE, width, 48)
	end
	local freeY = if narrow then goal.Y + goal.H + GAP else supplies.Y + supplies.H + GAP

	local chip = if small then { W = 50, H = 54 } else { W = 60, H = 62 }
	local bar: Rect
	local map = rect(EDGE, h, 0, 0)
	if above and short then
		-- The map under the key for leaving, the golem's moves under it, and the squads between them and the mode's room
		local wide = math.min(120, h - EDGE * 2 - TOP - GAP * 2 - 60)
		map = rect(w - EDGE - wide, EDGE + TOP + GAP, wide, wide)
		local start = EDGE + FREE_W + GAP
		bar = rect(start, h - 4 - chip.H, w - EDGE - 130 - GAP - start, chip.H)
	elseif above and narrow then
		bar = rect(EDGE, h - EDGE - chip.H, w - EDGE * 2, chip.H)
		local wide = math.min(136, bar.Y - TOP - GAP * 3 - (freeY + FREE_H))
		map = rect(EDGE, bar.Y - TOP - GAP * 2 - wide, wide, wide)
	elseif above then
		local wide = math.clamp(h - EDGE - GAP - (freeY + FREE_H), 100, 220)
		map = rect(EDGE, h - EDGE - wide, wide, wide)
		local start = EDGE + wide + GAP * 2
		local room = w - EDGE - start
		local width = math.min(room, (chip.W + 4) * 11)
		bar = rect(math.max(start, (w - width) / 2), h - 10 - chip.H, width, chip.H)
	elseif jump and short then
		-- Right of the mode's room, which reaches down to the thumb stick here
		local from = EDGE + FREE_W + GAP
		bar = rect(from, h - 4 - chip.H, jump.X - 8 - from, chip.H)
	elseif jump then
		bar = rect(EDGE, jump.Y - 10 - chip.H, w - EDGE * 2, chip.H)
	else
		local width = math.min(w - EDGE * 2, (chip.W + 4) * 11)
		bar = rect((w - width) / 2, h - 10 - chip.H, width, chip.H)
	end

	local orders: { Rect } = {}
	local each = math.min(104, (bar.W - GAP * (WarLayout.Orders - 1)) / WarLayout.Orders)
	local from = bar.X + (bar.W - each * WarLayout.Orders - GAP * (WarLayout.Orders - 1)) / 2
	for index = 0, WarLayout.Orders - 1 do
		table.insert(orders, rect(from + index * (each + GAP), bar.Y - GAP - TOP, each, TOP))
	end

	-- On the smallest phones held upright three rows of them have to fit
	local size = if narrow and h < 560 then 44 elseif small then 60 else 72
	local list: { Rect }
	if above and short then
		list = moves(w - EDGE, h - 6, 60, true)
	elseif jump and short then
		-- Beside the orders, over the jump button
		list = moves(w - EDGE, math.min(jump.Y - 10, orders[1].Y - 4), size, true)
	else
		list = moves(w - EDGE - (if touch then 0 else 6), orders[1].Y - 10, size, false)
	end

	-- Only the smallest phones, held upright, have less than FREE_H
	local free = rect(EDGE, freeY, FREE_W, FREE_H)
	if narrow then
		free.H = math.min(FREE_H, orders[1].Y - GAP - freeY)
	end

	local message: Rect
	if narrow then
		local y = list[1].Y - GAP - 40
		message = rect(EDGE + FREE_W + GAP, goal.Y + goal.H + GAP, w - EDGE * 2 - FREE_W - GAP, 58)
		if message.W < 180 then
			y = math.max(y, freeY + free.H + GAP)
			local foot = if above then map.Y else orders[1].Y
			message = rect(EDGE, y, list[2].X - GAP - EDGE, math.min(58, foot - GAP - y))
			if message.H < 36 then
				message = table.clone(goal) -- for a moment, instead of what to do
			end
		end
	else
		message = rect(goal.X, goal.Y + goal.H + GAP, goal.W, if short then 34 else 40)
	end
	return {
		Supplies = supplies,
		Goal = goal,
		Leave = leave,
		Free = free,
		Message = message,
		Bar = bar,
		Chip = chip,
		Orders = orders,
		Moves = list,
		Confirm = rect(w - EDGE - 220, EDGE + TOP + GAP, 220, 104),
		Round = jump ~= nil or (above == true and touch),
		Small = small,
		Map = map,
	}
end

-- The sheet with the modes, and the one for calling squads: a title, and a list under it
function WarLayout.Sheet(w: number, h: number, rows: number, row: number): Sheet
	local width = math.min(w - EDGE * 2, 520)
	local height = math.min(h - EDGE * 2, 60 + rows * (row + GAP) + 12)
	return {
		Panel = rect((w - width) / 2, (h - height) / 2, width, height),
		List = rect(12, 56, width - 24, height - 56 - 12),
		Row = row,
	}
end

-- The war map that fills the screen: as big as it can be under the goal, beside what the mode shows at the left, or upright under it.
-- `ratio`: width of the land by its height
function WarLayout.Board(w: number, h: number, touch: boolean, ratio: number): Rect
	local war = WarLayout.War(w, h, touch)
	local free = war.Free
	local top = war.Goal.Y + war.Goal.H + GAP
	if h > w then
		top += BOARD_TOP
		local wide = math.min(w - EDGE * 2, (h - top - EDGE) * ratio)
		return rect((w - wide) / 2, h - EDGE - wide / ratio, wide, wide / ratio)
	end
	local roomW, roomH = w - EDGE * 2, h - top - EDGE
	local wide = math.min(roomW - free.W - GAP, roomH * ratio)
	local high = wide / ratio
	-- In the middle, unless that column is in its way
	return rect(math.max(free.X + free.W + GAP, (w - wide) / 2), top + (roomH - high) / 2, wide, high)
end

-- The map over everything, the squads at its foot. `ratio`: width of the land by its height
function WarLayout.Map(w: number, h: number, ratio: number): Map
	local chip = 50
	local wide = w > h
	local panel = rect(EDGE, EDGE, w - EDGE * 2, h - EDGE * 2)
	if wide then
		-- The squads in a column at the right
		local column = 118
		local mapH = math.min(panel.H - 16, (panel.W - column - 28) / ratio)
		local mapW = mapH * ratio
		panel.W = mapW + column + 28
		panel.H = mapH + 16
		panel.X, panel.Y = (w - panel.W) / 2, (h - panel.H) / 2
		local x = mapW + 18
		return {
			Panel = panel,
			Map = rect(8, 8, mapW, mapH),
			Title = rect(x, 8, column - TOP - 4, TOP),
			Close = rect(panel.W - 8 - TOP, 8, TOP, TOP),
			Bar = rect(x, 8 + TOP + GAP, column, mapH - (TOP + GAP) * 2),
			Orders = rect(x, 8 + mapH - TOP, column, TOP),
		}
	end
	local mapW = math.min(panel.W - 16, (panel.H - 8 - TOP - GAP - GAP - chip - GAP - TOP - 8) * ratio)
	local mapH = mapW / ratio
	panel.H = 8 + TOP + GAP + mapH + GAP + chip + GAP + TOP + 8
	panel.Y = (h - panel.H) / 2
	local y = 8 + TOP + GAP + mapH + GAP
	return {
		Panel = panel,
		Map = rect((panel.W - mapW) / 2, 8 + TOP + GAP, mapW, mapH),
		Title = rect(14, 8, panel.W - 28 - TOP, TOP),
		Close = rect(panel.W - 8 - TOP, 8, TOP, TOP),
		Bar = rect(8, y, panel.W - 16, chip),
		Orders = rect(8, y + chip + GAP, panel.W - 16, TOP),
	}
end

return table.freeze(WarLayout)
