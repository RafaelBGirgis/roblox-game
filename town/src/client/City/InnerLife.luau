--!strict
-- What lives in the caves (INNER.md): glow moths that flutter in open hollows, stone snails that creep along floors, and
-- blind pale fish that circle in a spring that has been found. Looks only: no rules, nothing is sent.
--
-- The creatures are small parts of their own in the cave's model, welded to its root part and moved by their welds alone.
-- They are in the space of CaveLand (mirrored where a cave opens to the back), between the rock's face and the wall behind
-- the rooms. Where they live is worked out from the town's number and the cells, so everybody sees the same, and anew only
-- when the cells or the buildings change; a creature whose spot is still free stays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)
local Inner = require(Shared.Inner)
local InnerStyle = require(Shared.Config.InnerStyle)
local LandStyle = require(Shared.Config.LandStyle)

local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId

local InnerLife = {}

local hash = Kit.Hash
local CELL = GridConfig.Cell
local ROCK = LandStyle.Rock
local LIFE = InnerStyle.Life
local sin, cos = math.sin, math.cos

local MOTH, SNAIL, FISH = 1, 2, 3
local NAMES = { "Moth", "Snail", "Fish" }
-- Who gets a part first; fish come before all of them
local ORDER = { MOTH, SNAIL, MOTH, MOTH, SNAIL, MOTH, MOTH, SNAIL, MOTH }
local FLOOR = 0.003 -- above the bottom of a cell: planks and trodden earth lie there
local MOTH_SIDE, MOTH_UP = 0.2, 0.15 -- cells a moth leaves the middle of its cells by
local SNAIL_IN, FISH_IN = 0.25, 0.8 -- cells a snail's and a fish's middle keeps from the end of its floor

-- As CaveLand has it: where the rock's face is at the bottom, how far it leans, and the wall behind the rooms
type Shape =
	{ Low: number, Lean: number, Wall: number, Height: number, Columns: number, Rows: number, Mirrored: boolean }
local shapes: { [GridId]: Shape } = {}
for id, grid in GridConfig.Grids do
	if grid.Kind == "Cave" then
		local half = grid.Depth / 2
		local back = if id == "Chest" then 0.36 else half - 0.04
		shapes[id] = {
			Low = math.max(ROCK.Face, 0.03 - half),
			Lean = ROCK.Lean,
			Wall = math.min(ROCK.Wall, back - 0.02),
			Height = grid.Rows * CELL,
			Columns = grid.Columns,
			Rows = grid.Rows,
			Mirrored = grid.Faces == "Back",
		}
	end
end

type Creature = {
	Kind: number,
	Home: number, -- row * (columns + 2) + column, as somebody sees the cave
	Seed: number,
	-- Where its middle may be
	X: number,
	Reach: number,
	Y: number,
	Z: number,
	Deep: number,
	Parts: { BasePart },
	Welds: { Weld },
	Sizes: { Vector3 }, -- body units
}

type State = {
	Id: GridId,
	TownId: number,
	Level: number,
	Scale: number,
	RootSpec: Kit.Spec,
	Base: CFrame, -- from the root part to the cave's space, in studs
	Cells: string,
	Taken: { [number]: string },
	Found: number, -- which of the springs
	Springs: { Inner.Spot },
	Free: { number }, -- by Home: 0 rock or built on, 1 free, 2 free with planks, -1 part of a place
	Flags: { number }, -- by Home: 1 a moth may live there, 2 a snail, 3 both
	Air: { number },
	Ground: { number },
	Creatures: { Creature },
}

local states: { [Kit.Handle]: State } = setmetatable({}, { __mode = "k" }) :: any

-- Parts ----------------------------------------------------------------------------------------------------------------

local function make(name: string, ball: boolean, color: Color3, lit: boolean, clear: number): BasePart
	local part = Instance.new("Part")
	if ball then
		part.Shape = Enum.PartType.Ball
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Name = name
	part.Color = color
	part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = clear
	part.CastShadow = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.RootPriority = -127
	return part
