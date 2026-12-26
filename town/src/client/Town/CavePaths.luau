--!strict
-- Where the tiny people can stand, walk and climb in a dug cave (Shared/Cave), and where ladders and ropes go.
-- Knows nothing about Roblox's world, so it is tested in tests/cave_paths_test.
--
-- Every open cell lies in a shaft: an upright run of open cells with ground at its foot. Two shafts side by side that share
-- a row are connected, and what lies between their feet is a level walk, a hop of one cell, or a climb. Climbs cost a
-- ladder, so only as many are chosen as it takes to join all ground, shortest first and always in the same order: digging
-- somewhere never moves a ladder somewhere else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
local CavePeopleConfig = require(Shared.Config.CavePeopleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)

type Building = Types.Building
type DistrictId = Types.DistrictId

export type Step = "Walk" | "Hop" | "Jump" | "Climb"
export type Ladder = {
	Key: number, -- the same number for the same ladder in the same place
	Kind: "Ladder" | "Rope",
	Cell: number, -- the ground it stands on
	Top: number, -- the cell whose floor it reaches
	X: number, -- of its middle, body units like all lengths here
	Y: number, -- of its foot
	Height: number,
}
export type Visit = {
	Id: number, -- of the building
	Kind: string,
	Cell: number, -- the ground to walk to
	X: number,
	Y: number,
	Z: number,
	Act: CavePeopleConfig.Act,
}
export type Front = { Cell: number, Side: number } -- rock at this side (-1 or 1) of a ground cell
export type Graph = {
	Shape: Cave.Shape,
	Dug: string,
	Foot: { number }, -- for every cell the ground under it; 0 in rock
	Ceiling: { number }, -- for every open cell the topmost row of its shaft; 0 in rock
	Links: { { number }? }, -- for every cell where a way leads through, the next cells
	Part: { number }, -- for those cells: which connected cave they are in
	Free: { boolean }, -- no building covers the cell
	Ground: { number },
	Fronts: { Front },
	Visits: { Visit },
	Heart: { number }, -- the ground around the heart, nearest first; never empty
	Ladders: { Ladder },
	Ways: { [number]: { number } }, -- by goal: for every cell the next one on the shortest way. Filled when asked for.
}

local CavePaths = {}

local PEOPLE = CavePeopleConfig

function CavePaths.X(shape: Cave.Shape, column: number): number
	return (column - (shape.Columns + 1) / 2) * shape.Cell.X
end

-- The middle of a cell's floor
function CavePaths.Floor(shape: Cave.Shape, cell: number): (number, number)
	local column, row = Cave.At(shape, cell)
	return (column - (shape.Columns + 1) / 2) * shape.Cell.X, (row - 1) * shape.Cell.Y
end

-- The cell at a place; places outside count as the nearest one.
function CavePaths.CellAt(shape: Cave.Shape, x: number, y: number): number
	local column = math.clamp(math.floor(x / shape.Cell.X + shape.Columns / 2) + 1, 1, shape.Columns)
	local row = math.clamp(math.floor(y / shape.Cell.Y) + 1, 1, shape.Rows)
	return (row - 1) * shape.Columns + column
end

-- How people get from a cell to a linked one
function CavePaths.Kind(shape: Cave.Shape, from: number, to: number): Step
	local columns = shape.Columns
	local across = (to - 1) % columns - (from - 1) % columns
	if across == 0 then
		return "Climb"
	elseif math.abs(across) == 2 then
		return "Jump"
	end
	return if (to - 1) // columns == (from - 1) // columns then "Walk" else "Hop"
end

local COST: { [Step]: number } = { Walk = 2, Hop = 3, Jump = 3, Climb = 3 }

local function link(links: { { number }? }, a: number, b: number)
	local from, to = links[a] :: { number }, links[b] :: { number }
	if table.find(from, b) == nil then
		table.insert(from, b)
		table.insert(to, a)
	end
end

type Climb = { Foot: number, Side: number, Rise: number, Rank: number }

local function visitsIn(graph: Graph, buildings: { Building }, district: DistrictId)
	local shape = graph.Shape
	for _, building in buildings do
		if building.District ~= district or building.Progress < 1 or building.Health < TownConfig.BrokenBelow then
			continue
		end
		local config = BuildingConfig[building.Kind]
		if config == nil then
			continue
		end
		local use = PEOPLE.Uses[building.Kind]
		local left, right, bottom = Cave.Footprint(shape, building.Kind, building.Plot)
		-- Wide small things have room for one at every cell; houses have one door, in the middle
		local spread = use ~= nil and use.Act ~= "Swing"
		for column = left, right do
			if (not spread and column ~= (left + right) / 2) or not Cave.IsOpen(shape, graph.Dug, column, bottom) then
				continue
			end
			local ground = graph.Foot[Cave.Cell(shape, column, bottom)]
			local x, floor = CavePaths.Floor(shape, ground)
			local standing = floor
			local under = bottom - 1 - (ground - 1) // shape.Columns
			if config.Hangs and use and use.Act == "Swing" then
				if under > 1 then
					continue -- nobody can reach the seat
				end
				standing += under * shape.Cell.Y
			elseif under > (if config.Hangs then PEOPLE.HangRows else 0) then
				continue
			end
			local visit: Visit = {
				Id = building.Id,
				Kind = building.Kind,
				Cell = ground,
				X = x,
				Y = standing + (if use then use.Y or 0 else 0),
				Z = if use then use.Z else PEOPLE.DoorZ,
				Act = if use then use.Act else "Door" :: CavePeopleConfig.Act,
			}
			table.insert(graph.Visits, visit)
		end
	end
