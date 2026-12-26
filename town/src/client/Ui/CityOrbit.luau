--!strict
-- The free camera over an open district: a city seen aslant, turned all the way round, tilted, slid over hills and
-- terraces, and zoomed from street level to the whole district. Pure: state, goals, smoothing and limits, and where the
-- eye stands. Everything is measured in body units from the centre of the body part that carries the grid, in that
-- part's own axes, so it works on any host of any size, however the part is turned in the world: Ui/CityCamera puts the
-- answer into the world. No Roblox services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)

local CityMath = require(script.Parent.CityMath)

type GridId = GridConfig.GridId

local CityOrbit = {}

local RULES = CityUiConfig.Orbit
local CELL = GridConfig.Cell

-- The screen, in the camera's own pixels.
export type Screen = {
	Size: Vector2, -- of the viewport
	Center: Vector2, -- the middle of the part that panels leave free
	Free: Vector2, -- and its size
	Scale: number, -- camera pixels for one layout pixel
}

-- How the camera stands: degrees and body units. Yaw 0 looks from the front of the body part (-Z) to its back.
-- Rise: how much higher than Target it looks. Zooming at a place on a steep mountain needs it for a while (pin); it goes
-- away as the view slides.
export type Aim = { Yaw: number, Pitch: number, Distance: number, Pan: Vector2, Rise: number? }

-- A place that zooming keeps at a pixel, and the goal it left: anything else that moves the view forgets it.
export type Held = { Place: Vector3, Pixel: Vector2, Goal: Aim }

export type Orbit = {
	Id: GridId,
	Screen: Screen,
	Goal: Aim, -- where it wants to be
	Now: Aim, -- where it is, gliding after
	OwnTilt: boolean, -- the player has tilted it, so zooming leaves the tilt alone
	Touched: boolean, -- the player has zoomed, so a new screen size keeps the distance
	Near: number, -- street level
	Far: number, -- the whole district and what lies around it
	First: number, -- as it opens
	Work: number, -- the distance to put things on cells from, and the tilt PitchFirst with it
	-- How much steeper and nearer than Now asks for the eye stands because something is in its way (Clear), gliding too
	Eased: { Lift: number, Pull: number }?,
	Held: Held?, -- what the last zoom held, for the next one at the same place of the screen
	Roof: ((x: number, z: number) -> number)?, -- how high a building stands over the ground there, in body units
	Shape: ((x: number, z: number) -> number)?, -- the same as a pointer meets it, without the empty corners of its box
}

-- Two fingers: what they have done since they came down.
export type Fingers = { Twist: number, Turning: boolean }

-- The ground ---------------------------------------------------------------------------------------------------------

