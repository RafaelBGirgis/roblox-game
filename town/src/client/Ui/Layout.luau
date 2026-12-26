--!strict
-- Where everything goes, as plain numbers, so it can be checked for every screen without Roblox.
-- Input is the safe area (below Roblox's top bar, clear of notches) in layout pixels.
export type Rect = { X: number, Y: number, W: number, H: number }

export type Hud = {
	Compact: boolean,
	Town: Rect, -- people
	Mood: Rect,
	Resources: { Rect }, -- Water, Food, Wood, Ore; a rate hangs RATE below each
	Book: Rect, -- keys at the top right
	Settings: Rect,
	Request: Rect,
	Tail: "Down" | "Right", -- the side of the bubble that points at the body
	Notices: Rect,
	Banner: Rect, -- replaces the request and the notices for a moment
	Build: Rect,
	Inside: Rect, -- into the golem's chest, right beside Build
	Battle: Rect, -- away from everything peaceful
	Panel: Rect, -- settings, over everything
	Page: Rect, -- the open town book, over everything
	Marker: Rect, -- the request arrow stays in here
	Stick: Rect?, -- kept clear for the thumbs
	Jump: Rect?,
}

export type Tool = "Dig" | "Fill" | "Place"

export type Build = {
	Side: boolean, -- cards in a column at the right instead of a row at the bottom
	Wide: boolean, -- cards with the picture beside the words
	Resources: { Rect },
	Bar: Rect, -- district arrows, name and Done
	Cards: Rect,
	Card: Rect, -- size of one card
	Sheet: Rect, -- a tapped building's repair and remove
	Free: Rect, -- where the district is seen
	Notices: Rect,
	-- In a cave
	Tools: { Rect }?, -- Dig, Fill, Place, Undo
	Tabs: number?, -- width of the tabs at the left of the cards: things to use, things to look at
	Tip: Rect?, -- a word about digging, where the cards are when placing
}

local Layout = {}

Layout.Rate = 15 -- height of the "+1.2/s" under a resource
local EDGE = 8
local GAP = 6
local CHIP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- Four chips from x to x + width.
local function chips(x: number, y: number, width: number): { Rect }
	local each = (width - GAP * 3) / 4
	local list = {}
	for index = 0, 3 do
		table.insert(list, rect(x + index * (each + GAP), y, each, CHIP))
	end
	return list
end

-- Roblox's own touch buttons (TouchJump and the dynamic thumbstick's resting place).
local function thumbs(w: number, h: number): (Rect, Rect)
	if math.min(w, h) <= 500 then
		return rect(0, h - 130, 130, 130), rect(w - 100, h - 94, 80, 80)
	end
	return rect(0, h - 240, 240, 240), rect(w - 175, h - 215, 130, 130)
end