end

function CavePaths.Build(shape: Cave.Shape, dug: string, buildings: { Building }, district: DistrictId): Graph
	local columns, rows = shape.Columns, shape.Rows
	local count = columns * rows
	local foot, ceiling = table.create(count, 0), table.create(count, 0)
	local links: { { number }? } = table.create(count, nil :: any)
	local free = table.create(count, true)
	local ground: { number } = {}
	local graph: Graph = {
		Shape = shape,
		Dug = dug,
		Foot = foot,
		Ceiling = ceiling,
		Links = links,
		Part = table.create(count, 0),
		Free = free,
		Ground = ground,
		Fronts = {},
		Visits = {},
		Heart = {},
		Ladders = {},
		Ways = {},
	}

	-- Shafts
	for cell = 1, count do
		if string.byte(dug, cell) == 49 then
			local below = cell - columns
			if below >= 1 and foot[below] > 0 then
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
			ceiling[cell] = if above <= count and foot[above] > 0 then ceiling[above] else (cell - 1) // columns + 1
		end
	end

	-- What stands where, to keep ladders away from front doors
	local crowded = table.create(count, 0)
	for _, building in buildings do
		if building.District == district and BuildingConfig[building.Kind] then
			local left, right, bottom, top = Cave.Footprint(shape, building.Kind, building.Plot)
			for column = left, right do
				for row = bottom, top do
					if Cave.Within(shape, column, row) then
						local cell = Cave.Cell(shape, column, row)
						free[cell] = false
						crowded[cell] = if column == (left + right) / 2 then 2 else 1
					end
				end
			end
		end
	end

	-- Joined ground, by its foot
	local parent: { [number]: number } = {}
	local function find(cell: number): number
		while parent[cell] do
			cell = parent[cell]
		end
		return cell
	end
	local function join(a: number, b: number): boolean
		a, b = find(a), find(b)
		if a == b then
			return false
		end
		parent[math.max(a, b)] = math.min(a, b)
		return true
	end

	local climbs: { Climb } = {}
	for _, cell in ground do
		local column, row = Cave.At(shape, cell)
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
		local x, y = CavePaths.Floor(shape, cell)
		local kind: "Ladder" | "Rope" = if rise >= PEOPLE.RopeFrom then "Rope" else "Ladder"
		table.insert(graph.Ladders, {
			Key = cell * 100 + rise,
			Kind = kind,
			Cell = cell,
			Top = cell + rise * columns,
			X = x,
			Y = y,
			Height = rise * shape.Cell.Y,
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

	-- Which cave each cell with a way through is in
	local parts = 0
	local queue: { number } = {}
	for _, start in ground do
		if graph.Part[start] > 0 then
			continue
		end
		parts += 1
		table.clear(queue)
		queue[1] = start
		graph.Part[start] = parts
		local at = 1
		while queue[at] do
			for _, near in links[queue[at]] :: { number } do
				if graph.Part[near] == 0 then
					graph.Part[near] = parts
					table.insert(queue, near)
				end
			end
			at += 1
		end
	end

	-- Around the heart. The rock under it may be gone: then they look up from wherever there is ground.
	local middle = Cave.Cell(shape, columns // 2, rows - 3)
	local under = if foot[middle] > 0 then foot[middle] else foot[middle + 1]
	if under > 0 then
		local part = graph.Part[under]
		local far: { [number]: number } = {}
		for _, cell in ground do
			if graph.Part[cell] == part then
				local column, row = Cave.At(shape, cell)
				local across, down = math.abs(column - (columns + 1) / 2), math.abs(rows - 3 - row)
				local distance = across + down * 1.5
				if distance <= 4 or cell == under then
					far[cell] = distance + cell / 1000
					table.insert(graph.Heart, cell)
				end
			end
		end
		table.sort(graph.Heart, function(a: number, b: number): boolean
			return far[a] < far[b]
		end)
	elseif ground[1] then
		graph.Heart[1] = ground[1]
	end

	visitsIn(graph, buildings, district)
	return graph
end

-- The next cell on the shortest way from one cell to another; nil if there is none or it is there already.
function CavePaths.Toward(graph: Graph, from: number, goal: number): number?
	if from == goal or graph.Links[goal] == nil or graph.Links[from] == nil then
		return nil
	end
	local way = graph.Ways[goal]
	if way == nil then
		-- From the goal outwards, as cheap ways first as their few different costs allow
		way = table.create(#graph.Foot, 0)
		graph.Ways[goal] = way
		local cost: { [number]: number } = { [goal] = 0 }
		local rings: { { number }? } = { { goal } }
		local ring, last = 1, 1
		while ring <= last do
			for _, cell in rings[ring] or {} do
				if cost[cell] ~= ring - 1 then
					continue -- found on a shorter way since
				end
				for _, near in graph.Links[cell] :: { number } do
					local total = ring - 1 + COST[CavePaths.Kind(graph.Shape, cell, near)]
					if cost[near] == nil or total < cost[near] then
						cost[near] = total
						way[near] = cell
						local later = rings[total + 1]
						if later then
							table.insert(later, near)
						else
							rings[total + 1] = { near }
							last = math.max(last, total + 1)
						end
					end
				end
			end
			ring += 1
		end
	end
	local next = way[from]
	return if next > 0 then next else nil
end

return table.freeze(CavePaths)