-- Where a place lies in the grid: columns and rows from the outer corner of cell 1 (also beside the grid), and which
-- terrace it is on.
local function cellsAt(id: GridId, x: number, z: number): (number, number, number)
	local grid = GridConfig.Grids[id]
	local column = (x - grid.Center.X) / CELL + grid.Columns / 2
	local along = z - grid.Center.Z + grid.Rows * CELL / 2
	local shelf = grid.Shelf
	if shelf == nil then
		return column, along / CELL, 0
	end
	local long = shelf.Rows * CELL + shelf.Out
	local step = math.clamp(along // long, 0, math.ceil(grid.Rows / shelf.Rows) - 1)
	return column, step * shelf.Rows + math.clamp((along - step * long) / CELL, 0, shelf.Rows), step
end

-- How high the ground lies at a place, hills and terraces as they are. Beside the grid: as at its nearest edge.
function CityOrbit.Ground(id: GridId, x: number, z: number): number
	local grid = GridConfig.Grids[id]
	local beside, along, step = cellsAt(id, x, z)
	local column: number, row: number = math.clamp(beside, 0, grid.Columns), math.clamp(along, 0, grid.Rows)
	local shelf = grid.Shelf
	local drop: number = if shelf then shelf.Drop * step else 0
	return CityMath.Level(id) - drop + Grid.Rise(id, column + 0.5, row + 0.5)
end

-- How far below the first terrace the camera looks when the view is `z` along the deck. Each terrace is looked at on
-- its own ground; over a brink the view sinks or climbs within a few cells (smoothly, so nothing jumps).
local function sunk(id: GridId, z: number): number
	local grid = GridConfig.Grids[id]
	local shelf = grid.Shelf
	if shelf == nil then
		return 0
	end
	local along = z - grid.Center.Z + grid.Rows * CELL / 2
	local long, reach = shelf.Rows * CELL + shelf.Out, RULES.BrinkCells * CELL
	local level = 0
	for brink = 1, math.ceil(grid.Rows / shelf.Rows) - 1 do
		local share = math.clamp((along - (brink * long - shelf.Out / 2 - reach)) / (reach * 2), 0, 1)
		level += share * share * (3 - 2 * share)
	end
	return shelf.Drop * level
end

-- The place the camera looks at when the view has slid `pan` from the middle of the grid: on the level ground, under
-- the hills. A camera that climbed every hill would rise and sink as it slides, and seen from low down the land would
-- run away under the finger. Up a mountain it does climb, smoothly (CityMath.Climb).
function CityOrbit.Target(id: GridId, pan: Vector2): Vector3
	local middle = CityMath.Middle(id)
	local x, z = middle.X + pan.X, middle.Z + pan.Y
	return Vector3.new(x, CityMath.Level(id) - sunk(id, z) + CityMath.Climb(id, x, z), z)
end

-- What the camera of an aim looks at.
function CityOrbit.Looked(orbit: Orbit, aim: Aim?): Vector3
	local at: Aim = aim or orbit.Now
	return CityOrbit.Target(orbit.Id, at.Pan) + Vector3.new(0, at.Rise or 0, 0)
end

-- Limits -------------------------------------------------------------------------------------------------------------

local function focal(screen: Screen): number
	return screen.Size.Y / 2 / math.tan(math.rad(RULES.FieldOfView) / 2)
end

-- The tilt the camera takes by itself: low among the houses, steeper from far away.
function CityOrbit.Tilt(orbit: Orbit, distance: number): number
	local function share(from: number, to: number): number
		return if to > from then math.clamp(math.log(distance / from) / math.log(to / from), 0, 1) else 0
	end
	if GridConfig.Grids[orbit.Id].Roof then
		return RULES.Under.First + (RULES.Under.Far - RULES.Under.First) * share(orbit.Near, orbit.Far)
	elseif distance <= orbit.Work then
		return RULES.PitchNear + (RULES.PitchFirst - RULES.PitchNear) * share(orbit.Near, orbit.Work)
	end
	return RULES.PitchFirst + (RULES.PitchFar - RULES.PitchFirst) * share(math.max(orbit.Work, orbit.First), orbit.Far)
end

-- Whether a mountain and what stands on it, and the corners of the grid, are in the free part when all is to be seen,
-- whichever way the view is turned.
local function fits(orbit: Orbit): boolean
	local screen, id = orbit.Screen, orbit.Id
	local middle, half = CityMath.Middle(id)
	local places = { Vector3.new(middle.X, CityOrbit.Ground(id, middle.X, middle.Z) + RULES.Peak, middle.Z) }
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local px, pz = middle.X + x * half.X, middle.Z + z * half.Y
			table.insert(places, Vector3.new(px, CityOrbit.Ground(id, px, pz), pz))
		end
	end
	for yaw = 0, 315, 45 do
		local aim: Aim = { Yaw = yaw, Pitch = RULES.PitchFar, Distance = orbit.Far, Pan = Vector2.zero }
		local frame = CityOrbit.Frame(orbit, aim)
		for _, place in places do
			local seen = CityOrbit.Pixel(orbit, frame, place)
			if
				seen == nil
				or math.abs(seen.X - screen.Center.X) > screen.Free.X / 2
				or math.abs(seen.Y - screen.Center.Y) > screen.Free.Y / 2
			then
				return false
			end
		end
	end
	return true
end

-- From how far a cell in the middle of the view is so many layout pixels wide.
local function distanceAt(screen: Screen, pixels: number): number
	return CELL * focal(screen) / (pixels * screen.Scale)
end

local function measure(orbit: Orbit)
	local screen = orbit.Screen
	local _, half = CityMath.Middle(orbit.Id)
	local tangent = math.tan(math.rad(RULES.FieldOfView) / 2)
	-- A house fills a share of the picture's height
	orbit.Near = RULES.HouseCells * CELL / RULES.HouseShare / (2 * tangent)
	-- All of the grid, whichever way it is turned, with room around it
	local least = math.max(120, math.min(screen.Free.X, screen.Free.Y))
	orbit.Far = math.max(orbit.Near * 2, half.Magnitude * RULES.Around / (tangent * least / screen.Size.Y))
	if CityMath.Tallest(orbit.Id) > RULES.HillMost then
		for _ = 1, 12 do
			if fits(orbit) then
				break
			end
			orbit.Far *= 1.06
		end
	end
	local short = math.min(screen.Size.X, screen.Size.Y) / screen.Scale
	local pixels = math.clamp(short * RULES.FirstShare, RULES.FirstLeast, RULES.FirstMost)
	orbit.Work = math.clamp(distanceAt(screen, RULES.HandPixels), orbit.Near * 1.1, orbit.Far * 0.7)
	orbit.First = math.clamp(distanceAt(screen, pixels), orbit.Near, orbit.Far * 0.92)
end

local function limit(orbit: Orbit)
	local goal = orbit.Goal
	local _, half = CityMath.Middle(orbit.Id)
	goal.Distance = math.clamp(goal.Distance, orbit.Near, orbit.Far)
	goal.Pitch = math.clamp(
		if orbit.OwnTilt then goal.Pitch else CityOrbit.Tilt(orbit, goal.Distance),
		RULES.PitchMin,
		if GridConfig.Grids[orbit.Id].Roof then RULES.Under.Most else RULES.PitchMax
	)
	goal.Pan = Vector2.new(math.clamp(goal.Pan.X, -half.X, half.X), math.clamp(goal.Pan.Y, -half.Y, half.Y))
end

-- Where the eye stands -----------------------------------------------------------------------------------------------

-- From what is looked at to the eye.
local function away(yaw: number, pitch: number): Vector3
	local turn, tilt = math.rad(yaw), math.rad(pitch)
	return Vector3.new(math.sin(turn) * math.cos(tilt), math.sin(tilt), -math.cos(turn) * math.cos(tilt))
end

local function inBox(eye: Vector3, box: CityUiConfig.Box, room: number): boolean
	return eye.X > box.Low.X - room
		and eye.X < box.High.X + room
		and eye.Y > box.Low.Y - room
		and eye.Y < box.High.Y + room
		and eye.Z > box.Low.Z - room
		and eye.Z < box.High.Z + room
end

local function inBody(id: GridId, eye: Vector3): boolean
	for _, box in RULES.Body[id] or {} do
		if inBox(eye, box, RULES.Clear) then
			return true
		end
	end
	return false
end

-- Whether the eye is in the ground of the grid, or in a roof; `bare`: roofs don't count.
local function inGround(orbit: Orbit, eye: Vector3, bare: boolean?): boolean
	local id = orbit.Id
	local grid = GridConfig.Grids[id]
	local column, row = cellsAt(id, eye.X, eye.Z)
	if column < -1 or column > grid.Columns + 1 or row < -1 or row > grid.Rows + 1 then
		return false
	end
	local floor = CityOrbit.Ground(id, eye.X, eye.Z)
	local roof = orbit.Roof
	if roof and not bare then
		floor += math.max(0, roof(eye.X, eye.Z))
	end
	return eye.Y < floor + RULES.Clear
end

-- Whether a mountain stands between the eye and what it looks at. Close to that place the ground is let be: a slope
-- starts there.
local function hidden(id: GridId, eye: Vector3, target: Vector3): boolean
	for step = 0, 5 do
		local at = eye + (target - eye) * (step * RULES.SightMost / 5)
		if at.Y < CityOrbit.Ground(id, at.X, at.Z) then
			local column, row = cellsAt(id, at.X, at.Z)
			local grid = GridConfig.Grids[id]
			if column > 0 and column < grid.Columns and row > 0 and row < grid.Rows then
				return true
			end
		end
	end
	return false
end

-- The lowest tilt from `low` on at which the eye, `far` from the target, is out of `blocked`.
local function lowestFree(target: Vector3, yaw: number, low: number, far: number, blocked: (Vector3) -> boolean): number
	local high = RULES.PitchOver
	for _ = 1, 20 do
		local middle = (low + high) / 2
		if blocked(target + away(yaw, middle) * far) then
			low = middle
		else
			high = middle
		end
	end
	return high
end

-- The tilt and the distance at which the eye is clear of the ground, of roofs and of the golem's own stone beside the
-- deck: pulled in before the stone, lifted over the ground. Nothing changes where the way is free.
function CityOrbit.Clear(orbit: Orbit, aim: Aim): (number, number)
	local target = CityOrbit.Looked(orbit, aim)
	local pitch, distance = aim.Pitch, aim.Distance
	local id = orbit.Id
	local function eye(tilt: number, far: number): Vector3
		return target + away(aim.Yaw, tilt) * far
	end
	local function lifted(low: number, far: number, blocked: (Vector3) -> boolean): number
		return lowestFree(target, aim.Yaw, low, far, blocked)
	end
	local function ground(at: Vector3): boolean
		return inGround(orbit, at)
	end
	local function body(at: Vector3): boolean
		return inBody(id, at)
	end
	local mountain = CityMath.Tallest(id) > RULES.HillMost and GridConfig.Grids[id].Shelf == nil
	for _ = 1, 3 do
		local fine = true
		if mountain and hidden(id, eye(pitch, distance), target) then
			-- Over the peak: the view tips until it sees the slope behind it
			fine = false
			pitch = lifted(pitch, distance, function(at: Vector3): boolean
				return hidden(id, at, target)
			end)
		end
		if body(eye(pitch, distance)) then
			fine = false
			-- Pulled in, but not into the street: from there on it goes up along the stone
			local near, far = math.min(distance, orbit.Near * RULES.PullMost), distance
			if body(eye(pitch, near)) then
				pitch, distance = lifted(pitch, near, body), near
			else
				for _ = 1, 20 do
					local middle = (near + far) / 2
					if body(eye(pitch, middle)) then
						far = middle
					else
						near = middle
					end
				end
				distance = near
			end
		end
		if ground(eye(pitch, distance)) then
			fine = false
			pitch = lifted(pitch, distance, ground)
			if ground(eye(pitch, distance)) then
				-- So near that not even from straight above it is over the roofs: further away, then
				local over = eye(pitch, distance)
				local high = CityOrbit.Ground(id, over.X, over.Z)
					+ (if orbit.Roof then math.max(0, orbit.Roof(over.X, over.Z)) else 0)
				distance = math.max(distance, (high + RULES.Clear * 1.01 - target.Y) / math.sin(math.rad(pitch)))
			end
		end
		if fine then
			break
		end
	end
	return pitch, distance
end

-- How many degrees higher than at its place the camera looks: none from the tilt it opens with on, most when lowest.
function CityOrbit.Lift(pitch: number): number
	return RULES.Lift * math.clamp((RULES.PitchFirst - pitch) / (RULES.PitchFirst - RULES.PitchMin), 0, 1)
end

-- The camera for an aim, in the axes of the grid's body part and in body units. What is looked at lies in the middle
-- of the free part of the screen, or below it when the camera is tilted low (Lift).
function CityOrbit.Frame(orbit: Orbit, aim: Aim?): CFrame
	local at: Aim = aim or orbit.Now
	local screen = orbit.Screen
	local target = CityOrbit.Looked(orbit, at)
	local eased = orbit.Eased
	local pitch, distance: number
	if aim == nil and eased then
		pitch, distance = math.min(at.Pitch + eased.Lift, RULES.PitchOver), at.Distance * eased.Pull
		local function ground(place: Vector3): boolean
			return inGround(orbit, place, true)
		end
		if ground(target + away(at.Yaw, pitch) * distance) then
			-- On its way it still stays over the land. Roofs begin all at once: over those it glides, or the view would leap
			pitch = lowestFree(target, at.Yaw, pitch, distance, ground)
		end
	else
		pitch, distance = CityOrbit.Clear(orbit, at)
	end
	local eye = target + away(at.Yaw, pitch) * distance
	-- Tilted low, it looks over what it stands before, and the sky comes into the picture
	local back = away(at.Yaw, pitch - CityOrbit.Lift(pitch))
	local right = Vector3.new(-math.cos(math.rad(at.Yaw)), 0, -math.sin(math.rad(at.Yaw)))
	local up = back:Cross(right)
	local perPixel = distance / focal(screen)
	local beside = screen.Center - screen.Size / 2
	return CFrame.fromMatrix(eye - right * (beside.X * perPixel) + up * (beside.Y * perPixel), right, up, back)
end

CityOrbit.FieldOfView = RULES.FieldOfView

-- Between the screen and the ground -----------------------------------------------------------------------------------

-- The ray of a pixel: where it starts and which way it goes.
function CityOrbit.Ray(orbit: Orbit, frame: CFrame, pixel: Vector2): (Vector3, Vector3)
	local screen = orbit.Screen
	local way = Vector3.new(pixel.X - screen.Size.X / 2, screen.Size.Y / 2 - pixel.Y, -focal(screen)).Unit
	local along: Vector3 = frame:VectorToWorldSpace(way)
	return frame.Position, along
end

-- Where a place is seen on the screen; nil behind the camera.
function CityOrbit.Pixel(orbit: Orbit, frame: CFrame, place: Vector3): Vector2?
	local screen = orbit.Screen
	local seen = frame:PointToObjectSpace(place)
	if seen.Z > -1e-4 then
		return nil
	end
	local size = focal(screen) / -seen.Z
	return Vector2.new(screen.Size.X / 2 + seen.X * size, screen.Size.Y / 2 - seen.Y * size)
end

-- The ground under a pixel as the camera of `aim` sees it. A pixel that shows the sky, or ground far away beside the
-- district, gives a place no further than `reach` from what the camera looks at, so that nothing leaps.
function CityOrbit.Under(orbit: Orbit, aim: Aim, pixel: Vector2): Vector3
	local id = orbit.Id
	local grid = GridConfig.Grids[id]
	local frame = CityOrbit.Frame(orbit, aim)
	local from, along = CityOrbit.Ray(orbit, frame, pixel)
	local target = CityOrbit.Looked(orbit, aim)
	local found: Vector3? = nil
	local hit = CityMath.Hit(id, from, along, false)
	if hit then
		-- On the grid exactly, hills and all; beside it the ground goes on level
		local shelf = grid.Shelf
		local step = if shelf then math.clamp(hit.Y // shelf.Rows, 0, math.ceil(grid.Rows / shelf.Rows) - 1) else 0
		local x = grid.Center.X + (hit.X - grid.Columns / 2) * CELL
		local z = grid.Center.Z - grid.Rows * CELL / 2 + hit.Y * CELL + (if shelf then step * shelf.Out else 0)
		local high = CityMath.Level(id)
			- (if shelf then shelf.Drop * step else 0)
			+ Grid.Rise(id, hit.X + 0.5, hit.Y + 0.5)
		found = Vector3.new(x, high, z)
	end
	local reach = aim.Distance * RULES.Reach
	if found == nil then
		local flat = Vector3.new(along.X, 0, along.Z)
		found = target + (if flat.Magnitude > 1e-4 then flat.Unit else Vector3.zero) * reach
	end
	local way = (found :: Vector3) - target
	local level = Vector3.new(way.X, 0, way.Z)
	if level.Magnitude > reach then
		level = level.Unit * reach
		return Vector3.new(target.X + level.X, target.Y, target.Z + level.Z)
	end
	return found :: Vector3
end

local level: (orbit: Orbit, pixels: Vector2) -> number

-- Slides the goal so that `place` on the ground is seen at `pixel`; `plain` is how far a finger's way would slide it over
-- level ground, in body units. Where the ground slopes the camera rises and sinks
-- as it slides, and a low ray then meets the ground quite elsewhere: so the way is found as Newton would, by trying.
local function bring(orbit: Orbit, place: Vector3, pixel: Vector2, plain: number)
	local goal = orbit.Goal
	-- Sliding on, the camera comes back to its height over the land
	goal.Rise = (goal.Rise or 0) * math.exp(-plain / (RULES.RiseCells * CELL))
	local trial: Aim = table.clone(goal)
	local function miss(pan: Vector2): Vector2
		trial.Pan = pan
		local seen = CityOrbit.Under(orbit, trial, pixel)
		return Vector2.new(place.X - seen.X, place.Z - seen.Z)
	end
	local pan = goal.Pan
	local off = miss(pan)
	local asked = off
	local target = CityOrbit.Target(orbit.Id, pan)
	local small, nudge = CELL / 4000, CELL / 4
	for _ = 1, 6 do
		if off.Magnitude < small then
			break
		end
		local x, z = miss(pan + Vector2.new(nudge, 0)), miss(pan + Vector2.new(0, nudge))
		local a, b = (x.X - off.X) / nudge, (z.X - off.X) / nudge
		local c, d = (x.Y - off.Y) / nudge, (z.Y - off.Y) / nudge
		local size = a * d - b * c
		-- On level ground the view slides as far as the place is off
		local step = if math.abs(size) > 0.05
			then Vector2.new(-(d * off.X - b * off.Y) / size, -(a * off.Y - c * off.X) / size)
			else off
		local most = goal.Distance * RULES.Reach
		if step.Magnitude > most then
			step = step.Unit * most
		end
		local better = false
		for _ = 1, 4 do
			local there = miss(pan + step)
			if there.Magnitude < off.Magnitude then
				pan, off, better = pan + step, there, true
				break
			end
			step /= 2
		end
		if not better then
			break
		end
	end
	if pan == goal.Pan and plain > 0 and off.Magnitude > small then
		-- Over the brink of a terrace the camera sinks faster than it slides, and nothing stays under the finger: then
		-- the view goes as far as it would over level ground, so that a finger can always slide it on
		pan += if off.Magnitude > plain then off.Unit * plain else off
	elseif plain > 0 and asked.Magnitude > small and CityMath.Climb(orbit.Id, target.X, target.Z) > 0 then
		-- Over the brow of a mountain the view tips while it slides, and the brow would stay under the finger for ever
		local way = asked.Unit
		if (pan - goal.Pan):Dot(way) < plain * RULES.BrowLeast then
			pan = goal.Pan + way * plain * RULES.BrowSlide
		end
	end
	goal.Pan = pan
	limit(orbit)
end

-- How far a way over the screen is over level ground, roughly: for where nothing better can be found.
function level(orbit: Orbit, pixels: Vector2): number
	local goal = orbit.Goal
	return pixels.Magnitude * goal.Distance / focal(orbit.Screen) / math.sin(math.rad(goal.Pitch))
end

-- What the player does ---------------------------------------------------------------------------------------------------

function CityOrbit.new(id: GridId, screen: Screen): Orbit
	local first: Aim = {
		Yaw = RULES.First[id] or RULES.Turned,
		Pitch = if GridConfig.Grids[id].Roof then RULES.Under.First else RULES.PitchFirst,
		Distance = 1,
		Pan = Vector2.zero,
	}
	local orbit: Orbit = {
		Id = id,
		Screen = screen,
		Goal = first,
		Now = table.clone(first),
		OwnTilt = false,
		Touched = false,
		Near = 1,
		Far = 2,
		First = 1,
		Work = 1,
		Eased = nil,
		Held = nil,
		Roof = nil,
		Shape = nil,
	}
	measure(orbit)
	orbit.Goal.Distance = orbit.First
	limit(orbit)
	orbit.Now = table.clone(orbit.Goal)
	return orbit
end

-- A new size of the screen, or of its free part. Until the player has zoomed the view stays as it opens.
function CityOrbit.SetScreen(orbit: Orbit, screen: Screen)
	orbit.Screen = screen
	orbit.Held = nil -- its pixel is another one now
	measure(orbit)
	if not orbit.Touched then
		orbit.Goal.Distance = orbit.First
	end
	limit(orbit)
end

-- Turns and tilts, in degrees. Tilting makes the tilt the player's own.
function CityOrbit.Turn(orbit: Orbit, yaw: number, pitch: number)
	local goal = orbit.Goal
	goal.Yaw += yaw
	if pitch ~= 0 then
		orbit.OwnTilt = true
		goal.Pitch += pitch
	end
	limit(orbit)
end

-- The yaw that looks north over a district, and how far the view is turned from it (-180..180).
function CityOrbit.North(id: GridId): number
	return RULES.North[id] or 0
end

function CityOrbit.Heading(orbit: Orbit, aim: Aim?): number
	return (((aim or orbit.Goal).Yaw - CityOrbit.North(orbit.Id)) + 180) % 360 - 180
end

-- Back to north, the nearest way round, and to the tilt the camera takes by itself.
function CityOrbit.FaceNorth(orbit: Orbit)
	orbit.Goal.Yaw -= CityOrbit.Heading(orbit)
	orbit.OwnTilt = false
	limit(orbit)
end

-- An eighth of the way round, to the next of the eight headings: 1 to the right, -1 to the left.
function CityOrbit.Eighth(orbit: Orbit, direction: number)
	local goal = orbit.Goal
	local from = (goal.Yaw - CityOrbit.North(orbit.Id)) / 45
	local to = if direction > 0 then math.floor(from + 1e-3) + 1 else math.ceil(from - 1e-3) - 1
	goal.Yaw = CityOrbit.North(orbit.Id) + to * 45
end

-- Sets the distance `factor` times what it is seen from. Where the golem's stone has pulled the eye in, coming nearer
-- starts from there: else the first turns of the wheel would do nothing.
local function approach(orbit: Orbit, factor: number)
	local goal = orbit.Goal
	local from = goal.Distance
	if factor < 1 then
		local _, seen = CityOrbit.Clear(orbit, goal)
		from = math.min(from, seen)
	end
	goal.Distance = math.clamp(from * factor, orbit.Near, orbit.Far)
	orbit.Touched = true
	limit(orbit)
end

-- Has the goal see `place` at `pixel`, with the eye about `far` from it. Every eye on the line through the pixel does that;
-- the one is taken at which the camera looks at the land as it does by itself (CityOrbit.Target), if there is one no more
-- than `most` nearer or further. On a mountain steeper than the look there may be none, or one far off that the view
-- would leap to: then the one that comes closest, and Rise is what is missing.
local function pin(orbit: Orbit, place: Vector3, pixel: Vector2, far: number, most: number)
	local goal = orbit.Goal
	local best: Aim?, bestOff = nil, math.huge
	local trial: Aim = table.clone(goal)
	-- More than once, because the eye makes way for land and roofs (Clear) otherwise from another place
	for _ = 1, 4 do
		local frame = CityOrbit.Frame(orbit, trial)
		local _, along = CityOrbit.Ray(orbit, frame, pixel)
		local toEye = frame.Position - CityOrbit.Looked(orbit, trial)
		local function looked(length: number): Vector3
			return place - along * length - toEye
		end
		local middle = CityMath.Middle(orbit.Id)
		local function over(length: number): number
			local at = looked(length)
			return at.Y - CityOrbit.Target(orbit.Id, Vector2.new(at.X - middle.X, at.Z - middle.Z)).Y
		end
		local length: number, least: number = far, math.abs(over(far))
		-- From the middle outwards: the first change of sign is the nearest place where nothing is missing
		local steps = 16
		local low, high = over(far), over(far)
		for count = 1, steps do
			local wide = most * count / steps
			local a: number, b: number = over(far - wide), over(far + wide)
			local from: number?, to = nil, 0
			if (a < 0) ~= (low < 0) then
				from, to = far - wide, far - wide + most / steps
			elseif (b < 0) ~= (high < 0) then
				from, to = far + wide, far + wide - most / steps
			end
			if from then
				local one, other = from :: number, to
				local below = over(one) < 0
				for _ = 1, 24 do
					local half = (one + other) / 2
					if (over(half) < 0) == below then
						one = half
					else
						other = half
					end
				end
				length, least = one, 0
				break
			end
			if math.abs(a) < least then
				length, least = far - wide, math.abs(a)
			end
			if math.abs(b) < least then
				length, least = far + wide, math.abs(b)
			end
			low, high = a, b
		end
		local at = looked(length)
		trial = table.clone(goal)
		trial.Pan, trial.Rise = Vector2.new(at.X - middle.X, at.Z - middle.Z), over(length)
		local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, trial), place)
		local off = if seen then (seen - pixel).Magnitude else math.huge
		if off < bestOff then
			best, bestOff = trial, off
		end
		if off < 0.005 then
			break
		end
	end
	if best then
		goal.Pan, goal.Rise = best.Pan, best.Rise
	end
