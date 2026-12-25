--!strict
-- Rock of a cavern that stands between the camera and what it looks at is seen through (HERO.md, "The two views"): from
-- above the near wall would hide the last streets before it, and behind the hero the camera would stand in the stone.
-- Works on whatever parts City/CavernLand has drawn, by where they are; only on this screen
-- (LocalTransparencyModifier), and everything is as it was after Clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Carve = require(Shared.Carve)
local Grid = require(Shared.Grid)
local Inside = require(Shared.Inside)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

local WALL = InsideConfig.Above.NearWall
local ROCK, NOTHING = string.byte("0"), string.byte("x")
local ROOF = "Roof" -- the name of the ceiling's parts (City/CavernLand)
local LIT = "Lit" -- and of what glows
local STOREY = "Storey" -- and of a timber floor's (City/StoreyLand): they hide what is under them and behind them

-- Places along one side of a part, as shares of its half size: near its ends and between them, close enough together that a
-- long block has one near every cell of its edge. Stones lie any way up.
local function along(size: number): { number }
	local steps = math.clamp(math.ceil(size / WALL.Step), 2, 10)
	local places: { number } = {}
	for step = 0, steps do
		table.insert(places, (step / steps * 2 - 1) * 0.92)
	end
	return places
end

local NearWall = {}

local faded: { [BasePart]: number } = {} -- how far each is seen through now
local hiding: { [BasePart]: boolean } = {} -- those that are in the way
local waited = math.huge
local lookedFrom, lookedAt = Vector3.zero, Vector3.zero

-- Is there open floor at a place of the stage? Nil outside the grid. What is dug by nooks is asked by nooks.
local function openAt(state: State, id: GridId, x: number, z: number): boolean?
	local land, frame = state.Land[id], Inside.Frame(id)
	if Carve.Is(id) then
		local shape = Carve.Shape(id)
		local column = (x - frame.X) / InsideConfig.Cell + shape.Columns / 4
		local row = (z - frame.Z) / InsideConfig.Cell + shape.Rows / 4
		local nook = Carve.NookAt(id, column, row)
		return if nook then Carve.LevelAt(Carve.Rock(id, land), nook) > 0 else nil
	end
	local cell = Inside.CellAt(id, Vector3.new(x, frame.Y, z))
	if cell and Grid.Shape(id).Storey then
		return string.byte(land.Cells, cell) ~= NOTHING -- where no floor is there may be rock
	end
	return if cell then string.byte(land.Cells, cell) ~= ROCK else nil
end

-- Does a part of the rock hide open floor from an eye? All in the stage's own space. Only floor close behind the part
-- counts: further away the rock is a hill in the picture, not a wall before it.
function NearWall.Hides(state: State, id: GridId, frame: CFrame, size: Vector3, eye: Vector3): boolean
	local floor = Inside.Level(id)
	local stands, hides = false, false -- in the rock, as a lamp or the heart's ribs do not; before open floor
	if math.max(size.X, size.Z) > WALL.Roof then
		return false
	end
	local half = size / 2
	local ups, deeps = along(size.Y), along(size.Z)
	for _, x in along(size.X) do
		for _, y in ups do
			for _, z in deeps do
				local at = frame * (Vector3.new(x, y, z) * half)
				stands = stands or not openAt(state, id, at.X, at.Z)
				local high = at.Y - floor
				if not hides and high >= WALL.Low and eye.Y > at.Y + 1 then
					local way = at - eye
					local on = high / -way.Y
					if math.sqrt(way.X * way.X + way.Z * way.Z) * on <= WALL.Reach then
						hides = openAt(state, id, at.X + way.X * on, at.Z + way.Z * on) == true
					end
				end
				if stands and hides then
					return true
				end
			end
		end
	end
	return false
end

-- Does a part stand in the line between an eye and what it looks at?
function NearWall.Crosses(frame: CFrame, size: Vector3, eye: Vector3, goal: Vector3): boolean
	local from, to = frame:PointToObjectSpace(eye), frame:PointToObjectSpace(goal)
	local way, half = to - from, size / 2
	local first, last = 0, 1
	for _, line in
		{
			Vector3.new(from.X, way.X, half.X),
			Vector3.new(from.Y, way.Y, half.Y),
			Vector3.new(from.Z, way.Z, half.Z),
		}
	do
		local at, along, reach = line.X, line.Y, line.Z
		if math.abs(along) < 1e-6 then
			if math.abs(at) > reach then
				return false
			end
		else
			local a, b = (-reach - at) / along, (reach - at) / along
			first = math.max(first, math.min(a, b))
			last = math.min(last, math.max(a, b))
			if first > last then
				return false
			end
		end
	end
	return true
