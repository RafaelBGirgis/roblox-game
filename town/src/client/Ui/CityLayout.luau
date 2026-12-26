--!strict
-- Where everything of the kingdom's screens goes, as plain numbers, so it can be checked for every size without Roblox.
-- Input is the safe area (below Roblox's top bar, clear of notches) in layout pixels.
local Layout = require(script.Parent.Layout)

export type Rect = Layout.Rect

export type Hud = {
	People: Rect, -- how many, how happy; opens the people page
	Goods: Rect, -- the bar of goods; opens the ledger
	GoodsShown: number, -- how many fit, coins included
	Castle: Rect,
	Book: Rect,
	Settings: Rect,
	Request: Rect,
	Warning: Rect,
	Toasts: Rect,
	Banner: Rect, -- a big moment; takes the place of request and warning
	Inside: Rect, -- the caves; right beside it
	Build: Rect, -- "Outside": the shoulders and all other open ground
	Map: Rect, -- the map of the world, in the same row
	Slots: { Rect }, -- Battle and what other parts of the game add, see HudController.AddButton
	Panel: Rect, -- settings, over everything
	Page: Rect, -- the kingdom sheet and the town book, over everything
	Marker: Rect, -- the pin of the request stays in here
	Middle: Rect, -- where the golem stands; nothing that stays may cover it
	Stick: Rect?,
	Jump: Rect?,
}

export type Build = {
	Side: boolean, -- the controls stand in a column at the right instead of above and below
	Figure: Rect, -- the small golem: which district this is
	Goods: Rect,
	GoodsShown: number,
	Done: Rect,
	Tools: Rect,
	Panel: Rect, -- cards, the thing in hand, a building, the map of the golem
	Header: Rect, -- the district's name and the request, over the view
	Free: Rect, -- where the district is seen
	Corner: { Rect }, -- undo, redo, see it all; they lie on the view
	Digging: Rect, -- how much is left to dig, on the view
	Check: Rect, -- the key that shows how every building does; on the view, under the other three
	Plans: Rect, -- "12 planned", beside it
	Toasts: Rect,
	Page: Rect,
	Tabs: Rect, -- inside Panel
	Cards: Rect, -- inside Panel
	Card: Rect, -- size of one card
	Down: boolean, -- cards run down instead of across
	Columns: number,
	-- Only in the city view of an open district (CityLayout.City): nearly all of the screen is the city, and what the
	-- panel holds lies along an edge, in a room of its own for each mode
	City: boolean?,
	Rooms: { [string]: Rect }?, -- by mode, and "BuildingLeft" for a card that would cover its building on the right
	Compass: Rect?,
	Low: boolean?, -- so little height that keys which are not needed now make room
	ToolSize: number?, -- of one round key
	ToolColumns: number?, -- the tools stand in so many columns; 0: in a row
	Cut: boolean?, -- the map is the golem cut open (CityLayout.Cut)
	Floors: Rect?, -- the keys of a cave's floors, at the right edge (CityLayout.FloorSpots)
	HeaderOpen: Rect?, -- the request unfolded; Header is the folded one
}

local CityLayout = {}

local EDGE = 8
local GAP = 6
local ROW = 44
CityLayout.ToolGap = 5
CityLayout.TabGap = 4
CityLayout.Tabs = 7
CityLayout.Inset = 6 -- between a panel's edge and what is in it
CityLayout.CardGap = 6
CityLayout.Slots = 4
CityLayout.Low = 600 -- on a lower screen a passing name stands between the request and the messages, not under them
CityLayout.BarHeight = 58 -- of the slim bar of the city view

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- Roblox's own touch buttons (TouchJump and the dynamic thumbstick's resting place).
local function thumbs(w: number, h: number): (Rect, Rect)
	if math.min(w, h) <= 500 then
		return rect(0, h - 130, 130, 130), rect(w - 100, h - 94, 80, 80)
	end
	return rect(0, h - 240, 240, 240), rect(w - 175, h - 215, 130, 130)
end

-- A phone on its side.
local function isShort(w: number, h: number): boolean
	return h < 430 and w >= 540
end

local function goodsShown(width: number, each: number): number
	return math.clamp(math.floor((width - 30) / each), 2, 8)
end

-- The keys along the foot of the screen, all in one row: [4][2][Map][Inside][Outside][1][3], so that those a town starts
-- with stand in the middle and each new one joins at the side. Where thumbs leave too little room for seven, the last two
-- stand over the right end instead. `up` is how high the lowest row stands over the bottom edge.
type Dock = { Slots: { Rect }, Map: Rect, Inside: Rect, Outside: Rect }

local DOCK_GAP = 6
local DOCK_LEAST = 46 -- narrower keys can't hold their word
local DOCK_ROOM = 282 -- the least a row of five needs. Screens are narrower for a moment while a phone is turned

