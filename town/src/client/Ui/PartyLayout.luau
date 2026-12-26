--!strict
-- Where everything on the sheet for a party into the mine goes, as plain numbers from the sheet's corner. Wide screens have two
-- columns, narrow ones one; the smallest phones leave out what is only nice to know.
local Layout = require(script.Parent.Layout)

type Rect = Layout.Rect

export type Row = { Picture: Rect?, Name: Rect, Text: Rect, Less: Rect, Number: Rect, More: Rect } -- from the row's corner
export type Sheet = {
	Panel: Rect, -- on the screen
	Title: Rect,
	Sub: Rect,
	Close: Rect,
	Gear: Rect, -- the key that leads to the gear, and back
	Heroes: { Rect },
	Face: Rect, -- inside a hero's card
	HeroName: Rect,
	HeroJob: Rect?,
	HeroText: Rect?,
	Levels: { Rect }, -- and behind them one for the endless depths
	Bar: Rect, -- how ready they are
	Ready: Rect,
	Rows: { Rect },
	Row: Row,
	Count: Rect?,
	Lead: Rect,
	Send: Rect,
	Time: Rect,
	-- The page with the heroes' gear: the heroes stay
	GearHeroes: { Rect },
	GearFace: Rect,
	GearHeroName: Rect,
	Pieces: { { Rect } }, -- by slot, by level
	Detail: Rect, -- of the piece that was tapped
	Wear: Rect, -- inside it
}

local PartyLayout = {}