end

local function cost(kind: number, level: number): number
	return if kind == SNAIL or level >= 4 then 2 else 1
end

local function remove(creature: Creature)
	for _, part in creature.Parts do
		part:Destroy()
	end
end

local function create(handle: Kit.Handle, state: State, kind: number, level: number): Creature
	local parts: { BasePart }, sizes: { Vector3 } = {}, {}
	local name = NAMES[kind]
	if kind == MOTH then
		parts[1], sizes[1] = make(name, true, LIFE.Moth, true, 0), Vector3.one * (if level >= 4 then 0.011 else 0.014)
		if level >= 4 then
			-- Both wings in one: it rocks
			parts[2], sizes[2] = make(name, false, LIFE.MothWing, false, 0.2), Vector3.new(0.032, 0.003, 0.015)
		end
	elseif kind == SNAIL then
		parts[1], sizes[1] = make(name, false, LIFE.Snail, false, 0), Vector3.new(0.022, 0.007, 0.01)
		parts[2], sizes[2] = make(name, true, LIFE.SnailShell, false, 0), Vector3.one * 0.014
	else
		parts[1], sizes[1] = make(name, false, LIFE.Fish, false, 0), Vector3.new(0.026, 0.01, 0.008)
		if level >= 4 then
			parts[2], sizes[2] = make(name, false, LIFE.Fish, false, 0), Vector3.new(0.009, 0.012, 0.003)
		end
	end
	local root = handle.Root.Part
	local welds: { Weld } = {}
	for index, part in parts do
		part.Size = sizes[index] * state.Scale
		-- In place before the weld takes hold, or it would drag the body along
		part.CFrame = root.CFrame * state.Base
		local weld = Instance.new("Weld")
		weld.C0 = state.Base
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		welds[index] = weld
		part.Parent = handle.Model
	end
	return {
		Kind = kind,
		Home = 0,
		Seed = 0,
		X = 0,
		Reach = 0,
		Y = 0,
		Z = 0,
		Deep = 0,
		Parts = parts,
		Welds = welds,
		Sizes = sizes,
	}
end

-- Where ----------------------------------------------------------------------------------------------------------------

local function seedOf(state: State, slot: number): number
	return state.TownId % 9973 * 7 + #state.Id * 131 + string.byte(state.Id, 1) * 3 + slot * 17
end

-- Reads the cells: where a moth and where a snail may live
local function survey(state: State, view: Land.View)
	local shape = shapes[state.Id]
	local columns, rows = shape.Columns, shape.Rows
	local mirrored = shape.Mirrored
	local wide = columns + 2
	local free, flags = state.Free, state.Flags
	local cells, taken = view.Cells, view.Taken
	-- A place in the rock has its own things: nobody lives there
	for index = 1, wide * (rows + 2) do
		free[index] = 0
		flags[index] = 0
	end
	for row = 1, rows do
		local base = (row - 1) * columns
		for column = 1, columns do
			local cell = base + (if mirrored then columns + 1 - column else column)
			local letter = string.byte(cells, cell) - 48
			if letter > 0 and taken[cell] == nil then
				free[row * wide + column] = letter
			end
		end
	end
	for _, spot in Inner.Spots(state.TownId, state.Id) do
		for _, cell in spot.Cells do
			local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
			local index = row * wide + (if mirrored then columns + 1 - column else column)
			free[index] = if free[index] > 0 then -1 else 0
		end
	end
	local air, ground = state.Air, state.Ground
	table.clear(air)
	table.clear(ground)
	for row = 1, rows - 1 do
		for column = 1, columns do
			local index = row * wide + column
			local own = free[index]
			if own > 0 and free[index + wide] > 0 then
				local flag = 0
				-- Room to the sides for the arch of the ceiling, and no planks with their beam overhead
				if free[index + wide] == 1 and free[index - 1] > 0 and free[index + 1] > 0 then
					flag = 1
					table.insert(air, index)
				end
				-- Planks, or rock below; not the roof of a house
				if
					own == 2
					or row == 1
					or free[index - wide] == 0
						and (taken[(row - 2) * columns + (if mirrored then columns + 1 - column else column)] == nil)
				then
					flag += 2
					table.insert(ground, index)
				end
				flags[index] = flag
			end
		end
	end