local function dockRow(from: number, to: number, bottom: number, small: boolean, most: number, last: Rect?): Dock?
	local room = to - from
	local main = if small then 1.18 else 1.3 -- the two ways into the town are larger
	if small and (room - DOCK_GAP * 6) / (5 + main * 2) < DOCK_LEAST then
		main = 1
	end
	local seven = (room - DOCK_GAP * 6) / (5 + main * 2)
	local five = (room - DOCK_GAP * 4) / (3 + main * 2)
	local all = seven >= DOCK_LEAST
	if not all and five < DOCK_LEAST then
		return nil
	end
	local each = math.floor(math.min(if all then seven else five, most))
	local wide = math.floor(each * main)
	-- A round picture, its word across the lower edge
	local high = if small then math.clamp(each + 6, 50, 62) else each + 8
	local mainHigh = if small then math.clamp(wide + 6, high, high + 10) else wide + 8
	local count = if all then 7 else 5
	local x = math.floor((from + to - each * (count - 2) - wide * 2 - DOCK_GAP * (count - 1)) / 2)
	local y = bottom - high
	local function take(w: number): Rect
		local tall = if w > each then mainHigh else high
		local at = rect(x, bottom - tall, w, tall)
		x += w + DOCK_GAP
		return at
	end
	local list: { Rect } = {}
	if all then
		list[4] = take(each)
	end
	local second = take(each)
	local map, inside, outside = take(each), take(wide), take(wide)
	local first = take(each)
	if all then
		return { Slots = { first, second, take(each), list[4] }, Map = map, Inside = inside, Outside = outside }
	end
	local over = last or rect(to - each, bottom - mainHigh, each, high)
	local right = over.X + over.W
	local top = over.Y - 8 - high
	return {
		Slots = {
			first,
			second,
			rect(right - each * 2 - DOCK_GAP, top, each, high),
			rect(right - each, top, each, high),
		},
		Map = map,
		Inside = inside,
		Outside = outside,
	}
end

local function dock(w: number, h: number, touch: boolean): Dock
	local right = math.max(w - EDGE, EDGE + DOCK_ROOM)
	if not touch then
		local low = h < 430
		return dockRow(EDGE, right, h - EDGE, low, if low then 62 else 82, nil) :: Dock
	end
	local stick, jump = thumbs(w, h)
	local most = if math.min(w, h) <= 500 then 62 else 74
	-- Between the thumbs, or above them on a screen held upright
	local between = if w >= 540
		then dockRow(
			stick.X + stick.W + 8,
			jump.X - 8,
			h - EDGE,
			true,
			most,
			rect(jump.X, jump.Y, w - EDGE - jump.X, 0)
		)
		else nil
	return between or dockRow(EDGE, right, stick.Y - 8, true, most, nil) :: Dock
end

-- `castle`: whether there is one to show already.
function CityLayout.Hud(w: number, h: number, touch: boolean, castle: boolean): Hud
	local short = isShort(w, h)
	local oneRow = w >= 540
	local wide = w >= 1180 and not short
	-- The corners: the banner of those who live here at the left, what is not the town itself at the right
	local people = if short
		then rect(EDGE, EDGE - 2, 78, 88)
		elseif oneRow then rect(EDGE, EDGE - 2, 108, 116)
		else rect(EDGE, EDGE - 2, 78, 88)
	local left = people.X + people.W + GAP
	local settings = rect(w - EDGE - ROW, EDGE, ROW, ROW)
	local book = rect(settings.X - GAP - ROW, EDGE, ROW, ROW)
	local crown = rect(book.X - GAP - ROW, EDGE, ROW, ROW)
	local until_ = if castle then crown.X - GAP else book.X - GAP
	local below = EDGE + ROW + GAP
	local requestH = if short then 58 else 64
	local request: Rect
	local goods: Rect
	if wide then
		-- What the town writes hangs beside its banner, and the goods in the middle of the screen
		request = rect(left, EDGE, 296, requestH)
		local from = request.X + request.W + GAP * 2
		local width = math.min(until_ - from, 560)
		goods = rect(math.clamp((w - width) / 2, from, until_ - width), EDGE, width, ROW + 4)
	elseif oneRow then
		goods = rect(left, EDGE, math.min(until_ - left, 560), ROW)
		request = rect(left, below, math.min(320, w / 2 - 52 - left), requestH)
	else
		goods = rect(left, below, w - EDGE - left, ROW)
		request = rect(EDGE, people.Y + people.H + GAP + 6, w - EDGE * 2, 58)
	end
	local warning = rect(request.X, request.Y + request.H + GAP, request.W, ROW)
	if short then
		warning.X, warning.W = EDGE, request.X + request.W - EDGE
	end

	local stick: Rect?, jump: Rect? = nil, nil
	if touch then
		stick, jump = thumbs(w, h)
	end
	local foot = dock(w, h, touch)

	-- Words that come and go: under the keys at the right, away from the golem
	local toasts: Rect
	if not oneRow then
		toasts = rect(EDGE, warning.Y + warning.H + GAP, w - EDGE * 2, 74)
	else
		local free = w - request.X - request.W - EDGE
		local width = math.min(310, if h < CityLayout.Low then free - 118 else free - EDGE)
		toasts = rect(w - EDGE - width, below, width, if short and h < 340 then 34 else 74)
	end
	local banner = if short
		then rect(EDGE, below, request.X + request.W - EDGE, 106)
		elseif oneRow then rect(left, below, math.min(400, w - 32 - left), 106)
		else rect(EDGE, request.Y, request.W, 106)

	local top = foot.Inside.Y
	for _, key in foot.Slots do
		top = math.min(top, key.Y)
	end
	local markerLeft = if short then request.X + request.W + 14 else 14
	local markerTop = if short then below else warning.Y + warning.H + 8
	local half = if short then 45 else 50
	local middle = rect(w / 2 - half, below, half * 2, foot.Inside.Y - below - 4)
	if not oneRow then
		middle.Y = warning.Y + warning.H + 80
		middle.H = math.max(60, h - 200 - middle.Y)
	end
	local panelW, panelH = math.min(380, w - EDGE * 2), math.min(400, h - EDGE * 2)
	local pageW, pageH = math.min(820, w - EDGE * 2), math.min(620, h - EDGE * 2)
	return {
		People = people,
		Goods = goods,
		GoodsShown = goodsShown(goods.W - 30, if goods.W < 340 then 56 else 78),
		Castle = crown,
		Book = book,
		Settings = settings,
		Request = request,
		Warning = warning,
		Toasts = toasts,
		Banner = banner,
		Map = foot.Map,
		Inside = foot.Inside,
		Build = foot.Outside,
		Slots = foot.Slots,
		Panel = rect((w - panelW) / 2, (h - panelH) / 2, panelW, panelH),
		Page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH),
		Marker = rect(markerLeft, markerTop, w - 14 - markerLeft, math.max(90, top - 10 - markerTop)),
		Middle = middle,
		Stick = stick,
		Jump = jump,
	}
