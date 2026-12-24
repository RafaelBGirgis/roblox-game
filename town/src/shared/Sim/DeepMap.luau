--!strict
-- The ways of the Deep: which cells of a level are open, where the lifts, veins and the boss are. Pure numbers, the
-- same for the same level and day. X and Z count from a corner of the level, in studs.
local DeepConfig = require(script.Parent.Parent.Config.DeepConfig)

local RULES = DeepConfig.Rules
local CELL, SIZE = RULES.Cell, RULES.Size

export type Spot = { X: number, Z: number }
export type Vein = { Kind: string, X: number, Z: number, DX: number, DZ: number } -- D: away from the wall
export type Map = {
	Level: number,
	Day: number,
	Size: number,
	Open: string, -- "1" open, "0" rock, row after row
	Entry: Spot,
	Shaft: Spot?, -- the way further down; nil on the last level
	Arena: Spot?,
	Veins: { Vein },
	Lurkers: { Vein }, -- where something pretends to be a vein; not told to clients
}
export type Dice = {
	Range: (from: number, to: number) -> number,
	Whole: (from: number, to: number) -> number,
}

local DeepMap = {}

function DeepMap.Dice(seed: number): Dice
	local state = (math.floor(seed) * 7919 + 104729) % 2147483646 + 1
	local function roll(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
	for _ = 1, 5 do
		roll()
	end
	return {
		Range = function(from: number, to: number): number
			return from + (to - from) * roll()
		end,
		Whole = function(from: number, to: number): number
			return math.min(to, from + math.floor(roll() * (to - from + 1)))
		end,
	}
end

-- Cells: 1 .. Size * Size, or nil outside.
function DeepMap.CellAt(size: number, x: number, z: number): number?
	local column, row = math.floor(x / CELL), math.floor(z / CELL)
	if column < 0 or row < 0 or column >= size or row >= size then
		return nil
	end
	return row * size + column + 1
end

function DeepMap.Middle(size: number, cell: number): (number, number)
	local column, row = (cell - 1) % size, math.floor((cell - 1) / size)
	return (column + 0.5) * CELL, (row + 0.5) * CELL
end

function DeepMap.IsOpen(map: Map, x: number, z: number): boolean
	local cell = DeepMap.CellAt(map.Size, x, z)
	return cell ~= nil and string.byte(map.Open, cell) == 49
end

-- Nothing but open ground on the straight way.
function DeepMap.Clear(map: Map, x: number, z: number, toX: number, toZ: number): boolean
	local dx, dz = toX - x, toZ - z
	local steps = math.ceil(math.sqrt(dx * dx + dz * dz) / (CELL * 0.4))
	for step = 1, steps do
		if not DeepMap.IsOpen(map, x + dx * step / steps, z + dz * step / steps) then
			return false
		end
	end
	return true
end

-- Steps from a cell to every open cell within `most`; shared by all that hunt the same golem.
function DeepMap.Field(map: Map, from: number, most: number): { [number]: number }
	local size = map.Size
	local field = { [from] = 0 }
	local queue, head = { from }, 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		local far = field[cell] + 1
		if far > most then
			break
		end
		local column = (cell - 1) % size
		for side = 1, 4 do
			local next = if side == 1
				then cell - size
				elseif side == 2 then cell + size
				elseif side == 3 then cell - 1
				else cell + 1
			if
				next >= 1
				and next <= size * size
				and not (side == 3 and column == 0)
				and not (side == 4 and column == size - 1)
				and field[next] == nil
				and string.byte(map.Open, next) == 49
			then
				field[next] = far
				table.insert(queue, next)
			end
		end
	end
	return field
end

type Room = { C: number, R: number, Radius: number }

local function carve(open: { boolean }, column: number, row: number, radius: number, dice: Dice)
	-- Bays and noses, so that no hall is a circle
	local a, b = dice.Range(0, 6.3), dice.Range(0, 6.3)
	for r = math.floor(row - radius - 1), math.ceil(row + radius + 1) do
		for c = math.floor(column - radius - 1), math.ceil(column + radius + 1) do
			if c >= 2 and r >= 2 and c < SIZE - 2 and r < SIZE - 2 then
				local dx, dz = c - column, r - row
				local angle = math.atan2(dz, dx)
				local edge = radius * (1 + 0.16 * math.sin(angle * 3 + a) + 0.1 * math.sin(angle * 5 + b))
				if dx * dx + dz * dz <= edge * edge then
					open[r * SIZE + c + 1] = true
				end
			end
		end
	end
end

local function tunnel(open: { boolean }, from: Room, to: Room, dice: Dice)
	local dc, dr = to.C - from.C, to.R - from.R
	local length = math.sqrt(dc * dc + dr * dr)
	local bend = dice.Range(-0.22, 0.22) * length
	local steps = math.ceil(length * 1.5)
	for step = 0, steps do
		local t = step / steps
		local side = math.sin(t * math.pi) * bend
		carve(open, from.C + dc * t - dr / length * side, from.R + dr * t + dc / length * side, 1.55, dice)
	end
end

local function placeRooms(count: number, boss: boolean, dice: Dice): { Room }
	local rooms: { Room } = {}
	if boss then
		table.insert(rooms, { C = SIZE / 2 + dice.Whole(-4, 4), R = SIZE - 12, Radius = 8.5 })
	end
	local tries = 0
	while #rooms < count and tries < 900 do
		tries += 1
		local radius = dice.Range(3, 5.2) * (if tries > 400 then 0.75 else 1)
		local margin = radius + 3
		local room = { C = dice.Range(margin, SIZE - margin), R = dice.Range(margin, SIZE - margin), Radius = radius }
		local fits = true
		for _, other in rooms do
			local dc, dr = other.C - room.C, other.R - room.R
			fits = fits and math.sqrt(dc * dc + dr * dr) > other.Radius + radius + 2.5
		end
		if fits then
			table.insert(rooms, room)
		end
	end
	return rooms
end

local function connect(open: { boolean }, rooms: { Room }, dice: Dice)
	local function gap(a: Room, b: Room): number
		return math.sqrt((a.C - b.C) ^ 2 + (a.R - b.R) ^ 2)
	end
	local joined: { [number]: boolean } = { [1] = true }
	local linked: { [string]: boolean } = {}
	for _ = 2, #rooms do
		local bestA, bestB, best = 0, 0, math.huge
		for a = 1, #rooms do
			for b = 1, #rooms do
				if joined[a] and not joined[b] and gap(rooms[a], rooms[b]) < best then
					bestA, bestB, best = a, b, gap(rooms[a], rooms[b])
				end
			end
		end
		joined[bestB] = true
		linked[`{math.min(bestA, bestB)}-{math.max(bestA, bestB)}`] = true
		tunnel(open, rooms[bestA], rooms[bestB], dice)
	end
	-- Some ways round, so that nobody is trapped in a dead end every time
	local extra = 0
	for a = 1, #rooms do
		for b = a + 1, #rooms do
			if extra < 3 and linked[`{a}-{b}`] == nil and gap(rooms[a], rooms[b]) < SIZE * 0.42 then
				extra += 1
				tunnel(open, rooms[a], rooms[b], dice)
			end
		end
	end
end

local function textOf(open: { boolean }): string
	local list = table.create(SIZE * SIZE, "0")
	for cell = 1, SIZE * SIZE do
		if open[cell] then
			list[cell] = "1"
		end
	end
	return table.concat(list)
end

local WAYS = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }

