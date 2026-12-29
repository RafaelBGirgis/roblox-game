--!strict
-- How the tiny people of the kingdom get about, and why. Knows nothing about Roblox's world; CityPeople draws them.
--
-- 1. A Graph per district: where one can stand, walk, hop and climb. In a cave every dug cell lies in a shaft with ground
--    at its foot, and only as many ladders are put up as it takes to join all ground. On a deck people keep to the roads.
-- 2. A Plan: the errands that the economy asks for right now, each with a leg in every district it passes through.
-- 3. A Walker: one person on one leg. Moving allocates nothing.
--
-- Lengths are body units from the centre of the BodyPart that carries the district.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CavernStyle = require(Shared.Config.CavernStyle)
local CityConfig = require(Shared.Config.CityConfig)
local CityPeopleConfig = require(Shared.Config.CityPeopleConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local KingdomTypes = require(Shared.KingdomTypes)
local LandStyle = require(Shared.Config.LandStyle)
local LinkConfig = require(Shared.Config.LinkConfig)
local PeopleConfig = require(Shared.Config.PeopleConfig)
local StoreyConfig = require(Shared.Config.StoreyConfig)
local TownConfig = require(Shared.Config.TownConfig)

type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type KingdomState = KingdomTypes.KingdomState
type Rank = KingdomTypes.Rank

export type Act = CityPeopleConfig.Act
export type Activity = "Live" | "Panic" | "Wave" | "Cheer" | "Dance"
export type Step = "Walk" | "Hop" | "Jump" | "Climb" | "Shelf"

-- A place beside the ways: walk to Cell, then go there
export type Spot = {
	Act: Act,
	Cell: number,
	X: number,
	Y: number,
	Z: number,
	Yaw: number,
	Deep: number, -- and then so far down
	Id: number, -- of the building, or 0
	Side: number, -- of the rock a pick swings at
	Rock: number?, -- the marked cell they dig
	Busy: boolean, -- somebody is there or on the way; only for places with room for one
	House: House?, -- it lies inside this building, over a slope
	Link: string?, -- the bridge or stairs that start here
}
-- The ground of a building on a mountain: its middle and half its size along X and Z. Inside, the floor is level
type House = { X: number, Z: number, Wide: number, Deep: number }
export type Ladder = {
	Key: number, -- the same number for the same ladder in the same place
	Rope: boolean,
	X: number,
	Y: number, -- of its foot
	Z: number,
	Height: number,
	Yaw: number,
}
export type Front = { Cell: number, Side: number }
export type Graph = {
	Id: GridId,
	Cave: boolean,
	-- A floor with rock in it, or a storey over one: like a deck, but people walk on all open floor, not only on roads
	Cavern: boolean,
	Columns: number,
	Rows: number,
	Cells: string,
	Out: number, -- the way to the viewer along Z, -1 or 1
	X: { number }, -- the middle of every cell's floor
	Y: { number },
	Z: { number },
	Slope: boolean, -- a mountain: between the middles of cells feet follow the ground, not the cells
	Lift: { number }, -- there: how high a road or bridge lies over the ground of its cell
	Foot: { number }, -- for every cell the ground under it; 0 where nobody can be. On a deck the cell itself
	Ceiling: { number }, -- the topmost row of a cell's shaft
	Links: { { number }? },
	Part: { number }, -- which connected piece a cell belongs to, 0 for none
	Free: { boolean }, -- no building covers it
	Owner: { [number]: number }, -- in a cavern: the building on a cell, by Id
	Ground: { number },
	Fronts: { Front },
	Heart: { number }, -- the ground around the heart, nearest first
	HeartX: number, -- its middle
	HeartZ: number,
	Doors: { [number]: Spot }, -- by building
	Works: { [number]: { Spot } },
	Guards: { [number]: { Spot } },
	Uses: { Spot },
	Ways: { [GridId]: Spot },
	Ladders: { Ladder },
	Rough: { number }?, -- in a cavern: what a cell costs more than a road in the open
	Fields: { [number]: { number } }, -- by goal: for every cell the next one on the shortest way. Filled when asked for
}

export type Kind =
	"Carry"
	| "Dig"
	| "Work"
	| "Shop"
	| "Serve"
	| "Child"
	| "Herd"
	| "Visit"
	| "Drill"
	| "Guard"
	| "Depart"
	| "Return"
-- One leg of what somebody is up to. Without From it starts wherever they are.
export type Errand = {
	Kind: Kind,
	Grid: GridId,
	From: Spot?,
	To: Spot,
	Good: string?,
	Rank: Rank,
	Weight: number,
	Next: Errand?, -- in the next district
}
export type Bag = { List: { Errand }, Weight: number }
export type Plan = { [GridId]: { [string]: Bag } }
-- Where to go next, and over how many districts still
type Hop = { Next: GridId, Left: number }
type Links = { [string]: number }

export type Town = {
	Graphs: { [GridId]: Graph },
	Signs: { [GridId]: number },
	Plan: Plan,
	Drills: { [GridId]: { Errand } }, -- soldiers and guards: every place is taken once
	Version: number, -- goes up when a graph changes
	Onward: { [string]: { [string]: Hop } }, -- by goal, worked out when asked for
	OnwardAt: number, -- the Version it is for
}

-- A Random, or what stands in for it in tests
export type Dice = {
	NextNumber: (self: any, low: number?, high: number?) -> number,
	NextInteger: (self: any, low: number, high: number) -> number,
}

export type Walker = {
	Graph: Graph,
	Mode: "Go" | "Enter" | "Stay" | "Leave" | "Drop" | "Escape",
	Cell: number, -- where they are, or were last
	Next: number, -- where they are going right now; the same as Cell while standing
	Before: number, -- where they came from: decks round their corners
	After: number, -- and where they will turn to
	Share: number, -- of the way from Cell to Next
	Kind: Step,
	Taste: number, -- 0..1, always the same for one person
	X: number,
	Y: number,
	Z: number,
	Climbing: boolean,
	To: Spot, -- where they are off to
	At: Spot, -- the place they stand at, enter or leave
	Hurry: number, -- times the walking speed
	BaseX: number, -- where they left the way for that place
	BaseY: number,
	BaseZ: number,
	Off: number, -- 0 on the way .. 1 at the place .. 2 down its hole
	Until: number,
	Speed: number, -- of a fall
	CheerUntil: number,
	CheerX: number,
	CheerZ: number,
	Distance: number, -- from the last change
	Own: Spot, -- a place made up on the way, reused
}

local Walks = {}

local PEOPLE = CityPeopleConfig
local LEDGE = PEOPLE.Ledge -- between two cells of a deck: higher is the edge of a terrace, lower a slope of a hill
local CELL = GridConfig.Cell
local HEIGHT = PEOPLE.Height
local HALF_PI = math.pi / 2

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function toward(from: number, to: number, most: number): number
	return if math.abs(to - from) <= most then to else from + math.sign(to - from) * most
end

-- The way somebody looks who moves by x, z
local function yawOf(x: number, z: number): number
	return math.atan2(-x, -z)
end

-- 1. Graphs -------------------------------------------------------------------------------------------------------

local ROCK, FLOOR, ROAD, WATER = string.byte("0"), string.byte("2"), string.byte("r"), string.byte("w")
local FREE = string.byte(".")
local COST: { [Step]: number } = { Walk = 2, Hop = 3, Jump = 3, Climb = 3, Shelf = 20 }

local function columnRow(graph: Graph, cell: number): (number, number)
	return (cell - 1) % graph.Columns + 1, (cell - 1) // graph.Columns + 1
end

function Walks.Kind(graph: Graph, from: number, to: number): Step
	if not graph.Cave then
		-- A slope is walked, the brink of a terrace climbed by a ladder
		return if math.abs(graph.Y[from] - graph.Y[to]) <= LEDGE then "Walk" else "Shelf"
	end
	local columns = graph.Columns
	local across = (to - 1) % columns - (from - 1) % columns
	if across == 0 then
		return "Climb"
	elseif math.abs(across) == 2 then
		return "Jump"
	end
	return if (to - 1) // columns == (from - 1) // columns then "Walk" else "Hop"
end

-- What a step counts when they choose their way, in halves of a cell: whole numbers
local function costOf(graph: Graph, from: number, to: number): number
	local cost = COST[Walks.Kind(graph, from, to)]
	return if graph.Slope
		then cost + math.round(PEOPLE.SlopeCost * math.abs(graph.Y[from] - graph.Y[to]) / CELL)
		else cost
end

-- How long a way is as if it were level: uphill it takes longer
local function effort(flat: number, climb: number): number
	return math.sqrt(flat * flat + climb * climb) + PEOPLE.Uphill * math.max(0, climb)
end

-- The height for feet at a place on a mountain, `lift` over its ground
local function groundAt(graph: Graph, x: number, z: number, lift: number): number
	return Grid.Ground(graph.Id, x, z) + lift
end

local function link(links: { { number }? }, a: number, b: number)
	local from, to = links[a] :: { number }, links[b] :: { number }
	if table.find(from, b) == nil then
		table.insert(from, b)
		table.insert(to, a)
	end
end

local function spot(act: Act, cell: number, x: number, y: number, z: number, yaw: number, id: number?): Spot
	return { Act = act, Cell = cell, X = x, Y = y, Z = z, Yaw = yaw, Deep = 0, Id = id or 0, Side = 0, Busy = false }
end

local function standing(building: Building): boolean
	return building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end
Walks.Standing = standing

type Climb = { Foot: number, Side: number, Rise: number, Rank: number }

-- Joined cells, by the smallest one
local function joiner(): (a: number, b: number) -> boolean
	local parent: { [number]: number } = {}
	local function find(cell: number): number
		while parent[cell] do
			cell = parent[cell]
		end
		return cell
	end
	return function(a: number, b: number): boolean
		a, b = find(a), find(b)
		if a == b then
			return false
		end
		parent[math.max(a, b)] = math.min(a, b)
		return true
	end
end

-- Shafts, hops and ladders, as in client/Town/CavePaths. A floor ends a shaft; where there is no other way they climb through
-- a hatch in it.
local function linkCave(graph: Graph, open: { boolean }, crowded: { number })
	local columns, rows = graph.Columns, graph.Rows
	local count = columns * rows
	local foot, ceiling, links, ground = graph.Foot, graph.Ceiling, graph.Links, graph.Ground
	for cell = 1, count do
		if open[cell] then
			local below = cell - columns
			if below >= 1 and foot[below] > 0 and string.byte(graph.Cells, cell) ~= FLOOR then
				foot[cell] = foot[below]
			else
				foot[cell] = cell
				links[cell] = {}
				table.insert(ground, cell)
			end
		end
	end
	for cell = count, 1, -1 do
		if foot[cell] > 0 then
			local above = cell + columns
			ceiling[cell] = if above <= count and foot[above] == foot[cell]
				then ceiling[above]
				else (cell - 1) // columns + 1
		end
	end

	local join = joiner()
	local climbs: { Climb } = {}
	for _, cell in ground do
		local column, row = columnRow(graph, cell)
		local under = if row > 1 then foot[cell - columns] else 0
		if under > 0 then
			local rise = row - ((under - 1) // columns + 1)
			local noise = crowded[under] + crowded[cell]
			table.insert(climbs, {
				Foot = under,
				Side = 0,
				Rise = rise,
				Rank = ((rise + 2 + noise * PEOPLE.LadderNoise) * count + under) * 2,
			})
		end
		for side = -1, 1, 2 do
			if column + side < 1 or column + side > columns then
				continue
			end
			local beside = cell + side
			if foot[beside] == 0 then
				table.insert(graph.Fronts, { Cell = cell, Side = side })
				continue
			end
			-- This foot is the higher one, or both are level: each pair of shafts is seen once per shared stretch
			local other = foot[beside]
			local rise = row - ((other - 1) // columns + 1)
			if rise == 0 then
				if side == 1 then
					link(links, cell, other)
					join(cell, other)
				end
			elseif rise == 1 then
				link(links, cell, other)
				join(cell, other)
			else
				local noise = 0
				for r = 0, rise do
					noise = math.max(noise, crowded[other + r * columns])
				end
				table.insert(climbs, {
					Foot = other,
					Side = -side, -- of the ladder on which the ledge is
					Rise = rise,
					Rank = ((rise + noise * PEOPLE.LadderNoise) * count + other) * 2 + (if side == 1 then 1 else 0),
				})
				-- Over the mouth of a shaft one cell wide they jump
				local far = beside + side
				if side == 1 and column + 2 <= columns and foot[far] == far then
					link(links, cell, far)
					join(cell, far)
				end
			end
		end
	end

	table.sort(climbs, function(a: Climb, b: Climb): boolean
		return a.Rank < b.Rank
	end)
	local rises: { [number]: number } = {}
	for _, climb in climbs do
		if join(climb.Foot, climb.Foot + climb.Rise * columns + climb.Side) then
			rises[climb.Foot] = math.max(rises[climb.Foot] or 0, climb.Rise)
		end
	end
	for _, cell in ground do
		local rise = rises[cell]
		if rise == nil then
			continue
		end
		table.insert(graph.Ladders, {
			Key = cell * 100 + rise,
			Rope = rise >= PEOPLE.RopeFrom,
			X = graph.X[cell],
			Y = graph.Y[cell],
			Z = graph.Z[cell] + graph.Out * PEOPLE.LadderOut,
			Height = rise * CELL,
			Yaw = if graph.Out < 0 then 0 else math.pi,
		})
		local column = (cell - 1) % columns + 1
		for r = 1, rise do
			local rung = cell + r * columns
			links[rung] = links[rung] or {}
			link(links, rung - columns, rung)
			-- Off onto any ledge it passes
			for side = -1, 1, 2 do
				if column + side >= 1 and column + side <= columns and foot[rung + side] == rung + side then
					link(links, rung, rung + side)
				end
			end
		end
	end
end

local function linkDeck(graph: Graph, open: { boolean })
	local columns, rows = graph.Columns, graph.Rows
	local count = columns * rows
	for cell = 1, count do
		if open[cell] then
			graph.Foot[cell] = cell
			graph.Links[cell] = {}
			table.insert(graph.Ground, cell)
		end
	end
	for _, cell in graph.Ground do
		if cell % columns ~= 0 and open[cell + 1] then
			link(graph.Links, cell, cell + 1)
		end
		local behind = cell + columns
		if behind > count or not open[behind] then
			continue
		end
		link(graph.Links, cell, behind) -- over the edge of a terrace the land puts a ladder on every road
	end
end

local function findParts(graph: Graph)
	local parts = 0
	local queue: { number } = {}
	for _, start in graph.Ground do
		if graph.Part[start] > 0 then
			continue
		end
		parts += 1
		table.clear(queue)
		queue[1] = start
		graph.Part[start] = parts
		local at = 1
		while queue[at] do
			for _, near in graph.Links[queue[at]] :: { number } do
				if graph.Part[near] == 0 then
					graph.Part[near] = parts
					table.insert(queue, near)
				end
			end
			at += 1
		end
	end
end

-- Where a building meets the ways, and what people do there
local function placeBuilding(graph: Graph, building: Building)
	local config = CityConfig[building.Kind]
	local id, kind = building.Id, building.Kind
	local plot = building.Plot
	local px, py, pz = graph.X[plot], graph.Y[plot], graph.Z[plot]
	local beneath: { [number]: boolean } = {}
	if not graph.Cave then
		-- Where it stands: on a mountain as high as its highest cell
		py += Grid.Stand(graph.Id, kind, plot, building.Turn).Y - Grid.Place(graph.Id, plot).Y
		for _, taken in Grid.Footprint(graph.Id, kind, plot, building.Turn) do
			beneath[taken] = true
		end
	end
	local facing = if graph.Cave then Vector3.new(0, 0, graph.Out) else Grid.Facing(graph.Id, building.Turn)
	local fx, fz = facing.X, facing.Z
	-- Along the front
	local rx, rz = -fz, fx
	local half = config.Fit.W / 2
	local deep = if graph.Cave then math.min(config.Fit.D, 3) / 2 else config.Fit.D / 2
	local out = yawOf(fx, fz)
	local use = PEOPLE.Uses[kind]

	local cell = 0
	if graph.Cave then
		if config.Hangs then
			-- They come and look at it from the ground under it
			local column, row = columnRow(graph, plot)
			local lowest = math.max(1, row - config.Fit.H + 1)
			local ground = graph.Foot[(lowest - 1) * graph.Columns + column]
			local under = if ground > 0 then lowest - 1 - (ground - 1) // graph.Columns else math.huge
			if under > (if use and use.Act == "Swing" then 1 else PEOPLE.HangRows) then
				return
			end
			cell = ground
			py = if use and use.Act == "Swing" then graph.Y[(lowest - 1) * graph.Columns + column] else graph.Y[ground]
		else
			cell = graph.Foot[plot]
			if cell ~= plot then
				return
			end
		end
	else
		-- The road before the front, as near to its middle as possible; without one there, any road that touches it
		local best = math.huge
		local middle, line = columnRow(graph, plot)
		local reach = (math.max(config.Fit.W, config.Fit.D) + 1) // 2
		for row = math.max(1, line - reach), math.min(graph.Rows, line + reach) do
			for column = math.max(1, middle - reach), math.min(graph.Columns, middle + reach) do
				local ground = (row - 1) * graph.Columns + column
				-- Not from another terrace of the Back. On a mountain the door may lie over the road or under it, but the
				-- less the better
				local higher = math.abs(graph.Y[ground] - py)
				if graph.Foot[ground] == 0 or (higher > LEDGE and not graph.Slope) then
					continue
				end
				local ahead = (column - middle) * fx + (row - line) * fz
				local across = math.abs((column - middle) * rx + (row - line) * rz)
				local far = math.max(math.abs(ahead) - deep, across - half)
				local before = ahead > deep and across < half
				if far < 0.6 then
					local score = across
						+ (if before or (kind == "Gatehouse" and far <= 0) then 0 else 10)
						+ (if graph.Slope then PEOPLE.DoorClimb * higher / CELL else 0)
					if score < best then
						best, cell = score, ground
					end
				end
			end
		end
	end
	if cell == 0 or graph.Links[cell] == nil then
		return
	end

	local turned = building.Turn % 2 == 1
	local house: House = {
		X = px,
		Z = pz,
		Wide = (if turned then config.Fit.D else config.Fit.W) * CELL / 2,
		Deep = (if turned then config.Fit.W else config.Fit.D) * CELL / 2,
	}
	-- In a cavern there may be rock or water beside a door: whether they can go straight there from the way
	local function clear(x: number, z: number): boolean
		for step = 1, 6 do
			local place = Vector3.new(
				graph.X[cell] + (x - graph.X[cell]) * step / 6,
				0,
				graph.Z[cell] + (z - graph.Z[cell]) * step / 6
			)
			local there = Grid.CellAt(graph.Id, place)
			if there == nil or (graph.Foot[there] == 0 and graph.Owner[there] ~= id) then
				return false
			end
		end
		return true
	end
	local function at(act: Act, along: number, ahead: number, up: number, yaw: number): Spot
		-- In cells from the middle of the plot
		local x, z = px + (rx * along + fx * ahead) * CELL, pz + (rz * along + fz * ahead) * CELL
		local y = py
		if graph.Slope then
			-- Outside the building they stand on the slope, inside on its level floor
			local inside = math.abs(x - house.X) < house.Wide and math.abs(z - house.Z) < house.Deep
			local place =
				spot(act, cell, x, (if inside then py else groundAt(graph, x, z, LandStyle.RoadTop)), z, yaw, id)
			place.Y += up * CELL
			place.House = if inside then house else nil
			return place
		elseif not graph.Cave then
			-- Outside the building they stand on the ground of the cell they are in, not at the building's height:
			-- on a hill those differ
			local column = math.clamp(math.floor((x - graph.X[1]) / CELL + 0.5) + 1, 1, graph.Columns)
			local row = math.clamp(math.floor((z - graph.Z[1]) / CELL + 0.5) + 1, 1, graph.Rows)
			local ground = (row - 1) * graph.Columns + column
			if not beneath[ground] and math.abs(graph.Z[ground] - z) <= CELL and graph.Foot[ground] ~= 0 then
				y = graph.Y[ground]
			elseif not beneath[ground] then
				y = graph.Y[cell]
			end
		end
		if graph.Cavern and not clear(x, z) then
			-- On the way itself, a little to that side
			local aside = math.clamp(along, -1, 1) * 0.25 * CELL
			return spot(act, cell, graph.X[cell] + rx * aside, graph.Y[cell], graph.Z[cell] + rz * aside, yaw, id)
		end
		return spot(act, cell, x, y + up * CELL, z, yaw, id)
	end
	if config.Decor or use then
		if use then
			local wide = if use.Act == "Swing" or use.Act == "Sleep" then 1 else math.max(1, config.Fit.W)
			-- From a road behind or beside it they look at it from there
			local toX, toZ = graph.X[cell] - px, graph.Z[cell] - pz
			local before = graph.Cave or toX * fx + toZ * fz > 0
			for i = 1, wide do
				local along = i - (wide + 1) / 2
				local place: Spot
				if before then
					local yaw = if use.Act == "Swing" or kind == "Bench" then out else out + math.pi
					place = at(use.Act, along, use.Out, use.Up or 0, yaw)
				else
					place = at(use.Act, 0, 0, use.Up or 0, yawOf(-toX, -toZ))
					place.X, place.Z = graph.X[cell] - toX * 0.3, graph.Z[cell] - toZ * 0.3
					if not graph.Cave then
						-- On the road they look from
						local road = if graph.Slope
							then groundAt(graph, place.X, place.Z, graph.Lift[cell])
							else graph.Y[cell]
						place.Y = road + (use.Up or 0) * CELL
						place.House = nil
					end
				end
				table.insert(graph.Uses, place)
			end
		end
		if config.Decor then
			return
		end
	end
	-- Without a road before the door they go in on the side where the road is
	local doorAlong = 0
	if not graph.Cave and kind ~= "Gatehouse" then
		local toX, toZ = (graph.X[cell] - px) / CELL, (graph.Z[cell] - pz) / CELL
		local ahead, aside = toX * fx + toZ * fz, toX * rx + toZ * rz
		if not (ahead > deep and math.abs(aside) < half) then
			if math.abs(aside) > half then
				local way = math.sign(aside)
				fx, fz = rx * way, rz * way
				half, deep = deep, half
			else
				fx, fz = -fx, -fz
			end
			rx, rz = -fz, fx
			out = yawOf(fx, fz)
			doorAlong = math.clamp(toX * rx + toZ * rz, 0.5 - half, half - 0.5)
		end
	end
	if kind == "Gatehouse" or kind == "Watchtower" or kind == "Keep" then
		local guards = {}
		local places = if kind == "Watchtower" then { 0.35 } else { -0.85, 0.85 }
		for i = 1, math.min(PEOPLE.GuardMost, #places) do
			table.insert(guards, at("Guard", places[i], deep + 0.22, 0, out))
		end
		graph.Guards[id] = guards
	end
	if kind == "Gatehouse" then
		return
	end
	graph.Doors[id] = at("Door", doorAlong, deep - 0.45, 0, out + math.pi)
	if kind == "Barracks" then
		-- Two ranks before the front, the second one between the heads of the first
		local rows = {}
		for i = 1, PEOPLE.DrillMost do
			local second = i > PEOPLE.DrillMost / 2
			local along = (i - 1) % (PEOPLE.DrillMost / 2) - (PEOPLE.DrillMost / 2 - 1) / 2
			table.insert(
				rows,
				at(
					"Drill",
					(along + (if second then 0.3 else -0.2)) * 1.25,
					deep + (if second then 0.18 else 0.62),
					0,
					out
				)
			)
		end
		graph.Guards[id] = rows
	end
	if config.Workers > 0 and config.Makes then
		local labour = PEOPLE.Labours[kind] or PEOPLE.Labour
		local works = {}
		for i = 1, math.min(config.Workers, PEOPLE.WorkersSeen) do
			-- Beside the door, left and right in turn
			local side = if i % 2 == 1 then 1 else -1
			local along = side * (half - 0.5 - (i - 1) // 2 * 0.9)
			if labour.Field then
				table.insert(works, at(labour.Act, along * 0.75, 0.2 + (i % 3) * 0.55, 0, out + math.pi + side * 0.6))
			else
				table.insert(works, at(labour.Act, along, deep + 0.2, 0, out + math.pi - side * 0.5))
			end
		end
		graph.Works[id] = works
	end
end

-- Water on both sides of a road, which may be four wide: people walk on a bridge
local function onBridge(cells: string, columns: number, rows: number, cell: number): boolean
	local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
	local function wet(dx: number, dz: number): boolean
		for far = 1, 4 do
			local c, r = column + dx * far, row + dz * far
			if c < 1 or c > columns or r < 1 or r > rows then
				return false
			end
			local ground = string.byte(cells, (r - 1) * columns + c)
			if ground ~= ROAD then
				return ground == WATER
			end
		end
		return false
	end
	return (wet(-1, 0) and wet(1, 0)) or (wet(0, -1) and wet(0, 1))
end

local function findHeart(graph: Graph)
	local count = graph.Columns * graph.Rows
	local x, y, z, hearts = 0, 0, 0, 0
	for cell = 1, count do
		if Grid.IsHeart(graph.Id, cell) then
			x, y, z, hearts = x + graph.X[cell], y + graph.Y[cell], z + graph.Z[cell], hearts + 1
		end
	end
	if hearts == 0 then
		return
	end
	x, y, z = x / hearts, y / hearts, z / hearts
	graph.HeartX, graph.HeartZ = x, z
	local far: { [number]: number } = {}
	for _, cell in graph.Ground do
		if graph.Cavern and Grid.IsHeart(graph.Id, cell) then
			continue -- they stand round the hollow, not under the stone
		end
		local distance = if graph.Cavern
			then math.sqrt((graph.X[cell] - x) ^ 2 + (graph.Z[cell] - z) ^ 2) / CELL
			else (math.abs(graph.X[cell] - x) + math.abs(graph.Y[cell] - y) * 1.5) / CELL
		far[cell] = distance + cell / 1000
		if distance <= 11 then
			table.insert(graph.Heart, cell)
		end
	end
	table.sort(graph.Heart, function(a: number, b: number): boolean
		return far[a] < far[b]
	end)
	-- Only what hangs together with the nearest
	local first = graph.Heart[1]
	for i = #graph.Heart, 2, -1 do
		if graph.Part[graph.Heart[i]] ~= graph.Part[first] then
			table.remove(graph.Heart, i)
		end
	end
end

function Walks.Build(id: GridId, cells: string, buildings: { Building }, links: Links?): Graph
	local config = GridConfig.Grids[id]
	local columns, rows = config.Columns, config.Rows
	local count = columns * rows
	local cave = config.Kind == "Cave"
	local storey = config.Kind == "Storey"
	local cavern = config.Kind == "Cavern" or storey
	local x, y, z = table.create(count, 0), table.create(count, 0), table.create(count, 0)
	local lift = table.create(count, 0)
	for cell = 1, count do
		local place = Grid.Place(id, cell)
		x[cell], y[cell], z[cell] = place.X, place.Y, place.Z
		if not cave and (not cavern or string.byte(cells, cell) == ROAD) then
			lift[cell] = if string.byte(cells, cell) == ROAD and onBridge(cells, columns, rows, cell)
				then LandStyle.BridgeTop
				elseif cavern then CavernStyle.RoadTop * CELL
				else LandStyle.RoadTop
			y[cell] += lift[cell]
		end
	end
	local free = table.create(count, true)
	local crowded = table.create(count, 0)
	local covered = table.create(count, false)
	local owner: { [number]: number } = {}
	for _, building in buildings do
		if building.Grid ~= id or CityConfig[building.Kind] == nil then
			continue
		end
		local middle = columnRow({ Columns = columns } :: any, building.Plot)
		for _, cell in Grid.Footprint(id, building.Kind, building.Plot, building.Turn) do
			free[cell] = false
			if cavern then
				owner[cell] = building.Id
			end
			crowded[cell] = if (cell - 1) % columns + 1 == middle then 2 else 1
			covered[cell] = building.Kind ~= "Gatehouse"
		end
	end
	local open = table.create(count, false)
	for cell = 1, count do
		local ground = string.byte(cells, cell)
		open[cell] = if cave
			then ground ~= ROCK
			else (ground == ROAD or (cavern and ground == FREE)) and not covered[cell] and not (storey and Grid.IsWell(
				id,
				cell
			))
	end
	for _, way in GridConfig.Ways do
		if way.Stairs and way.A == id then
			continue -- ground like any other, whether there are stairs yet or not
		elseif way.A == id then
			open[(way.RowA - 1) * columns + way.ColumnA] = true
		elseif way.B == id then
			open[(way.RowB - 1) * columns + way.ColumnB] = true
		end
	end

	local rough: { number }? = nil
	if cavern then
		local solid = if storey then string.byte("x") else ROCK -- beside the edge of a floor they walk no more gladly
		local list = table.create(count, 0)
		for cell = 1, count do
			local column = (cell - 1) % columns + 1
			local beside = (column > 1 and string.byte(cells, cell - 1) == solid)
				or (column < columns and string.byte(cells, cell + 1) == solid)
				or (cell > columns and string.byte(cells, cell - columns) == solid)
				or (cell + columns <= count and string.byte(cells, cell + columns) == solid)
			list[cell] = (if string.byte(cells, cell) == ROAD then 0 else PEOPLE.OffRoad)
				+ (if beside then PEOPLE.BesideRock else 0)
		end
		rough = list
	end

	local graph: Graph = {
		Id = id,
		Cave = cave,
		Cavern = cavern,
		Rough = rough,
		Owner = owner,
		HeartX = 0,
		HeartZ = 0,
		Columns = columns,
		Rows = rows,
		Cells = cells,
		Out = if config.Faces == "Back" then 1 else -1,
		X = x,
		Y = y,
		Z = z,
		Slope = not cave and GridConfig.Mountains[id] ~= nil,
		Lift = lift,
		Foot = table.create(count, 0),
		Ceiling = table.create(count, 0),
		Links = table.create(count, nil :: any),
		Part = table.create(count, 0),
		Free = free,
		Ground = {},
		Fronts = {},
		Heart = {},
		Doors = {},
		Works = {},
		Guards = {},
		Uses = {},
		Ways = {},
		Ladders = {},
		Fields = {},
	}
	if cave then
		linkCave(graph, open, crowded)
	else
		linkDeck(graph, open)
	end
	findParts(graph)
	findHeart(graph)
	for _, building in buildings do
		if building.Grid == id and CityConfig[building.Kind] and standing(building) then
			placeBuilding(graph, building)
		end
	end
	for _, way in GridConfig.Ways do
		local here = way.A == id
		if not here and way.B ~= id then
			continue
		end
		local column, row = if here then way.ColumnA else way.ColumnB, if here then way.RowA else way.RowB
		local cell = graph.Foot[(row - 1) * columns + column]
		if way.Stairs and cell == 0 then
			continue -- rock, where nobody has dug the place for the stairs yet
		end
		local place: Spot
		if cave then
			-- To the back of the cave, where the tunnel starts
			place = spot("Way", cell, x[cell], y[cell], z[cell] - graph.Out * LandStyle.Rock.Wall, 0)
			place.Yaw = if graph.Out < 0 then math.pi else 0
		elseif way.Stairs then
			-- Onto the first step, or down from the landing: on the stairs themselves nobody is seen
			local side = if StoreyConfig.Storeys[way.B].Stairs.Landing.Left > way.ColumnB then 1 else -1
			place = spot("Way", cell, x[cell] + side * CELL * PEOPLE.StairOut, y[cell], z[cell], 0)
			if not here then
				place.Deep = PEOPLE.WayDeep
			end
		elseif cavern then
			-- Out through the rock
			local across, along = Inside.WayOut(id, cell)
			local out = CELL * PEOPLE.MouthOut
			place = spot("Way", cell, x[cell] + across * out, y[cell], z[cell] + along * out, 0)
		elseif row == 1 then
			-- Into the body behind the deck
			place = spot("Way", cell, x[cell], y[cell], z[cell] - CELL * 1.1, 0)
		else
			-- Down some steps
			place = spot("Way", cell, x[cell], y[cell], z[cell], 0)
			place.Deep = PEOPLE.WayDeep
		end
		graph.Ways[if here then way.B else way.A] = place
	end
	for link in links or {} do
		local a, b = Grid.LinkEnds(link)
		local here, there = if a.Grid == id then a else b, if a.Grid == id then b else a
		if here.Grid == id and open[here.Cell] then
			local cell = here.Cell
			local place = spot("Link", cell, x[cell], y[cell], z[cell], 0)
			place.Link = link
			graph.Ways[there.Grid] = place
		end
	end
	return graph
end

-- The next cell on the shortest way from one cell to another; 0 if there is none or it is there already.
function Walks.Toward(graph: Graph, from: number, goal: number): number
	if from == goal or graph.Links[goal] == nil or graph.Links[from] == nil then
		return 0
	end
	local field = graph.Fields[goal]
	local rough = graph.Rough
	if field == nil then
		-- From the goal outwards, as cheap ways first as their few different costs allow
		field = table.create(#graph.Foot, 0)
		graph.Fields[goal] = field
		local cost: { [number]: number } = { [goal] = 0 }
		local rings: { [number]: { number } } = { [0] = { goal } }
		local ring, last = 0, 0
		while ring <= last do
			local list = rings[ring]
			if list then
				for _, cell in list do
					if cost[cell] ~= ring then
						continue -- found on a shorter way since
					end
					for _, near in graph.Links[cell] :: { number } do
						local total = ring + costOf(graph, cell, near) + (if rough then rough[near] else 0)
						local known = cost[near]
						if known == nil or total < known then
							cost[near] = total
							field[near] = cell
							local later = rings[total]
							if later then
								table.insert(later, near)
							else
								rings[total] = { near }
								last = math.max(last, total)
							end
						end
					end
				end
			end
			ring += 1
		end
	end
	return field[from]
end

-- Whether a way is all road without ladders and too steep slopes, and how many cells long it is: a cart can take it.
function Walks.Level(graph: Graph, from: number, goal: number): (boolean, number)
	local cell, steps = from, 0
	while cell ~= goal and steps < 200 do
		local next = Walks.Toward(graph, cell, goal)
		if
			next == 0
			or Walks.Kind(graph, cell, next) ~= "Walk"
			or (graph.Slope and math.abs(graph.Y[cell] - graph.Y[next]) > PEOPLE.CartSteep)
		then
			return false, steps
		end
		cell = next
		steps += 1
	end
	return true, steps
end

-- The cell at a place; places outside count as the nearest one.
local function cellAt(graph: Graph, x: number, y: number): number
	local columns = graph.Columns
	local column = math.clamp(math.floor((x - graph.X[1]) / CELL + 0.5) + 1, 1, columns)
	local row = math.clamp(math.floor((y - graph.Y[1]) / CELL) + 1, 1, graph.Rows)
	return (row - 1) * columns + column
end
Walks.CellAt = cellAt

-- 2. The plan -----------------------------------------------------------------------------------------------------

local function signOf(cells: string, buildings: { Building }, id: GridId, links: Links?): number
	local sign = #cells
	for link in links or {} do
		local config = LinkConfig.Links[link]
		if config.A == id or config.B == id then
			sign += 7919 * config.Order ^ 2 -- the same in any order
		end
	end
	-- Cheap and good enough: two maps of one length differ somewhere, and the string itself is compared as well
	for _, building in buildings do
		if building.Grid == id then
			sign = (
				sign * 31
				+ building.Id * 1009
				+ building.Plot * 7
				+ building.Turn * 3
				+ (if standing(building) then 1 else 0)
			) % 2 ^ 40
		end
	end
	return sign
end

function Walks.Town(): Town
	return { Graphs = {}, Signs = {}, Plan = {}, Drills = {}, Version = 0, Onward = {}, OnwardAt = 0 }
end

-- Works out the ways of at most `most` districts that have changed; those in `first` before the others. Returns the
-- changed ones with the graphs they had, and whether there is more to do.
function Walks.Update(
	town: Town,
	state: KingdomState,
	most: number,
	first: { [GridId]: number }?
): ({ [GridId]: Graph | false }, boolean)
	local changed: { [GridId]: Graph | false } = {}
	local more = false
	for turn = 1, 2 do
		for id in GridConfig.Grids do
			if changed[id] ~= nil or (turn == 1 and (first == nil or (first[id] or 0) <= 0)) then
				continue
			end
			local land = state.Land[id]
			if land == nil or not state.Open[id] then
				if town.Graphs[id] then
					changed[id] = town.Graphs[id]
					town.Graphs[id] = nil
					town.Version += 1
				end
				continue
			end
			local before = town.Graphs[id]
			local sign = signOf(land.Cells, state.Buildings, id, state.Links)
			if before and before.Cells == land.Cells and town.Signs[id] == sign then
				continue
			elseif most <= 0 then
				more = true
				break
			end
			most -= 1
			town.Graphs[id] = Walks.Build(id, land.Cells, state.Buildings, state.Links)
			town.Signs[id] = sign
			town.Version += 1
			changed[id] = before or false
		end
	end
	return changed, more
end

local function keyOf(id: GridId, part: number): string
	return `{id} {part}`
end

-- From every part of every district the district to go to next on the way to one of them, and how many are left to cross.
-- Tunnels, bridges and stairs join what they lead to, not whole districts.
local function towards(town: Town, id: GridId, part: number): { [string]: Hop }
	if town.OnwardAt ~= town.Version then
		town.Onward, town.OnwardAt = {}, town.Version
	end
	local goal = keyOf(id, part)
	local known = town.Onward[goal]
	if known then
		return known
	end
	local hops: { [string]: Hop } = { [goal] = { Next = id, Left = 0 } }
	town.Onward[goal] = hops
	if part == 0 then
		return hops
	end
	local queue: { { Grid: GridId, Part: number, Left: number } } = { { Grid = id, Part = part, Left = 0 } }
	local at = 1
	while queue[at] do
		local here = queue[at]
		at += 1
		local graph = town.Graphs[here.Grid]
		for other, place in graph.Ways do
			local there = town.Graphs[other]
			local back = if there then there.Ways[here.Grid] else nil
			if back == nil or graph.Part[place.Cell] ~= here.Part then
				continue
			end
			local joined = there.Part[back.Cell]
			local key = keyOf(other, joined)
			if joined > 0 and hops[key] == nil then
				hops[key] = { Next = here.Grid, Left = here.Left + 1 }
				table.insert(queue, { Grid = other, Part = joined, Left = here.Left + 1 })
			end
		end
	end
	return hops
end

-- Legs from one place to another, over all districts between; nil if there is no way.
local function route(
	town: Town,
	kind: Kind,
	rank: Rank,
	weight: number,
	fromGrid: GridId,
	from: Spot,
	toGrid: GridId,
	to: Spot,
	good: string?
): Errand?
	local first: Errand? = nil
	local last: Errand? = nil
	local id, start = fromGrid, from
	local aim = town.Graphs[toGrid]
	if aim == nil then
		return nil
	end
	local hops = towards(town, toGrid, aim.Part[to.Cell])
	for _ = 1, 12 do
		local graph = town.Graphs[id]
		if graph == nil then
			return nil
		end
		local goal: Spot? = to
		local nextId: GridId? = nil
		local hop = hops[keyOf(id, graph.Part[start.Cell])]
		if hop == nil then
			return nil
		elseif hop.Left > 0 then
			nextId = hop.Next
			goal = graph.Ways[nextId :: GridId]
		end
		if goal == nil or graph.Part[start.Cell] ~= graph.Part[goal.Cell] or graph.Part[goal.Cell] == 0 then
			return nil
		end
		local leg: Errand =
			{ Kind = kind, Grid = id, From = start, To = goal, Good = good, Rank = rank, Weight = weight }
		if last then
			last.Next = leg
		end
		first = first or leg
		last = leg
		if nextId == nil then
			return first
		end
		local other = town.Graphs[nextId]
		if other == nil then
			return nil
		end
		start = other.Ways[id]
		id = nextId
	end
	return nil
end
Walks.Route = route

type Place = { Grid: GridId, Spot: Spot, Building: Building? }

-- The nearest of some places that can be reached
local function nearest(town: Town, from: Place, places: { Place }): Place?
	local best: Place? = nil
	local bestFar = math.huge
	for _, place in places do
		if place.Building and place.Building == from.Building then
			continue
		end
		local graph, own = town.Graphs[place.Grid], town.Graphs[from.Grid]
		local hop = if graph and own
			then towards(town, place.Grid, graph.Part[place.Spot.Cell])[keyOf(from.Grid, own.Part[from.Spot.Cell])]
			else nil
		if hop == nil then
			continue
		end
		local far = hop.Left * 12
		if hop.Left == 0 then
			far += (math.abs(place.Spot.X - from.Spot.X) + math.abs(place.Spot.Y - from.Spot.Y) + math.abs(
				place.Spot.Z - from.Spot.Z
			)) / CELL
		end
		if far < bestFar then
			best, bestFar = place, far
		end
	end
	return best
end

local RANK_OF_LEVEL: { any } = PeopleConfig.Order

local function rankOf(tier: string?): Rank
	return (tier or "Settlers") :: Rank
end

-- A number that changes when there is something else to do, though the ways are the same.
function Walks.Economy(state: KingdomState): number
	local sign = 7
	for _, building in state.Buildings do
		sign = (sign * 31 + building.Id * 5 + building.Level * 3 + math.ceil((building.Work - 0.02) * 2)) % 2 ^ 40
	end
	for _, good in PEOPLE.Needy do
		sign = (sign * 2 + (if (state.Goods[good] or 0) >= 1 then 1 else 0)) % 2 ^ 40
	end
	return sign
end

-- Where people stand to dig the marked cells that touch a hollow: beside the rock, on it, or under it; in a cavern on the
-- floor on any side of it. The first marks first.
function Walks.DigPlaces(graph: Graph, state: KingdomState): { Spot }
	local places: { Spot } = {}
	local marks: { number }? = if state.Marks then state.Marks[graph.Id] else nil
	if marks == nil or not (graph.Cave or graph.Cavern) then
		return places
	end
	local columns, rows = graph.Columns, graph.Rows
	local taken: { [number]: boolean } = {}
	local function offer(rock: number)
		local column, row = columnRow(graph, rock)
		if graph.Foot[rock] > 0 then
			return -- dug by now
		end
		for way = 1, 4 do
			local side = if way == 1 then -1 elseif way == 2 then 1 else 0
			local up = if way == 3 then 1 elseif way == 4 then -1 else 0
			local c, r = column + side, row + up
			local cell = (r - 1) * columns + c
			local ground = if c >= 1 and c <= columns and r >= 1 and r <= rows then graph.Foot[cell] else 0
			-- What is too high they hack at from the ground under it; nobody floats
			if ground == 0 or taken[ground] or (cell - ground) // columns > PEOPLE.DigUp then
				continue
			end
			taken[ground] = true
			if graph.Cavern then
				-- On the floor beside it, with their face to the rock
				local lean = CELL * PEOPLE.DigLean
				local place = spot(
					"Dig",
					ground,
					graph.X[ground] - side * lean,
					graph.Y[ground],
					graph.Z[ground] - up * lean,
					yawOf(-side, -up)
				)
				place.Rock = rock
				table.insert(places, place)
				return
			end
			local x = graph.X[ground] - side * CELL * 0.1
			local yaw = if side < 0 then -HALF_PI elseif side > 0 then HALF_PI else 0
			local place = spot("Dig", ground, x, graph.Y[ground], graph.Z[ground] + graph.Out * PEOPLE.Lane, yaw)
			if side == 0 then
				place.Yaw = if graph.Out < 0 then math.pi else 0 -- with their back to whoever looks
			end
			place.Side, place.Rock = -side, rock
			table.insert(places, place)
			return
		end
	end
	local digging = state.Digging
	if digging and digging.Grid == graph.Id then
		offer(digging.Cell)
	end
	for _, rock in marks do
		if #places >= PEOPLE.DigPlaces then
			break
		end
		offer(rock)
	end
	return places
end

-- What there is to do right now. Every errand with a way into a district is in that district's bag.
function Walks.MakePlan(town: Town, state: KingdomState)
	local plan: Plan = {}
	local drills: { [GridId]: { Errand } } = {}
	for id in town.Graphs do
		plan[id] = {}
		drills[id] = {}
	end
	town.Plan, town.Drills = plan, drills

	local function put(leg: Errand?)
		while leg do
			local bags = plan[leg.Grid]
			local bag = bags[leg.Kind]
			if bag == nil then
				bag = { List = {}, Weight = 0 }
				bags[leg.Kind] = bag
			end
			table.insert(bag.List, leg)
			bag.Weight += leg.Weight
			leg = leg.Next
		end
	end
	local function go(kind: Kind, rank: Rank, weight: number, from: Place, to: Place?, good: string?)
		if to and weight > 0 then
			put(route(town, kind, rank, weight, from.Grid, from.Spot, to.Grid, to.Spot, good))
		end
	end

	local stores: { Place } = {}
	local serving: { [string]: { Place } } = {}
	local users: { [string]: { Place } } = {}
	local makers: { Place } = {}
	local houses: { Place } = {}
	local made: { [string]: boolean } = {}
	for _, building in state.Buildings do
		local graph = town.Graphs[building.Grid]
		local config = CityConfig[building.Kind]
		local door = if graph then graph.Doors[building.Id] else nil
		if config == nil or graph == nil then
			continue
		end
		local guards = graph.Guards[building.Id]
		if guards then
			for _, place in guards do
				local kind: Kind = if place.Act == "Drill" then "Drill" else "Guard"
				local post: Errand =
					{ Kind = kind, Grid = building.Grid, From = door, To = place, Rank = "Settlers", Weight = 1 }
				table.insert(drills[building.Grid], post)
			end
		end
		if door == nil then
			continue
		end
		local place: Place = { Grid = building.Grid, Spot = door, Building = building }
		if building.Kind == "House" then
			table.insert(houses, place)
		elseif building.Kind == "Storehouse" then
			table.insert(stores, place)
		end
		if config.Serves then
			serving[config.Serves] = serving[config.Serves] or {}
			table.insert(serving[config.Serves], place)
		end
		if config.Makes then
			table.insert(makers, place)
			if building.Work > 0.02 then
				made[config.Makes.Good] = true
			end
		end
		if config.Uses and building.Work > 0.02 then
			for good in config.Uses do
				users[good] = users[good] or {}
				table.insert(users[good], place)
			end
		end
	end
	-- The heart's cave is the first storehouse
	for id, graph in town.Graphs do
		local cell = graph.Heart[1]
		if cell then
			local out = graph.Out * PEOPLE.Lane * 0.75
			local place = spot("Heart", cell, graph.X[cell], graph.Y[cell], graph.Z[cell] + out, 0)
			if graph.Cavern then
				place.Z = graph.Z[cell]
				place.Yaw = yawOf(graph.HeartX - place.X, graph.HeartZ - place.Z)
			end
			table.insert(stores, { Grid = id, Spot = place })
		end
	end

	for _, place in makers do
		local building = place.Building :: Building
		local config = CityConfig[building.Kind]
		local rank = rankOf(config.Tier)
		local makes = config.Makes :: any
		local works = town.Graphs[place.Grid].Works[building.Id]
		if building.Work <= 0.02 then
			continue -- nobody works where something is missing
		end
		-- What it makes, to those who need it and to the store
		local much = building.Work * math.sqrt(makes.PerMinute / 4)
		local user = if users[makes.Good] then nearest(town, place, users[makes.Good]) else nil
		go(
			"Carry",
			rank,
			much * (if user then 1 - PEOPLE.UserShare else 1),
			place,
			nearest(town, place, stores),
			makes.Good
		)
		go("Carry", rank, much * PEOPLE.UserShare, place, user, makes.Good)
		-- What it needs and nobody makes here comes from the store
		for good in config.Uses or {} do
			if not made[good] and (state.Goods[good] or 0) >= 1 then
				local store = nearest(town, place, stores)
				if store then
					go("Carry", rank, 0.6 * building.Work, store, place, good)
				end
			end
		end
		for _, work in works or {} do
			local weight = 0.3 + building.Work
			local shift: Errand =
				{ Kind = "Work", Grid = place.Grid, From = place.Spot, To = work, Rank = rank, Weight = weight }
			put(shift)
		end
		if building.Kind == "Sheepfold" then
			local graph = town.Graphs[place.Grid]
			-- Out to pasture: the furthest road of this district
			local best, bestFar = 0, 6 * CELL
			for _, cell in graph.Ground do
				local far = math.abs(graph.X[cell] - place.Spot.X) + math.abs(graph.Z[cell] - place.Spot.Z)
				if graph.Part[cell] == graph.Part[place.Spot.Cell] and far > bestFar and far < 18 * CELL then
					best, bestFar = cell, far
				end
			end
			if best > 0 then
				local meadow = spot("Idle", best, graph.X[best], graph.Y[best], graph.Z[best], 0, building.Id)
				put({ Kind = "Herd", Grid = place.Grid, From = place.Spot, To = meadow, Rank = rank, Weight = 1 })
			end
		end
	end

	-- Goods for the market stalls, and home with a full basket
	local wares: { string } = {}
	for _, good in PEOPLE.Needy do
		if (state.Goods[good] or 0) >= 1 then
			table.insert(wares, good)
		end
	end
	for i, market in serving.Market or {} do
		for j = 1, math.min(2, #wares) do
			local store = nearest(town, market, stores)
			if store then
				go("Carry", "Settlers", 0.5, store, market, wares[(i + j - 2) % #wares + 1])
			end
		end
	end
	for i, house in houses do
		local building = house.Building :: Building
		local rank = RANK_OF_LEVEL[math.clamp(building.Level, 1, 4)]
		local market = if serving.Market then nearest(town, house, serving.Market) else nil
		go("Shop", rank, 1, house, market)
		if market and #wares > 0 then
			go("Shop", rank, 1.4, market, house, wares[i % #wares + 1])
		end
		for _, service in PeopleConfig.Ranks[rank].Services do
			local places = serving[service]
			local place = if service ~= "Market" and places then nearest(town, house, places) else nil
			if place then
				go(if service == "School" then "Child" else "Serve", rank, 1, house, place)
				go(if service == "School" then "Child" else "Serve", rank, 0.7, place, house)
			end
		end
	end

	-- Leisure: small things, the heart, a stroll; from any home, and back into one
	for id, graph in town.Graphs do
		for i, place in graph.Uses do
			local rank = RANK_OF_LEVEL[i % math.clamp(state.Tier or 1, 1, 4) + 1]
			put({ Kind = "Visit", Grid = id, To = place, Rank = rank, Weight = 1 })
		end
		for i = 1, math.min(5, #graph.Heart) do
			local cell = graph.Heart[i]
			local place = spot("Heart", cell, graph.X[cell], graph.Y[cell], graph.Z[cell], 0)
			local deep = if graph.Free[cell] then PEOPLE.DeepIn * (i % 3) / 2 else -PEOPLE.Lane * 0.85
			if graph.Cavern then
				place.Yaw = yawOf(graph.HeartX - place.X, graph.HeartZ - place.Z)
			else
				place.Z -= graph.Out * deep
			end
			put({
				Kind = "Visit",
				Grid = id,
				To = place,
				Rank = "Settlers",
				Weight = math.max(1, #graph.Uses) * PEOPLE.HeartShare / 5 + 0.2,
			})
		end
	end
	for _, house in houses do
		local building = house.Building :: Building
		put({
			Kind = "Visit",
			Grid = house.Grid,
			To = house.Spot,
			Rank = RANK_OF_LEVEL[math.clamp(building.Level, 1, 4)],
			Weight = 0.15,
		})
	end
end

-- One of the errands of a kind in a district, by weight; nil if there is none.
function Walks.Pick(town: Town, id: GridId, kind: string, dice: Dice): Errand?
	local bags = town.Plan[id]
	local bag = if bags then bags[kind] else nil
	if bag == nil then
		return nil
	end
	local at = dice:NextNumber() * bag.Weight
	for _, errand in bag.List do
		at -= errand.Weight
		if at <= 0 then
			return errand
		end
	end
	return bag.List[#bag.List]
end

-- Something to do on the other side of a bridge or stairs: a load for a store or workshop, a shop, a neighbour, or a look
-- around where nothing is built yet. Starts at the link itself; `from` is the district it starts in.
function Walks.Over(town: Town, state: KingdomState, link: string, from: GridId, dice: Dice): Errand?
	local config = LinkConfig.Links[link]
	local to = if config.A == from then config.B else config.A
	local graph, other = town.Graphs[from], town.Graphs[to]
	local start = if graph then graph.Ways[to] else nil
	local back = if other then other.Ways[from] else nil
	if start == nil or back == nil or start.Link ~= link then
		return nil
	end
	local part = other.Part[back.Cell]
	local goal: Spot? = nil
	local kind: Kind, good = "Serve" :: Kind, nil :: string?
	local total = 0
	for _, building in state.Buildings do
		local door = if building.Grid == to then other.Doors[building.Id] else nil
		if door == nil or other.Part[door.Cell] ~= part then
			continue
		end
		local what = CityConfig[building.Kind]
		local store = building.Kind == "Storehouse"
		local weight = if store or what.Serves or what.Makes then PEOPLE.OverServes else 1
		total += weight
		if dice:NextNumber() * total <= weight then
			goal = door
			kind, good = if what.Serves == "Market" then "Shop" else "Serve", nil
			if store or what.Uses then
				for each in what.Uses or state.Goods do
					if (state.Goods[each] or 0) >= 1 and PEOPLE.Loads[each] then
						kind, good = "Carry", each
						break
					end
				end
			end
		end
	end
	if goal == nil then
		local seen = 0
		for _, cell in other.Ground do
			if other.Part[cell] == part and cell ~= back.Cell then
				seen += 1
				if dice:NextNumber() * seen <= 1 then
					goal = spot("Idle", cell, other.X[cell], other.Y[cell], other.Z[cell], 0)
				end
			end
		end
	end
	if goal == nil then
		return nil
	end
	local rank: Rank = "Settlers"
	return {
		Kind = kind,
		Grid = from,
		To = start,
		Good = good,
		Rank = rank,
		Weight = 1,
		Next = { Kind = kind, Grid = to, From = back, To = goal, Good = good, Rank = rank, Weight = 1 },
	}
end

-- The kind of the next errand, by the shares in the config of what there is to do.
function Walks.PickKind(town: Town, id: GridId, visits: number, dice: Dice): string?
	local bags = town.Plan[id]
	if bags == nil then
		return nil
	end
	local total = 0
	for kind, share in PEOPLE.Shares do
		if bags[kind] then
			total += if kind == "Visit" then share * visits else share
		end
	end
	local at = dice:NextNumber() * total
	for kind, share in PEOPLE.Shares do
		if bags[kind] then
			at -= if kind == "Visit" then share * visits else share
			if at <= 0 then
				return kind
			end
		end
	end
	return if bags.Visit then "Visit" else nil
end

-- Where somebody comes from who was not here before: a home, or a tunnel. nil where there is neither.
function Walks.Entry(town: Town, state: KingdomState, id: GridId, part: number, dice: Dice): Spot?
	local graph = town.Graphs[id]
	if graph == nil then
		return nil
	end
	local found: Spot? = nil
	local count = 0
	local function offer(place: Spot, weight: number)
		if graph.Part[place.Cell] == part then
			count += weight
			if dice:NextNumber() * count <= weight then
				found = place
			end
		end
	end
	for _, place in graph.Doors do
		offer(place, 1)
	end
	for other, place in graph.Ways do
		-- Nobody vanishes on a bridge
		if place.Act == "Way" and state.Open[other] and town.Graphs[other] then
			offer(place, 1)
		end
	end
	return found
end

-- Where people climb down from the golem near a building, and up again: over the open front of a cave, or over the edge
-- of a deck from the road nearest to it. Never in a cavern.
function Walks.Exit(graph: Graph, near: Spot): Spot?
	local config = GridConfig.Grids[graph.Id]
	if graph.Cave then
		local cell = near.Cell
		local z = graph.Z[cell] + graph.Out * (PEOPLE.OutBeyond - LandStyle.Rock.Face)
		local place = spot("Rope", cell, graph.X[cell], graph.Y[cell], z, if graph.Out < 0 then math.pi else 0)
		place.Deep = PEOPLE.RopeDeep
		return place
	elseif graph.Cavern then
		return nil -- rock all round
	end
	local columns, rows = graph.Columns, graph.Rows
	local best: Spot? = nil
	local bestFar = math.huge
	for _, cell in graph.Ground do
		if graph.Part[cell] ~= graph.Part[near.Cell] then
			continue
		end
		local column, row = columnRow(graph, cell)
		-- Front, back, left, right: how many free cells lie between the road and the edge
		for side = 1, 4 do
			local dx = if side == 3 then -1 elseif side == 4 then 1 else 0
			local dz = if side == 1 then -1 elseif side == 2 then 1 else 0
			if config.Shelf and dz ~= 1 then
				continue -- the terraces lie against the body
			end
			local c, r, steps = column + dx, row + dz, 0
			local clear = true
			while c >= 1 and c <= columns and r >= 1 and r <= rows do
				local at = (r - 1) * columns + c
				if string.sub(graph.Cells, at, at) == "x" then
					break
				end
				clear = clear and graph.Free[at] and string.sub(graph.Cells, at, at) == "."
				clear = clear and (graph.Slope or math.abs(graph.Y[at] - graph.Y[cell]) < LEDGE)
				c, r, steps = c + dx, r + dz, steps + 1
			end
			local far = steps * 3
				+ (math.abs(graph.X[cell] - near.X) + math.abs(graph.Z[cell] - near.Z)) / CELL
				+ (if dx ~= 0 then 2 else 0)
			if clear and far < bestFar then
				bestFar = far
				local reach = (steps + PEOPLE.RopeOut) * CELL
				local place =
					spot("Rope", cell, graph.X[cell] + dx * reach, graph.Y[cell], graph.Z[cell] + dz * reach, 0)
				place.Yaw = yawOf(-dx, -dz) -- they climb with their face to the rock
				place.Deep = PEOPLE.RopeDeep
				if graph.Slope then
					place.Y = groundAt(graph, place.X, place.Z, LandStyle.RoadTop) -- as high as the rim
				end
				best = place
			end
		end
	end
	return best
end

local STAY = PEOPLE.Stay

-- 3. Walkers ------------------------------------------------------------------------------------------------------

function Walks.New(graph: Graph, cell: number, taste: number): Walker
	local own = spot("Idle", cell, graph.X[cell], graph.Y[cell], graph.Z[cell], 0)
	return {
		Graph = graph,
		Mode = "Go",
		Cell = cell,
		Next = cell,
		Before = cell,
		After = 0,
		Share = 0,
		Kind = "Walk",
		Taste = taste,
		X = own.X,
		Y = own.Y,
		Z = own.Z,
		Climbing = false,
		To = own,
		At = own,
		Hurry = 1,
		BaseX = own.X,
		BaseY = own.Y,
		BaseZ = own.Z,
		Off = 0,
		Until = 0,
		Speed = 0,
		CheerUntil = 0,
		CheerX = 0,
		CheerZ = 0,
		Distance = 0,
		Own = own,
	}
end

local function laneZ(w: Walker, cell: number, heading: number): number
	-- Those who go right pass in front of those who go left
	return w.Graph.Z[cell]
		+ w.Graph.Out * (PEOPLE.Lane + (w.Taste - 0.5) * PEOPLE.LaneSpread + heading * PEOPLE.LaneSpread)
end

local function roadLane(w: Walker): number
	return PEOPLE.RoadLane + (w.Taste - 0.5) * PEOPLE.RoadSpread
end

-- Where the way begins or ends at a cell, for somebody going from there to `next` (0: nowhere yet)
local function setBase(w: Walker, next: number)
	local graph = w.Graph
	local cell = w.Cell
	w.BaseX, w.BaseY, w.BaseZ = graph.X[cell], graph.Y[cell], graph.Z[cell]
	if graph.Cave then
		w.BaseZ = laneZ(w, cell, 0)
	elseif next > 0 then
		local dx, dz = graph.X[next] - w.BaseX, graph.Z[next] - w.BaseZ
		local lane = roadLane(w)
		w.BaseX -= dz * lane
		w.BaseZ += dx * lane
		if graph.Slope then
			w.BaseY = groundAt(graph, w.BaseX, w.BaseZ, graph.Lift[cell])
		end
	end
end

-- How high somebody is on the way from their base to the place they enter or leave, `share` 0..1 of it, at x, z. On a
-- mountain along the ground; only the last bit to a building's level floor is a short straight path from the road up to its
-- edge.
local function aside(w: Walker, share: number, x: number, z: number): number
	local graph, at = w.Graph, w.At
	if not graph.Slope then
		return w.BaseY + (at.Y - w.BaseY) * share
	end
	local ground = Grid.Ground(graph.Id, x, z)
	local house = at.House
	if house == nil then
		-- As far over the ground as the two ends are
		local from = w.BaseY - Grid.Ground(graph.Id, w.BaseX, w.BaseZ)
		local to = at.Y - Grid.Ground(graph.Id, at.X, at.Z)
		return ground + from + (to - from) * share
	end
	-- Where the way comes over the building's edge
	local dx, dz = at.X - w.BaseX, at.Z - w.BaseZ
	local edge = 0
	if math.abs(w.BaseX - house.X) > house.Wide and dx ~= 0 then
		edge = math.max(edge, (house.X - math.sign(dx) * house.Wide - w.BaseX) / dx)
	end
	if math.abs(w.BaseZ - house.Z) > house.Deep and dz ~= 0 then
		edge = math.max(edge, (house.Z - math.sign(dz) * house.Deep - w.BaseZ) / dz)
	end
	local straight = w.BaseY + (at.Y - w.BaseY) * (if share < edge then share / edge else 1)
	-- Uphill of the building the slope may lie higher than its floor
	return math.max(straight, ground + LandStyle.RoadTop)
end

-- Off to a place.
function Walks.Send(w: Walker, to: Spot)
	local graph = w.Graph
	w.To = to
	w.Hurry = 1
	if w.Mode == "Stay" or w.Mode == "Enter" then
		w.Mode = "Leave"
		if w.Off < 1 then
			-- Turned round half way: from here straight back
			local own = w.Own
			own.Act, own.Cell, own.Deep, own.Id, own.Side = "Idle", w.Cell, 0, 0, 0
			own.X, own.Y, own.Z, own.House = w.X, w.Y, w.Z, nil
			if to ~= own then
				w.At, w.Off = own, 1
			end
		end
		setBase(w, Walks.Toward(graph, w.Cell, to.Cell))
		w.Before, w.Next, w.Share, w.Climbing = w.Cell, w.Cell, 0, false
	elseif w.Mode == "Go" and graph.Cave and w.Next ~= w.Cell then
		-- Turn round here rather than at the next cell
		if to.Cell == w.Cell or Walks.Toward(graph, w.Next, to.Cell) == w.Cell then
			w.Cell, w.Next, w.Share = w.Next, w.Cell, 1 - w.Share
		end
	elseif w.Mode == "Go" and w.Next ~= w.Cell then
		w.After = Walks.Toward(graph, w.Next, to.Cell)
	end
end

-- Out of a door or a tunnel, which they have reached out of sight
function Walks.Emerge(w: Walker, graph: Graph, from: Spot, to: Spot)
	w.Graph = graph
	w.Mode = "Leave"
	w.Cell, w.Next, w.Before, w.After, w.Share = from.Cell, from.Cell, from.Cell, 0, 0
	w.At, w.To = from, to
	w.Off = if from.Deep > 0 then 2 else 1
	w.X, w.Y, w.Z = from.X, from.Y - from.Deep, from.Z
	w.Climbing = false
	w.Hurry = 1
	setBase(w, Walks.Toward(graph, from.Cell, to.Cell))
end

-- Right at a place, for people who were there before anybody looked.
function Walks.PutAt(w: Walker, graph: Graph, at: Spot, now: number, dice: Dice)
	w.Graph = graph
	w.Mode, w.Off, w.Climbing, w.Hurry = "Stay", 1, false, 1
	w.Cell, w.Next, w.Before, w.After, w.Share = at.Cell, at.Cell, at.Cell, 0, 0
	w.At, w.To = at, at
	w.X, w.Y, w.Z = at.X, at.Y, at.Z
	setBase(w, 0)
	w.Until = now + dice:NextNumber(0, STAY[at.Act][2])
end

-- Somewhere on the way from one place to another.
function Walks.PutBetween(w: Walker, graph: Graph, from: Spot, to: Spot, dice: Dice)
	w.Graph = graph
	local cell: number, length = from.Cell, 0
	while cell ~= to.Cell and length < 400 do
		cell = Walks.Toward(graph, cell, to.Cell)
		if cell == 0 then
			break
		end
		length += 1
	end
	cell = from.Cell
	local before: number = cell
	for _ = 1, dice:NextInteger(0, math.max(0, length - 1)) do
		before = cell
		cell = Walks.Toward(graph, cell, to.Cell)
	end
	w.Mode, w.Off, w.Climbing, w.Hurry = "Go", 0, false, 1
	w.Cell, w.Next, w.Before, w.After, w.Share = cell, cell, before, 0, 0
	w.At, w.To = to, to
	setBase(w, Walks.Toward(graph, cell, to.Cell))
	w.X, w.Y, w.Z = w.BaseX, w.BaseY, w.BaseZ
end

-- The cells to dance on: around a fountain, before the market, around the heart, or anywhere.
function Walks.PartyCells(state: KingdomState, graph: Graph): { number }
	local cells: { number } = {}
	for _, use in graph.Uses do
		if use.Act == "Party" then
			table.insert(cells, use.Cell)
		end
	end
	if #cells == 0 and #graph.Heart > 0 then
		return graph.Heart
	end
	for _, building in state.Buildings do
		local door = if #cells == 0 and building.Kind == "Market" then graph.Doors[building.Id] else nil
		if door then
			table.insert(cells, door.Cell)
		end
	end
	-- And what lies around those
	for i = 1, math.min(#cells, 24) do
		for _, near in graph.Links[cells[i]] or {} do
			if #cells < 24 and graph.Foot[near] == near and table.find(cells, near) == nil then
				table.insert(cells, near)
			end
		end
	end
	return if #cells > 0 then cells else graph.Ground
end

-- A place of one's own around the middle of a cell, for a stroll
function Walks.Around(w: Walker, cell: number, dice: Dice): Spot
	local graph = w.Graph
	local own = if w.At == w.Own then table.clone(w.Own) else w.Own
	w.Own = own
	local a, b = dice:NextNumber(), dice:NextNumber()
	own.Act, own.Cell, own.Deep, own.Id, own.Side = "Idle", cell, 0, 0, 0
	own.House = nil
	own.X, own.Y = graph.X[cell] + (a - 0.5) * CELL * 0.5, graph.Y[cell]
	if graph.Cave then
		local lane = laneZ(w, cell, 0)
		own.Z = lane - graph.Out * (if graph.Free[cell] then b * (PEOPLE.Lane + PEOPLE.DeepIn) else b * 0.016)
	else
		own.Z = graph.Z[cell] + (b - 0.5) * CELL * 0.5
		if graph.Slope then
			own.Y = groundAt(graph, own.X, own.Z, graph.Lift[cell])
		end
	end
	own.Yaw = (dice:NextNumber() - 0.5) * 1.6 + (if graph.Out < 0 then 0 else math.pi)
	return own
end

-- Any of the ground they can reach
function Walks.Stroll(w: Walker, dice: Dice)
	local graph = w.Graph
	local part = graph.Part[w.Cell]
	local cell = if graph.Part[w.Cell] > 0 then w.Cell else graph.Ground[1]
	for _ = 1, 6 do
		local try = graph.Ground[dice:NextInteger(1, #graph.Ground)]
		if graph.Part[try] == part then
			cell = try
			break
		end
	end
	if cell then
		Walks.Send(w, Walks.Around(w, cell, dice))
	end
end

local function pickAt(w: Walker, front: Front, dice: Dice)
	local graph = w.Graph
	local own = Walks.Around(w, front.Cell, dice)
	own.Act = "Pick"
	own.X = graph.X[front.Cell] + front.Side * CELL * 0.18
	own.Z = laneZ(w, front.Cell, 0)
	own.Side = front.Side
	own.Yaw = if front.Side > 0 then -HALF_PI else HALF_PI
	Walks.Send(w, own)
end

-- Between two terraces the land has a leaning ladder on every road. Where it is stepped on and off (Z), how long the road
-- to it is, how long the climb takes as if it were level, and the whole length
local function shelfWay(graph: Graph, from: number, to: number): (number, number, number, number, number)
	local down = graph.Y[from] > graph.Y[to]
	local up, low = if down then from else to, if down then to else from
	local out = if graph.Z[low] > graph.Z[up] then 1 else -1
	local top = graph.Z[up] + out * LandStyle.LadderOut
	local foot = top + out * LandStyle.LadderLean
	local on, off = if down then top else foot, if down then foot else top
	local flat = math.abs(on - graph.Z[from])
	local climb = math.abs(graph.Y[from] - graph.Y[to]) / PEOPLE.Climb
	return on, off, flat, climb, flat + climb + math.abs(off - graph.Z[to])
end

-- Where the way puts them
local function place(w: Walker, dt: number)
	local graph = w.Graph
	local from, to = w.Cell, w.Next
	local X, Y, Z = graph.X, graph.Y, graph.Z
	if graph.Cave then
		local x, y = X[from], Y[from]
		w.Climbing = false
		local heading = 0
		if to ~= from then
			local toX, toY = X[to], Y[to]
			local t = w.Share
			heading = math.sign(toX - x)
			if w.Kind == "Climb" then
				w.Climbing = true
				y += (toY - y) * t
			elseif w.Kind == "Hop" then
				-- Up first and then across, so that no foot goes through the edge; the same way down
				local up = if toY > y then t else 1 - t
				local low, high = math.min(y, toY), math.max(y, toY)
				x += (toX - x) * t
				y = low + (high - low) * smooth((up - 0.06) / 0.26)
			elseif w.Kind == "Jump" then
				local top = math.min(graph.Ceiling[from], graph.Ceiling[(from + to) // 2], graph.Ceiling[to])
				local spare = (top - (from - 1) // graph.Columns) * CELL - HEIGHT
				x += (toX - x) * t
				y += math.min(PEOPLE.JumpHeight, spare) * 4 * t * (1 - t)
			else
				x += (toX - x) * t
			end
		end
		w.X, w.Y = x, y
		local z = if w.Climbing then Z[from] + graph.Out * PEOPLE.ClimbOut else laneZ(w, from, heading)
		w.Z = toward(w.Z, z, PEOPLE.SideSpeed * dt)
		return
	end

	w.Climbing = false
	if to == from then
		return
	end
	if w.Kind == "Shelf" then
		-- To the edge, down or up the ladder, and on, all at one pace. It begins and ends at the right hand side
		local low, high = Y[from], Y[to]
		local edge, off, flat, climb, long = shelfWay(graph, from, to)
		local gone = w.Share * long
		if gone < flat then
			local t = gone / flat
			w.X, w.Y = w.BaseX + (X[from] - w.BaseX) * t, low
			w.Z = w.BaseZ + (edge - w.BaseZ) * t
		elseif gone < flat + climb then
			local t = (gone - flat) / climb
			w.Climbing = true
			w.X, w.Y, w.Z = X[from], low + (high - low) * t, edge + (off - edge) * t
		else
			local t = (gone - flat - climb) / math.max(1e-6, long - flat - climb)
			local toX, toZ = X[to], Z[to]
			local after = w.After
			if after > 0 and math.abs(Y[after] - high) < LEDGE then
				local lane = roadLane(w)
				toX, toZ = toX - (Z[after] - Z[to]) * lane, toZ + (X[after] - X[to]) * lane
			end
			w.X, w.Y = X[from] + (toX - X[from]) * t, high
			w.Z = off + (toZ - off) * t
		end
		return
	end
	-- Through the cell in which they are now, rounding its corner on the right hand side of the road
	local before, cell, after, u = w.Before, from, to, 0.5 + w.Share
	if w.Share >= 0.5 then
		before, cell, after, u = from, to, w.After, w.Share - 0.5
	end
	local cx, cz = X[cell], Z[cell]
	local d1x, d1z = cx - X[before], cz - Z[before]
	if math.abs(d1x) + math.abs(d1z) > CELL * 1.5 or math.abs(Y[before] - Y[cell]) > LEDGE then
		d1x, d1z = 0, 0
	end
	local d2x, d2z = 0, 0
	if after > 0 and math.abs(Y[after] - Y[cell]) < LEDGE then
		d2x, d2z = X[after] - cx, Z[after] - cz
	end
	if d1x == 0 and d1z == 0 then
		d1x, d1z = d2x, d2z
	elseif d2x == 0 and d2z == 0 then
		d2x, d2z = d1x, d1z
	end
	local lane = roadLane(w)
	local ax, az = cx - d1x / 2 - d1z * lane, cz - d1z / 2 + d1x * lane
	local bx, bz = cx + d2x / 2 - d2z * lane, cz + d2z / 2 + d2x * lane
	local kx, kz = cx - d1z * lane, cz + d1x * lane
	local dot = d1x * d2x + d1z * d2z
	if math.abs(dot) < 1e-6 then
		kx, kz = kx - d2z * lane, kz + d2x * lane
	elseif dot < 0 then
		kx, kz = cx + d1x * 0.3, cz + d1z * 0.3 -- about turn
	end
	local v = 1 - u
	w.X = v * v * ax + 2 * u * v * kx + u * u * bx
	w.Z = v * v * az + 2 * u * v * kz + u * u * bz
	-- Up onto a bridge or a hill and down again. In the middle of the cell they are as high as the cell, which is where a
	-- walk begins and ends and where a ladder stands. On a mountain that is how high the road lies over the ground, and the
	-- ground is asked where their feet are: beside the middle of the road it is higher or lower
	local H = if graph.Slope then graph.Lift else Y
	local y = H[cell]
	if d1x ~= 0 or d1z ~= 0 then
		local fromY = if math.abs(Y[before] - Y[cell]) < LEDGE then (H[before] + H[cell]) / 2 else H[cell]
		local toY = if after > 0 and math.abs(Y[after] - Y[cell]) < LEDGE then (H[after] + H[cell]) / 2 else H[cell]
		y = if u < 0.5 then fromY + (H[cell] - fromY) * u * 2 else H[cell] + (toY - H[cell]) * (u * 2 - 1)
	end
	w.Y = if graph.Slope then groundAt(graph, w.X, w.Z, y) else y
end

export type Result = "Done" | "Inside" | "Lost"

-- One step in time. `pace` is this person's walking speed in units per second. Says when they need something new to do:
-- "Done" with what they did in sight, "Inside" a door or a tunnel, "Lost" with no way to where they were going.
function Walks.Step(w: Walker, activity: Activity, now: number, dt: number, pace: number): Result?
	local graph = w.Graph
	local mode = w.Mode
	if mode == "Escape" then
		-- Out in front of the rock and into the cave again
		w.Share = math.min(1, w.Share + dt / PEOPLE.HopSeconds)
		local t = smooth(w.Share / 0.7)
		local out = graph.Z[w.Next] + graph.Out * (PEOPLE.OutBeyond - LandStyle.Rock.Face)
		w.X = w.BaseX + (graph.X[w.Next] - w.BaseX) * t
		w.Y = w.BaseY + (graph.Y[w.Next] - w.BaseY) * t + 0.016 * math.sin(t * math.pi)
		w.Z = out + (laneZ(w, w.Next, 0) - out) * smooth((w.Share - 0.7) / 0.3)
		if w.Share >= 1 then
			w.Mode, w.Speed, w.Share = "Drop", 0, 0
		end
		return nil
	elseif mode == "Drop" then
		local cell = graph.Foot[cellAt(graph, w.X, w.Y + 0.001)]
		if cell == 0 then
			return "Lost"
		end
		w.Speed = math.min(PEOPLE.DropSpeed, w.Speed + PEOPLE.DropGain * dt)
		if w.Y + HEIGHT > graph.Y[1] + graph.Ceiling[cell] * CELL then
			w.Speed = PEOPLE.DuckSpeed -- out from under the rock that has just come down there
		end
		w.X = toward(w.X, graph.X[cell], pace * 2 * dt)
		w.Y = math.max(graph.Y[cell], w.Y - w.Speed * dt)
		w.Z = toward(w.Z, laneZ(w, cell, 0), PEOPLE.SideSpeed * 2 * dt)
		if w.Y <= graph.Y[cell] and w.X == graph.X[cell] then
			w.Mode, w.Cell, w.Next, w.Before, w.Share = "Go", cell, cell, cell, 0
			return "Lost"
		end
		return nil
	end

	-- They stop to wave and to cheer, but not in the middle of a jump
	local midair = w.Next ~= w.Cell and (w.Kind == "Hop" or w.Kind == "Jump")
	if (activity == "Wave" or now < w.CheerUntil) and not midair then
		return nil
	end

	local speed = pace * w.Hurry
	if mode == "Go" then
		local left = speed * dt
		for _ = 1, 6 do
			if w.Next == w.Cell then
				local goal = w.To.Cell
				local next = Walks.Toward(graph, w.Cell, goal)
				if next == 0 then
					if goal ~= w.Cell then
						return "Lost"
					end
					w.At = w.To
					w.Mode, w.Off = "Enter", 0
					w.BaseX, w.BaseY, w.BaseZ = w.X, w.Y, w.Z
					break
				end
				w.Next, w.Share = next, 0
				w.After = if graph.Cave then 0 else Walks.Toward(graph, next, goal)
				w.Kind = Walks.Kind(graph, w.Cell, next)
				w.BaseX, w.BaseZ = w.X, w.Z
			end
			local kind = w.Kind
			local long = CELL
			if kind == "Climb" then
				long = CELL / PEOPLE.Climb
			elseif kind == "Jump" then
				long *= 1.2 -- two cells, at a run
			elseif kind == "Hop" then
				long *= 1.3
			elseif kind == "Shelf" then
				_, _, _, _, long = shelfWay(graph, w.Cell, w.Next)
			elseif graph.Slope then
				long = effort(CELL, graph.Y[w.Next] - graph.Y[w.Cell])
			end
			local rest = (1 - w.Share) * long
			if rest > left then
				w.Share += left / long
				break
			end
			left -= rest
			w.Before, w.Cell, w.Share = w.Cell, w.Next, 0
			if graph.Cave then
				w.Before = w.Cell
			end
		end
		if w.Mode == "Go" then
			place(w, dt)
		end
	elseif mode == "Enter" or mode == "Leave" then
		local at = w.At
		local entering = mode == "Enter"
		if w.Off > 1 or (entering and w.Off == 1) then
			-- On the rope or the steps
			local by = speed * PEOPLE.Climb * dt / at.Deep
			w.Off = math.clamp(w.Off + (if entering then by else -by), 1, 2)
			w.Climbing = at.Act == "Rope"
		else
			w.Climbing = false
			local dx, dy, dz = at.X - w.BaseX, at.Y - w.BaseY, at.Z - w.BaseZ
			local far = math.sqrt(dx * dx + dy * dy + dz * dz)
			if graph.Slope then
				far = effort(math.sqrt(dx * dx + dz * dz), if entering then dy else -dy)
			end
			far = math.max(0.02, far)
			local by = speed * dt / far
			w.Off = math.clamp(w.Off + (if entering then by else -by), 0, 1)
		end
		local flat = math.min(1, w.Off)
		w.X = w.BaseX + (at.X - w.BaseX) * flat
		w.Z = w.BaseZ + (at.Z - w.BaseZ) * flat
		w.Y = aside(w, flat, w.X, w.Z)
		if w.Off > 1 then
			w.Y -= at.Deep * (w.Off - 1)
		end
		if entering and w.Off >= (if at.Deep > 0 then 2 else 1) then
			w.Mode = "Stay"
			w.Climbing = false
			local stay = STAY[at.Act]
			w.Until = now + stay[1] + (stay[2] - stay[1]) * ((w.Taste * 7.31 + now * 0.37) % 1)
			if at.Act == "Door" or at.Act == "Way" or at.Act == "Link" or at.Act == "Rope" then
				return "Inside"
			end
		elseif not entering and w.Off <= 0 then
			w.Mode = "Go"
			w.Climbing = false
		end
	elseif now >= w.Until then
		return "Done"
	end
	return nil
end

-- Out of sight, behind a door or in a tunnel.
function Walks.Indoors(w: Walker): boolean
	local act = w.At.Act
	return w.Mode == "Stay" and (act == "Door" or act == "Way" or act == "Rope")
end

-- How much room is over their head, in units; never less than 0.
function Walks.Headroom(w: Walker): number
	local graph = w.Graph
	if not graph.Cave then
		return 1
	end
	local ceiling = graph.Ceiling[cellAt(graph, w.X, w.Y + 0.001)]
	return if ceiling > 0 then math.max(0, graph.Y[1] + ceiling * CELL - w.Y - HEIGHT) else 0
end

-- When the ways change --------------------------------------------------------------------------------------------

local function nearestGround(graph: Graph, x: number, y: number, z: number): number
	local best, bestDistance = graph.Ground[1], math.huge
	for _, cell in graph.Ground do
		local distance = math.abs(graph.X[cell] - x) + math.abs(graph.Y[cell] - y) * 2
		if not graph.Cave then
			distance += math.abs(graph.Z[cell] - z)
		end
		if distance < bestDistance then
			best, bestDistance = cell, distance
		end
	end
	return best
end

-- Puts somebody right after their district became `graph`. False: they need something new to do.
function Walks.Adapt(w: Walker, graph: Graph): boolean
	w.Graph = graph
	if #graph.Ground == 0 then
		return false
	end
	if not graph.Cave then
		local links = graph.Links
		if links[w.Cell] and (w.Next == w.Cell or links[w.Next]) then
			w.After = if w.After > 0 and links[w.After] then w.After else 0
			return links[w.To.Cell] ~= nil
				and graph.Part[w.To.Cell] == graph.Part[w.Cell]
				and not (w.To.Rock and graph.Foot[w.To.Rock] > 0)
		end
		-- The road is gone: over the grass to the nearest one
		local own = if w.To == w.Own then table.clone(w.Own) else w.Own
		w.Own = own
		own.Act, own.Deep, own.Id, own.Side = "Idle", 0, 0, 0
		own.Cell = nearestGround(graph, w.X, w.Y, w.Z)
		own.X, own.Y, own.Z, own.House = w.X, w.Y, w.Z, nil
		w.Mode, w.At, w.Off, w.Climbing = "Leave", own, 1, false
		w.Cell, w.Next, w.Before, w.Share = own.Cell, own.Cell, own.Cell, 0
		setBase(w, 0)
		return false
	end

	if w.Mode == "Escape" and graph.Foot[w.Next] > 0 then
		return true
	end
	if w.At.Act == "Rope" and (w.Mode == "Enter" or w.Mode == "Leave") then
		return graph.Links[w.Cell] ~= nil
	end
	local cell = cellAt(graph, w.X, w.Y + 0.001)
	if w.Mode == "Escape" or graph.Foot[cell] == 0 then
		-- Rock where they stand: out through the front, and into the nearest hollow
		w.Mode, w.Share, w.Off, w.Climbing = "Escape", 0, 0, false
		w.Next = nearestGround(graph, w.X, w.Y, w.Z)
		w.Cell = w.Next
		w.BaseX, w.BaseY = w.X, w.Y
		return true
	elseif w.Mode == "Drop" then
		return true
	end
	local ways = graph.Links[w.Cell]
	local holds = ways ~= nil and (w.Next == w.Cell or (graph.Links[w.Next] ~= nil and table.find(ways, w.Next) ~= nil))
	if holds and w.Mode ~= "Go" then
		holds = graph.Foot[w.Cell] == w.Cell
	end
	if not holds then
		w.Mode, w.Speed, w.Off, w.Climbing = "Drop", 0, 0, false
		return true
	end
	return graph.Links[w.To.Cell] ~= nil
		and graph.Part[w.To.Cell] == graph.Part[w.Cell]
		and not (w.To.Rock and graph.Foot[w.To.Rock] > 0)
		and not (w.To.Act == "Pick" and w.To.Side ~= 0 and graph.Foot[w.To.Cell + w.To.Side] > 0)
end

type Near = { Front: Front, Far: number }

-- The player dug (or filled) `cells`: people near by turn round and cheer, and the nearest run there with their picks.
-- `sent` is told who.
function Walks.Notice(
	walkers: { Walker },
	graph: Graph,
	cells: { number },
	dug: boolean,
	now: number,
	dice: Dice,
	sent: (Walker) -> ()
)
	for _, w in walkers do
		w.Distance = math.huge
		for _, cell in cells do
			local x, y = graph.X[cell], graph.Y[cell] + CELL / 2
			local distance = if graph.Cavern
				then math.sqrt((x - w.X) ^ 2 + (graph.Z[cell] - w.Z) ^ 2)
				else math.sqrt((x - w.X) ^ 2 + (y - w.Y) ^ 2)
			if distance < w.Distance then
				w.Distance = distance
				if now > w.CheerUntil then
					w.CheerX, w.CheerZ = x, graph.Z[cell]
				end
			end
		end
		if
			w.Distance < PEOPLE.SeenWithin
			and now > w.CheerUntil + PEOPLE.CheerAgain
			and not Walks.Indoors(w)
			and not (w.Mode == "Stay" and w.At.Act == "Sleep")
		then
			w.CheerUntil = now + PEOPLE.CheerSeconds * (0.7 + w.Taste * 0.6)
		end
	end
	if not dug or not graph.Cave then
		return
	end
	local fronts: { Near } = {}
	for _, front in graph.Fronts do
		local column, row = columnRow(graph, front.Cell)
		local far = math.huge
		for _, cell in cells do
			local c, r = columnRow(graph, cell)
			far = math.min(far, math.abs(c - column) + math.abs(r - row))
		end
		if far <= PEOPLE.DigWithin then
			table.insert(fronts, { Front = front, Far = far + front.Cell / 1000 })
		end
	end
	if #fronts == 0 then
		return
	end
	table.sort(fronts, function(a: Near, b: Near): boolean
		return a.Far < b.Far
	end)
	table.sort(walkers, function(a: Walker, b: Walker): boolean
		return a.Distance < b.Distance
	end)
	local digging = 0
	for _, w in walkers do
		if digging >= PEOPLE.Diggers then
			break
		elseif w.Mode == "Drop" or w.Mode == "Escape" or Walks.Indoors(w) then
			continue
		end
		local front = fronts[digging % #fronts + 1].Front
		if graph.Part[front.Cell] == graph.Part[w.Cell] then
			digging += 1
			sent(w)
			pickAt(w, front, dice)
			w.Hurry = PEOPLE.Hurry
		end
	end
end

return table.freeze(Walks)