end

-- Three keys down the left edge of the view, and a line of words beside them. Then the key of check mode and the plans:
-- under the three, or beside the last of them where the view is so low that a passing word at its foot would cover them.
local function overView(free: Rect): ({ Rect }, Rect, Rect, Rect)
	local corner = {}
	for index = 0, 2 do
		table.insert(corner, rect(free.X + 2, free.Y + 2 + index * (ROW + 4), ROW, ROW))
	end
	local room = free.W - ROW - 14
	local width = math.min(room, 300)
	local low = free.H < 250
	local check = if low
		then rect(free.X + 2 + ROW + 4, corner[3].Y, ROW, ROW)
		else rect(free.X + 2, free.Y + 2 + 3 * (ROW + 4), ROW, ROW)
	local plans = rect(check.X + ROW + 4, check.Y, math.min(118, free.X + free.W - 2 - check.X - ROW - 4), ROW)
	return corner, rect(free.X + ROW + 8 + (room - width) / 2, free.Y + 4, width, 28), check, plans
end

-- What is in the panel: the groups in a row on top, the cards under it.
local function fillPanel(panel: Rect): (Rect, Rect, Rect, boolean, number)
	local inset = CityLayout.Inset
	local tabs = rect(panel.X + inset, panel.Y + inset, panel.W - inset * 2, ROW)
	local cards = rect(tabs.X, tabs.Y + ROW + 5, tabs.W, panel.H - inset * 2 - ROW - 5)
	local down = cards.H >= 300
	if down then
		-- One under the other and wide, so that each can be read at a glance
		local columns = math.max(1, math.floor((cards.W + CityLayout.CardGap) / 300))
		local width = (cards.W - 6 - (columns - 1) * CityLayout.CardGap) / columns
		return tabs, cards, rect(0, 0, width, 104), true, columns
	end
	return tabs, cards, rect(0, 0, math.clamp(cards.W * 0.58, 184, 214), cards.H), false, 1
end

