--!strict
-- Where everything on the trade sheet goes, as plain numbers. Rects inside a page count from the sheet's corner, those of a
-- caravan from the corner of its card, those of a kingdom from the corner of its key.
local Layout = require(script.Parent.Layout)

type Rect = Layout.Rect

export type Card = {
	Picture: Rect,
	Name: Rect,
	Status: Rect,
	Bar: Rect,
	Load: Rect,
	Again: Rect,
}

export type Sheet = {
	Wide: boolean,
	Panel: Rect, -- on the screen
	Title: Rect,
	Sub: Rect,
	Back: Rect,
	Close: Rect,
	-- The caravans
	Cards: { Rect },
	Card: Card,
	-- A new one
	Realms: { Rect },
	Picture: Rect,
	RealmName: Rect,
	LoadWord: Rect,
	Loads: { Rect },
	BringWord: Rect,
	Brings: { Rect },
	Result: Rect,
	Again: Rect,
	Send: Rect,
}

local TradeLayout = { Choices = 3 }

local EDGE = 8 -- to the screen
local PAD = 12 -- to the sheet
local GAP = 6
local HEAD = 56
local TAP = 44
local WORD = 46 -- width of "Load" and "Bring"
local NAME = 18
local TALLEST = 104 -- a kingdom's key, upright
local LEAST_REALM = 76 -- width a kingdom's name needs

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- `count` rects side by side, wrapped after `columns`.
local function grid(area: Rect, columns: number, count: number): { Rect }
	local rows = math.ceil(count / columns)
	local w = (area.W - GAP * (columns - 1)) / columns
	local h = (area.H - GAP * (rows - 1)) / rows
	local list = {}
	for index = 0, count - 1 do
		local column, row = index % columns, index // columns
		table.insert(list, rect(area.X + column * (w + GAP), area.Y + row * (h + GAP), w, h))
	end
	return list
end

local function card(w: number, h: number, wide: boolean): Card
	if wide then
		return {
			Picture = rect(8, 7, 40, 40),
			Name = rect(56, 7, w - 62, 40),
			Status = rect(10, 50, w - 18, 34),
			Bar = rect(10, 88, w - 20, 8),
			Load = rect(10, 100, w - 18, h - 50 - 102),
			Again = rect(8, h - 50, w - 16, TAP),
		}
	end
	return {
		Picture = rect(10, 8, 46, 46),
		Name = rect(66, 6, w - 76, 20),
		Status = rect(66, 27, w - 76, 16),
		Bar = rect(66, 46, w - 78, 8),
		Load = rect(10, 60, w - 16 - 124, h - 62),
		Again = rect(w - 126, h - 50, 118, TAP),
	}
end

-- `width` and `height` are the safe area in layout pixels
function TradeLayout.Sheet(width: number, height: number, caravans: number, realms: number): Sheet
	local wide = width >= 560 and (height < 560 or width >= 900)
	local w = math.min(width - EDGE * 2, if wide then 760 else 420)
	local rows = if (w - PAD * 2 + GAP) / 4 - GAP >= LEAST_REALM then 2 else 3
	local tall = HEAD + PAD + rows * (TALLEST + GAP) + TAP * 2 + 34 + 50 + GAP * 3
	local h = math.min(height - EDGE * 2, if wide then 340 else tall)
	local inner = w - PAD * 2
	local body = rect(PAD, HEAD, inner, h - HEAD - PAD)
	local cards = if wide
		then grid(body, caravans, caravans)
		else grid(rect(body.X, body.Y, body.W, math.min(body.H, caravans * 130)), 1, caravans)

	local form: Rect
	local map: Rect
	if wide then
		local right = math.max(250, inner * 0.48)
		map = rect(body.X, body.Y, inner - right - PAD, body.H)
		form = rect(body.X + inner - right, body.Y, right, body.H)
	else
		local needs = TAP * 2 + 34 + 50 + GAP * 3
		map = rect(body.X, body.Y, inner, body.H - needs - GAP)
		form = rect(body.X, map.Y + map.H + GAP, inner, needs)
	end
	local columns = if (map.W + GAP) / 4 - GAP >= LEAST_REALM then 4 else 3
	local places = grid(map, columns, realms)
	local place = places[1]
	local bring = form.Y + TAP + GAP
	local foot = form.Y + form.H - 50
	local result = bring + TAP + GAP
	local again = math.min(112, form.W * 0.4)
	return {
		Wide = wide,
		Panel = rect((width - w) / 2, (height - h) / 2, w, h),
		Title = rect(PAD + 4, 5, w - 80, 26),
		Sub = rect(PAD + 4, 32, w - 80, 18),
		Back = rect(PAD, 6, TAP, TAP),
		Close = rect(w - PAD - TAP, 6, TAP, TAP),
		Cards = cards,
		Card = card(cards[1].W, cards[1].H, wide),
		Realms = places,
		Picture = rect(5, 5, place.W - 10, place.H - NAME - 8),
		RealmName = rect(1, place.H - NAME - 2, place.W - 2, NAME),
		LoadWord = rect(form.X, form.Y, WORD, TAP),
		Loads = grid(rect(form.X + WORD, form.Y, form.W - WORD, TAP), TradeLayout.Choices, TradeLayout.Choices),
		BringWord = rect(form.X, bring, WORD, TAP),
		Brings = grid(rect(form.X + WORD, bring, form.W - WORD, TAP), TradeLayout.Choices, TradeLayout.Choices),
		Result = rect(form.X, result, form.W, foot - GAP - result),
		Again = rect(form.X, foot, again, 50),
		Send = rect(form.X + again + GAP, foot, form.W - again - GAP, 50),
	}
end

return TradeLayout
