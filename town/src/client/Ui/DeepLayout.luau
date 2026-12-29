--!strict
-- Where everything on the screens of the Deep goes, as plain numbers (see Ui/Layout), and which stops of the lift can
-- be reached. Thumbs first: Hit, Dash and the rune sit around Roblox's jump button, the middle stays free for what bites.
local DeepConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.DeepConfig)

local CityLayout = require(script.Parent.CityLayout)
local Layout = require(script.Parent.Layout)

type Rect = Layout.Rect

export type Mine = {
	Health: Rect,
	Bag: Rect,
	Party: Rect, -- the hero, and who still stands
	Danger: Rect, -- and the name of the level
	Leave: Rect,
	Compass: { Rect },
	Boss: Rect,
	Notice: Rect,
	Loot: Rect, -- what just went into the bag floats up here
	Hit: Rect,
	Dash: Rect,
	Skill: Rect, -- the hero's rune
	Round: boolean, -- round keys for thumbs
	Near: Rect, -- the key for what one stands at
	Stick: Rect?,
	Jump: Rect?,
	-- Shown over the others for a moment
	Banner: Rect,
	Wake: Rect, -- a guardian wakes or rages: over the name of the level, so that it never hides the guardian's head
	Confirm: Rect,
	Down: Rect,
}

export type Panel = {
	Panel: Rect,
	Top: number, -- under the title
	RowHeight: number,
	Tall: boolean, -- two lines of things in a row instead of one
	Scrolls: boolean,
	KeyWidth: number,
}

-- Gate: what still bars the way to the level after Deepest. Floor: where the lift of the camp goes in the endless depths, nil
-- while nobody has been there. All floors share one stop, the one below the last level.
-- Risk: for levels the party on its way is not ready for, a word that says so
export type Ride = {
	Current: number,
	Deepest: number,
	CanGoDown: boolean,
	Gate: string?,
	Floor: number?,
	Risk: { [number]: string }?,
}
export type Stop = "Here" | "Go" | "Locked" | "Camp" -- Camp: only from there

local LAST = #DeepConfig.Levels
local DeepLayout = {}

local EDGE = 8
local GAP = 6
local TOP = 44
DeepLayout.LootRow = 22
DeepLayout.PanelTop = 54

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- "Go down", beside the stair on the island: over the row of keys at the foot of the town's own screen.
function DeepLayout.Island(w: number, h: number, touch: boolean): Rect
	local hud = CityLayout.Hud(w, h, touch, true)
	local width, height = 176, 56
	local place = rect((w - width) / 2, hud.Inside.Y - 12 - height, width, height)
	for _, key in hud.Slots do
		if CityLayout.Overlap(key, place) then
			place.X = math.max(EDGE, key.X - GAP - width)
			place.W = math.min(width, key.X - GAP - place.X)
		end
	end
	return place
end