end

-- What a pixel shows, houses and all, where the ground at `found` is seen or would be behind them. The view tips as it
-- comes nearer, and a roof then moves a good way against the ground behind it: so the roof itself must be held.
local function touched(orbit: Orbit, aim: Aim, pixel: Vector2, found: Vector3): Vector3
	local roof = orbit.Shape or orbit.Roof
	if roof == nil then
		return found
	end
	local id = orbit.Id
	local from, along = CityOrbit.Ray(orbit, CityOrbit.Frame(orbit, aim), pixel)
	local length = (found - from):Dot(along)
	if (from + along * length - found).Magnitude > CELL / 2 then
		-- The sky, or land too far away: the ground there was only made up, but a house may still stand before it
		length = aim.Distance + RULES.RoofCells / 2 * CELL
	end
	local function built(far: number): boolean
		local at = from + along * far
		local high = roof(at.X, at.Z)
		return high > 0 and at.Y <= CityOrbit.Ground(id, at.X, at.Z) + high
	end
	-- Back from the ground towards the eye: the last house on the way is the one that is seen
	local step = CELL / 4
	local first: number? = nil
	for count = 1, RULES.RoofCells * 4 do
		local far = length - count * step
		if far <= 0 then
			break
		elseif built(far) then
			first = far
		end
	end
	if first == nil then
		return found
	end
	local inside, free = first, math.max(0, first - step)
	for _ = 1, 8 do
		local middle = (inside + free) / 2
		if built(middle) then
			inside = middle
		else
			free = middle
		end
	end
	return from + along * inside
