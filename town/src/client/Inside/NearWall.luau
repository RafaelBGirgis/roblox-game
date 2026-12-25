--!strict
-- Rock of a cavern that stands between the camera and what it looks at is seen through (HERO.md, "The two views"): from
-- above the near wall would hide the last streets before it, and behind the hero the camera would stand in the stone.
-- Works on whatever parts City/CavernLand has drawn, by where they are; only on this screen
-- (LocalTransparencyModifier), and everything is as it was after Clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Inside = require(Shared.Inside)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)

type State = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId

local WALL = InsideConfig.Above.NearWall
local ROCK = 48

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

local function cellAt(id: GridId, x: number, z: number): number?
	return Inside.CellAt(id, Vector3.new(x, Inside.Frame(id).Y, z))
end

-- Does a part of the rock hide open floor from an eye? All in the stage's own space. Only floor close behind the part
-- counts: further away the rock is a hill in the picture, not a wall before it.
function NearWall.Hides(state: State, id: GridId, frame: CFrame, size: Vector3, eye: Vector3): boolean
	local cells, floor = state.Land[id].Cells, Inside.Frame(id).Y
	local stands, hides = false, false -- in the rock, as a lamp or the heart's ribs do not; before open floor
	if size.X > WALL.Roof then
		return false
	end
	local half = size / 2
	local ups, deeps = along(size.Y), along(size.Z)
	for _, x in along(size.X) do
		for _, y in ups do
			for _, z in deeps do
				local at = frame * (Vector3.new(x, y, z) * half)
				local own = cellAt(id, at.X, at.Z)
				stands = stands or own == nil or string.byte(cells, own) == ROCK
				local high = at.Y - floor
				if not hides and high >= WALL.Low and eye.Y > at.Y + 1 then
					local way = at - eye
					local on = high / -way.Y
					if math.sqrt(way.X * way.X + way.Z * way.Z) * on <= WALL.Reach then
						local behind = cellAt(id, at.X + way.X * on, at.Z + way.Z * on)
						hides = behind ~= nil and string.byte(cells, behind) ~= ROCK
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

-- Which parts of the cavern's land are in the way: `goal` is the hero's head on foot, nil from above
local function look(land: Instance, state: State, id: GridId, origin: Vector3, eye: Vector3, goal: Vector3?)
	table.clear(hiding)
	local floor = Inside.Frame(id).Y
	for _, part in land:GetDescendants() do
		if
			not part:IsA("BasePart")
			or part.Size.X > WALL.Roof
			or part.Position.Y - origin.Y + part.Size.Magnitude / 2 < floor + WALL.Low
		then
			continue
		end
		if goal then
			if NearWall.Crosses(part.CFrame, part.Size, eye, goal) then
				local at = part.Position - origin
				local own = cellAt(id, at.X, at.Z)
				if own == nil or string.byte(state.Land[id].Cells, own) == ROCK then
					hiding[part] = true
				end
			end
		elseif NearWall.Hides(state, id, part.CFrame - origin, part.Size, eye - origin) then
			hiding[part] = true
		end
	end
	for part in hiding do
		faded[part] = faded[part] or 0
	end
end

-- Every frame in a cavern. `land` is the model its land is drawn in, as far as it is there.
function NearWall.Step(
	dt: number,
	land: Instance?,
	state: State,
	id: GridId,
	origin: Vector3,
	eye: Vector3,
	goal: Vector3?
)
	waited += dt
	if land == nil then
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
		look(land, state, id, origin, eye, goal)
	end
	local share = 1 - math.exp(-dt * WALL.Glide)
	for part, now in faded do
		local wanted = if hiding[part] then WALL.Clear else 0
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