function Layout.Hud(w: number, h: number, touch: boolean): Hud
	local oneRow = w >= 610
	local town: Rect, mood: Rect, book: Rect, settings: Rect
	local resources: { Rect }
	local below: number
	if oneRow then
		local total = math.min(w - EDGE * 2, 800)
		local x = (w - total) / 2
		local people = if total > 700 then 122 else 104
		local face = if total > 700 then 112 else 74
		town = rect(x, EDGE, people, CHIP)
		mood = rect(x + people + GAP, EDGE, face, CHIP)
		settings = rect(x + total - CHIP, EDGE, CHIP, CHIP)
		book = rect(settings.X - GAP - CHIP, EDGE, CHIP, CHIP)
		local from = mood.X + mood.W + GAP
		resources = chips(from, EDGE, book.X - GAP - from)
		below = EDGE + CHIP + Layout.Rate + 5
	else
		local inner = w - EDGE * 2
		town = rect(EDGE, EDGE, 122, CHIP)
		settings = rect(EDGE + inner - CHIP, EDGE, CHIP, CHIP)
		book = rect(settings.X - GAP - CHIP, EDGE, CHIP, CHIP)
		mood = rect(town.X + town.W + GAP, EDGE, book.X - GAP * 2 - town.X - town.W, CHIP)
		resources = chips(EDGE, EDGE + CHIP + GAP, inner)
		below = EDGE + CHIP * 2 + GAP + Layout.Rate + 5
	end

	local short = h < 430 and w >= 560 -- a phone on its side
	local request: Rect, notices: Rect
	local tail: "Down" | "Right" = "Down"
	if short then
		-- Beside the body, not over it.
		local side = math.min(260, w / 2 - 95)
		request = rect(EDGE, below, side, 76)
		notices = rect(w - EDGE - side, below, side, 74)
		tail = "Right"
	else
		local width = math.min(w - EDGE * 2, 420)
		request = rect((w - width) / 2, below, width, 62)
		notices = rect((w - width) / 2, below + 62 + 16, width, 74)
	end
	local bannerWidth = math.min(w - EDGE * 2, 440)
	local banner = rect((w - bannerWidth) / 2, below, bannerWidth, 104)
	if short then
		banner = rect(EDGE, below, request.W, 100)
	end

	local stick: Rect?, jump: Rect? = nil, nil
	local build: Rect, inside: Rect, battle: Rect
	local markerBottom: number
	if touch then
		local s, j = thumbs(w, h)
		stick, jump = s, j
		local size = if math.min(w, h) <= 500 then 78 else 92
		-- Above the jump button, or beside it where there is no room above.
		build = if short
			then rect(j.X - 14 - size, h - 14 - size, size, size)
			else rect(w - 12 - size, j.Y - 12 - size, size, size)
		inside = if short
			then rect(build.X - 8 - size, build.Y, size, size)
			else rect(build.X, build.Y - 8 - size, size, size)
		-- At the edge away from Build, above where thumbs rest. On its side a phone only has room on the right.
		battle = if short
			then rect(w - EDGE - 116, notices.Y + notices.H + 8, 116, CHIP)
			else rect(EDGE, math.max(notices.Y + notices.H + 8, math.min(h * 0.56, s.Y - 12) - 64), 64, 64)
		markerBottom = inside.Y - 10
	else
		build = rect((w - 176) / 2, h - 16 - 58, 176, 58)
		battle = rect(w - 16 - 150, h - 16 - 50, 150, 50)
		-- Build and Inside stand side by side in the middle
		build.X = w / 2 + 4
		inside = rect(w / 2 - 4 - build.W, build.Y, build.W, build.H)
		if battle.X < build.X + build.W + 8 then -- a narrow window: above Build
			battle = rect(battle.X, build.Y - 8 - battle.H, battle.W, battle.H)
		end
		markerBottom = math.min(build.Y, battle.Y) - 12
	end
	local markerTop = if short then below else notices.Y + 34 + 6
	local markerLeft, markerRight = 14, w - 14
	if short then
		markerLeft = request.X + request.W + 26
		markerTop = below -- a passing notice may cover the pin
		if touch then
			markerRight = battle.X - 8
		end
	elseif touch then
		markerLeft = battle.X + battle.W + 8
	end

	local panelW, panelH = math.min(380, w - EDGE * 2), math.min(400, h - EDGE * 2)
	local pageW, pageH = math.min(780, w - EDGE * 2), math.min(600, h - EDGE * 2)
	return {
		Compact = mood.W < 90,
		Town = town,
		Mood = mood,
		Resources = resources,
		Book = book,
		Settings = settings,
		Request = request,
		Tail = tail,
		Notices = notices,
		Banner = banner,
		Build = build,
		Inside = inside,
		Battle = battle,
		Panel = rect((w - panelW) / 2, (h - panelH) / 2, panelW, panelH),
		Page = rect((w - pageW) / 2, (h - pageH) / 2, pageW, pageH),
		Marker = rect(markerLeft, markerTop, markerRight - markerLeft, markerBottom - markerTop),
		Stick = stick,
		Jump = jump,
	}
end

-- Four tools side by side.
local function tools(area: Rect): { Rect }
	local each = (area.W - GAP * 3) / 4
	local list = {}
	for index = 0, 3 do
		table.insert(list, rect(area.X + index * (each + GAP), area.Y, each, area.H))
	end
	return list
end