function DeepLayout.Mine(w: number, h: number, touch: boolean): Mine
	local hud = Layout.Hud(w, h, touch)
	local stick, jump = hud.Stick, hud.Jump
	local short = h < 430 and w >= 560 -- a phone on its side
	local narrow = w < 610 and not short

	-- Keys
	local hit: Rect, dash: Rect, skill: Rect, near: Rect
	local nearW, nearH = 176, 56
	if jump and stick then
		local small = math.min(w, h) <= 500
		local big = if small then 92 else 124
		local size = if small then 66 else 88
		local middleX, middleY = jump.X + jump.W / 2, jump.Y + jump.H / 2
		hit = rect(jump.X - 10 - big, math.min(middleY - big / 2, h - EDGE - big), big, big)
		dash = rect(math.min(w - EDGE - size, middleX - size / 2), jump.Y - 10 - size, size, size)
		skill = rect(math.min(hit.X + (big - size) / 2, dash.X - 10 - size), hit.Y - 10 - size, size, size)
		local from, to = stick.X + stick.W + GAP, hit.X - GAP
		if to - from >= nearW then
			near = rect((from + to - nearW) / 2, h - 14 - nearH, nearW, nearH)
		else
			near = rect((w - nearW) / 2, math.min(dash.Y, skill.Y) - 10 - nearH, nearW, nearH)
		end
	else
		local size = 78
		hit = rect(w / 2 - size * 1.5 - GAP * 2, h - 14 - size, size, size)
		dash = rect(w / 2 - size / 2, h - 14 - size, size, size)
		skill = rect(w / 2 + size / 2 + GAP * 2, h - 14 - size, size, size)
		near = if h < 430
			then rect(skill.X + size + 16, h - 14 - nearH, nearW, nearH)
			else rect((w - nearW) / 2, hit.Y - 16 - nearH, nearW, nearH)
	end

	-- What one has
	local leave = rect(w - EDGE - TOP, EDGE, TOP, TOP)
	local second = EDGE + TOP + GAP
	local health: Rect, bag: Rect, party: Rect, danger: Rect, boss: Rect, notice: Rect, loot: Rect, banner: Rect
	local compass: { Rect } = {}
	if narrow then
		local half = (w - EDGE * 2 - GAP) / 2
		local top = (leave.X - GAP * 2 - EDGE) / 2
		health = rect(EDGE, EDGE, top, TOP)
		party = rect(EDGE + top + GAP, EDGE, top, TOP)
		danger = rect(EDGE, second, half, TOP)
		bag = rect(EDGE + half + GAP, second, half, TOP)
		local third = second + TOP + GAP
		local each = (w - EDGE * 2 - GAP * 2) / 3
		for index = 0, 2 do
			compass[index + 1] = rect(EDGE + index * (each + GAP), third, each, 30)
		end
		boss = rect(EDGE, third + 30 + GAP, w - EDGE * 2, 34)
		notice = rect(EDGE, boss.Y + boss.H + GAP, w - EDGE * 2, 40)
		banner = rect(EDGE, notice.Y, w - EDGE * 2, 92)
		loot = rect(bag.X, banner.Y + banner.H + GAP, half, DeepLayout.LootRow * 4)
	else
		local side = if short then 190 else 270
		local middle = math.min(if short then 230 else 300, w - 2 * (EDGE + side + GAP * 2))
		health = rect(EDGE, EDGE, side, TOP)
		bag = rect(EDGE, second, side, TOP)
		party = rect(EDGE, second + TOP + GAP, side, if short then 34 else TOP)
		danger = rect((w - middle) / 2, EDGE, middle, TOP)
		for index = 0, 2 do
			compass[index + 1] = rect(w - EDGE - 112, second + index * (30 + 4), 112, 30)
		end
		local left, right = bag.X + bag.W + GAP * 2, compass[1].X - GAP * 2
		local width = math.min(right - left, 440)
		local x = math.clamp((w - width) / 2, left, right - width)
		boss = rect(x, second, width, 34)
		notice = rect(x, second + 34 + GAP, width, 36)
		banner = rect(x, second + 34 + GAP, width, if short then 74 else 92)
		loot = rect(EDGE, party.Y + party.H + GAP, side, DeepLayout.LootRow * 4)
	end

	local confirmW, downW = 250, math.min(w - EDGE * 2, 380)
	return {
		Health = health,
		Bag = bag,
		Party = party,
		Danger = danger,
		Leave = leave,
		Compass = compass,
		Boss = boss,
		Notice = notice,
		Loot = loot,
		Hit = hit,
		Dash = dash,
		Skill = skill,
		Round = touch,
		Near = near,
		Stick = stick,
		Jump = jump,
		Banner = banner,
		Wake = if narrow then rect(EDGE, second, w - EDGE * 2, TOP) else rect(boss.X, EDGE, boss.W, TOP),
		Confirm = rect(w - EDGE - confirmW, second, confirmW, 128),
		Down = rect((w - downW) / 2, (h - 130) / 2, downW, 130),
	}
end

local function panel(w: number, h: number, most: number, low: number, tall: number, rows: number, key: number): Panel
	local isTall = w < 560
	local width = math.min(w - EDGE * 2, most)
	local room = h - EDGE * 2 - DeepLayout.PanelTop - EDGE
	local rowHeight = if isTall then tall else low
	if not isTall then
		-- A little air where there is room, a tighter row where that shows them all
		rowHeight = math.clamp(math.floor(room / rows), math.min(low, 49), low + 14)
	end
	if isTall and rowHeight * rows > room then
		rowHeight = math.max(math.floor(room / rows), tall - 14)
	end
	local list = math.min(room, rowHeight * rows)
	local height = DeepLayout.PanelTop + list + EDGE
	return {
		Panel = rect((w - width) / 2, (h - height) / 2, width, height),
		Top = DeepLayout.PanelTop,
		RowHeight = rowHeight,
		Tall = isTall,
		Scrolls = rowHeight * rows > room,
		KeyWidth = key,
	}
end

function DeepLayout.Anvil(w: number, h: number): Panel
	return panel(w, h, 700, 68, 104, 5, 104)
end

function DeepLayout.Lift(w: number, h: number): Panel
	return panel(w, h, 640, 58, 92, LAST + 2, 92)
end

-- What somebody says, where big news stands.
function DeepLayout.Speech(banner: Rect): Rect
	local width = math.min(banner.W, 420)
	return rect(banner.X + (banner.W - width) / 2, banner.Y, width, math.min(banner.H, 72))
end

function DeepLayout.Shelf(w: number, h: number): Panel
	return panel(w, h, 780, 84, 148, 5, 0)
end

-- What the lift can do about a level (0 is the camp, the one after the last level all floors below) from where it stands.
function DeepLayout.Stop(level: number, ride: Ride): Stop
	if level > LAST then
		-- From the last level or from floor to floor by the shaft, else from the camp to where a party may start
		if ride.CanGoDown and ride.Current >= LAST then
			return "Go"
		elseif ride.Current > LAST then
			return "Here"
		elseif ride.Floor == nil then
			return "Locked"
		end
		return if ride.Current > 0 then "Camp" else "Go"
	end
	if level == ride.Current then
		return "Here"
	elseif level == 0 then
		return "Go"
	elseif ride.Current > 0 and ride.CanGoDown and level == ride.Current + 1 then
		return "Go"
	elseif level > ride.Deepest then
		return "Locked"
	elseif ride.Current > 0 then
		return "Camp"
	end
	return "Go"
end

return DeepLayout