function CityLayout.Build(w: number, h: number): Build
	local pageW, pageH = math.min(820, w - EDGE * 2), math.min(620, h - EDGE * 2)
	local page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH)
	if w >= 540 and w > h then
		-- Everything to press stands beside the golem, near the right thumb
		local small = h < 430
		local column = if small
			then math.clamp(w - (h - EDGE * 2) - EDGE * 3, math.min(344, w * 0.61), 392)
			else math.clamp(w * 0.34, 340, 440)
		local x = w - EDGE - column
		local top = 48
		local figure = rect(x, EDGE, 50, top)
		local done = rect(x + column - 72, EDGE, 72, top)
		local goods = rect(figure.X + 50 + GAP, EDGE, done.X - GAP - figure.X - 50 - GAP, top)
		local tools = rect(x, EDGE + top + GAP, column, if small then 50 else 58)
		local panelY = tools.Y + tools.H + GAP
		local panel = rect(x, panelY, column, h - EDGE - panelY)
		local headerH = 46
		local wide = x - EDGE * 2
		local headerW = math.min(wide, 440)
		local header = rect(EDGE + (wide - headerW) / 2, EDGE, headerW, headerH)
		local free = rect(EDGE, header.Y + headerH + 4, wide, h - EDGE - header.Y - headerH - 4)
		local tabs, cards, card, down, columns = fillPanel(panel)
		local toastW = math.min(wide, 340)
		local corner, digging, check, plans = overView(free)
		return {
			Side = true,
			Figure = figure,
			Goods = goods,
			GoodsShown = math.clamp(math.floor((goods.W - 26) / 50), 2, 6),
			Done = done,
			Tools = tools,
			Panel = panel,
			Header = header,
			Free = free,
			Corner = corner,
			Digging = digging,
			Check = check,
			Plans = plans,
			Toasts = rect(EDGE + (wide - toastW) / 2, h - EDGE - 34, toastW, 34),
			Page = page,
			Tabs = tabs,
			Cards = cards,
			Card = card,
			Down = down,
			Columns = columns,
		}
	end
	-- Upright: what is happening above, what to do below
	local width = math.min(w - EDGE * 2, 620)
	local x = (w - width) / 2
	local figure = rect(x, EDGE, 50, 48)
	local done = rect(x + width - 72, EDGE, 72, 48)
	local goods = rect(figure.X + 50 + GAP, EDGE, done.X - GAP - figure.X - 50 - GAP, 48)
	local header = rect(x, EDGE + 48 + GAP, width, 46)
	local panelH = math.clamp(h * 0.3, 176, 250)
	local panel = rect(x, h - EDGE - panelH, width, panelH)
	local tools = rect(x, panel.Y - GAP - 52, width, 52)
	local top = header.Y + header.H + GAP
	local tabs, cards, card, down, columns = fillPanel(panel)
	local free = rect(EDGE, top, w - EDGE * 2, tools.Y - top - GAP)
	local corner, digging, check, plans = overView(free)
	return {
		Side = false,
		Figure = figure,
		Goods = goods,
		GoodsShown = math.clamp(math.floor((goods.W - 26) / 50), 2, 6),
		Done = done,
		Tools = tools,
		Panel = panel,
		Header = header,
		Free = free,
		Corner = corner,
		Digging = digging,
		Check = check,
		Plans = plans,
		Toasts = rect(x + 10, tools.Y - 40, width - 20, 34),
		Page = page,
		Tabs = tabs,
		Cards = cards,
		Card = card,
		Down = down,
		Columns = columns,
	}
end

