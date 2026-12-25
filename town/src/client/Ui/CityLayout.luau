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
	Hint: Rect, -- a sentence above the two, with an arrow down to Inside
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
	ToolSize: number?, -- of one round key
	ToolColumns: number?, -- the tools stand in so many columns; 0: in a row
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

-- Two rows of two, from the top right corner of the area they get.
local function slots(right: number, top: number, w: number, h: number): { Rect }
	local list = {}
	for index = 0, CityLayout.Slots - 1 do
		local column, row = 1 - index % 2, index // 2
		table.insert(list, rect(right - (column + 1) * w - column * GAP, top + row * (h + GAP), w, h))
	end
	return list
end

-- `castle`: whether there is one to show already.
function CityLayout.Hud(w: number, h: number, touch: boolean, castle: boolean): Hud
	local short = isShort(w, h)
	local oneRow = w >= 540
	local total = math.min(w - EDGE * 2, 940)
	local x = (w - total) / 2
	local settings = rect(x + total - ROW, EDGE, ROW, ROW)
	local book = rect(settings.X - GAP - ROW, EDGE, ROW, ROW)
	local crown = rect(book.X - GAP - ROW, EDGE, ROW, ROW)
	local until_ = if castle then crown.X - GAP else book.X - GAP
	local people = rect(x, EDGE, if total < 640 then 112 else 128, ROW)
	local goods: Rect
	local below = EDGE + ROW + GAP
	if oneRow then
		goods = rect(people.X + people.W + GAP, EDGE, until_ - people.X - people.W - GAP, ROW)
	else
		goods = rect(EDGE, below, w - EDGE * 2, ROW)
		below += ROW + GAP
	end

	local request: Rect, warning: Rect, toasts: Rect, banner: Rect
	if short then
		request = rect(EDGE, below, math.min(286, w / 2 - 74), 70)
	elseif oneRow then
		request = rect(math.min(x, 16), below, math.min(330, w / 2 - 90), 76)
	else
		request = rect(EDGE, below, w - EDGE * 2, 70)
	end
	warning = rect(request.X, request.Y + request.H + GAP, request.W, ROW)

	local stick: Rect?, jump: Rect? = nil, nil
	local outside: Rect, inside: Rect
	local keys: { Rect }
	local markerRight = w - 14
	local markerBottom: number
	if touch then
		local s, j = thumbs(w, h)
		stick, jump = s, j
		local size = if math.min(w, h) <= 500 then 78 else 92
		if short then
			outside = rect(j.X - 14 - size, h - 12 - size, size, size)
			inside = rect(outside.X - 8 - size, outside.Y, size, size)
			keys = slots(w - EDGE, below, 62, math.min(60, (outside.Y - below - GAP - 4) / 2))
			markerRight = keys[1].X - 8
		else
			outside = rect(w - 12 - size, j.Y - 12 - size, size, size)
			inside = rect(outside.X - 8 - size, outside.Y, size, size)
			local top = if oneRow then below else warning.Y + warning.H + GAP
			-- The lowest phones held upright: flatter keys, so that they end above Inside
			keys = slots(w - EDGE, top, 62, math.clamp((inside.Y - top - GAP * 2) / 2, ROW, 60))
			markerRight = keys[1].X - 8
		end
		markerBottom = inside.Y - 10
	else
		local wide = if w >= 700 then 176 else 140
		outside = rect(w / 2 + 4, h - 16 - 58, wide, 58)
		inside = rect(w / 2 - 4 - wide, outside.Y, wide, 58)
		keys = slots(w - 16, h - 16 - 52 * 2 - GAP, 118, 52)
		if keys[1].X < outside.X + outside.W + 8 then
			local up = outside.Y - 12 - (52 * 2 + GAP)
			keys = slots(w - 16, up, if short then 62 else 118, 52)
		end
		markerBottom = outside.Y - 12
	end

	if short then
		-- Down between the thumbs: a passing word may cover the feet, never the town
		local left = if stick then stick.X + stick.W + 6 else EDGE
		local width = math.min(320, inside.X - 8 - left)
		toasts = rect(left, h - EDGE - 34, width, 34)
		if width < 230 then
			toasts = rect(warning.X, warning.Y, warning.W, 34)
		elseif stick and CityLayout.Overlap(warning, stick) then
			-- So low that a warning would lie under the left thumb: the two change places
			toasts = rect(request.X, request.Y + request.H + GAP, request.W, 34)
			warning = rect(left, h - EDGE - ROW, width, ROW)
		end
		banner = rect(EDGE, below, request.W, 106)
	else
		local width = math.min(w - EDGE * 2, 400)
		if oneRow then
			local room = w - (request.X + request.W) - EDGE * 2
			width = math.min(width, room)
			toasts = rect(math.max((w - width) / 2, request.X + request.W + EDGE), below, width, 74)
		else
			toasts = rect(EDGE, warning.Y + warning.H + GAP, keys[1].X - 8 - EDGE, 74)
		end
		banner = rect(request.X, below, if oneRow then math.min(440, w - 32) else request.W, 110)
	end

	local markerLeft = if short then request.X + request.W + 14 else 14
	local markerTop = if short then below else warning.Y + warning.H + 8
	local middle = rect(w / 2 - 55, below, 110, outside.Y - below - 4)
	if not oneRow then
		middle.Y = warning.Y + warning.H + 80
		middle.H = math.max(60, h - 200 - middle.Y)
	end
	local hintW = math.min(250, w - EDGE * 2)
	local hint =
		rect(math.clamp(inside.X + inside.W / 2 - hintW / 2, EDGE, w - EDGE - hintW), inside.Y - 14 - 48, hintW, 48)
	local panelW, panelH = math.min(380, w - EDGE * 2), math.min(400, h - EDGE * 2)
	local pageW, pageH = math.min(820, w - EDGE * 2), math.min(620, h - EDGE * 2)
	return {
		People = people,
		Goods = goods,
		GoodsShown = goodsShown(goods.W, if goods.W < 340 then 56 else 66),
		Castle = crown,
		Book = book,
		Settings = settings,
		Request = request,
		Warning = warning,
		Toasts = toasts,
		Banner = banner,
		Inside = inside,
		Build = outside,
		Hint = hint,
		Slots = keys,
		Panel = rect((w - panelW) / 2, (h - panelH) / 2, panelW, panelH),
		Page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH),
		Marker = rect(markerLeft, markerTop, markerRight - markerLeft, math.max(90, markerBottom - markerTop)),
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
		local columns = math.max(1, math.floor((cards.W + CityLayout.CardGap) / 190))
		local width = (cards.W - 6 - (columns - 1) * CityLayout.CardGap) / columns
		return tabs, cards, rect(0, 0, width, 134), true, columns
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
function CityLayout.City(w: number, h: number): Build
	local pageW, pageH = math.min(820, w - EDGE * 2), math.min(620, h - EDGE * 2)
	local page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH)
	local side = w >= 540 and h < 500 -- a phone on its side
	local big = w >= 900 and h >= 600
	local edge = if big then 10 else 6
	local top = if big then 48 else ROW
	local key = if big then 52 else 46
	local step = ROW + 4

	-- The line on top
	local figure = rect(edge, edge, if big then 50 else ROW, top)
	local done = rect(w - edge - (if big then 76 else 64), edge, if big then 76 else 64, top)
	local header: Rect, goods: Rect
	local below = edge + top + GAP
	if w >= 540 then
		local chip = math.clamp(w * 0.27, 156, 280)
		header = rect(done.X - GAP - chip, edge, chip, top)
		goods = rect(figure.X + figure.W + GAP, edge, header.X - GAP - figure.X - figure.W - GAP, top)
	else
		goods = rect(figure.X + figure.W + GAP, edge, done.X - GAP - figure.X - figure.W - GAP, top)
		header = rect(edge, below, math.min(w - edge * 2, 300), ROW)
		below += ROW + GAP
	end
	local openW = math.min(320, w - edge * 2)
	local headerOpen = rect(math.max(edge, header.X + header.W - openW), header.Y + header.H + 4, openW, 80)
	if w < 540 then
		headerOpen.X = header.X
	end

	-- The tools
	local most = 5 -- Build and four brushes
	local tools: Rect
	local columns = 0
	if side then
		local fit = math.max(1, (h - edge - below + 4) // (key + 4))
		columns = math.ceil(most / fit)
		local rows = math.ceil(most / columns)
		local wide = columns * key + (columns - 1) * 4
		tools = rect(w - edge - wide, below, wide, rows * (key + 4) - 4)
	else
		local wide = most * (key + 6) - 6
		tools = rect((w - wide) / 2, h - edge - key, wide, key)
	end

	-- Small keys down the left edge: undo, redo, all of it, north, check. What does not fit starts a second column.
	local floor = if side then h - edge else tools.Y - GAP
	local fit = math.max(1, (floor - below + 4) // step)
	local function small(index: number): Rect
		local column, row = (index - 1) // fit, (index - 1) % fit
		if column > 0 then
			row = fit - 1 - row -- beside the last ones
		end
		return rect(edge + column * step, below + row * step, ROW, ROW)
	end
	local corner = { small(1), small(2), small(3) }
	local compass, check = small(4), small(5)
	local leftEdge = edge + ROW + GAP
	if fit < 5 then
		leftEdge += step
	end
	local plans = rect(check.X + step, check.Y, 118, ROW)
	if fit >= 5 and check.Y + step + ROW <= floor then
		plans = rect(check.X, check.Y + step, 118, ROW) -- under it, where the column goes on
	end

	-- Where the city is seen, and the rooms along its edge
	local free: Rect
	local barX: number, barW: number, barBottom: number
	if side then
		barX, barW, barBottom = leftEdge, tools.X - GAP - leftEdge, h - edge
		free = rect(leftEdge, below, barW, h - edge - below)
	else
		barW = math.min(w - edge * 2, if big then 860 else 620)
		barX, barBottom = (w - barW) / 2, tools.Y - GAP
		free = rect(0, below, w, barBottom - below)
	end
	local tile = rect(0, 0, 172, 66)
	local cards = rect(barX, barBottom - (ROW + 4 + tile.H + 6), barW, ROW + 4 + tile.H + 6)
	local slim = barW >= 540
	local barH = if slim then 58 else 108
	local hold = rect(barX, barBottom - barH, barW, barH)
	if not slim then
		-- Two lines, and the tools make room for them
		hold = rect(barX, h - edge - barH, barW, barH)
	end
	local cardW = math.min(barW, math.clamp(w / 3, 344, 400))
	local cardH = math.clamp(h * 0.4, 136, 236)
	local card: Rect, cardLeft: Rect
	if big then
		-- Down the side, under the line on top
		card = rect(w - edge - cardW, below, cardW, cardH)
		cardLeft = rect(leftEdge, below, cardW, cardH)
	elseif side then
		card = rect(barX + barW - cardW, barBottom - cardH, cardW, cardH)
		cardLeft = rect(barX, barBottom - cardH, cardW, cardH)
	else
		card = rect(barX, h - edge - cardH, barW, cardH)
		cardLeft = card
	end
	local mapW = math.min(340, w - leftEdge - edge)
	local mapH = math.min(4 * ROW + 3 * 3 + 8, h - below - edge)
	local map = rect(leftEdge, below, mapW, mapH)
	local wordsW = math.min(300, (if w >= 540 then headerOpen.X - GAP else w - edge) - leftEdge)
	local digging = rect(leftEdge, below, wordsW, 28)
	local toastW = math.min(340, w - leftEdge - edge)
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
		Toasts = rect(leftEdge, below + 32, toastW, 34),
		Page = page,
		Tabs = rect(cards.X, cards.Y, math.min(cards.W, CityLayout.Tabs * step - 4), ROW),
		Cards = rect(cards.X, cards.Y + ROW + 4, cards.W, tile.H + 6),
		Card = tile,
		Down = false,
		Columns = 1,
		City = true,
		Rooms = {
			Cards = cards,
			Hold = hold,
			Paint = hold,
			Check = hold,
			Building = card,
			BuildingLeft = cardLeft,
			Plan = card,
			Plans = card,
			Map = map,
		},
		Compass = compass,
		ToolSize = key,
		ToolColumns = columns,
		HeaderOpen = headerOpen,
	}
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

-- How much of the screen the panels of a city view cover with the panel in a mode, 0..1: the line on top, the tools,
-- the small keys, and the room of that mode (nil: the panel is away). The real views are measured in tests/ui_run.
function CityLayout.Covered(build: Build, mode: string?, w: number, h: number): number
	local list = { build.Figure, build.Goods, build.Done, build.Header, build.Corner[1], build.Corner[2], build.Corner[3] }
	table.insert(list, build.Check)
	if build.Compass then
		table.insert(list, build.Compass)
	end
	local room = if mode and build.Rooms then build.Rooms[mode] else nil
	if room == nil or not CityLayout.Overlap(room, build.Tools) then
		table.insert(list, build.Tools)
	end
	if room then
		table.insert(list, room)
	end
	local sum = 0
	for _, box in list do
		sum += box.W * box.H
	end
	return sum / (w * h)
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

return CityLayout