end

-- From what the camera looks at to `held`, over level ground.
local function besideTarget(orbit: Orbit, held: Vector3): Vector2
	local target = CityOrbit.Target(orbit.Id, orbit.Goal.Pan)
	return Vector2.new(held.X - target.X, held.Z - target.Z)
end

local function sameAim(a: Aim, b: Aim): boolean
	return a.Yaw == b.Yaw
		and a.Pitch == b.Pitch
		and a.Distance == b.Distance
		and a.Pan == b.Pan
		and (a.Rise or 0) == (b.Rise or 0)
end

-- Nearer (below 1) or further away. What is seen at `at` stays there; without it, the middle of the free part.
function CityOrbit.Zoom(orbit: Orbit, factor: number, at: Vector2?)
	local goal = orbit.Goal
	if at == nil then
		approach(orbit, factor)
		goal.Rise = (goal.Rise or 0) / math.max(1, factor)
		return
	end
	local before = orbit.Held
	local place: Vector3, pixel: Vector2 = Vector3.zero, at
	if
		before
		and sameAim(before.Goal, goal)
		and (before.Pixel - at).Magnitude <= RULES.HoldPixels * orbit.Screen.Scale
	then
		-- One more turn of the wheel: what was zoomed at, even when a brow has come before it as the view tipped
		place, pixel = before.Place, before.Pixel
	else
		place = touched(orbit, goal, at, CityOrbit.Under(orbit, goal, at))
	end
	local pan, distance = goal.Pan, goal.Distance
	local beside = besideTarget(orbit, place)
	local eyeFar = (CityOrbit.Frame(orbit, goal).Position - place).Magnitude
	local _, stood = CityOrbit.Clear(orbit, goal)
	approach(orbit, factor)
	-- How far the view slides over level ground. The sky and land far away count as nearer than they are: the view would
	-- else fly to the edge of the district
	local most = distance * RULES.ZoomReach
	local far = beside.Magnitude > most
	goal.Pan = pan + (if far then beside.Unit * most else beside) * (1 - goal.Distance / distance)
	if not far then
		local share = if goal.Distance == distance then 1 else goal.Distance / stood
		pin(orbit, place, pixel, eyeFar * share, math.abs(distance - goal.Distance) * RULES.ZoomStray)
	end
	limit(orbit)
	orbit.Held = if far then nil else { Place = place, Pixel = pixel, Goal = table.clone(goal) }