local EDGE = 8 -- to the screen
local PAD = 12 -- to the sheet
local GAP = 6
local HEAD = 52
local TAP = 44
local GEAR = 54 -- wide

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- One above the other. What is left over goes to those who can use it; who does not fit and may stay out is left out,
-- the last first.
type Block = { Name: string, Least: number, Most: number, Optional: boolean? }
local function stack(blocks: { Block }, x: number, y: number, w: number, h: number): { [string]: Rect }
	local list = table.clone(blocks)
	local function needs(): number
		local sum = GAP * (#list - 1)
		for _, block in list do
			sum += block.Least
		end
		return sum
	end
	for index = #list, 1, -1 do
		if list[index].Optional and needs() > h then
			table.remove(list, index)
		end
	end
	local wish = 0
	for _, block in list do
		wish += block.Most - block.Least
	end
	local share = if wish > 0 then math.clamp((h - needs()) / wish, 0, 1) else 0
	local placed: { [string]: Rect } = {}
	for _, block in list do
		local tall = math.floor(block.Least + (block.Most - block.Least) * share)
		placed[block.Name] = rect(x, y, w, tall)
		y += tall + GAP
	end
	return placed
end

local function across(area: Rect, count: number, gap: number): { Rect }
	local w = (area.W - gap * (count - 1)) / count
	local list = {}
	for index = 0, count - 1 do
		table.insert(list, rect(area.X + index * (w + gap), area.Y, w, area.H))
	end
	return list
end

local function down(area: Rect, count: number, gap: number): { Rect }
	local h = (area.H - gap * (count - 1)) / count
	local list = {}
	for index = 0, count - 1 do
		table.insert(list, rect(area.X, area.Y + index * (h + gap), area.W, h))
	end
	return list
end

-- `width` and `height` are the safe area in layout pixels.
function PartyLayout.Sheet(
	width: number,
	height: number,
	heroes: number,
	levels: number,
	kinds: number,
	slots: number
): Sheet
	local wide = width >= 540 and (height < 560 or width >= 900)
	local w = math.min(width - EDGE * 2, if wide then 860 else 440)
	local h = math.min(height - EDGE * 2, if wide then 384 else 700)
	local inner = w - PAD * 2
	local room = h - HEAD - PAD + 4

	local rowGap = 2
	local rowsBlock: Block = {
		Name = "Rows",
		Least = kinds * TAP + (kinds - 1) * rowGap,
		Most = kinds * 62 + (kinds - 1) * rowGap,
	}
	local heroesBlock: Block = { Name = "Heroes", Least = 58, Most = 118 }
	local textBlock: Block = { Name = "HeroText", Least = 36, Most = 38, Optional = true }
	local levelsBlock: Block = { Name = "Levels", Least = TAP, Most = 50 }
	local readyBlock: Block = { Name = "Ready", Least = 28, Most = 48 }
	local countBlock: Block = { Name = "Count", Least = 18, Most = 20, Optional = true }
	local keysBlock: Block = { Name = "Keys", Least = 46, Most = 56 }

	local at: { [string]: Rect }
	if wide then
		local left = math.floor(inner * 0.56)
		at = stack({ heroesBlock, textBlock, levelsBlock, readyBlock, keysBlock }, PAD, HEAD, left, room)
		local right = PAD + left + PAD
		for name, place in stack({ rowsBlock, countBlock }, right, HEAD, w - PAD - right, room) do
			at[name] = place
		end
	else
		at = stack(
			{ heroesBlock, textBlock, levelsBlock, rowsBlock, countBlock, readyBlock, keysBlock },
			PAD,
			HEAD,
			inner,
			room
		)
	end

	-- One key more than levels, closer together where a thumb would find them too narrow
	local levelGap = math.min(5, (at.Levels.W - (levels + 1) * TAP) / levels)

	local cards = across(at.Heroes, heroes, 5)
	local card = cards[1]
	local jobs = card.H >= 84
	local under = if jobs then 35 else 18
	local face = math.min(card.W - 6, card.H - under - 4)
	local rows = down(at.Rows, kinds, rowGap)
	local row = rows[1]
	local middle = (row.H - TAP) / 2
	local more = row.W - TAP - 2
	local less = more - 34 - TAP
	local picture = if row.W >= 236 then rect(3, (row.H - 40) / 2, 40, 40) else nil
	local from = if picture then 50 else 8
	local keys = at.Keys
	local time = 62
	local each = (keys.W - time - GAP * 2) / 2

	-- Gear
	local gridBlock: Block =
		{ Name = "Grid", Least = slots * TAP + (slots - 1) * 5, Most = slots * 84 + (slots - 1) * 5 }
	local detailBlock: Block = { Name = "Detail", Least = 112, Most = 126 }
	local gear: { [string]: Rect }
	if wide then
		local left = math.floor(inner * 0.46)
		gear = stack({ heroesBlock, detailBlock }, PAD, HEAD, left, room)
		-- As low as the panel
		gear.Detail.H = HEAD + room - gear.Detail.Y
		local right = PAD + left + PAD
		gear.Grid = rect(right, HEAD, w - PAD - right, room)
	else
		gear = stack({ heroesBlock, gridBlock, detailBlock }, PAD, HEAD, inner, room)
	end
	local gearHeroes = across(gear.Heroes, heroes, 5)
	local one = gearHeroes[1]
	local head = math.min(one.W - 6, one.H - 22)
	local pieces = {}
	for slot, line in down(gear.Grid, slots, 5) do
		pieces[slot] = across(line, levels, 5)
	end

	return {
		Panel = rect((width - w) / 2, (height - h) / 2, w, h),
		Title = rect(PAD + 4, 4, w - 90 - GEAR, 26),
		Sub = rect(PAD + 4, 30, w - 90 - GEAR, 18),
		Close = rect(w - PAD - TAP, 5, TAP, TAP),
		Gear = rect(w - PAD - TAP - GAP - GEAR, 5, GEAR, TAP),
		GearHeroes = gearHeroes,
		GearFace = rect((one.W - head) / 2, 3, head, head),
		GearHeroName = rect(1, one.H - 18, one.W - 2, 17),
		Pieces = pieces,
		Detail = gear.Detail,
		Wear = rect(gear.Detail.W - 108, gear.Detail.H - 52, 100, TAP),
		Heroes = cards,
		Face = rect((card.W - face) / 2, 3, face, face),
		HeroName = rect(1, card.H - under, card.W - 2, 17),
		HeroJob = if jobs then rect(1, card.H - 18, card.W - 2, 15) else nil,
		HeroText = at.HeroText,
		Levels = across(at.Levels, levels + 1, levelGap),
		Bar = rect(at.Ready.X, at.Ready.Y, at.Ready.W, 9),
		Ready = rect(at.Ready.X, at.Ready.Y + 11, at.Ready.W, at.Ready.H - 11),
		Rows = rows,
		Row = {
			Picture = picture,
			Name = rect(from, row.H / 2 - 18, less - from - 2, 19),
			Text = rect(from, row.H / 2 + 1, less - from - 2, 16),
			Less = rect(less, middle, TAP, TAP),
			Number = rect(less + TAP, middle, 34, TAP),
			More = rect(more, middle, TAP, TAP),
		},
		Count = at.Count,
		Lead = rect(keys.X, keys.Y, each, keys.H),
		Send = rect(keys.X + each + GAP, keys.Y, each, keys.H),
		Time = rect(keys.X + keys.W - time, keys.Y, time, keys.H),
	}
end

return PartyLayout
