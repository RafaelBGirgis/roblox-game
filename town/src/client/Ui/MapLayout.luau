--!strict
-- The map of the world as plain numbers: where everything on its sheet goes, where its key can stand beside the HUD,
-- and the land itself as coloured tiles. Knows nothing about instances, so it is checked without Roblox.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLayout = require(script.Parent.CityLayout)
local Land = require(Shared.World.Land)
local Layout = require(script.Parent.Layout)
local RegionConfig = require(Shared.Config.RegionConfig)
local TravelConfig = require(Shared.Config.TravelConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

export type Rect = Layout.Rect

export type Sheet = {
	Panel: Rect, -- on the screen; everything else counts from its corner
	Map: Rect,
	Title: Rect,
	Sub: Rect,
	Close: Rect,
	Card: Rect, -- what was tapped
	CardName: Rect, -- inside Card
	CardText: Rect,
	Go: Rect, -- the key to travel, or the one that turns the card's pages
	GoPart: Rect, -- where the two stand when both are there
	MorePart: Rect,
	Stars: Rect, -- beside the title: gold stars of all regions
	Moment: Rect, -- what is going on in the world, or comes next; no height where there is no room for it
	Small: boolean, -- a small map: names in two lines, small signs
}

-- Squares of the land's grid with one colour
export type Tile = { X: number, Y: number, W: number, H: number, Ground: string, Shade: number }
export type Line = { X: number, Y: number, Long: number, Turn: number } -- shares of the map's size; degrees

local MapLayout = {}

local EDGE = 8
local PAD = 10
local TAP = 44
local REGION = 78 -- the key from a stone's card to its region's
local STARS = 76 -- a star and "8 of 8"
local COLUMNS, ROWS = TravelConfig.Map.Columns, TravelConfig.Map.Rows
local LAND, WALL = RegionConfig.Land, RegionConfig.SeaWall
MapLayout.Ratio = WALL.ReachX / WALL.ReachZ -- width by height

local function rect(x: number, y: number, w: number, h: number): Rect
	return { X = x, Y = y, W = w, H = h }
end

-- Shares of the map's width and height; north is up.
function MapLayout.At(x: number, z: number): (number, number)
	return (x - LAND.X) / WALL.ReachX / 2 + 0.5, (z - LAND.Z) / WALL.ReachZ / 2 + 0.5
end

-- The place in the world under a point of the map.
function MapLayout.World(x: number, y: number): (number, number)
	return LAND.X + (x - 0.5) * 2 * WALL.ReachX, LAND.Z + (y - 0.5) * 2 * WALL.ReachZ
end

-- A circle in the world as shares of the map: its middle, and how wide and high.
function MapLayout.Circle(x: number, z: number, radius: number): Rect
	local cx, cy = MapLayout.At(x, z)
	return { X = cx, Y = cy, W = radius / WALL.ReachX, H = radius / WALL.ReachZ }
end

function MapLayout.Sheet(w: number, h: number): Sheet
	local wide = w > h
	if wide then
		-- On the lowest phones every pixel goes to the map, or the stones would be too close for a thumb
		local edge, pad = EDGE, PAD
		if h < 300 then
			edge, pad = 4, 6
		end
		local column = math.clamp(w * 0.26, 196, 300)
		local mapH = math.min(h - edge * 2 - pad * 2, (w - edge * 2 - pad * 3 - column) / MapLayout.Ratio)
		local mapW = mapH * MapLayout.Ratio
		local panelW, panelH = mapW + column + pad * 3, mapH + pad * 2
		local x = mapW + pad * 2
		-- The card stays under the right thumb
		local low = panelH < 300
		-- On the lowest phones the card needs the banner's room; the line above tells the moment there
		local subH, momentH = 30, if low then 0 else 44
		local head = 28 + subH + 2 + (if low then 0 else momentH + 4)
		local cardH = math.min(panelH - pad * 2 - head, 320)
		local cardY = panelH - pad - cardH
		local titleW = column - TAP - 8 - STARS - 2
		return {
			Panel = rect((w - panelW) / 2, (h - panelH) / 2, panelW, panelH),
			Map = rect(pad, pad, mapW, mapH),
			Title = rect(x + 2, pad, titleW, 26),
			Stars = rect(x + 4 + titleW, pad + 2, STARS, 22),
			Sub = rect(x + 2, pad + 28, column - TAP - 8, subH),
			Moment = rect(x, pad + 30 + subH, column, momentH),
			Close = rect(panelW - pad - TAP, pad, TAP, TAP),
			Card = rect(x, cardY, column, cardH),
			CardName = rect(10, 5, column - 20, 36),
			CardText = rect(10, 42, column - 20, cardH - 42 - 58),
			Go = rect(8, cardH - 56, column - 16, 48),
			GoPart = rect(8, cardH - 56, column - 22 - REGION, 48),
			MorePart = rect(column - 8 - REGION, cardH - 56, REGION, 48),
			Small = mapH < 520,
		}
	end
	-- Room for seven lines on the card where the map can spare it
	local top, least, momentH = 92, 176, 32
	local mapW = math.min(w - EDGE * 2 - PAD * 2, (h - EDGE * 2 - top - PAD * 2 - least) * MapLayout.Ratio)
	if mapW < 300 then
		least = 128
		mapW = math.min(w - EDGE * 2 - PAD * 2, (h - EDGE * 2 - top - PAD * 2 - least) * MapLayout.Ratio)
	end
	if mapW < 280 then
		-- The smallest phones held upright: the stones need the room more, and the moment is told in the line above
		top, momentH = 56, 0
		mapW = math.min(w - EDGE * 2 - PAD * 2, (h - EDGE * 2 - top - PAD * 2 - least) * MapLayout.Ratio)
	end
	local mapH = mapW / MapLayout.Ratio
	-- What the map leaves goes to the card
	local cardH = math.clamp(h - EDGE * 2 - top - PAD * 2 - mapH, least, 230)
	local panelW = math.min(w - EDGE * 2, math.max(mapW + PAD * 2, 400))
	local panelH = top + mapH + PAD + cardH + PAD
	local inner = panelW - PAD * 2
	return {
		Panel = rect((w - panelW) / 2, (h - panelH) / 2, panelW, panelH),
		Map = rect((panelW - mapW) / 2, top, mapW, mapH),
		Title = rect(PAD + 4, 5, inner - TAP - 14 - STARS, 24),
		Stars = rect(PAD + 4 + inner - TAP - 12 - STARS, 6, STARS, 22),
		Sub = rect(PAD + 4, 29, inner - TAP - 12, 26),
		Moment = rect(PAD, 56, inner, momentH),
		Close = rect(panelW - PAD - TAP, 6, TAP, TAP),
		Card = rect(PAD, top + mapH + PAD, inner, cardH),
		CardName = rect(10, 4, inner - 20, 24),
		CardText = rect(10, 28, inner - 20, cardH - 28 - 56),
		Go = rect(8, cardH - 54, inner - 16, 48),
		GoPart = rect(8, cardH - 54, inner - 22 - REGION, 48),
		MorePart = rect(inner - 8 - REGION, cardH - 54, REGION, 48),
		Small = mapH < 520,
	}
end

-- The key that opens the map, in the row at the foot of the HUD.
function MapLayout.Key(w: number, h: number, touch: boolean): Rect
	return CityLayout.Hud(w, h, touch, true).Map
end

-- Where the request's pin may go.
function MapLayout.Marker(w: number, h: number, touch: boolean): Rect
	return CityLayout.Hud(w, h, touch, false).Marker
end

-- "Weeping Fen", for a moment: between what is above the golem's head and at its sides.
function MapLayout.Region(w: number, h: number, touch: boolean): Rect
	local hud = CityLayout.Hud(w, h, touch, true)
	local from, to = hud.Request.X + hud.Request.W + 6, hud.Toasts.X - 6
	if w >= 540 and (h < CityLayout.Low or to - from >= 280) then
		local width = math.min(to - from, 420)
		return rect(
			math.clamp((w - width) / 2, from, to - width),
			math.max(hud.Request.Y, hud.Goods.Y + hud.Goods.H + 6),
			width,
			64
		)
	end
	-- Under all that stands at the top
	local y = math.max(hud.Toasts.Y + hud.Toasts.H, hud.Warning.Y + hud.Warning.H) + 4
	local width = math.min(w - EDGE * 2, 420)
	return rect((w - width) / 2, y, width, 64)
end

-- What a golem that walks by itself is doing: at the top of the same place. Without room for words it is only a key.
function MapLayout.Walk(w: number, h: number, touch: boolean): Rect
	local place = MapLayout.Region(w, h, touch)
	local width = math.min(place.W, 330)
	return rect(place.X + (place.W - width) / 2, place.Y, width, 52)
end

-- The card of a deed that is going on: at the right, a little over the middle. On a screen held upright that is where the
-- names of regions and the walking golem's sign are, and on a low one the sign's edge, so it goes under them.
function MapLayout.Deed(w: number, h: number, touch: boolean, width: number, height: number): Rect
	local sign = if w >= 540 then MapLayout.Walk(w, h, touch) else MapLayout.Region(w, h, touch)
	local x, y = w - 14 - width, h * 0.42 - height / 2
	local under = sign.Y + sign.H + 2
	if x < sign.X + sign.W and y < under and sign.Y < y + height + 2 then
		-- Small phones have their keys there: over the sign, where notes come and go
		y = if w < 540 and h < 650 then sign.Y - 2 - height else under
	end
	return rect(x, y, width, height)
end

-- The keys at the foot of the card, `count` of them side by side.
function MapLayout.Keys(sheet: Sheet, count: number): { Rect }
	if count <= 1 then
		return { sheet.Go }
	elseif count == 2 then
		return { sheet.GoPart, sheet.MorePart }
	end
	local whole = sheet.Go
	local width = (whole.W - 6 * (count - 1)) / count
	local keys: { Rect } = {}
	for index = 1, count do
		keys[index] = rect(whole.X + (index - 1) * (width + 6), whole.Y, width, whole.H)
	end
	return keys
end

export type Sign = { X: number, Y: number, Half: number } -- pixels on the map

-- Moves signs a little, so that they neither cover each other nor what is in `fixed`. Changes them in place.
function MapLayout.Spread(signs: { Sign }, fixed: { Rect }, w: number, h: number)
	for _ = 1, 40 do
		local moved = false
		for index, sign in signs do
			for other = index + 1, #signs do
				local second = signs[other]
				local dx, dy = second.X - sign.X, second.Y - sign.Y
				local far = math.sqrt(dx * dx + dy * dy)
				local need = sign.Half + second.Half + 1
				if far < need then
					if far < 0.1 then
						dx, dy, far = 1, index % 2, 1
					end
					local push = (need - far) / far / 2 + 0.01
					sign.X -= dx * push
					sign.Y -= dy * push
					second.X += dx * push
					second.Y += dy * push
					moved = true
				end
			end
			for _, area in fixed do
				local left, right = sign.X + sign.Half - area.X, area.X + area.W - sign.X + sign.Half
				local up, down = sign.Y + sign.Half - area.Y, area.Y + area.H - sign.Y + sign.Half
				local least = math.min(left, right, up, down)
				if least > 0.01 then
					if least == left then
						sign.X -= left
					elseif least == right then
						sign.X += right
					elseif least == up then
						sign.Y -= up
					else
						sign.Y += down
					end
					moved = true
				end
			end
			sign.X = math.clamp(sign.X, sign.Half, w - sign.Half)
			sign.Y = math.clamp(sign.Y, sign.Half, h - sign.Half)
		end
		if not moved then
			return
		end
	end
end

-- The land ---------------------------------------------------------------------------------------------------------

-- Ground as the map shows it: patches too small to see from up there go with their neighbours
local SAME: { [string]: string } = { Lush = "Grass", Chalk = "Grass", RedRock = "Red" }
-- The same green everywhere would not tell where one region ends
local GREENS: { [string]: string } = { Fen = "Fen", Rest = "Rest" }

-- The kind most of the nine squares here have; its own on a draw.
local function most(kinds: { string }, column: number, row: number): string
	local here = (row - 1) * COLUMNS + column
	local counts: { [string]: number } = {}
	local best, bestCount = kinds[here], 0
	counts[best] = 0.5
	for y = math.max(1, row - 1), math.min(ROWS, row + 1) do
		for x = math.max(1, column - 1), math.min(COLUMNS, column + 1) do
			local kind = kinds[(y - 1) * COLUMNS + x]
			local count = (counts[kind] or 0) + 1
			counts[kind] = count
			if count > bestCount then
				best, bestCount = kind, count
			end
		end
	end
	return best
end

-- Measures the land and turns it into tiles. Squares without a tile are deep water. `rest` is called often: wait in
-- there when a frame has had enough of this.
-- The mist over regions that are shut: puffs that overlap, in shares of the map, a row of them for every few squares of
-- the land. `isShut` is asked for a region's id.
function MapLayout.Mist(isShut: (id: string) -> boolean): { Rect }
	local columns, rows = COLUMNS // 2, ROWS // 2
	local puffs: { Rect } = {}
	for row = 1, rows do
		local from: number? = nil
		for column = 1, columns + 1 do
			local covered = false
			if column <= columns then
				local id = Land.RegionAt(MapLayout.World((column - 0.5) / columns, (row - 0.5) / rows))
				covered = id ~= nil and isShut(id)
			end
			if covered and from == nil then
				from = column
			elseif from and not covered then
				local w = column - from
				table.insert(puffs, rect((from - 1.4) / columns, (row - 1.5) / rows, (w + 0.8) / columns, 2 / rows))
				from = nil
			end
		end
	end
	return puffs
end

function MapLayout.Tiles(rest: () -> ()): { Tile }
	local dx, dz = WALL.ReachX * 2 / COLUMNS, WALL.ReachZ * 2 / ROWS
	local level, bed = WorldConfig.WaterLevel, Land.SeaBed
	local heights: { number } = table.create(COLUMNS * ROWS, bed)
	local function place(column: number, row: number): (number, number)
		return LAND.X - WALL.ReachX + (column - 0.5) * dx, LAND.Z - WALL.ReachZ + (row - 0.5) * dz
	end
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			local x, z = place(column, row)
			if Land.IsInside(x, z) then
				heights[(row - 1) * COLUMNS + column] = Land.HeightAt(x, z)
			end
			if column % 4 == 0 then
				rest()
			end
		end
	end
	local function heightAt(column: number, row: number): number
		return heights[(math.clamp(row, 1, ROWS) - 1) * COLUMNS + math.clamp(column, 1, COLUMNS)]
	end

	local kinds: { string } = table.create(COLUMNS * ROWS, "") :: any
	local shades: { string } = table.create(COLUMNS * ROWS, "2") :: any
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			local at = (row - 1) * COLUMNS + column
			local height = heights[at]
			if height >= level then
				local east = (heightAt(column + 1, row) - heightAt(column - 1, row)) / dx / 2
				local south = (heightAt(column, row + 1) - heightAt(column, row - 1)) / dz / 2
				local x, z = place(column, row)
				local ground: string = Land.GroundAt(x, z, height, math.sqrt(east * east + south * south))
				if ground == "Road" then
					ground = Land.GroundAt(x + 40, z + 40, height, 0) -- roads are drawn as lines
				end
				ground = if ground == "Road" then "Grass" else SAME[ground] or ground
				if ground == "Grass" then
					ground = GREENS[Land.RegionAt(x, z) or ""] or ground
				end
				kinds[at] = ground
				-- The light comes from the north-west
				local lit = (east + south) * 0.71
				local from = TravelConfig.Map.ShadeFrom
				shades[at] = if lit > from then "1" elseif lit < -from then "3" else "2"
			elseif height > level - 16 then
				kinds[at] = "Shoal"
			end
			if column % 4 == 0 then
				rest()
			end
		end
	end

	local looks: { string } = table.create(COLUMNS * ROWS, "") :: any
	for row = 1, ROWS do
		for column = 1, COLUMNS do
			local kind = most(kinds, column, row)
			looks[(row - 1) * COLUMNS + column] = if kind == ""
				then ""
				elseif kind == "Shoal" then "Shoal2"
				else kind .. most(shades, column, row)
		end
		rest()
	end

	-- Runs of equal squares, as many rows deep as the whole run goes on
	local tiles: { Tile } = {}
	for row = 1, ROWS do
		local column = 1
		while column <= COLUMNS do
			local look = looks[(row - 1) * COLUMNS + column]
			local w = 1
			while column + w <= COLUMNS and looks[(row - 1) * COLUMNS + column + w] == look do
				w += 1
			end
			if look ~= "" then
				local h, same = 1, true
				while same and row + h <= ROWS do
					for x = column, column + w - 1 do
						if looks[(row + h - 1) * COLUMNS + x] ~= look then
							same = false
							break
						end
					end
					if same then
						h += 1
					end
				end
				for y = row, row + h - 1 do
					for x = column, column + w - 1 do
						looks[(y - 1) * COLUMNS + x] = ""
					end
				end
				table.insert(tiles, {
					X = column - 1,
					Y = row - 1,
					W = w,
					H = h,
					Ground = string.sub(look, 1, -2),
					Shade = tonumber(string.sub(look, -1)) :: number,
				})
			end
			column += w
		end
		rest()
	end
	return tiles
end

local ROAD_STRAYS = 14 -- studs; a square of the map is three times as wide

local function piece(from: { number }, to: { number }): Line
	local wide, down = to[1] - from[1], to[2] - from[2]
	local x, y = MapLayout.At((to[1] + from[1]) / 2, (to[2] + from[2]) / 2)
	return {
		X = x,
		Y = y,
		Long = math.sqrt(wide * wide + down * down) / WALL.ReachX / 2,
		Turn = math.deg(math.atan2(down, wide)),
	}
end

-- How far the farthest point between two of a road lies from the straight line through them, in studs
local function strays(road: { { number } }, from: number, to: number): number
	local a, b = road[from], road[to]
	local wide, down = b[1] - a[1], b[2] - a[2]
	local long = math.max(math.sqrt(wide * wide + down * down), 1)
	local widest = 0
	for index = from + 1, to - 1 do
		widest = math.max(widest, math.abs((road[index][1] - a[1]) * down - (road[index][2] - a[2]) * wide) / long)
	end
	return widest
end

-- Roads as straight pieces, as few as show the way. X and Y are the middle of one, Long a share of the map's width.
function MapLayout.Roads(): { Line }
	local lines: { Line } = {}
	for _, road in Land.Roads do
		local last = 1
		for index = 2, #road do
			if index == #road or strays(road, last, index + 1) > ROAD_STRAYS then
				table.insert(lines, piece(road[last], road[index]))
				last = index
			end
		end
	end
	return lines
end

-- Rivers are narrower than a square of the land, so they are drawn as lines too, down to the coast.
function MapLayout.Rivers(): { Line }
	local lines: { Line } = {}
	for _, river in RegionConfig.Rivers do
		local points = river.Points
		local last = points[1]
		for index = 1, #points - 1 do
			local a, b = points[math.max(1, index - 1)], points[index]
			local c, d = points[index + 1], points[math.min(#points, index + 2)]
			for step = 1, 3 do
				local t = step / 3
				local at = {}
				for axis = 1, 2 do
					at[axis] = 0.5
						* (
							2 * b[axis]
							+ (c[axis] - a[axis]) * t
							+ (2 * a[axis] - 5 * b[axis] + 4 * c[axis] - d[axis]) * t * t
							+ (3 * b[axis] - a[axis] - 3 * c[axis] + d[axis]) * t * t * t
						)
				end
				if Land.RegionAt((last[1] + at[1]) / 2, (last[2] + at[2]) / 2) then
					table.insert(lines, piece(last, at))
				end
				last = at
			end
		end
	end
	return lines
end

return MapLayout
