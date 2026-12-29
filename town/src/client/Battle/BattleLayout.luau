--!strict
-- Where everything on the fight screen goes, as plain numbers (see Ui/Layout). Thumbs first: the moves sit around
-- Roblox's jump button, the middle of the screen stays free for the giants.
local Layout = require(script.Parent.Parent:WaitForChild("Ui").Layout)

type Rect = Layout.Rect

export type Fight = {
	Courage: Rect,
	Clock: Rect,
	Leave: Rect,
	Points: Rect,
	PointRows: number,
	Feed: Rect,
	FeedRows: number,
	Notice: Rect,
	Banner: Rect,
	Moves: { [string]: Rect },
	Round: boolean, -- round keys for thumbs, square ones with their key names otherwise
	Free: Rect, -- names over giants are shown in here
	Confirm: Rect,
	Stick: Rect?,
	Jump: Rect?,
}

export type Card = { Panel: Rect, Top: number, Columns: number, RowHeight: number }

local BattleLayout = {}

local EDGE = 8
local GAP = 6
local TOP = 44
BattleLayout.PointRow = 22
BattleLayout.FeedRow = 32

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

local function placeMoves(w: number, h: number, narrow: boolean, jump: Rect?): ({ [string]: Rect }, number)
	local moves: { [string]: Rect } = {}
	local movesTop: number
	if jump then
		-- Rows of keys that grow out of the jump button's corner
		local size = if math.min(w, h) <= 500 then 64 else 84
		local big = size + 12
		local middleX, middleY = jump.X + jump.W / 2, jump.Y + jump.H / 2
		local right = math.min(w - EDGE - size, middleX - size / 2)
		local second = jump.Y - 10 - size
		local column = size + 12
		moves.Shove = rect(jump.X - 10 - big, middleY - big / 2, big, big)
		moves.Volley = rect(right, second, size, size)
		moves.Stomp = rect(right - column, second, size, size)
		if narrow then
			moves.Dash = rect(right, second - 10 - size, size, size)
			moves.Brace = rect(right - column, second - 10 - size, size, size)
			movesTop = moves.Dash.Y
		else
			moves.Dash = rect(right - column * 2, second, size, size)
			moves.Brace = rect(moves.Shove.X - 10 - size, middleY - size / 2, size, size)
			movesTop = second
		end
	else
		local size = math.min(82, (w - EDGE * 2 - GAP * 2 * 4) / 5)
		local each = size + GAP * 2
		local x = (w - (each * 5 - GAP * 2)) / 2
		for index, move in { "Shove", "Volley", "Stomp", "Dash", "Brace" } do
			moves[move] = rect(x + (index - 1) * each, h - 14 - size, size, size)
		end
		movesTop = h - 14 - size
	end
	return moves, movesTop
end

function BattleLayout.Fight(w: number, h: number, touch: boolean): Fight
	local hud = Layout.Hud(w, h, touch)
	local stick, jump = hud.Stick, hud.Jump
	local short = h < 430 and w >= 560 -- a phone on its side
	local narrow = w < 610 and not short

	local leave = rect(w - EDGE - TOP, EDGE, TOP, TOP)
	local below = EDGE + TOP + GAP
	local clockW = if narrow then 74 else 96
	local clock: Rect
	local courage: Rect
	if narrow then
		clock = rect(leave.X - GAP - clockW, EDGE, clockW, TOP)
		courage = rect(EDGE, EDGE, clock.X - GAP - EDGE, TOP)
	else
		clock = rect((w - clockW) / 2, EDGE, clockW, TOP)
		courage = rect(EDGE, EDGE, math.min(300, clock.X - GAP * 2 - EDGE), TOP)
	end

	-- The keys come first; the lists get what is left above them.
	local moves, movesTop = placeMoves(w, h, narrow, jump)

	local rows = if short or narrow then 4 elseif touch then 6 else 8
	if short and stick then
		rows = math.clamp(math.floor((stick.Y - below - 8) / BattleLayout.PointRow), 2, rows)
	end
	local pointsW = if narrow then 142 elseif short then 150 else 200
	local points = rect(EDGE, below, pointsW, rows * BattleLayout.PointRow + 8)
	local feedRows = if short then math.clamp(math.floor((movesTop - below) / BattleLayout.FeedRow), 1, 2) else 3
	local feedW = if narrow then w - EDGE * 2 - pointsW - GAP elseif short then 206 else 280
	local feed = rect(w - EDGE - feedW, below, feedW, feedRows * BattleLayout.FeedRow)

	local notice: Rect
	local banner: Rect
	local under = not short and feed.X - points.X - points.W < 420 -- no room between the two lists
	if under then
		local width = math.min(w - EDGE * 2, 440)
		local y = below + points.H + GAP
		notice = rect((w - width) / 2, y, width, 36)
		banner = rect((w - width) / 2, y, width, 96)
	else
		local left, right = points.X + points.W + GAP * 2, feed.X - GAP * 2
		local width = math.min(right - left, 420)
		notice = rect((left + right - width) / 2, below, width, 36)
		banner = rect((left + right - width) / 2, below, width, if short then 74 else 96)
		if short and banner.Y + banner.H > movesTop then
			-- The smallest phones: over the points for a moment, rather than over the keys
			banner = rect(EDGE, below, math.min(320, moves.Dash.X - GAP - EDGE), 74)
		end
	end

	local freeTop = if under then notice.Y + notice.H + GAP elseif short then below else below + 36 + GAP
	local free = rect(EDGE, freeTop, w - EDGE * 2, movesTop - GAP - freeTop)
	if short then
		-- Between the lists and the keys there is no height left; use the middle instead.
		local left = points.X + points.W + GAP
		free = rect(left, freeTop, moves.Dash.X - GAP - left, h - 40 - freeTop)
	end
	return {
		Courage = courage,
		Clock = clock,
		Leave = leave,
		Points = points,
		PointRows = rows,
		Feed = feed,
		FeedRows = feedRows,
		Notice = notice,
		Banner = banner,
		Moves = moves,
		Round = jump ~= nil,
		Free = free,
		Confirm = rect(w - EDGE - 220, below, 220, 104),
		Stick = stick,
		Jump = jump,
	}
end

BattleLayout.CardBottom = 98

-- The card before the first fight, for `rows` lines about the town.
function BattleLayout.Card(w: number, h: number, rows: number): Card
	local two = w >= 560
	local columns = if two then 2 else 1
	local width = math.min(w - EDGE * 2, if two then 620 else 400)
	local top = if two then 64 else 78 -- the sentence under the title takes one line or two
	local rowHeight = 50
	local lines = math.ceil(rows / columns)
	local height = math.min(h - EDGE * 2, top + lines * rowHeight + BattleLayout.CardBottom)
	return {
		Panel = rect((w - width) / 2, (h - height) / 2, width, height),
		Top = top,
		Columns = columns,
		RowHeight = rowHeight,
	}
end

return BattleLayout