end

-- A finger slid from one pixel to another: the ground under it comes along. Returns the pixels there was no room for.
function CityOrbit.Drag(orbit: Orbit, from: Vector2, to: Vector2): Vector2
	local goal = orbit.Goal
	local held = CityOrbit.Under(orbit, goal, from)
	local before = goal.Pan
	bring(orbit, held, to, level(orbit, to - from))
	local _, half = CityMath.Middle(orbit.Id)
	if goal.Pan == before then
		return to - from
	elseif math.abs(goal.Pan.X) < half.X and math.abs(goal.Pan.Y) < half.Y then
		return Vector2.zero
	end
	-- At the edge of the district: what the finger went further
	local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, goal), held)
	local rest = if seen then to - seen else Vector2.zero
	return if rest.Magnitude > (to - from).Magnitude then to - from else rest
end

-- The same from the middle of the free part, for keys, sticks and the edge of the screen.
function CityOrbit.Pan(orbit: Orbit, delta: Vector2): Vector2
	return CityOrbit.Drag(orbit, orbit.Screen.Center, orbit.Screen.Center + delta)
end

-- Two fingers moved: slid together, drawn apart or together, and twisted. A twist counts only once it is one: fingers
-- that go up or down together never run exactly side by side.
function CityOrbit.Fingers(): Fingers
	return { Twist = 0, Turning = false }