end

-- Is a part between an eye and a hero, head, feet or sides? The hero is seen, not only the hat.
function NearWall.Covers(frame: CFrame, size: Vector3, eye: Vector3, goal: Vector3): boolean
	local way = goal - eye
	local side = Vector3.new(-way.Z, 0, way.X)
	side = if side.Magnitude > 1e-3 then side.Unit * WALL.Beside else Vector3.xAxis * WALL.Beside
	return NearWall.Crosses(frame, size, eye, goal)
		or NearWall.Crosses(frame, size, eye, goal + side)
		or NearWall.Crosses(frame, size, eye, goal - side)
		or NearWall.Crosses(frame, size, eye, goal - Vector3.new(0, WALL.Feet, 0))
end

-- Is a part in the hero's way on foot: rock, what hangs over open floor, or the heart stone, but not a lamp? In the stage's own
-- space.
function NearWall.Blocks(
	state: State,
	id: GridId,
	name: string,
	frame: CFrame,
	size: Vector3,
	eye: Vector3,
	goal: Vector3
): boolean
	return NearWall.Covers(frame, size, eye, goal)
		and (
			name == ROOF
			or name == STOREY
			or (name == LIT and size.Y >= WALL.Stone)
			or not openAt(state, id, frame.Position.X, frame.Position.Z)
		)
end

-- Which parts of the cavern's land, or its floors', are in the way: `goal` is the hero's head on foot, nil from above
local function look(land: Instance, state: State, id: GridId, origin: Vector3, eye: Vector3, goal: Vector3?)
	local floor = Inside.Level(id)
	for _, part in land:GetDescendants() do
		if
			not part:IsA("BasePart")
			or part.Transparency >= 1 -- the roof, from above
			or (goal == nil and part.Name == STOREY) -- what is seen from above lies on it
			or math.max(part.Size.X, part.Size.Z) > WALL.Roof
			or part.Position.Y - origin.Y + part.Size.Magnitude / 2 < floor + WALL.Low
		then
			continue
		end
		if goal then
			if NearWall.Blocks(state, id, part.Name, part.CFrame - origin, part.Size, eye - origin, goal - origin) then
				hiding[part] = true
			end
		elseif NearWall.Hides(state, id, part.CFrame - origin, part.Size, eye - origin) then
			hiding[part] = true
		end
	end
end

-- Every frame in a cavern. `lands` are the models its land and its floors' are drawn in, as far as they are there.
function NearWall.Step(
	dt: number,
	lands: { Instance },
	state: State,
	id: GridId,
	origin: Vector3,
	eye: Vector3,
	goal: Vector3?
)
	waited += dt
	if #lands == 0 then
		table.clear(hiding)
	elseif
		waited >= WALL.Still
		or (
			waited >= WALL.Every
			and ((eye - lookedFrom).Magnitude > 0.5 or ((goal or Vector3.zero) - lookedAt).Magnitude > 0.5)
		)
	then
		-- Standing still only the digging changes what is in the way
		waited = 0
		lookedFrom, lookedAt = eye, goal or Vector3.zero
		table.clear(hiding)
		for _, land in lands do
			look(land, state, id, origin, eye, goal)
		end
		for part in hiding do
			faded[part] = faded[part] or 0
		end
	end
	local share = 1 - math.exp(-dt * WALL.Glide)
	local clear = if goal then WALL.Clear else WALL.ClearAbove
	for part, now in faded do
		local wanted = if hiding[part] then clear else 0
		local new = now + (wanted - now) * share
		if wanted == 0 and new < 0.02 then
			part.LocalTransparencyModifier = 0
			faded[part] = nil
		else
			part.LocalTransparencyModifier = new
			faded[part] = new
		end
	end
end

-- All of the rock is solid again
function NearWall.Clear()
	for part in faded do
		part.LocalTransparencyModifier = 0
	end
	table.clear(faded)
	table.clear(hiding)
	waited = math.huge
end

return table.freeze(NearWall)