-- Every place against a wall with room in front of it.
local function wallPlaces(map: Map): { Vein }
	local places: { Vein } = {}
	for cell = 1, SIZE * SIZE do
		if string.byte(map.Open, cell) ~= 49 then
			continue
		end
		local x, z = DeepMap.Middle(SIZE, cell)
		for _, way in WAYS do
			local wall = not DeepMap.IsOpen(map, x + way[1] * CELL, z + way[2] * CELL)
			local room = DeepMap.IsOpen(map, x - way[1] * CELL, z - way[2] * CELL)
			if wall and room then
				table.insert(places, {
					Kind = "",
					X = x + way[1] * CELL * 0.42,
					Z = z + way[2] * CELL * 0.42,
					DX = -way[1],
					DZ = -way[2],
				})
				break
			end
		end
	end
	return places
end

-- In random order, away from lifts and from each other; closer together where there is no other room.
local function placeVeins(map: Map, kinds: { string }, dice: Dice): { Vein }
	local taken: { { X: number, Z: number, Gap: number } } = {}
	for _, spot in { map.Entry, map.Shaft } :: { Spot } do
		table.insert(taken, { X = spot.X, Z = spot.Z, Gap = RULES.LiftRadius + 14 })
	end
	local veins: { Vein } = {}
	for _, apart in { 46, 34, 24 } do
		local places = wallPlaces(map)
		while #veins < #kinds and #places > 0 do
			local place = table.remove(places, dice.Whole(1, #places)) :: Vein
			local fits = true
			for _, spot in taken do
				fits = fits and (spot.X - place.X) ^ 2 + (spot.Z - place.Z) ^ 2 > math.max(spot.Gap, apart) ^ 2
			end
			if fits then
				place.Kind = kinds[#veins + 1]
				table.insert(veins, place)
				table.insert(taken, { X = place.X, Z = place.Z, Gap = 0 })
			end
		end
	end
	return veins
end

function DeepMap.Make(level: number, day: number): Map
	local plan = DeepConfig.Levels[level]
	local dice = DeepMap.Dice(day * 31 + level * 7907)
	local boss = plan.Boss ~= nil
	local open: { boolean } = {}
	local rooms = placeRooms(plan.Rooms, boss, dice)
	for _, room in rooms do
		carve(open, room.C, room.R, room.Radius, dice)
	end
	connect(open, rooms, dice)

	local map: Map = {
		Level = level,
		Day = day,
		Size = SIZE,
		Open = textOf(open),
		Entry = { X = 0, Z = 0 },
		Shaft = nil,
		Arena = nil,
		Veins = {},
		Lurkers = {},
	}
	local function middle(room: Room): number
		return math.floor(room.R) * SIZE + math.floor(room.C) + 1
	end
	-- The two halls furthest apart along the ways; on the last level the one furthest from the boss
	local from, to, most = 1, 1, -1
	for a = 1, if boss then 1 else #rooms do
		local field = DeepMap.Field(map, middle(rooms[a]), math.huge)
		for b = 1, #rooms do
			local far = field[middle(rooms[b])] or -1
			if far > most then
				from, to, most = a, b, far
			end
		end
	end
	local fromX, fromZ = DeepMap.Middle(SIZE, middle(rooms[from]))
	local toX, toZ = DeepMap.Middle(SIZE, middle(rooms[to]))
	if boss then
		map.Entry = { X = toX, Z = toZ }
		map.Arena = { X = fromX, Z = fromZ }
	else
		map.Entry = { X = fromX, Z = fromZ }
		map.Shaft = { X = toX, Z = toZ }
	end

	-- In a fixed order: pairs() of a dictionary may differ from server to server
	local kinds: { string } = {}
	for _, kind in { "Geode", "Gems", "RichOre", "Ore", "Coal", "Stone" } do
		for _ = 1, plan.Veins[kind] or 0 do
			table.insert(kinds, kind)
		end
	end
	local count = #kinds
	for _ = 1, plan.Hidden do
		table.insert(kinds, "Ore")
	end
	local veins = placeVeins(map, kinds, dice)
	for index, vein in veins do
		table.insert(if index > count then map.Lurkers else map.Veins, vein)
	end
	return map
end

return table.freeze(DeepMap)