end

function CityOrbit.Pinch(orbit: Orbit, fingers: Fingers, a0: Vector2, b0: Vector2, a1: Vector2, b1: Vector2)
	local goal = orbit.Goal
	local before, after = (a0 + b0) / 2, (a1 + b1) / 2
	local held = CityOrbit.Under(orbit, goal, before)
	local far = besideTarget(orbit, held).Magnitude > goal.Distance * RULES.ZoomReach
	local zoomed = false
	local apart = far or not fingers.Turning -- zoomed first, then slid; a twist needs both at once
	local was, is = (b0 - a0).Magnitude, (b1 - a1).Magnitude
	local least = RULES.PinchApart * orbit.Screen.Scale
	if was > least and is > least then
		local turned = math.deg(math.atan2(b1.Y - a1.Y, b1.X - a1.X) - math.atan2(b0.Y - a0.Y, b0.X - a0.X))
		turned = (turned + 180) % 360 - 180
		if fingers.Turning then
			goal.Yaw -= turned
		else
			fingers.Twist += turned
			fingers.Turning = math.abs(fingers.Twist) > RULES.TwistFrom
		end
		if apart then
			zoomed = true
			CityOrbit.Zoom(orbit, was / is, before)
		else
			approach(orbit, was / is)
		end
	end
	if apart then
		CityOrbit.Drag(orbit, before, after)
		local kept = if zoomed then orbit.Held else nil
		if kept then
			-- The fingers took it along: the next move goes on with the same place
			kept.Pixel, kept.Goal = after, table.clone(goal)
		end
	else
		bring(orbit, held, after, level(orbit, after - before))
	end