-- A cave wants to be as large as it can be: its cells are small, and all of them are meant for a thumb. So the tools
-- stay where thumbs rest, and cards are only there while something is being placed.
local function buildInCave(w: number, h: number, tool: Tool): Build
	local placing = tool == "Place"
	if h < 430 and w >= 560 then
		-- A phone on its side: the cave takes the full height, everything else stands beside it
		local column = math.clamp(w - (h - EDGE * 2) - EDGE * 3, 244, 360)
		local x = w - EDGE - column
		local barY = EDGE + CHIP + Layout.Rate + 4
		local toolsAt = rect(x, barY + 46 + GAP, column, 52)
		local below = toolsAt.Y + toolsAt.H + GAP
		local cards = rect(x, below, column, h - EDGE - below)
		local free = rect(EDGE, EDGE, x - EDGE * 2, h - EDGE * 2)
		return {
			Side = false,
			Wide = true,
			Resources = chips(x, EDGE, column),
			Bar = rect(x, barY, column, 46),
			Cards = cards,
			Card = rect(0, 0, 194, cards.H - 16),
			Sheet = rect(x, toolsAt.Y, column, h - EDGE - toolsAt.Y),
			Free = free,
			Notices = rect(free.X + (free.W - 280) / 2, EDGE, 280, 74),
			Tools = tools(toolsAt),
			Tabs = 48,
			Tip = if placing then nil else cards,
		}
	end
	local big = w >= 700 and h >= 640
	local gap = if big then EDGE else 5
	local stripW = math.min(w - EDGE * 2, 480)
	local barW = math.min(w - EDGE * 2, 520)
	local barH = if big then 52 else 50
	local toolsH = if big then 60 else 52
	local toolsAt = rect((w - barW) / 2, h - EDGE - toolsH, barW, toolsH)
	local cardsW = math.min(w - EDGE * 2, 1080)
	local cardsH = if big then 184 else 100
	local cards = rect((w - cardsW) / 2, toolsAt.Y - gap - cardsH, cardsW, cardsH)
	local bar = rect((w - barW) / 2, (if placing then cards.Y else toolsAt.Y) - gap - barH, barW, barH)
	local top = EDGE + CHIP + Layout.Rate + 4
	local noticeW = math.min(w - EDGE * 2, 420)
	return {
		Side = false,
		Wide = not big,
		Resources = chips((w - stripW) / 2, EDGE, stripW),
		Bar = bar,
		Cards = cards,
		Card = rect(0, 0, if big then 148 else 194, cardsH - 16),
		Sheet = rect(cards.X, cards.Y, cardsW, h - EDGE - cards.Y),
		Free = rect(EDGE, top, w - EDGE * 2, bar.Y - top - gap),
		Notices = rect((w - noticeW) / 2, top, noticeW, 74),
		Tools = tools(toolsAt),
		Tabs = if big then 66 else 48,
	}
end

-- `tool` is what the player holds in a cave, nil anywhere else.
function Layout.Build(w: number, h: number, tool: Tool?): Build
	if tool then
		return buildInCave(w, h, tool)
	end
	if h < 430 and w >= 560 then
		local column = 244
		local left = w - column - EDGE * 3
		local bar = rect(EDGE, h - EDGE - 52, left, 52)
		local top = EDGE + CHIP + Layout.Rate + 4
		return {
			Side = true,
			Wide = true,
			Resources = chips(EDGE, EDGE, left),
			Bar = bar,
			Cards = rect(w - EDGE - column, EDGE, column, h - EDGE * 2),
			Sheet = rect(w - EDGE - column, EDGE, column, h - EDGE * 2),
			Card = rect(0, 0, column - 16, 78),
			Free = rect(EDGE, top, left, bar.Y - top - 4),
			Notices = rect(EDGE + (left - 280) / 2, top, 280, 74),
		}
	end
	local big = w >= 700
	local cardsH = if big then 184 else 160
	local cardsW = math.min(w - EDGE * 2, 1080)
	local cards = rect((w - cardsW) / 2, h - EDGE - cardsH, cardsW, cardsH)
	local barW = math.min(w - EDGE * 2, 520)
	local bar = rect((w - barW) / 2, cards.Y - EDGE - 52, barW, 52)
	local stripW = math.min(w - EDGE * 2, 480)
	local top = EDGE + CHIP + Layout.Rate + 4
	local noticeW = math.min(w - EDGE * 2, 420)
	return {
		Side = false,
		Wide = false,
		Resources = chips((w - stripW) / 2, EDGE, stripW),
		Bar = bar,
		Cards = cards,
		Sheet = cards,
		Card = rect(0, 0, if big then 148 else 122, cardsH - 16),
		Free = rect(EDGE, top, w - EDGE * 2, bar.Y - top - 6),
		Notices = rect((w - noticeW) / 2, top, noticeW, 74),
	}
end

function Layout.Place(gui: GuiObject, where: Rect)
	gui.AnchorPoint = Vector2.zero
	gui.Position = UDim2.fromOffset(math.round(where.X), math.round(where.Y))
	gui.Size = UDim2.fromOffset(math.round(where.W), math.round(where.H))
end

return Layout