end

-- How far the cells of one kind go on to one side, two at most
local function run(flags: { number }, home: number, step: number, bit: number): number
	local far = 0
	while far < 2 and flags[home + (far + 1) * step] // bit % 2 == 1 do
		far += 1
	end
	return far
end

local function settle(state: State, creature: Creature, home: number)
	local shape = shapes[state.Id]
	local wide = shape.Columns + 2
	local column, row = home % wide, home // wide
	local bit = if creature.Kind == MOTH then 1 else 2
	local left, right = run(state.Flags, home, -1, bit), run(state.Flags, home, 1, bit)
	local y = (row - 1) * CELL
	local front = shape.Low + shape.Lean * math.clamp(y / shape.Height, 0, 1)
	local deep = shape.Wall - front
	local seed = creature.Seed
	creature.Home = home
	creature.X = (column + (right - left) / 2 - (shape.Columns + 1) / 2) * CELL
	if creature.Kind == MOTH then
		creature.Reach = ((left + right) / 2 + MOTH_SIDE) * CELL
		creature.Y = y + CELL / 2
		creature.Z = front + deep * 0.5
		creature.Deep = deep * 0.3
	else
		creature.Reach = math.max(0, (left + right) / 2 - SNAIL_IN) * CELL
		creature.Y = y + FLOOR
		creature.Z = front + deep * (0.3 + 0.5 * hash(seed + 5))
		creature.Deep = 0
	end
end

-- The floor of a found spring that is free: its middle column (seen, may lie between two cells) and how many cells
local function pool(state: State, view: Land.View, spot: Inner.Spot): (number, number, number)
	local shape = shapes[state.Id]
	local columns = shape.Columns
	local cells, taken = view.Cells, view.Taken
	local best, from, length = 0, 0, 0
	for column = spot.Left, spot.Right + 1 do
		local cell = (spot.Bottom - 1) * columns + column
		local free = column <= spot.Right
			and string.byte(cells, cell) ~= 48
			and taken[cell] == nil
			and (spot.Bottom == 1 or string.byte(cells, cell) == 50 or string.byte(cells, cell - columns) == 48)
		if free then
			length += 1
		else
			if length > best then
				best, from = length, column - length
			end
			length = 0
		end
	end
	local middle = from + (best - 1) / 2
	return if shape.Mirrored then columns + 1 - middle else middle, best, spot.Bottom
end

local function foundOf(state: State, view: Land.View): number
	local inner = view.Inner
	local found = 0
	if inner then
		for index, spot in state.Springs do
			if inner.Found[spot.Key] then
				found += 2 ^ index
			end
		end
	end
	return found
end