end

-- Moves the view no further than it must to have a place of the grid well inside it: body units from the grid's
-- middle, as Aim.Pan. `share` of the free part, from its middle, is "well inside".
function CityOrbit.Show(orbit: Orbit, place: Vector2, share: number)
	local goal = orbit.Goal
	local screen = orbit.Screen
	local middle = CityMath.Middle(orbit.Id)
	local x, z = middle.X + place.X, middle.Z + place.Y
	local there = Vector3.new(x, CityOrbit.Ground(orbit.Id, x, z), z)
	local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, goal), there)
	if seen == nil then
		goal.Pan, goal.Rise = place, 0
		limit(orbit)
		return
	end
	local reach = screen.Free / 2 * share
	local wanted = Vector2.new(
		math.clamp(seen.X, screen.Center.X - reach.X, screen.Center.X + reach.X),
		math.clamp(seen.Y, screen.Center.Y - reach.Y, screen.Center.Y + reach.Y)
	)
	if (wanted - seen).Magnitude > 0.5 then
		bring(orbit, there, wanted, level(orbit, wanted - seen))
		local now = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, goal), there)
		if
			now == nil
			or math.abs(now.X - screen.Center.X) > reach.X + 2
			or math.abs(now.Y - screen.Center.Y) > reach.Y + 2
		then
			-- A terrace's brink lay in the way: then the place itself is looked at
			goal.Pan, goal.Rise = place, 0
			limit(orbit)
		end
	end