-- The city view of an open district: the city fills the screen. A slim line on top, round tool keys in the thumb's
-- reach (down the right edge of a phone held sideways, else along the bottom), small keys down the left edge, and for
-- what the panel shows a low room along the bottom: tiles, a bar for the thing in hand, a compact card for a building.
-- With nothing open (mode "Look") there is no panel at all.
-- `keys`: how many round keys the tools have at most, Build and its brushes; 5 where nothing is said.
-- `floors`: how many keys for the floors of a cave there must be room for, 0 where this ground has only one; nil in a game
-- without such floors, whose map of the golem is the smaller one.
function CityLayout.City(w: number, h: number, keys: number?, floors: number?): Build
	local pageW, pageH = math.min(820, w - EDGE * 2), math.min(620, h - EDGE * 2)
	local page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH)
	local side = w >= 540 and h < 500 -- a phone on its side
	local big = w >= 900 and h >= 600
	local edge = if big then 10 else 6
	local top = if big then 48 else ROW
	local key = if big then 62 else 48
	local each = if big then 52 else ROW -- a small key at the left edge, and a group of buildings
	local step = each + 4

	-- The line on top
	local figure = if big then rect(edge, edge, 76, 76) else rect(edge, edge, ROW, top)
	local done = rect(w - edge - (if big then 76 else 64), edge, if big then 76 else 64, top)
	local header: Rect, goods: Rect
	local below = edge + top + GAP
	if w >= 540 then
		local chip = math.clamp(w * 0.27, 156, if big then 300 else 250)
		header = rect(done.X - GAP - chip, edge, chip, top)
		local room = header.X - GAP - figure.X - figure.W - GAP
		goods = rect(figure.X + figure.W + GAP, edge, math.min(room, 460), top)
	else
		goods = rect(figure.X + figure.W + GAP, edge, done.X - GAP - figure.X - figure.W - GAP, top)
		header = rect(edge, below, math.min(w - edge * 2, 230), ROW)
		below += ROW + GAP
	end

	-- The tools
	local most = keys or 5 -- Build and four brushes; in a cavern one more
	local tools: Rect
	local columns = 0
	if side then
		-- In one column wherever keys of a thumb's size allow it
		key = math.clamp(math.floor((h - edge - below + 4) / most) - 4, ROW, key)
		local fit = math.max(1, (h - edge - below + 4) // (key + 4))
		columns = math.ceil(most / fit)
		local rows = math.ceil(most / columns)
		local wide = columns * key + (columns - 1) * 4
		tools = rect(w - edge - wide, below, wide, rows * (key + 4) - 4)
	else
		key = math.clamp(math.floor((w - edge * 2 + 6) / most) - 6, ROW, key)
		local wide = most * (key + 6) - 6
		tools = rect((w - wide) / 2, h - edge - key, wide, key)
	end

	-- The request unfolded: under its chip, beside the tools
	local openW = math.min(if big then 420 else 340, w - edge * 2)
	local headerOpen = rect(header.X + header.W - openW, header.Y + header.H + 4, openW, if big then 92 else 80)
	if w < 540 then
		headerOpen = rect(edge + figure.W + GAP, header.Y, w - edge * 2 - figure.W - GAP, 84) -- beside undo
	elseif side then
		headerOpen.X = math.min(headerOpen.X, tools.X - GAP - openW)
	end

	-- Small keys down the left edge: undo, redo, all of it, north, check. Where five don't fit, the last one stands at
	-- the head of a second column, over whatever lies along the bottom.
	local leftEdge = edge + figure.W + GAP
	local under = if big then figure.Y + figure.H + 16 else below -- its name stands under the golem
	local floor = if side then h - edge else tools.Y - GAP
	local fit = math.max(1, (floor - under + 4) // step)
	local function small(index: number): Rect
		local column, row = (index - 1) // fit, (index - 1) % fit
		return rect(edge + column * step + (if big then 12 else 0), under + row * step, each, each)
	end
	local corner = { small(1), small(2), small(3) }
	local compass, check = small(4), small(5)
	-- What is said on the view stands in a line under the top: "12 planned", then what is left to dig
	local lineX = if fit < 5 then math.max(leftEdge, check.X + step) else leftEdge
	local plans = rect(lineX, below, 112, ROW)
	local lineEnd = if side then tools.X - GAP else w - edge
	local high = floors or 0
	local floorW = if big then 156 else ROW
	if high > 0 and not big then
		lineEnd -= floorW + GAP
	end
	local digging = rect(plans.X + plans.W + 4, below, math.min(300, lineEnd - plans.X - plans.W - 4), 28)

	-- Where the city is seen, and the rooms along its edge
	local free: Rect
	local barX: number, barW: number, barBottom: number
	local foot = h - edge -- of what takes the place of the tools
	if side then
		barX, barW, barBottom = leftEdge, tools.X - GAP - leftEdge, foot
		free = rect(leftEdge, below, barW, foot - below)
	else
		barW = math.min(w - edge * 2, if big then 860 else 620)
		barX, barBottom = (w - barW) / 2, tools.Y - GAP
		free = rect(0, below, w, barBottom - below)
	end
	-- The groups and their tiles
	local tile = if big then rect(0, 0, 250, 88) else rect(0, 0, 184, 62)
	if barW % (tile.W + CityLayout.CardGap) < 24 or barW % (tile.W + CityLayout.CardGap) > 178 then
		tile.W -= 14 -- a piece of the next one is always seen: the row goes on
	end
	local cards = rect(barX, barBottom - (each + 5 + tile.H + 4), barW, each + 5 + tile.H + 4)
	-- A brush: one line that leaves the tools where they are, to change to another
	local paintW = math.min(barW, if h < 300 then 370 else 470)
	local paint = rect(barX + (barW - paintW) / 2, barBottom - CityLayout.BarHeight, paintW, CityLayout.BarHeight)
	-- The thing in hand: it takes the place of the tools
	local wide = if side then w - edge - leftEdge else w - edge * 2
	local holdW = math.min(wide, if side and h < 300 then 460 else 640)
	local slim = holdW >= 440
	local holdH = if slim then CityLayout.BarHeight else 106
	local holdX = if side then leftEdge + (wide - holdW) / 2 else (w - holdW) / 2
	local hold = rect(holdX, foot - holdH, holdW, holdH)
	local checkH = if holdW >= 600 then CityLayout.BarHeight else 106
	-- A building
	local cardW = math.min(barW, math.clamp(w / 3, 344, 400))
	local cardH = math.clamp(h * 0.4, 136, 210)
	local card: Rect, cardLeft: Rect
	if big then
		-- Down the side, under the line on top
		card = rect(w - edge - cardW, below, cardW, cardH)
		cardLeft = rect(leftEdge, math.max(below, plans.Y + ROW + GAP), cardW, cardH)
	elseif side then
		card = rect(w - edge - cardW, foot - cardH, cardW, cardH)
		cardLeft = rect(leftEdge, foot - cardH, cardW, cardH)
	else
		card = rect(barX, foot - cardH, barW, cardH)
		cardLeft = card
	end
	local floorKeys: Rect? = nil
	if high > 0 then
		-- Under a building's card on a large screen, under the top line on a small one
		local floorKey = if big then 50 else ROW
		local y = if big then card.Y + card.H + GAP else below
		local x = if big then w - edge - floorW else lineEnd + GAP
		floorKeys = rect(x, y, floorW, high * (floorKey + 4) - 4)
	end
	local mapW = math.min(340, w - lineX - edge)
	local mapH = math.min(4 * ROW + 3 * 3 + 8, foot - below)
	local map = rect(lineX, below, mapW, mapH)
	if floors then
		-- The golem cut open: as much as its caves with all their floors need
		mapW = math.min(if big then 660 else 560, w - lineX - edge)
		mapH = math.min(CityLayout.CutHigh, h - edge - below)
		map = rect(if big then (w - mapW) / 2 else lineX, below, mapW, mapH)
	end
	local toastW = math.min(340, lineEnd - leftEdge)
	return {
		Side = side,
		Figure = figure,
		Goods = goods,
		GoodsShown = math.clamp(math.floor((goods.W - 26) / 50), 2, 7),
		Done = done,
		Tools = tools,
		Panel = cards,
		Header = header,
		Free = free,
		Corner = corner,
		Digging = digging,
		Check = check,
		Plans = plans,
		Toasts = rect(leftEdge + (lineEnd - leftEdge - toastW) / 2, below + ROW + 4, toastW, 34),
		Page = page,
		Tabs = rect(cards.X, cards.Y, math.min(cards.W, CityLayout.Tabs * step - 4), each),
		Cards = rect(cards.X, cards.Y + each + 5, cards.W, tile.H + 4),
		Card = tile,
		Down = false,
		Columns = 1,
		City = true,
		Rooms = {
			Cards = cards,
			Hold = hold,
			Paint = paint,
			Check = rect(hold.X, foot - checkH, hold.W, checkH),
			Building = card,
			BuildingLeft = cardLeft,
			Plan = rect(card.X, if big then card.Y else foot - 136, card.W, 136),
			PlanLeft = rect(cardLeft.X, if big then cardLeft.Y else foot - 136, cardLeft.W, 136),
			Plans = rect(card.X, if big then card.Y else foot - 136, card.W, 136),
			Map = map,
		},
		Compass = compass,
		Low = side and h < 300,
		ToolSize = key,
		ToolColumns = columns,
		HeaderOpen = headerOpen,
		Floors = floorKeys,
		Cut = floors ~= nil,
	}
end

-- The keys of `count` floors inside Build.Floors, from above, as rectangles in it. They stand from its foot up, so that the
-- ground floor's key stays where it is when a floor is added.
function CityLayout.FloorSpots(area: Rect, count: number): { Rect }
	local each = if area.W >= 100 then 50 else ROW
	local list = {}
	for index = 1, count do
		table.insert(list, rect(0, area.H - (count - index + 1) * (each + 4) + 4, area.W, each))
	end
	return list
end

-- Where each of `count` round tool keys stands in the city view, inside Build.Tools: down its columns, or in a row
-- from the middle.
function CityLayout.ToolSpots(build: Build, count: number): { Rect }
	local size, columns = build.ToolSize or ROW, build.ToolColumns or 0
	local list = {}
	if columns > 0 then
		local rows = math.max(1, (build.Tools.H + 4) // (size + 4))
		for index = 0, count - 1 do
			-- From the outer edge inwards: the first keys are nearest the thumb
			local column, row = columns - 1 - index // rows, index % rows
			table.insert(list, rect(column * (size + 4), row * (size + 4), size, size))
		end
		return list
	end
	local wide = count * (size + 6) - 6
	local x = (build.Tools.W - wide) / 2
	for index = 0, count - 1 do
		table.insert(list, rect(x + index * (size + 6), 0, size, size))
	end
	return list
end

-- `count` keys side by side.
function CityLayout.Row(area: Rect, count: number, gap: number): { Rect }
	local each = (area.W - gap * (count - 1)) / count
	local list = {}
	for index = 0, count - 1 do
		table.insert(list, rect(area.X + index * (each + gap), area.Y, each, area.H))
	end
	return list
end

-- The ten districts as blocks of a golem seen from the front: his right is on the left of the picture.
local FIGURE: { [string]: { number } } = {
	Crown = { 1, 0 },
	Back = { 2, 0 },
	RightShoulder = { 0, 1 },
	Skull = { 1, 1 },
	LeftShoulder = { 2, 1 },
	RightArm = { 0, 2 },
	Chest = { 1, 2 },
	LeftArm = { 2, 2 },
	RightLeg = { 0, 3 },
	LeftLeg = { 2, 3 },
}

function CityLayout.Figure(area: Rect): { [string]: Rect }
	local gap = if area.H < 200 then 3 else 5
	local w, h = (area.W - gap * 2) / 3, (area.H - gap * 3) / 4
	local list = {}
	for id, at in FIGURE do
		list[id] = rect(area.X + at[1] * (w + gap), area.Y + at[2] * (h + gap), w, h)
	end
	return list
end

-- The golem cut open ------------------------------------------------------------------------------------------------------

export type Cut = {
	Rooms: { [string]: Rect },
	Decks: { [string]: boolean }, -- open land on him, which has no floors
	Picture: Rect?, -- the golem himself behind the signs; nil where there is no room for him
	Single: { [string]: boolean }, -- one key for all shelves there, for want of room: the keys at the side lead to the others
	Tall: boolean, -- the upper floors stand under the name, not beside it
}

local CUT_GAP, CUT_EDGE = 6, 8
local CUT_SIGN, CUT_LEAST = 132, 78 -- how wide a name's key is
local CUT_FLOOR = ROW + 3 -- one more floor beside it
local CUT_DECKS = {
	Crown = true,
	Back = true,
	RightShoulder = true,
	LeftShoulder = true,
	LeftCliff1 = true,
	RightCliff1 = true,
	BackCliff1 = true,
}
local CUT_RATIO = 4 / 3 -- of the picture "Body"
local CUT_LEAST_PICTURE = 250 -- lower than this the signs would lie over each other on him
-- Where each part of him is on that picture, as shares; and the parts from the top down
local CUT_AT: { { Y: number, Parts: { { Id: string, X: number } } } } = {
	{ Y = 0.09, Parts = { { Id = "Crown", X = 0.5 }, { Id = "Back", X = 0.86 } } },
	{
		Y = 0.33,
		Parts = { { Id = "RightShoulder", X = 0.16 }, { Id = "Skull", X = 0.5 }, { Id = "LeftShoulder", X = 0.84 } },
	},
	{ Y = 0.6, Parts = { { Id = "RightArm", X = 0.14 }, { Id = "Chest", X = 0.5 }, { Id = "LeftArm", X = 0.86 } } },
	{ Y = 0.88, Parts = { { Id = "RightLeg", X = 0.33 }, { Id = "LeftLeg", X = 0.67 } } },
}
-- The same with a row for the shelves in his packed rock, once there are any
local CUT_CLIFFS: typeof(CUT_AT) = {
	CUT_AT[1],
	{ Y = 0.33, Parts = CUT_AT[2].Parts },
	{ Y = 0.52, Parts = CUT_AT[3].Parts },
	{
		Y = 0.7,
		Parts = { { Id = "RightCliff1", X = 0.14 }, { Id = "BackCliff1", X = 0.5 }, { Id = "LeftCliff1", X = 0.86 } },
	},
	CUT_AT[4],
}

-- And where five rows are too many, on a phone lying down: the shelves stand beside the crown, with one key each
local CUT_SHORT: typeof(CUT_AT) = {
	{
		Y = 0.09,
		Parts = {
			{ Id = "RightCliff1", X = 0.1 },
			{ Id = "BackCliff1", X = 0.3 },
			{ Id = "Crown", X = 0.5 },
			{ Id = "Back", X = 0.7 },
			{ Id = "LeftCliff1", X = 0.9 },
		},
	},
	CUT_AT[2],
	CUT_AT[3],
	CUT_AT[4],
}

CityLayout.CutHigh = 500

-- A sign on every part of him, for so many floors in each (`counts`, 1 where nothing is said).
function CityLayout.Cut(area: Rect, counts: { [string]: number }): Cut
	local room = area.W - CUT_EDGE * 2
	local rows = {}
	local cliffs = counts.LeftCliff1 or counts.RightCliff1 or counts.BackCliff1
	local short = area.H < 8 + #CUT_CLIFFS * CUT_FLOOR
	for _, row in if not cliffs then CUT_AT elseif short then CUT_SHORT else CUT_CLIFFS do
		local parts = {}
		for _, part in row.Parts do
			if counts[part.Id] or not string.find(part.Id, "Cliff") then
				table.insert(parts, part)
			end
		end
		table.insert(rows, { Y = row.Y, Parts = parts })
	end
	local single: { [string]: boolean } = {}
	if cliffs and short then
		counts = table.clone(counts)
		for _, id in { "LeftCliff1", "RightCliff1", "BackCliff1" } do
			single[id] = true
			counts[id] = if counts[id] then 1 else nil
		end
	end
	-- Beside each other the fullest row has to fit; else the upper floors go under the names
	local fullest = 0
	for _, row in rows do
		local more = 0
		for _, part in row.Parts do
			more += (counts[part.Id] or 1) - 1
		end
		fullest = math.max(fullest, more)
	end
	local sign = (room - CUT_GAP * 2 - fullest * CUT_FLOOR) / 3
	local lines = 0
	for _, row in rows do
		local most = 1
		for _, part in row.Parts do
			most = math.max(most, counts[part.Id] or 1)
		end
		lines += if most > 1 then 2 else 1
	end
	local tall = sign < CUT_LEAST and lines * CUT_FLOOR + 3 * CUT_GAP + CUT_EDGE <= area.H
	if tall then
		sign = (room - CUT_GAP * 2) / 3
	end
	sign = math.min(sign, CUT_SIGN)

	local high = math.min(area.H - CUT_EDGE * 2, room / CUT_RATIO)
	local picture: Rect? = nil
	if high >= CUT_LEAST_PICTURE then
		local wide = high * CUT_RATIO
		picture = rect(area.X + (area.W - wide) / 2, area.Y + (area.H - high) / 2, wide, high)
	end
	local frame = picture or rect(area.X + CUT_EDGE, area.Y, room, area.H)
	if tall and picture == nil then
		-- A narrow page: he stands behind the signs, larger than the page, his hands out of sight
		local deep = math.min(area.H - CUT_EDGE * 2, room * 1.1)
		picture = rect(area.X + (area.W - deep * CUT_RATIO) / 2, area.Y + (area.H - deep) / 2, deep * CUT_RATIO, deep)
	end

	local places: { [string]: Rect } = {}
	local y = area.Y + 4
	local spare = area.H - 8 - (if tall then lines else #rows) * CUT_FLOOR
	for index, row in rows do
		local list: { Rect } = {}
		local deep = ROW
		for _, part in row.Parts do
			local more = (counts[part.Id] or 1) - 1
			local wide = if #row.Parts > 3
				then math.min(sign, (room - CUT_GAP * (#row.Parts - 1)) / #row.Parts)
				elseif tall then math.max(sign, more * CUT_FLOOR - 3)
				else sign + more * CUT_FLOOR
			local h = if tall and more > 0 then ROW + CUT_FLOOR else ROW
			deep = math.max(deep, h)
			local x =
				math.clamp(frame.X + part.X * frame.W - wide / 2, area.X + CUT_EDGE, area.X + area.W - CUT_EDGE - wide)
			places[part.Id] = rect(x, 0, wide, h)
			table.insert(list, places[part.Id])
		end
		-- Side by side: those at the edges make room for the one in the middle
		if #list == 3 then
			local left, middle, right = list[1], list[2], list[3]
			left.X = math.max(area.X + CUT_EDGE, math.min(left.X, middle.X - CUT_GAP - left.W))
			right.X = math.min(area.X + area.W - CUT_EDGE - right.W, math.max(right.X, middle.X + middle.W + CUT_GAP))
			middle.X = math.clamp(
				middle.X,
				left.X + left.W + CUT_GAP,
				math.max(left.X + left.W + CUT_GAP, right.X - CUT_GAP - middle.W)
			)
		elseif #list > 3 then
			for order, place in list do
				place.X = area.X + CUT_EDGE + (room - place.W) * (order - 1) / (#list - 1)
			end
		elseif #list == 2 then
			local over = list[1].X + list[1].W + CUT_GAP - list[2].X
			if over > 0 then
				list[2].X = math.min(area.X + area.W - CUT_EDGE - list[2].W, list[2].X + over / 2)
				list[1].X = math.max(area.X + CUT_EDGE, math.min(list[1].X, list[2].X - CUT_GAP - list[1].W))
			end
		end
		if picture and not tall then
			y = math.max(area.Y + 4, picture.Y + row.Y * picture.H - ROW / 2)
		end
		for _, place in list do
			place.Y = y
		end
		if tall or not picture then
			y += deep + 3 + (if index < #rows then math.max(0, spare) / (#rows - 1) else 0)
		end
	end
	return { Rooms = places, Decks = CUT_DECKS, Picture = picture, Single = single, Tall = tall }
end

-- The keys of a cave's floors, from above, as rectangles in its room. The ground floor's key has the cave's name and
-- stands first; the others are small, after it or under it.
function CityLayout.CutFloors(room: Rect, count: number, tall: boolean): { Rect }
	local list = {}
	local small = (count - 1) * CUT_FLOOR
	for index = 1, count do
		local number = count - index
		table.insert(
			list,
			if tall
				then (if number == 0
					then rect(0, 0, room.W, ROW)
					else rect((room.W - small + 3) / 2 + (number - 1) * CUT_FLOOR, CUT_FLOOR, ROW, ROW))
				elseif number == 0 then rect(0, 0, room.W - small, ROW)
				else rect(room.W - small + (number - 1) * CUT_FLOOR + 3, 0, ROW, ROW)
		)
	end
	return list
end

-- The golem to tap needs four rows of keys: on low screens it takes the place of the tools too.
function CityLayout.Map(build: Build): Rect
	if build.Rooms then
		return build.Rooms.Map
	end
	local need = 4 * ROW + 3 * 3 + 8
	local panel = build.Panel
	if panel.H >= need then
		return rect(panel.X, panel.Y, panel.W, math.min(panel.H, 316))
	end
	return rect(panel.X, build.Tools.Y, panel.W, panel.Y + panel.H - build.Tools.Y)
end

function CityLayout.Overlap(a: Rect, b: Rect): boolean
	return a.X < b.X + b.W - 0.5 and b.X < a.X + a.W - 0.5 and a.Y < b.Y + b.H - 0.5 and b.Y < a.Y + a.H - 0.5
end

-- The key of a hero that changes between the view on foot and the one from above (client/Inside/InsideHud): over "Inside",
-- or beside it where the two keys stand over each other.
function CityLayout.HeroKey(hud: Hud): Rect
	local inside = hud.Inside
	return { X = inside.X, Y = inside.Y - 8 - 46, W = inside.W, H = 46 }
end

return CityLayout