-- Who lives here now, and where
local function people(handle: Kit.Handle, state: State, view: Land.View, level: number)
	local shape = shapes[state.Id]
	local wide = shape.Columns + 2
	local most = LIFE.Most[math.clamp(level, 1, 4)] or 0
	if state.Id ~= "Chest" then
		most = most // 2
	end
	local creatures = state.Creatures
	local count = 0
	-- Takes the creature of a slot over if it is of the same kind and size
	local function slot(kind: number): Creature
		count += 1
		local creature = creatures[count]
		if creature == nil or creature.Kind ~= kind or #creature.Parts ~= cost(kind, level) then
			if creature then
				remove(creature)
			end
			creature = create(handle, state, kind, level)
			creatures[count] = creature
		end
		creature.Seed = seedOf(state, count)
		return creature
	end
	if most > 0 then
		survey(state, view)
		local fishes = 0
		for index, spot in state.Springs do
			if state.Found // 2 ^ index % 2 == 1 and most >= cost(FISH, level) then
				local middle, long, row = pool(state, view, spot)
				if long >= 2 then
					most -= cost(FISH, level)
					fishes += 1
					local fish = slot(FISH)
					local y = (row - 1) * CELL
					local front = shape.Low + shape.Lean * math.clamp(y / shape.Height, 0, 1)
					fish.Home = -index
					fish.X = (middle - (shape.Columns + 1) / 2) * CELL
					fish.Reach = math.min(long / 2 - FISH_IN, 0.9) * CELL
					fish.Y = y + FLOOR + 0.009
					fish.Z = (front + shape.Wall) / 2
					fish.Deep = (shape.Wall - front) * 0.28
				end
			end
		end
		for _, kind in ORDER do
			local list = if kind == MOTH then state.Air else state.Ground
			local price = cost(kind, level)
			if price > most then
				continue -- a smaller one may still fit
			end
			-- A snail needs two cells of floor
			local bit = if kind == MOTH then 1 else 2
			local old = creatures[count + 1]
			local home = 0
			if old and old.Kind == kind and old.Home > 0 and state.Flags[old.Home] // bit % 2 == 1 then
				home = old.Home
			elseif #list > 0 then
				local seed = seedOf(state, count + 1)
				for try = 1, 8 do
					local wanted = list[math.min(#list, math.floor(hash(seed + try * 3.1) * #list) + 1)]
					local fine = kind == MOTH or run(state.Flags, wanted, -1, 2) + run(state.Flags, wanted, 1, 2) >= 1
					-- Not on top of each other
					for other = fishes + 1, count do
						local at = creatures[other].Home
						if math.abs(at % wide - wanted % wide) < 3 and math.abs(at // wide - wanted // wide) < 2 then
							fine = false
							break
						end
					end
					if fine then
						home = wanted
						break
					end
				end
			end
			if home == 0 then
				continue
			end
			if kind == SNAIL and run(state.Flags, home, -1, 2) + run(state.Flags, home, 1, 2) < 1 then
				continue
			end
			most -= price
			settle(state, slot(kind), home)
		end
	end
	for index = #creatures, count + 1, -1 do
		remove(creatures[index])
		creatures[index] = nil
	end
end

-- Moving ---------------------------------------------------------------------------------------------------------------

-- Brings the creatures of a cave that is in sight up to date and moves them. `now` in seconds, from any clock.
function InnerLife.Step(id: GridId, handle: Kit.Handle, view: Land.View, level: number, now: number)
	local shape = shapes[id]
	if shape == nil then
		return
	end
	local state = states[handle]
	if state == nil then
		if (LIFE.Most[math.clamp(level, 1, 4)] or 0) <= 0 then
			return
		end
		local springs: { Inner.Spot } = {}
		for _, spot in Inner.Spots(view.TownId, id) do
			if spot.Id == "Spring" then
				table.insert(springs, spot)
			end
		end
		local fresh: State = {
			Id = id,
			TownId = view.TownId,
			Level = 0,
			Scale = 0,
			RootSpec = handle.Root.Spec,
			Base = CFrame.identity,
			Cells = "",
			Taken = view.Taken,
			Found = -1,
			Springs = springs,
			Free = table.create((shape.Columns + 2) * (shape.Rows + 2), 0),
			Flags = table.create((shape.Columns + 2) * (shape.Rows + 2), 0),
			Air = {},
			Ground = {},
			Creatures = {},
		}
		states[handle] = fresh
		state = fresh
	end
	local scale = handle.Scale
	if scale ~= state.Scale or handle.Root.Spec ~= state.RootSpec then
		local inverse = handle.Root.Spec.At:Inverse()
		state.Scale, state.RootSpec = scale, handle.Root.Spec
		state.Base = inverse.Rotation + inverse.Position * scale
		for _, creature in state.Creatures do
			for index, part in creature.Parts do
				part.Size = creature.Sizes[index] * scale
			end
		end
	end
	local found = foundOf(state, view)
	if level ~= state.Level or view.Cells ~= state.Cells or view.Taken ~= state.Taken or found ~= state.Found then
		state.Level, state.Cells, state.Taken, state.Found = level, view.Cells, view.Taken, found
		people(handle, state, view, level)
	end

	local base = state.Base
	for _, creature in state.Creatures do
		local seed = creature.Seed
		local welds = creature.Welds
		local kind = creature.Kind
		if kind == MOTH then
			local a = now * (0.5 + 0.4 * hash(seed + 1)) + seed
			local x = creature.X + creature.Reach * (0.82 * sin(a) + 0.18 * sin(a * 3.7 + seed))
			local y = creature.Y + MOTH_UP * CELL * (0.7 * sin(a * 1.31 + 2) + 0.3 * sin(now * 6.1 + seed))
			local z = creature.Z + creature.Deep * sin(a * 0.77 + 4)
			welds[1].C0 = base * CFrame.new(x * scale, y * scale, z * scale)
			local wing = welds[2]
			if wing then
				local beat = 0.6 * sin(now * 21 + seed)
				local c, s = cos(beat), sin(beat)
				wing.C0 = base * CFrame.new(x * scale, y * scale, z * scale, c, -s, 0, s, c, 0, 0, 0, 1)
			end
		elseif kind == SNAIL then
			local a = now * (0.07 + 0.06 * hash(seed + 1)) + seed
			local x = creature.X + creature.Reach * sin(a)
			-- The shell rides on its back
			local back = if creature.Reach > 0 then -math.clamp(cos(a) * 5, -1, 1) * 0.004 else 0.004
			welds[1].C0 = base * CFrame.new(x * scale, (creature.Y + 0.0035) * scale, creature.Z * scale)
			welds[2].C0 = base * CFrame.new((x + back) * scale, (creature.Y + 0.0105) * scale, creature.Z * scale)
		else
			local a = now * (0.55 + 0.25 * hash(seed + 1)) + seed
			local ca, sa = cos(a), sin(a)
			local x, z = creature.X + creature.Reach * ca, creature.Z + creature.Deep * sa
			local y = creature.Y + 0.002 * sin(now * 1.3 + seed)
			-- Its nose leads: the X axis along the way it swims
			local vx, vz = -creature.Reach * sa, creature.Deep * ca
			local long = math.sqrt(vx * vx + vz * vz)
			local c, s = 1, 0
			if long > 1e-6 then
				c, s = vx / long, -vz / long
			end
			welds[1].C0 = base * CFrame.new(x * scale, y * scale, z * scale, c, 0, s, 0, 1, 0, -s, 0, c)
			local tail = welds[2]
			if tail then
				local wag = 0.5 * sin(now * 9 + seed)
				local tx, tz = x - c * 0.014, z + s * 0.014
				local c2, s2 = c * cos(wag) - s * sin(wag), s * cos(wag) + c * sin(wag)
				tail.C0 = base * CFrame.new(tx * scale, y * scale, tz * scale, c2, 0, s2, 0, 1, 0, -s2, 0, c2)
			end
		end
	end
end

-- How many parts its creatures have now
function InnerLife.Count(handle: Kit.Handle): number
	local state = states[handle]
	local total = 0
	if state then
		for _, creature in state.Creatures do
			total += #creature.Parts
		end
	end
	return total
end

-- Forgets a cave that is taken down. Its parts go with its model; here they go at once.
function InnerLife.Drop(handle: Kit.Handle)
	local state = states[handle]
	if state then
		for _, creature in state.Creatures do
			remove(creature)
		end
		states[handle] = nil
	end
end

return table.freeze(InnerLife)