end

-- Slides the view until a place of the grid is seen `way` camera pixels from where it is now. Unlike Pan, which counts from
-- the middle of the view: up and down a mountain what lies elsewhere goes another way than the middle does.
function CityOrbit.Carry(orbit: Orbit, place: Vector2, way: Vector2)
	local middle = CityMath.Middle(orbit.Id)
	local x, z = middle.X + place.X, middle.Z + place.Y
	local there = Vector3.new(x, CityOrbit.Ground(orbit.Id, x, z), z)
	local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, orbit.Goal), there)
	if seen then
		bring(orbit, there, seen + way, level(orbit, way))
	end
end

-- Looks at a place of the grid, from `distance` if one is given.
function CityOrbit.LookAt(orbit: Orbit, place: Vector2, distance: number?)
	orbit.Goal.Pan, orbit.Goal.Rise = place, 0
	if distance then
		orbit.Goal.Distance = distance
	end
	limit(orbit)
	local middle = CityMath.Middle(orbit.Id)
	local x, z = middle.X + place.X, middle.Z + place.Y
	if CityMath.Climb(orbit.Id, x, z) > 0 then
		-- The camera looks at a mountain a little under its ground: the place itself comes to the middle
		bring(orbit, Vector3.new(x, CityOrbit.Ground(orbit.Id, x, z), z), orbit.Screen.Center, 0)
	end
end

-- Comes nearer until a cell in the middle of the view is so many layout pixels wide, if it is not yet.
function CityOrbit.Near(orbit: Orbit, pixels: number)
	local distance = distanceAt(orbit.Screen, pixels)
	if orbit.Goal.Distance > distance then
		orbit.Goal.Distance = distance
		orbit.Touched = true
		limit(orbit)
	end
end

-- All of the district and what lies around it.
function CityOrbit.Whole(orbit: Orbit)
	orbit.Goal.Pan, orbit.Goal.Rise = Vector2.zero, 0
	orbit.Goal.Distance = orbit.Far
	orbit.Touched = true
	limit(orbit)
end

function CityOrbit.IsWhole(orbit: Orbit): boolean
	return orbit.Goal.Distance >= orbit.Far * 0.98
end

-- How wide a cell in the middle of the view looks, in camera pixels.
function CityOrbit.CellPixels(orbit: Orbit, aim: Aim?): number
	return CELL * focal(orbit.Screen) / (aim or orbit.Goal).Distance
end

-- Where the eye has to be for Now, and the glide to it: what makes way for the golem's stone would else leap.
local function ease(orbit: Orbit, alpha: number)
	local now = orbit.Now
	local pitch, distance = CityOrbit.Clear(orbit, now)
	local lift, pull = pitch - now.Pitch, distance / now.Distance
	local eased = orbit.Eased
	if eased == nil or alpha >= 1 then
		orbit.Eased = { Lift = lift, Pull = pull }
		return
	end
	local quick = math.min(1, alpha * RULES.EaseQuick)
	eased.Lift += (lift - eased.Lift) * quick
	eased.Pull += (pull - eased.Pull) * quick
end

-- Glides towards the goal: `share` of the way that is left, 1 to be there at once.
function CityOrbit.Step(orbit: Orbit, share: number)
	local now, goal = orbit.Now, orbit.Goal
	local alpha = math.clamp(share, 0, 1)
	if alpha >= 1 then
		now.Yaw, now.Pitch, now.Distance, now.Pan = goal.Yaw, goal.Pitch, goal.Distance, goal.Pan
		now.Rise = goal.Rise
		ease(orbit, 1)
		return
	end
	now.Yaw += (goal.Yaw - now.Yaw) * alpha
	now.Pitch += (goal.Pitch - now.Pitch) * alpha
	-- While it zooms the view slides in step with the distance, not with the time: only so does the ground under the
	-- pointer stay there on the way, and not just at the end
	local before = now.Distance - goal.Distance
	now.Distance *= (goal.Distance / now.Distance) ^ alpha
	local left = if math.abs(before) > goal.Distance * 1e-4
		then math.clamp((now.Distance - goal.Distance) / before, 0, 1)
		else 1 - alpha
	now.Pan = goal.Pan:Lerp(now.Pan, left)
	local risen = goal.Rise or 0
	now.Rise = risen + ((now.Rise or 0) - risen) * left
	ease(orbit, alpha)
	if math.abs(goal.Yaw - now.Yaw) < 0.01 and math.abs(goal.Yaw) > 720 then
		-- Round and round: the numbers stay small
		local turns = (goal.Yaw // 360) * 360
		goal.Yaw -= turns
		now.Yaw -= turns
	end
end

-- There without a glide.
function CityOrbit.Settle(orbit: Orbit)
	CityOrbit.Step(orbit, 1)
end

return CityOrbit
