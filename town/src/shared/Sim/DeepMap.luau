--!strict
-- The ways of the Deep: which cells of a level are open, where the lifts, veins and the boss are. Pure numbers, the
-- same for the same level and day. X and Z count from a corner of the level, in studs.
local DeepConfig = require(script.Parent.Parent.Config.DeepConfig)
local Rooms = require(script.Parent.Parent.Config.Deep.Rooms)

local RULES = DeepConfig.Rules
local CELL, SIZE = RULES.Cell, RULES.Size

export type Spot = { X: number, Z: number }
export type Vein = { Kind: string, X: number, Z: number, DX: number, DZ: number } -- D: away from the wall
export type Hall = { X: number, Z: number, Radius: number }
-- The secret room: X and Z are the middle of the cracked wall, D points out of it
export type Nook = { X: number, Z: number, DX: number, DZ: number, Room: Spot, Cells: { number }, Shut: boolean }
export type Map = {
	Level: number,
	Day: number,
	Size: number,
	Open: string, -- "1" open, "0" rock, row after row
	Entry: Spot,
	Shaft: Spot?, -- the way further down
	Arena: Spot?,
	Veins: { Vein },
	Lurkers: { Vein }, -- where something pretends to be a vein; not told to clients
	Halls: { Hall }, -- those without a lift or the arena, for big things to look at
	Sites: { Vein }, -- Kind: key of Level.Sites
	Vents: { Vein }, -- Kind: index of Level.Hazards, as text; D: the way a line runs
	Nook: Nook?,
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

local USUAL = { Small = 3, Large = 5.2, Way = 1.55, Loops = 3 } -- the halls and ways of a level, in cells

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

local function tunnel(open: { boolean }, from: Room, to: Room, wide: number, dice: Dice)
	local dc, dr = to.C - from.C, to.R - from.R
	local length = math.sqrt(dc * dc + dr * dr)
	local bend = dice.Range(-0.22, 0.22) * length
	local steps = math.ceil(length * 1.5)
	for step = 0, steps do
		local t = step / steps
		local side = math.sin(t * math.pi) * bend
		carve(open, from.C + dc * t - dr / length * side, from.R + dr * t + dc / length * side, wide, dice)
	end
end

local function placeRooms(count: number, arena: number?, small: number, large: number, dice: Dice): { Room }
	local rooms: { Room } = {}
	if arena then
		table.insert(rooms, { C = SIZE / 2 + dice.Whole(-4, 4), R = SIZE - 12, Radius = arena })
	end
	local tries = 0
	while #rooms < count and tries < 900 do
		tries += 1
		local radius = dice.Range(small, large) * (if tries > 400 then 0.75 else 1)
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

local function connect(open: { boolean }, rooms: { Room }, wide: number, loops: number, dice: Dice)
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
		tunnel(open, rooms[bestA], rooms[bestB], wide, dice)
	end
	-- Some ways round, so that nobody is trapped in a dead end every time
	local extra = 0
	for a = 1, #rooms do
		for b = a + 1, #rooms do
			if extra < loops and linked[`{a}-{b}`] == nil and gap(rooms[a], rooms[b]) < SIZE * 0.42 then
				extra += 1
				tunnel(open, rooms[a], rooms[b], wide, dice)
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

type Taken = { { X: number, Z: number, Gap: number } }

local function isFree(taken: Taken, x: number, z: number, apart: number): boolean
	for _, spot in taken do
		if (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 <= math.max(spot.Gap, apart) ^ 2 then
			return false
		end
	end
	return true
end

-- In random order, away from what is there already and from each other; closer together where there is no other room.
local function placeVeins(map: Map, kinds: { string }, taken: Taken, dice: Dice): { Vein }
	local veins: { Vein } = {}
	for _, apart in { 46, 34, 24 } do
		local places = wallPlaces(map)
		while #veins < #kinds and #places > 0 do
			local place = table.remove(places, dice.Whole(1, #places)) :: Vein
			if isFree(taken, place.X, place.Z, apart) then
				place.Kind = kinds[#veins + 1]
				table.insert(veins, place)
				table.insert(taken, { X = place.X, Z = place.Z, Gap = 0 })
			end
		end
	end
	return veins
end

-- A small room in the rock with a short way to a hall, two cells wide. Its cells stay closed in `Open`.
local function placeNook(map: Map, taken: Taken, dice: Dice): Nook?
	local places = wallPlaces(map)
	local behind = RULES.NookBehind
	while #places > 0 do
		local place = table.remove(places, dice.Whole(1, #places)) :: Vein
		local inX, inZ = -place.DX, -place.DZ
		local sideX, sideZ = -inZ, inX
		-- The middle of the open cell in front
		local x, z = place.X + place.DX * CELL * 0.42, place.Z + place.DZ * CELL * 0.42
		local function at(far: number, side: number): (number, number)
			return x + (inX * far + sideX * side) * CELL, z + (inZ * far + sideZ * side) * CELL
		end
		local fits = DeepMap.IsOpen(map, at(0, 1))
			and DeepMap.IsOpen(map, at(-1, 1))
			and isFree(taken, place.X, place.Z, 44)
		for far = 1, behind + 4 do
			local wide = if far < 2 then 1 else 3
			for side = -wide + 1, wide do
				local cx, cz = at(far, side)
				local column, row = math.floor(cx / CELL), math.floor(cz / CELL)
				fits = fits
					and column >= 1
					and row >= 1
					and column < SIZE - 1
					and row < SIZE - 1
					and not DeepMap.IsOpen(map, cx, cz)
			end
		end
		if fits then
			local cells: { number } = {}
			for far = 1, behind + 2 do
				local wide = if far < behind - 1 then 1 elseif far == behind + 2 then 1 else 2
				for side = -wide + 1, wide do
					local cx, cz = at(far, side)
					table.insert(cells, DeepMap.CellAt(SIZE, cx, cz) :: number)
				end
			end
			local doorX, doorZ = at(0.62, 0.5)
			local roomX, roomZ = at(behind, 0.5)
			table.insert(taken, { X = doorX, Z = doorZ, Gap = 0 })
			return {
				X = doorX,
				Z = doorZ,
				DX = place.DX,
				DZ = place.DZ,
				Room = { X = roomX, Z = roomZ },
				Cells = cells,
				Shut = true,
			}
		end
	end
	return nil
end

-- The same map with the secret room open.
function DeepMap.Opened(map: Map): Map
	local nook = map.Nook
	if nook == nil or not nook.Shut then
		return map
	end
	local cells = string.split(map.Open, "")
	for _, cell in nook.Cells do
		cells[cell] = "1"
	end
	local opened = table.clone(map)
	opened.Open = table.concat(cells)
	local open = table.clone(nook)
	open.Shut = false
	opened.Nook = open
	return opened
end

-- Special rooms, others each day, each in the middle of a hall of its own; the trapped one with its plates all round.
local function placeSpecial(map: Map, taken: Taken, dice: Dice)
	local plan = DeepConfig.Levels[map.Level]
	local kinds: { string }, halls = {}, table.clone(map.Halls)
	local plates, trap = Rooms.Plates, 0
	for index, hazard in plan.Hazards do
		trap = if hazard.Name == Rooms.Hazard then index else trap
	end
	for _, kind in Rooms.Kinds do
		if plan.Sites[kind] and (kind ~= "RoomTrapped" or trap > 0) then
			table.insert(kinds, dice.Whole(1, #kinds + 1), kind)
		end
	end
	for number = 1, math.min(Rooms.PerLevel, #kinds) do
		local kind = kinds[number]
		local ring: { Vein } = {}
		for _ = 1, #halls do
			local hall = table.remove(halls, dice.Whole(1, #halls)) :: Hall
			local turn = dice.Range(0, math.pi * 2)
			local fits = isFree(taken, hall.X, hall.Z, 60)
			table.clear(ring)
			for plate = 1, if kind == "RoomTrapped" then plates.Count else 0 do
				local dx = math.cos(turn + plate / plates.Count * math.pi * 2)
				local dz = math.sin(turn + plate / plates.Count * math.pi * 2)
				local x, z = hall.X + dx * plates.Far, hall.Z + dz * plates.Far
				fits = fits and DeepMap.IsOpen(map, x, z)
				table.insert(ring, { Kind = tostring(trap), X = x, Z = z, DX = dx, DZ = dz })
			end
			if fits then
				-- Its front looks towards the lift, where a party comes from
				local dx, dz = map.Entry.X - hall.X, map.Entry.Z - hall.Z
				local far = math.max(1, math.sqrt(dx * dx + dz * dz))
				table.insert(map.Sites, { Kind = kind, X = hall.X, Z = hall.Z, DX = dx / far, DZ = dz / far })
				table.move(ring, 1, #ring, #map.Vents + 1, map.Vents)
				table.insert(taken, { X = hall.X, Z = hall.Z, Gap = if #ring > 0 then plates.Far + 16 else 32 })
				break
			end
		end
	end
end

local function sorted<T>(list: { [string]: T }, before: (a: string, b: string) -> boolean): { string }
	local names: { string } = {}
	for name in list do
		table.insert(names, name)
	end
	table.sort(names, before)
	return names
end

local function placeSites(map: Map, arena: number, taken: Taken, dice: Dice)
	local sites = DeepConfig.Levels[map.Level].Sites
	local names = sorted(sites, function(a: string, b: string): boolean
		return a < b
	end)
	for _, name in names do
		local site = sites[name]
		local function add(x: number, z: number, dx: number, dz: number)
			table.insert(map.Sites, { Kind = name, X = x, Z = z, DX = dx, DZ = dz })
			table.insert(taken, { X = x, Z = z, Gap = site.Size / 2 + 22 })
		end
		if site.Where == "Room" then
			continue
		elseif site.Where == "Nook" then
			local nook = map.Nook
			if nook then
				add(nook.Room.X, nook.Room.Z, nook.DX, nook.DZ)
			end
		elseif site.Where == "Arena" then
			local middle = map.Arena
			local turn = dice.Range(0, math.pi * 2)
			for index = 1, if middle then site.Count else 0 do
				local angle = turn + index / site.Count * math.pi * 2
				local dx, dz = math.cos(angle), math.sin(angle)
				local far = arena * CELL * 0.66
				local spot = middle :: Spot
				while far > CELL and not DeepMap.IsOpen(map, spot.X + dx * (far + 8), spot.Z + dz * (far + 8)) do
					far -= 4
				end
				add(spot.X + dx * far, spot.Z + dz * far, -dx, -dz)
			end
		elseif site.Where == "Wall" then
			local places = wallPlaces(map)
			local left = site.Count
			for _, apart in { 60, 40 } do
				for _ = 1, 150 do
					local place = places[dice.Whole(1, #places)]
					if left > 0 and isFree(taken, place.X, place.Z, apart) then
						left -= 1
						add(place.X, place.Z, place.DX, place.DZ)
					end
				end
			end
		else
			local left = site.Count
			for try = 1, 240 do
				if left == 0 or #map.Halls == 0 then
					break
				end
				local hall = map.Halls[dice.Whole(1, #map.Halls)]
				local angle = dice.Range(0, math.pi * 2)
				local far = if try <= 40 then 0 else dice.Range(0.2, 0.6) * hall.Radius
				local x, z = hall.X + math.cos(angle) * far, hall.Z + math.sin(angle) * far
				if
					DeepMap.IsOpen(map, x, z) and isFree(taken, x, z, site.Size / 2 + (if try <= 160 then 40 else 24))
				then
					left -= 1
					add(x, z, math.cos(angle), math.sin(angle))
				end
			end
		end
	end
end

-- Where the ground itself is dangerous: never close to a lift.
local function placeVents(map: Map, taken: Taken, dice: Dice)
	for index, hazard in DeepConfig.Levels[map.Level].Hazards do
		if hazard.Where ~= "Place" then
			continue
		end
		local length = hazard.Attack.Length or 0
		local left = hazard.Count
		for try = 1, 600 do
			if left == 0 then
				break
			end
			local cell = dice.Whole(1, SIZE * SIZE)
			local x, z = DeepMap.Middle(SIZE, cell)
			if string.byte(map.Open, cell) ~= 49 or not isFree(taken, x, z, if try < 400 then 40 else 26) then
				continue
			end
			local bestX, bestZ, most = 1, 0, -1
			for turn = 0, if length > 0 then 15 else -1 do
				local dx, dz = math.cos(turn / 8 * math.pi), math.sin(turn / 8 * math.pi)
				local far = 0
				while far < length and DeepMap.IsOpen(map, x + dx * (far + 8), z + dz * (far + 8)) do
					far += 8
				end
				if far > most then
					bestX, bestZ, most = dx, dz, far
				end
			end
			local clear = length == 0 or most >= length * 0.75
			for step = 0, math.ceil(length / 16) do
				for _, lift in { map.Entry, map.Shaft } :: { Spot } do
					local gapX, gapZ = x + bestX * step * 16 - lift.X, z + bestZ * step * 16 - lift.Z
					local least = RULES.LiftRadius + hazard.Attack.Radius + 6
					clear = clear and gapX * gapX + gapZ * gapZ > least * least
				end
			end
			if clear then
				left -= 1
				table.insert(map.Vents, { Kind = tostring(index), X = x, Z = z, DX = bestX, DZ = bestZ })
				table.insert(taken, { X = x, Z = z, Gap = 0 })
			end
		end
	end
end

local function make(level: number, day: number, try: number): Map
	local plan = DeepConfig.Levels[level]
	local dice = DeepMap.Dice(day * 31 + level * 7907 + try * 104717)
	local boss = plan.Boss ~= nil
	local shape = plan.Shape or USUAL
	local arena = if boss then plan.ArenaRadius or 8.5 else nil
	local open: { boolean } = {}
	local rooms = placeRooms(plan.Rooms, arena, shape.Small, shape.Large, dice)
	for _, room in rooms do
		carve(open, room.C, room.R, room.Radius, dice)
	end
	connect(open, rooms, shape.Way, shape.Loops, dice)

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
		Halls = {},
		Sites = {},
		Vents = {},
		Nook = nil,
	}
	local function middle(room: Room): number
		return math.floor(room.R) * SIZE + math.floor(room.C) + 1
	end
	-- The two halls furthest apart along the ways, neither of them the boss's
	local from, to, most = 1, 1, -1
	for a = 1, #rooms do
		if boss and a == 1 then
			continue
		end
		local field = DeepMap.Field(map, middle(rooms[a]), math.huge)
		for b = 1, #rooms do
			local far = field[middle(rooms[b])] or -1
			if far > most and not (boss and b == 1) then
				from, to, most = a, b, far
			end
		end
	end
	local fromX, fromZ = DeepMap.Middle(SIZE, middle(rooms[from]))
	local toX, toZ = DeepMap.Middle(SIZE, middle(rooms[to]))
	if boss then
		local x, z = DeepMap.Middle(SIZE, middle(rooms[1]))
		map.Arena = { X = x, Z = z }
	end
	map.Entry = { X = fromX, Z = fromZ }
	map.Shaft = { X = toX, Z = toZ }
	local taken: Taken = {}
	for _, spot in { map.Entry, map.Shaft } :: { Spot } do
		table.insert(taken, { X = spot.X, Z = spot.Z, Gap = RULES.LiftRadius + 14 })
	end
	for index, room in rooms do
		if index ~= from and index ~= to and not (boss and index == 1) then
			local x, z = DeepMap.Middle(SIZE, middle(room))
			table.insert(map.Halls, { X = x, Z = z, Radius = room.Radius * CELL })
		end
	end

	placeSpecial(map, taken, dice)
	if plan.Nook then
		map.Nook = placeNook(map, taken, dice)
	end
	placeSites(map, arena or 0, taken, dice)

	-- In a fixed order: pairs() of a dictionary may differ from server to server. The hardest get the best places
	local kinds: { string } = {}
	local order = sorted(plan.Veins, function(a: string, b: string): boolean
		local first, second = DeepConfig.Veins[a], DeepConfig.Veins[b]
		if first.Pick ~= second.Pick then
			return first.Pick > second.Pick
		end
		return if first.Toughness == second.Toughness then a < b else first.Toughness > second.Toughness
	end)
	for _, kind in order do
		for _ = 1, plan.Veins[kind] do
			table.insert(kinds, kind)
		end
	end
	local count = #kinds
	for _ = 1, plan.Hidden do
		table.insert(kinds, "Ore")
	end
	local arenaSpot = map.Arena
	if arenaSpot then
		-- Whoever only wants to dig need not wake the guardian
		table.insert(taken, { X = arenaSpot.X, Z = arenaSpot.Z, Gap = DeepConfig.Boss.Wakes + 14 })
	end
	local veins = placeVeins(map, kinds, taken, dice)
	for index, vein in veins do
		table.insert(if index > count then map.Lurkers else map.Veins, vein)
	end
	if arenaSpot then
		table.remove(taken, #taken - #veins)
	end
	placeVents(map, taken, dice)
	return map
end

-- Everything the plan asks for fits nearly always; if not, the next try has other ways.
function DeepMap.Make(level: number, day: number): Map
	local plan = DeepConfig.Levels[level]
	local wanted, rooms = 0, 0
	for _, site in plan.Sites do
		wanted += if site.Toughness and site.Where ~= "Room" then site.Count else 0
	end
	for _, kind in Rooms.Kinds do
		rooms += if plan.Sites[kind] then 1 else 0
	end
	wanted += math.min(rooms, Rooms.PerLevel)
	local map = make(level, day, 0)
	for try = 1, 12 do
		local usable = 0
		for _, site in map.Sites do
			usable += if plan.Sites[site.Kind].Toughness then 1 else 0
		end
		if usable >= wanted and (map.Nook ~= nil or plan.Nook == nil) then
			break
		end
		map = make(level, day, try)
	end
	return map
end

return table.freeze(DeepMap)
