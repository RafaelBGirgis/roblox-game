--!strict
-- Where everything on the expedition sheet goes, as plain numbers. Rects inside a page count from the sheet's corner,
-- those of a party from the corner of its card.
local Layout = require(script.Parent.Layout)

type Rect = Layout.Rect

export type Party = {
	Picture: Rect,
	Name: Rect,
	Status: Rect,
	Bar: Rect,
	Goods: Rect, -- while out
	GoodsBack: Rect, -- beside or above the key
	Unpack: Rect,
}

export type Sheet = {
	Wide: boolean,
	Panel: Rect, -- on the screen
	Title: Rect,
	Sub: Rect,
	Back: Rect,
	Close: Rect,
	-- The parties
	Cards: { Rect },
	Party: Party,
	-- A new party
	Places: { Rect },
	Picture: Rect, -- inside a place
	PlaceName: Rect,
	Less: Rect,
	Count: Rect,
	More: Rect,
	Free: Rect,
	Times: { Rect },
	Result: Rect,
	Send: Rect,
}

local ExpeditionLayout = {}

local EDGE = 8 -- to the screen
local PAD = 12 -- to the sheet
local GAP = 6
local CLOSE = 3 -- between the times, so that six thumbs' widths fit the smallest phone
local HEAD = 56
local TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- `count` rects side by side, wrapped after `columns`.
local function grid(area: Rect, columns: number, count: number, gap: number): { Rect }
	local rows = math.ceil(count / columns)
	local w = (area.W - gap * (columns - 1)) / columns
	local h = (area.H - gap * (rows - 1)) / rows
	local list = {}
	for index = 0, count - 1 do
		local column, row = index % columns, index // columns
		table.insert(list, rect(area.X + column * (w + gap), area.Y + row * (h + gap), w, h))
	end
	return list
end

local function party(w: number, h: number, wide: boolean): Party
	if wide then
		return {
			Picture = rect(8, 7, 40, 40),
			Name = rect(10, 48, w - 16, 21),
			Status = rect(56, 7, w - 62, 40),
			Bar = rect(10, 76, w - 20, 8),
			Goods = rect(10, 92, w - 16, h - 96),
			GoodsBack = rect(10, 70, w - 16, h - 50 - 70),
			Unpack = rect(8, h - 50, w - 16, TAP),
		}
	end
	return {
		Picture = rect(10, 8, 46, 46),
		Name = rect(66, 6, w - 76, 20),
		Status = rect(66, 27, w - 76, 16),
		Bar = rect(66, 46, w - 78, 8),
		Goods = rect(10, 60, w - 16, h - 62),
		GoodsBack = rect(10, 60, w - 16 - 112, h - 62),
		Unpack = rect(w - 114, h - 54, 106, TAP),
	}
end

-- `width` and `height` are the safe area in layout pixels; `places` and `times` how many there are to choose from.
function ExpeditionLayout.Sheet(width: number, height: number, parties: number, places: number, times: number): Sheet
	local wide = width >= 560 and (height < 560 or width >= 900)
	local w = math.min(width - EDGE * 2, if wide then 720 else 420)
	local h = math.min(height - EDGE * 2, if wide then 330 else 580)
	local inner = w - PAD * 2
	local body = rect(PAD, HEAD, inner, h - HEAD - PAD)

	local cards: { Rect }
	if wide then
		cards = grid(body, parties, parties, GAP)
	else
		-- No taller than they need to be
		cards = grid(rect(body.X, body.Y, body.W, math.min(body.H, parties * 150)), 1, parties, GAP)
	end

	local form: Rect -- people, time, result and the key
	local map: Rect
	if wide then
		local right = math.max(TAP * times + CLOSE * (times - 1), inner * 0.5)
		map = rect(body.X, body.Y, inner - right - PAD, body.H)
		form = rect(body.X + inner - right, body.Y, right, body.H)
	else
		local needs = TAP * 2 + 34 + 50 + GAP * 3
		map = rect(body.X, body.Y, inner, body.H - needs - GAP)
		form = rect(body.X, map.Y + map.H + GAP, inner, needs)
	end
	local spots = grid(map, 3, places, GAP)
	local spot = spots[1]
	local nameH = 32
	local pictureH = spot.H - nameH - 8

	local times0 = form.Y + TAP + GAP
	local send = rect(form.X, form.Y + form.H - 50, form.W, 50)
	local result = times0 + TAP + GAP
	return {
		Wide = wide,
		Panel = rect((width - w) / 2, (height - h) / 2, w, h),
		Title = rect(PAD + 4, 5, w - 80, 26),
		Sub = rect(PAD + 4, 32, w - 80, 18),
		Back = rect(PAD, 6, TAP, TAP),
		Close = rect(w - PAD - TAP, 6, TAP, TAP),
		Cards = cards,
		Party = party(cards[1].W, cards[1].H, wide),
		Places = spots,
		Picture = rect(5, 5, spot.W - 10, pictureH),
		PlaceName = rect(2, spot.H - nameH - 2, spot.W - 4, nameH),
		Less = rect(form.X, form.Y, TAP, TAP),
		Count = rect(form.X + TAP, form.Y, 76, TAP),
		More = rect(form.X + TAP + 76, form.Y, TAP, TAP),
		Free = rect(form.X + TAP * 2 + 76 + 12, form.Y, form.W - TAP * 2 - 76 - 12, TAP),
		Times = grid(rect(form.X, times0, form.W, TAP), times, times, CLOSE),
		Result = rect(form.X, result, form.W, send.Y - GAP - result),
		Send = send,
	}
end

return ExpeditionLayout
