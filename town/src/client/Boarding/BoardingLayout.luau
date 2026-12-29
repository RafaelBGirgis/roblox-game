--!strict
-- Where the soldiers' part of the fight screen goes, as plain numbers. It fits itself round what BattleLayout has placed:
-- the Board key stands on top of the moves, the gemstones hang under the line of help.
local BattleLayout = require(script.Parent.Parent:WaitForChild("Battle").BattleLayout)

export type Rect = { X: number, Y: number, W: number, H: number }
export type Boarding = {
	Board: Rect,
	Home: Rect,
	Kinds: { Rect }, -- one per trained kind
	Lines: { Rect }, -- one or two: my gemstone, and the one my soldiers are after
}

local BoardingLayout = {}

local EDGE = 8
local GAP = 6
local CHIP = 44
local BIG = 60
local LINE = 34

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- Under the line of help. On the smallest phones there is only room for one, in its place.
local function placeLines(fight: BattleLayout.Fight, left: number, top: number): { Rect }
	local notice = fight.Notice
	local width = math.min(notice.W, 420)
	local x = notice.X + (notice.W - width) / 2
	local lines: { Rect } = {}
	for index = 1, 2 do
		local y = notice.Y + notice.H + GAP + (index - 1) * (LINE + 4)
		if y + LINE <= top then
			table.insert(lines, rect(x, y, width, LINE))
		elseif index == 1 then
			table.insert(lines, rect(x, notice.Y, math.min(width, left - GAP - x), LINE))
		end
	end
	return lines
end

function BoardingLayout.Place(w: number, h: number, fight: BattleLayout.Fight): Boarding
	local top, left = math.huge, math.huge
	for _, move in fight.Moves do
		top = math.min(top, move.Y)
		left = math.min(left, move.X)
	end
	local short = h < 430 and w >= 560
	local wide = CHIP * 3 + GAP * 3 + BIG
	local kinds: { Rect } = {}
	local board: Rect
	local home: Rect
	if short then
		-- A phone on its side has no room above the moves: a block in the bottom middle, between stick and moves
		local stick = fight.Stick
		local from = if stick then stick.X + stick.W + GAP else EDGE
		local x = math.max(from, math.min(left - GAP * 2 - wide, (from + left - wide) / 2))
		local y = h - EDGE - BIG
		if x + wide > left - GAP then
			-- Too narrow even for that: two rows
			x = math.max(from, left - GAP - CHIP * 3 - GAP * 2)
			for index = 1, 3 do
				kinds[index] = rect(x + (index - 1) * (CHIP + GAP), h - EDGE - CHIP, CHIP, CHIP)
			end
			board = rect(x + (CHIP + GAP) * 3 - GAP - BIG, h - EDGE - CHIP - GAP - BIG, BIG, BIG)
			home = rect(x, board.Y + BIG - CHIP, CHIP + 20, CHIP)
			return { Board = board, Home = home, Kinds = kinds, Lines = placeLines(fight, left, math.min(top, board.Y)) }
		end
		for index = 1, 3 do
			kinds[index] = rect(x + (index - 1) * (CHIP + GAP), y + BIG - CHIP, CHIP, CHIP)
		end
		board = rect(x + (CHIP + GAP) * 3, y, BIG, BIG)
		home = rect(x, y - GAP - CHIP, CHIP * 2 + GAP, CHIP)
	else
		local y = top - 12 - BIG
		local right = w - EDGE
		if fight.Stick == nil then
			-- Without thumbs the moves are in the bottom middle, and so is this
			right = (w + wide) / 2
		end
		board = rect(right - BIG, y, BIG, BIG)
		for index = 1, 3 do
			kinds[index] = rect(right - wide + (index - 1) * (CHIP + GAP), y + BIG - CHIP, CHIP, CHIP)
		end
		home = rect(right - wide - GAP - CHIP * 2, y + BIG - CHIP, CHIP * 2, CHIP)
		if home.X < EDGE then
			home = rect(right - CHIP * 2, y - GAP - CHIP, CHIP * 2, CHIP)
		end
	end

	return {
		Board = board,
		Home = home,
		Kinds = kinds,
		Lines = placeLines(fight, left, math.min(if short then top else math.huge, board.Y, home.Y)),
	}
end

-- The barracks sheet.
function BoardingLayout.Barracks(w: number, h: number): Rect
	local width, height = math.min(w - EDGE * 2, 440), math.min(h - EDGE * 2, 316)
	return rect((w - width) / 2, (h - height) / 2, width, height)
end

return table.freeze(BoardingLayout)
