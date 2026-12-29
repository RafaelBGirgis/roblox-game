-- The city view's camera without Roblox: Ui/CityOrbit over every open district, at every angle and on every screen.
-- From the town folder: lune run tests/ui_orbit.luau, and with "mountain" over a shoulder and a crown that are one steep
-- mountain each; with "cavern" over the caverns inside the golem.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3

local MOUNTAIN, CAVERN = process.args[1] == "mountain", process.args[1] == "cavern"
if CAVERN then
	Loader.Caverns(true)
end
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local PEAK = 0.65
if MOUNTAIN then
	-- The crown: one hill as GridConfig has them. The shoulder: a cone with a flat top and a soft foot (below).
	GridConfig = table.clone(GridConfig)
	GridConfig.Hills = table.clone(GridConfig.Hills)
	GridConfig.Mountains = {} -- or they would be the land, and not these
	for _, id in { "LeftShoulder", "Crown" } do
		local grid = GridConfig.Grids[id]
		local wide, deep = grid.Columns / 2 - 1, grid.Rows / 2 - 1
		GridConfig.Hills[id] =
			{ { Column = (grid.Columns + 1) / 2, Row = (grid.Rows + 1) / 2, Wide = wide, Deep = deep, Up = PEAK } }
	end
	Loader.Replace("src/shared/Config/GridConfig.luau", GridConfig)
end
local CityUiConfig = Loader.Require("src/shared/Config/CityUiConfig.luau")
if MOUNTAIN then
	-- Shared/Grid as it is, only open to a Rise of our own
	local own = table.clone(Loader.Environment)
	own.script = { Parent = Loader.Shared }
	own.require = function(target)
		return Loader.Require(target.__path)
	end
	local path = "src/shared/Grid.luau"
	local source, count = string.gsub(fs.readFile(path), "return table%.freeze%(Grid%)", "return Grid")
	assert(count == 1, "Grid.luau ends otherwise now")
	Loader.Replace(path, luau.load(source, { debugName = path, environment = own, injectGlobals = true })())
end
local Grid = Loader.Require("src/shared/Grid.luau")
if MOUNTAIN then
	local rise, hill = Grid.Rise, GridConfig.Hills.LeftShoulder[1]
	function Grid.Rise(id, column, row)
		if id ~= "LeftShoulder" then
			return rise(id, column, row)
		end
		local far = math.sqrt(((column - hill.Column) / hill.Wide) ^ 2 + ((row - hill.Row) / hill.Deep) ^ 2)
		local share = math.clamp((1 - far) / 0.78, 0, 1)
		return PEAK * share * share * (1.75 - 0.75 * share * share)
	end
end
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
local CityOrbit = Loader.Require("src/client/Ui/CityOrbit.luau")
local RULES = CityUiConfig.Orbit
local CELL = GridConfig.Cell

local passed, failed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		if failed < 40 then
			print(`  failed: {what}`)
		end
	end
end

local DECKS = {}
for _, id in Grid.Ids do
	local kind = GridConfig.Grids[id].Kind
	if (kind == "Deck") ~= CAVERN and kind ~= "Cave" then
		table.insert(DECKS, id)
	end
end
check(#DECKS == 13, "all open districts and shelves, or all caverns with the floors over them")

-- Screens: the viewport, and the part that the panels of Ui/CityLayout leave free
local function screen(w, h, scale, left, top, right, bottom)
	local free = Vector2.new(w - left - right, h - top - bottom)
	return {
		Size = Vector2.new(w, h),
		Center = Vector2.new(left + free.X / 2, top + free.Y / 2),
		Free = free,
		Scale = scale,
	}
end
local SCREENS = {
	Phone = screen(844, 390, 1, 8, 44, 8, 60),
	Upright = screen(390, 844, 1, 4, 96, 4, 70),
	Tablet = screen(1180, 820, 1.2, 8, 56, 8, 84),
	Computer = screen(1920, 1080, 1.5, 10, 60, 10, 96),
}

local function eyeOf(orbit, aim)
	-- Before it is moved aside for the free part of the screen: where the rules for the eye are asked
	local pitch, distance = CityOrbit.Clear(orbit, aim)
	local turn, tilt = math.rad(aim.Yaw), math.rad(pitch)
	local away = Vector3.new(math.sin(turn) * math.cos(tilt), math.sin(tilt), -math.cos(turn) * math.cos(tilt))
	return CityOrbit.Target(orbit.Id, aim.Pan) + away * distance, pitch, distance
end

local function overGrid(id, x, z)
	local grid = GridConfig.Grids[id]
	return math.abs(x - grid.Center.X) <= grid.Columns * CELL / 2
		and math.abs(z - grid.Center.Z) <= grid.Rows * CELL / 2
end

-- One mountain ----------------------------------------------------------------------------------------------------------
if MOUNTAIN then
	-- Where a ray first meets the land, walked in tiny steps: the measure for what is picked
	local function firstOf(id, from, along)
		local grid = GridConfig.Grids[id]
		for far = 0, 8, 0.01 do
			local at = from + along * far
			if at.Y < grid.Center.Y - 0.01 then
				return nil
			end
			if overGrid(id, at.X, at.Z) and at.Y <= CityOrbit.Ground(id, at.X, at.Z) then
				return at
			end
		end
		return nil
	end
	local eyes, lifts, seenThere, asked, picks, level, slides, held = 0, 0, 0, 0, 0, 0, 0, 0
	for _, id in { "LeftShoulder", "Crown" } do
		local middle, half = CityMath.Middle(id)
		check(
			math.abs(CityOrbit.Ground(id, middle.X, middle.Z) - GridConfig.Grids[id].Center.Y - PEAK) < 0.03,
			`{id}: a peak in the middle`
		)
		local shape = CityOrbit.Target(id, Vector2.zero).Y - GridConfig.Grids[id].Center.Y
		check(shape > PEAK * 0.65 and shape < PEAK, `{id}: the camera climbs the mountain with the view: {shape}`)
		for name, view in SCREENS do
			if name == "Tablet" then
				continue
			end
			-- All of it, from the foot to a castle on the peak
			for yaw = 0, 345, 15 do
				local orbit = CityOrbit.new(id, view)
				orbit.Goal.Yaw = yaw
				CityOrbit.Whole(orbit)
				local frame = CityOrbit.Frame(orbit, orbit.Goal)
				local places = { Vector3.new(middle.X, CityOrbit.Ground(id, middle.X, middle.Z) + 0.3, middle.Z) }
				for _, x in { -1, 1 } do
					for _, z in { -1, 1 } do
						local px, pz = middle.X + x * half.X, middle.Z + z * half.Y
						table.insert(places, Vector3.new(px, CityOrbit.Ground(id, px, pz), pz))
					end
				end
				for index, place in places do
					local at = CityOrbit.Pixel(orbit, frame, place)
					check(
						at
							and math.abs(at.X - view.Center.X) <= view.Free.X / 2 + 4
							and math.abs(at.Y - view.Center.Y) <= view.Free.Y / 2 + 4,
						`{name} {id} turned {yaw}: the whole view has {if index == 1 then "the peak" else "a corner"}: {at}`
					)
				end
			end
			-- Street level and as it opens, on the peak and all round the slopes
			for turn = 0, 315, 45 do
				for _, out in { 0, 0.35, 0.65 } do
					local place = Vector2.new(math.sin(math.rad(turn)) * half.X, -math.cos(math.rad(turn)) * half.Y)
						* out
					local x, z = middle.X + place.X, middle.Z + place.Y
					local ground = Vector3.new(x, CityOrbit.Ground(id, x, z), z)
					for yaw = 0, 300, 60 do
						for _, near in { true, false } do
							local orbit = CityOrbit.new(id, view)
							orbit.Goal.Yaw = yaw
							if near then
								CityOrbit.Zoom(orbit, 1e-6)
							end
							CityOrbit.LookAt(orbit, place)
							local where =
								`{name} {id} {if near then "street level" else "opened"} {turn}/{out} turned {yaw}`
							local frame = CityOrbit.Frame(orbit, orbit.Goal)
							local eye = frame.Position
							local over = eye.Y
								- (if overGrid(id, eye.X, eye.Z) then CityOrbit.Ground(id, eye.X, eye.Z) else -10)
							check(over > 0.02, `{where}: the camera is {over} over the ground`)
							local at = CityOrbit.Pixel(orbit, frame, ground)
							asked += 1
							if at and (at - view.Center).Magnitude < view.Free.Y * 0.3 then
								local first = firstOf(id, eye, (ground - eye).Unit)
								if first and (first - ground).Magnitude < CELL then
									seenThere += 1
								end
							end
						end
					end
				end
			end
		end
		-- The eye, everywhere and at every tilt
		local orbit = CityOrbit.new(id, SCREENS.Phone)
		for yaw = 0, 345, 15 do
			for _, pitch in { 20, 30, 45, 62, 78 } do
				for _, share in { 0, 0.25, 0.6, 1 } do
					for x = -0.9, 0.9, 0.3 do
						for z = -0.9, 0.9, 0.3 do
							local aim = {
								Yaw = yaw,
								Pitch = pitch,
								Distance = orbit.Near * (orbit.Far / orbit.Near) ^ share,
								Pan = Vector2.new(x * half.X, z * half.Y),
							}
							local eye, steeper = eyeOf(orbit, aim)
							eyes += 1
							lifts += if steeper > pitch + 1e-6 then 1 else 0
							if overGrid(id, eye.X, eye.Z) then
								check(
									eye.Y >= CityOrbit.Ground(id, eye.X, eye.Z) + RULES.Clear - 1e-3,
									`{id} {yaw}/{pitch}/{share} at {x}, {z}: the eye is in the mountain`
								)
							end
						end
					end
				end
			end
		end
		-- What a finger picks is the slope in front, not the one behind the peak
		for yaw = 0, 315, 45 do
			for _, pitch in { 20, 40, 70 } do
				for _, share in { 0, 0.5, 1 } do
					for _, pan in { Vector2.zero, Vector2.new(0.3, -0.4), Vector2.new(-0.5, 0.5) } do
						orbit = CityOrbit.new(id, SCREENS.Phone)
						orbit.Goal.Yaw = yaw
						CityOrbit.Turn(orbit, 0, pitch - orbit.Goal.Pitch)
						orbit.Goal.Distance = orbit.Near * (orbit.Far / orbit.Near) ^ share
						orbit.Goal.Pan = pan * half
						local frame = CityOrbit.Frame(orbit, orbit.Goal)
						for px = 0.1, 0.9, 0.2 do
							for py = 0.05, 0.95, 0.15 do
								local from, along = CityOrbit.Ray(orbit, frame, Vector2.new(px, py) * orbit.Screen.Size)
								local first = firstOf(id, from, along)
								if first then
									picks += 1
									level += if along.Y > -1e-3 then 1 else 0
									local hit = CityMath.Hit(id, from, along, false)
									local cell = hit
										and Vector2.new(
											middle.X - half.X + hit.X * CELL - first.X,
											middle.Z - half.Y + hit.Y * CELL - first.Z
										)
									check(
										cell and cell.Magnitude < CELL * 0.75,
										`{id} {yaw}/{pitch}/{share} pixel {px}, {py}: picks {hit}, {cell and cell.Magnitude / CELL} cells off`
									)
								end
							end
						end
					end
				end
			end
		end
		-- Gliding past the golem's head the camera makes way without a leap, and stays over the ground
		for yaw = 0, 315, 45 do
			for _, share in { 0, 0.4 } do
				orbit = CityOrbit.new(id, SCREENS.Phone)
				orbit.Goal.Yaw = yaw
				orbit.Goal.Distance = orbit.Near * (orbit.Far / orbit.Near) ^ share
				local ahead = Vector2.new(-math.sin(math.rad(yaw)), math.cos(math.rad(yaw)))
				local reach = math.min(half.X, half.Y) * 0.95
				orbit.Goal.Pan = ahead * -reach
				orbit.Goal.Pitch = CityOrbit.Tilt(orbit, orbit.Goal.Distance)
				CityOrbit.Settle(orbit)
				local last = CityOrbit.Frame(orbit).Position
				for step = 1, 150 do
					-- Two seconds across, sixty frames a second
					orbit.Goal.Pan = ahead * (reach * (math.min(step, 120) / 60 - 1))
					CityOrbit.Step(orbit, 0.095)
					local eye = CityOrbit.Frame(orbit).Position
					local where = `{id} turned {yaw}, zoom {share}, frame {step}`
					check(
						(eye - last).Magnitude < orbit.Goal.Distance * 0.16,
						`{where}: the camera leaps by {(eye - last).Magnitude}`
					)
					check(
						not overGrid(id, eye.X, eye.Z) or eye.Y > CityOrbit.Ground(id, eye.X, eye.Z) + 0.02,
						`{where}: the camera is in the mountain`
					)
					last = eye
				end
			end
		end
		-- One finger slides the view over the peak, from the front to the back and across
		for _, view in { SCREENS.Phone, SCREENS.Computer } do
			for yaw = 0, 315, 45 do
				for _, near in { true, false } do
					orbit = CityOrbit.new(id, view)
					orbit.Goal.Yaw = yaw
					if near then
						CityOrbit.Zoom(orbit, 1e-6)
					end
					local ahead = Vector2.new(-math.sin(math.rad(yaw)), math.cos(math.rad(yaw)))
					local where = `{id} {if near then "street level" else "opened"} turned {yaw}`
					local begin = -math.min(half.X, half.Y) * 0.95
					CityOrbit.LookAt(orbit, ahead * begin)
					local last, crossed = nil, false
					for step = 1, 200 do
						local from = view.Center + Vector2.new(0, view.Free.Y * 0.05)
						local to = from + Vector2.new(0, view.Free.Y * 0.05)
						local goal = table.clone(orbit.Goal)
						local under = CityOrbit.Under(orbit, goal, from)
						CityOrbit.Drag(orbit, from, to)
						slides += 1
						local after = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, orbit.Goal), under)
						if after and (after - to).Magnitude < 2 * view.Scale then
							held += 1
						end
						local slid = (orbit.Goal.Pan - goal.Pan).Magnitude
						check(slid < goal.Distance * 0.45, `{where} step {step}: the view leaps by {slid}`)
						local eye = CityOrbit.Frame(orbit, orbit.Goal).Position
						if last then
							check(
								(eye - last).Magnitude < goal.Distance * 0.75,
								`{where} step {step}: the camera leaps by {(eye - last).Magnitude}`
							)
						end
						last = eye
						if orbit.Goal.Pan:Dot(ahead) > math.min(half.X, half.Y) * 0.6 then
							crossed = true
							break
						end
					end
					check(crossed, `{where}: a finger slides it over the peak, not only to {orbit.Goal.Pan:Dot(ahead)}`)
				end
			end
		end
	end
	print(
		`  mountain: {eyes} stands, {lifts} lifted; {seenThere} of {asked} places looked at are in plain sight; {picks} picks, {level} of them level or upwards; {held} of {slides} slides stay under the finger`
	)
	check(seenThere > asked * 0.95, `places looked at are seen: {seenThere} of {asked}`)
	check(level > 50, `rays that go up were tried: {level}`)
	check(held > slides * 0.9, `the land stays under the finger: {held} of {slides}`)
	print(`Orbit over a mountain: {passed} checks passed, {failed} failed`)
	process.exit(if failed > 0 then 1 else 0)
end

-- As it opens ----------------------------------------------------------------------------------------------------------
for name, view in SCREENS do
	for _, id in DECKS do
		local orbit = CityOrbit.new(id, view)
		local goal = orbit.Goal
		check(goal.Pitch >= 34 and goal.Pitch <= 46, `{name} {id}: opens aslant, at {goal.Pitch} degrees`)
		local heading = math.abs(CityOrbit.Heading(orbit))
		local shelf = GridConfig.Grids[id].Pack ~= nil -- those open facing the limb
		check(
			(heading >= 20 or shelf) and heading <= (if shelf then 70 else 40),
			`{name} {id}: opens turned by {heading} degrees`
		)
		check(
			orbit.Near < orbit.First and orbit.First < orbit.Far,
			`{name} {id}: near {orbit.Near}, first {orbit.First}, far {orbit.Far}`
		)
		check(goal.Distance == orbit.First and orbit.Now.Distance == orbit.First, `{name} {id}: stands where it opens`)
		local frame = CityOrbit.Frame(orbit)
		local seen = CityOrbit.Pixel(orbit, frame, CityOrbit.Target(id, Vector2.zero))
		check(
			seen and (seen - view.Center).Magnitude < 0.5,
			`{name} {id}: the middle of the grid is in the middle of the free part: {seen}`
		)
		check(frame.UpVector.Y > 0.5 and math.abs(frame.RightVector.Y) < 1e-6, `{name} {id}: the horizon is level`)
		local wide = CityOrbit.CellPixels(orbit) / view.Scale
		check(wide >= 14.9 and wide <= 46, `{name} {id}: a cell in the middle is {wide} layout pixels wide`)

		-- Street level: a house fills a third of the height
		CityOrbit.Zoom(orbit, 1e-6)
		check(math.abs(orbit.Goal.Distance - orbit.Near) < 1e-6, `{name} {id}: zooming in ends at street level`)
		check(
			orbit.Goal.Pitch >= 30 and orbit.Goal.Pitch < RULES.PitchFirst,
			`{name} {id}: and the view tilts only a little by itself: {orbit.Goal.Pitch}`
		)
		CityOrbit.Settle(orbit)
		local low = CityOrbit.Target(id, orbit.Goal.Pan)
		local f = CityOrbit.Frame(orbit)
		local a, b = CityOrbit.Pixel(orbit, f, low), CityOrbit.Pixel(orbit, f, low + Vector3.new(0, 3 * CELL, 0))
		local share = a and b and (a - b).Magnitude / view.Size.Y or 0
		check(share > 0.26 and share < 0.4, `{name} {id}: a house fills a third of the height at street level: {share}`)
		-- With a tilt this low the sky is in the picture: the top row of pixels looks over the horizon
		local _, along = CityOrbit.Ray(orbit, f, Vector2.new(view.Size.X / 2, 0))
		CityOrbit.Turn(orbit, 0, -90)
		CityOrbit.Settle(orbit)
		_, along = CityOrbit.Ray(orbit, CityOrbit.Frame(orbit), Vector2.new(view.Size.X / 2, 0))
		check(along.Y > 0.1, `{name} {id}: tilted low, there is sky at the top of the screen: {along.Y}`)
		local horizon = view.Size.Y / 2
			- math.tan(math.rad(RULES.PitchMin - RULES.Lift)) * view.Size.Y / 2 / math.tan(math.rad(20))
		check(
			horizon / view.Size.Y > 0.12 and horizon / view.Size.Y < 0.35,
			`{name} {id}: the sky is the top {horizon / view.Size.Y} of the picture`
		)
		local low2 = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), CityOrbit.Target(id, orbit.Goal.Pan))
		check(
			low2
				and low2.Y > view.Center.Y
				and low2.Y < view.Center.Y + view.Free.Y * 0.3
				and math.abs(low2.X - view.Center.X) < 1,
			`{name} {id}: and the place looked at is a little below the middle: {low2}`
		)

		-- All of it
		CityOrbit.Whole(orbit)
		check(orbit.Goal.Pitch > 50 or orbit.OwnTilt, `{name} {id}: far away it looks down steeper`)
		orbit.OwnTilt = false
		for yaw = 0, 315, 45 do
			orbit.Goal.Yaw = yaw
			CityOrbit.Whole(orbit)
			CityOrbit.Settle(orbit)
			local whole = CityOrbit.Frame(orbit)
			local _, half = CityMath.Middle(id)
			local out = 0
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					local corner = CityOrbit.Target(id, Vector2.new(x * half.X, z * half.Y))
					local at = CityOrbit.Pixel(orbit, whole, corner)
					if
						at == nil
						or math.abs(at.X - view.Center.X) > view.Free.X / 2
						or math.abs(at.Y - view.Center.Y) > view.Free.Y / 2
					then
						out += 1
					end
				end
			end
			check(
				out == 0,
				`{name} {id}: zoomed out and turned to {yaw}, all four corners are in the free part ({out} are not)`
			)
		end
	end
end

-- Limits ----------------------------------------------------------------------------------------------------------------
for _, id in DECKS do
	local orbit = CityOrbit.new(id, SCREENS.Phone)
	local _, half = CityMath.Middle(id)
	CityOrbit.Turn(orbit, 0, 500)
	check(orbit.Goal.Pitch == RULES.PitchMax, `{id}: tilts no steeper than {RULES.PitchMax}`)
	CityOrbit.Turn(orbit, 0, -500)
	check(orbit.Goal.Pitch == RULES.PitchMin, `{id}: and no lower than {RULES.PitchMin}`)
	check(orbit.OwnTilt, `{id}: the tilt is the player's now`)
	CityOrbit.Zoom(orbit, 3)
	check(orbit.Goal.Pitch == RULES.PitchMin, `{id}: zooming leaves the player's tilt alone`)
	local before = orbit.Goal.Yaw
	for _ = 1, 8 do
		CityOrbit.Turn(orbit, 45, 0)
	end
	check(math.abs(orbit.Goal.Yaw - before - 360) < 1e-6, `{id}: turns all the way round`)
	CityOrbit.Zoom(orbit, 1e9)
	check(
		orbit.Goal.Distance == orbit.Far and CityOrbit.IsWhole(orbit),
		`{id}: zooms out to the whole district, no further`
	)
	-- The district can't be lost: whatever is dragged, the camera looks at a place on it
	for _, way in { Vector2.new(5000, 0), Vector2.new(-9000, 300), Vector2.new(0, 7000), Vector2.new(200, -8000) } do
		for _ = 1, 6 do
			CityOrbit.Pan(orbit, way)
		end
		local pan = orbit.Goal.Pan
		check(
			math.abs(pan.X) <= half.X + 1e-6 and math.abs(pan.Y) <= half.Y + 1e-6,
			`{id}: dragged by {way}, the view stays over the district: {pan}`
		)
		CityOrbit.Settle(orbit)
		local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), CityOrbit.Target(id, pan))
		check(
			seen
				and math.abs(seen.X - orbit.Screen.Center.X) < 1
				and math.abs(seen.Y - orbit.Screen.Center.Y) < orbit.Screen.Free.Y * 0.3,
			`{id}: and a place of the district is in the middle of the screen`
		)
	end
	local rest = CityOrbit.Pan(orbit, Vector2.new(200, -8000))
	check(rest.Magnitude > 1000, `{id}: a drag past the edge says how much was left: {rest}`)

	-- North, and the eight headings
	orbit = CityOrbit.new(id, SCREENS.Phone)
	CityOrbit.Eighth(orbit, 1)
	check(
		math.abs(CityOrbit.Heading(orbit) % 45) < 1e-6,
		`{id}: a turn key ends on one of the eight headings: {CityOrbit.Heading(orbit)}`
	)
	local first = CityOrbit.Heading(orbit)
	CityOrbit.Eighth(orbit, 1)
	check(math.abs((CityOrbit.Heading(orbit) - first) % 360 - 45) < 1e-6, `{id}: the next one is 45 degrees on`)
	CityOrbit.Eighth(orbit, -1)
	CityOrbit.Eighth(orbit, -1)
	check(math.abs((first - CityOrbit.Heading(orbit)) % 360 - 45) < 1e-6, `{id}: and back the other way`)
	CityOrbit.Turn(orbit, 200, 20)
	CityOrbit.Settle(orbit)
	CityOrbit.FaceNorth(orbit)
	check(math.abs(CityOrbit.Heading(orbit)) < 1e-6, `{id}: the compass turns it to north`)
	check(math.abs(orbit.Goal.Yaw - orbit.Now.Yaw) <= 180 + 1e-6, `{id}: the nearest way round`)
	check(
		not orbit.OwnTilt and math.abs(orbit.Goal.Pitch - CityOrbit.Tilt(orbit, orbit.Goal.Distance)) < 1e-6,
		`{id}: and the tilt is the camera's own again`
	)
end

-- What is under the finger stays under it ------------------------------------------------------------------------------------
-- At every angle and zoom, on every screen. Seen from low down a hill hides ground behind it, and a terrace's brink
-- the terrace below: where the ground under the finger jumps like that nothing can stay under it, and all that is
-- asked is that the view does not leap. Those are counted, and must stay few.
local function shown(orbit, place)
	return CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit, orbit.Goal), place)
end
local worst = { Slide = 0, Zoom = 0, Pinch = 0 }
local exact, jumps, edges, walls = 0, 0, 0, 0
for name, view in SCREENS do
	for _, id in DECKS do
		local _, half = CityMath.Middle(id)
		local function stays(orbit, held, pixel, what, where, was)
			local pan = orbit.Goal.Pan
			local after = shown(orbit, held)
			if math.abs(pan.X) > half.X - 1e-6 or math.abs(pan.Y) > half.Y - 1e-6 or after == nil then
				edges += 1 -- the view is at the edge of the district
				return
			end
			local under = CityOrbit.Under(orbit, orbit.Goal, pixel)
			local off = (after - pixel).Magnitude
			local back = shown(orbit, under)
			if (under - held).Magnitude > CELL / 1000 or back == nil or (back - pixel).Magnitude > 0.6 then
				jumps += 1
				local slid = (pan - was.Pan).Magnitude
				check(
					slid < was.Distance,
					`{where}: where the ground jumps the view does not leap after a {what}: it slides {slid} from a distance of {was.Distance}`
				)
				return
			end
			exact += 1
			worst[what] = math.max(worst[what], off)
			check(off < 1.5 * view.Scale, `{where}: what was under the finger is {off} px from it after a {what}`)
		end
		for yaw = 0, 330, 30 do
			for _, pitch in { 20, 34, 55, 78 } do
				for _, share in { 0, 0.35, 1 } do
					local orbit = CityOrbit.new(id, view)
					orbit.Goal.Yaw = yaw
					CityOrbit.Turn(orbit, 0, pitch - orbit.Goal.Pitch)
					orbit.Goal.Distance = orbit.Near * (orbit.Far / orbit.Near) ^ share
					orbit.Touched = true
					local where = `{name} {id} {yaw}/{pitch}/{share}`
					-- A finger in the lower half of the free part, on the district
					for _, at in { Vector2.new(-0.2, 0.3), Vector2.new(0.25, 0.1), Vector2.new(0, 0.2) } do
						local from = view.Center + Vector2.new(at.X * view.Free.X, at.Y * view.Free.Y)
						local goal = table.clone(orbit.Goal)
						local held = CityOrbit.Under(orbit, orbit.Goal, from)
						if not overGrid(id, held.X, held.Z) then
							continue
						end
						local first = shown(orbit, held)
						if GridConfig.Grids[id].Shelf and first and (first - from).Magnitude >= 0.6 then
							-- The finger is on the wall between two terraces: that counts as the brink above it
							walls += 1
							check(
								CityMath.CellAt(
									id,
									CityMath.Hit(id, CityOrbit.Ray(orbit, CityOrbit.Frame(orbit, orbit.Goal), from))
								) ~= nil,
								`{where}: a wall has a cell`
							)
							continue
						end
						check(
							first and (first - from).Magnitude < 0.6,
							`{where}: the ground under a finger is found: {first} for {from}`
						)
						-- Slide
						local to = from + Vector2.new(-0.07 * view.Free.X, -0.05 * view.Free.Y)
						local rest = CityOrbit.Drag(orbit, from, to)
						stays(orbit, held, to, "Slide", where, goal)
						check(
							rest.Magnitude <= (to - from).Magnitude + 1e-3,
							`{where}: what is left of a slide: {rest}`
						)
						-- Zoom towards the pointer
						orbit.Goal = table.clone(goal)
						CityOrbit.Zoom(orbit, 0.8, from)
						stays(orbit, held, from, "Zoom", where, goal)
						check(orbit.Goal.Distance <= goal.Distance, `{where}: it came nearer`)
						-- Pinch and twist around the middle between two fingers
						orbit.Goal = table.clone(goal)
						local fingers = CityOrbit.Fingers()
						local apart = Vector2.new(60 * view.Scale, 0)
						local turned = Vector2.new(math.cos(math.rad(20)), math.sin(math.rad(20))) * 75 * view.Scale
						CityOrbit.Pinch(orbit, fingers, from - apart, from + apart, from - turned, from + turned)
						stays(orbit, held, from, "Pinch", where, goal)
						orbit.Goal = table.clone(goal)
					end
				end
			end
		end
	end
end
print(
	`  under the finger: {exact} times it stays ({worst.Slide} px off at worst after a slide, {worst.Zoom} after a zoom, {worst.Pinch} after a pinch),`
)
print(
	`  {jumps} times the ground jumps there (a hill's or a terrace's edge), {edges} times the view is at the district's edge, {walls} times the finger is on a terrace's wall`
)
check(exact > 5000, `tried often enough: {exact}`)
check(jumps < exact * 0.08, `the ground jumps under few fingers: {jumps} of {exact + jumps}`)

-- Two fingers ---------------------------------------------------------------------------------------------------------------
for _, id in DECKS do
	local view = SCREENS.Phone
	local orbit = CityOrbit.new(id, view)
	local yaw, distance = orbit.Goal.Yaw, orbit.Goal.Distance
	-- Both go up together, one a little sideways and a little faster: that slides, and must not turn
	local fingers = CityOrbit.Fingers()
	local a, b = Vector2.new(330, 240), Vector2.new(480, 250)
	local pan = orbit.Goal.Pan
	for step = 1, 20 do
		local a1, b1 = a + Vector2.new(0.4, -5), b + Vector2.new(-0.5, -5.6)
		CityOrbit.Pinch(orbit, fingers, a, b, a1, b1)
		a, b = a1, b1
	end
	check(orbit.Goal.Yaw == yaw, `{id}: two fingers going up together do not turn the view`)
	check(not fingers.Turning, `{id}: no twist was seen`)
	check((orbit.Goal.Pan - pan).Magnitude > 2 * CELL, `{id}: they slide it`)
	check(math.abs(orbit.Goal.Distance / distance - 1) < 0.2, `{id}: and hardly zoom`)

	-- A real twist turns it, by as much as the fingers turn once it has begun
	orbit = CityOrbit.new(id, view)
	fingers = CityOrbit.Fingers()
	local middle = view.Center
	local function at(angle, wide)
		local arm = Vector2.new(math.cos(math.rad(angle)), math.sin(math.rad(angle))) * wide
		return middle - arm, middle + arm
	end
	local held = CityOrbit.Under(orbit, orbit.Goal, middle + Vector2.new(60, 0))
	for angle = 3, 60, 3 do
		local a0, b0 = at(angle - 3, 80)
		local a1, b1 = at(angle, 80)
		CityOrbit.Pinch(orbit, fingers, a0, b0, a1, b1)
	end
	check(fingers.Turning, `{id}: a twist is seen`)
	local turned = math.abs(orbit.Goal.Yaw - yaw)
	check(turned > 40 and turned < 60, `{id}: a twist of 60 degrees turns the view by {turned}`)
	check(math.abs(orbit.Goal.Distance / distance - 1) < 1e-4, `{id}: and does not zoom`)
	-- The land turns with the fingers, not against them
	local seen = shown(orbit, held)
	local wanted = middle + Vector2.new(math.cos(math.rad(48)), math.sin(math.rad(48))) * 60
	check(
		seen and (seen - middle).Unit:Dot((wanted - middle).Unit) > 0.7,
		`{id}: the land turns the way the fingers do: {seen}`
	)

	-- A pinch zooms
	orbit = CityOrbit.new(id, view)
	CityOrbit.Zoom(orbit, 2.5)
	distance = orbit.Goal.Distance
	fingers = CityOrbit.Fingers()
	for wide = 62, 120, 2 do
		local a0, b0 = at(10, wide - 2)
		local a1, b1 = at(10, wide)
		CityOrbit.Pinch(orbit, fingers, a0, b0, a1, b1)
	end
	check(
		math.abs(orbit.Goal.Distance / distance - 0.5) < 0.02,
		`{id}: fingers twice as far apart bring it twice as near: {orbit.Goal.Distance / distance}`
	)
	check(orbit.Goal.Yaw == yaw, `{id}: a pinch does not turn`)
end

-- The eye is never in the ground, in a roof or in the golem ----------------------------------------------------------------------
local lifted, pulled, tried = 0, 0, 0
for _, id in DECKS do
	local grid = GridConfig.Grids[id]
	local _, half = CityMath.Middle(id)
	for _, roofs in { false, true } do
		local orbit = CityOrbit.new(id, SCREENS.Phone)
		if roofs then
			-- A town of keeps: seven cells high everywhere
			orbit.Roof = function()
				return 7 * CELL
			end
		end
		for yaw = 0, 345, 15 do
			for _, pitch in { 20, 30, 45, 62, 78 } do
				for _, share in { 0, 0.25, 0.6, 1 } do
					for x = -1, 1, 0.5 do
						for z = -1, 1, 0.5 do
							local aim = {
								Yaw = yaw,
								Pitch = pitch,
								Distance = orbit.Near * (orbit.Far / orbit.Near) ^ share,
								Pan = Vector2.new(x * half.X, z * half.Y),
							}
							tried += 1
							local eye, steeper, nearer = eyeOf(orbit, aim)
							lifted += if steeper > pitch + 1e-6 then 1 else 0
							pulled += if nearer < aim.Distance - 1e-6 then 1 else 0
							local where = `{id} yaw {yaw} pitch {pitch} zoom {share} at {x}, {z}`
							if overGrid(id, eye.X, eye.Z) then
								local floor = CityOrbit.Ground(id, eye.X, eye.Z) + (if roofs then 7 * CELL else 0)
								check(
									eye.Y >= floor + RULES.Clear - 1e-3,
									`{where}: the eye is {eye.Y - floor} over the ground{if roofs
										then " and the roofs"
										else ""}`
								)
							end
							for _, box in RULES.Body[id] or {} do
								local inside = eye.X > box.Low.X
									and eye.X < box.High.X
									and eye.Y > box.Low.Y
									and eye.Y < box.High.Y
									and eye.Z > box.Low.Z
									and eye.Z < box.High.Z
								check(not inside, `{where}: the eye is in the golem's stone, at {eye}`)
							end
							check(
								steeper <= RULES.PitchOver
									and nearer >= math.min(aim.Distance, orbit.Near * RULES.PullMost) - 1e-6,
								`{where}: {steeper} degrees from {nearer}`
							)
							-- What it looks at is still in the middle
							local frame = CityOrbit.Frame(orbit, aim)
							local seen = CityOrbit.Pixel(orbit, frame, CityOrbit.Target(id, aim.Pan))
							local below = if steeper >= RULES.PitchFirst then 1 else orbit.Screen.Free.Y * 0.3
							check(
								seen
									and math.abs(seen.X - orbit.Screen.Center.X) < 1
									and seen.Y > orbit.Screen.Center.Y - 1
									and seen.Y < orbit.Screen.Center.Y + below,
								`{where}: looks at its place: {seen}`
							)
						end
					end
				end
			end
		end
	end
	check(grid.Kind ~= "Cave", id)
end
print(`  eye: {tried} stands tried, {lifted} lifted over ground or roofs, {pulled} pulled in before the golem's stone`)
check(lifted > 0 and (pulled > 0 or CAVERN), "both rules for the eye were needed somewhere")
check(lifted + pulled < tried * 0.45, `mostly the eye stands where it is asked to: {lifted + pulled} of {tried}`)

-- Without a roof in the way nothing is lifted on level ground at the tilts the camera takes by itself
do
	local orbit = CityOrbit.new("LeftShoulder", SCREENS.Phone)
	local pitch, distance = CityOrbit.Clear(orbit, orbit.Goal)
	check(
		pitch == orbit.Goal.Pitch and distance == orbit.Goal.Distance,
		"as it opens, the eye stands where it is asked to"
	)
end

-- Showing a place, and gliding ----------------------------------------------------------------------------------------------------
for _, id in DECKS do
	local view = SCREENS.Phone
	local orbit = CityOrbit.new(id, view)
	local _, half = CityMath.Middle(id)
	local middle = CityMath.Middle(id)
	for _, corner in
		{ Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1), Vector2.new(0.1, 0.1) }
	do
		local place = Vector2.new(corner.X * (half.X - CELL / 2), corner.Y * (half.Y - CELL / 2))
		CityOrbit.Show(orbit, place, 0.72)
		local x, z = middle.X + place.X, middle.Z + place.Y
		local seen = shown(orbit, Vector3.new(x, CityOrbit.Ground(id, x, z), z))
		check(
			seen
				and math.abs(seen.X - view.Center.X) <= view.Free.X / 2 * 0.72 + 2
				and math.abs(seen.Y - view.Center.Y) <= view.Free.Y / 2 * 0.72 + 2,
			`{id}: a place at {corner} is brought well into view: {seen}`
		)
		local before = orbit.Goal.Pan
		CityOrbit.Show(orbit, place, 0.72)
		check((orbit.Goal.Pan - before).Magnitude < 1e-3, `{id}: and the view rests once it is`)
	end
	-- Gliding
	orbit = CityOrbit.new(id, view)
	CityOrbit.Turn(orbit, 350, 10)
	CityOrbit.Zoom(orbit, 2)
	CityOrbit.Pan(orbit, Vector2.new(120, 40))
	local far = math.abs(orbit.Goal.Yaw - orbit.Now.Yaw)
	CityOrbit.Step(orbit, 0.1)
	local nearer = math.abs(orbit.Goal.Yaw - orbit.Now.Yaw)
	check(nearer < far and nearer > 0, `{id}: it glides`)
	for _ = 1, 200 do
		CityOrbit.Step(orbit, 0.1)
	end
	check(
		math.abs(orbit.Goal.Yaw - orbit.Now.Yaw) < 0.01
			and math.abs(orbit.Goal.Distance - orbit.Now.Distance) < 1e-3
			and (orbit.Goal.Pan - orbit.Now.Pan).Magnitude < 1e-3,
		`{id}: and arrives`
	)
	CityOrbit.Turn(orbit, 90, 0)
	CityOrbit.Step(orbit, 1)
	check(orbit.Now.Yaw == orbit.Goal.Yaw, `{id}: with reduced motion it is there at once`)
	-- Zooming in on something: it stays under the pointer all the way there, and the view neither swings nor leaps
	orbit = CityOrbit.new(id, SCREENS.Computer)
	CityOrbit.Whole(orbit)
	CityOrbit.Zoom(orbit, 0.75)
	CityOrbit.Settle(orbit)
	local screenNow = orbit.Screen
	local pointer = screenNow.Center + Vector2.new(screenNow.Free.X * 0.12, screenNow.Free.Y * 0.12)
	local place = CityOrbit.Under(orbit, orbit.Goal, pointer)
	local strayed, previous = 0, orbit.Now.Distance
	for frame = 1, 90 do
		if frame <= 40 and frame % 8 == 1 then
			CityOrbit.Zoom(orbit, 0.88, pointer)
		end
		CityOrbit.Step(orbit, 1 - math.exp(-6 / 60))
		check(orbit.Now.Distance <= previous + 1e-9, `{id}: it only comes nearer`)
		previous = orbit.Now.Distance
		local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), place)
		strayed = math.max(strayed, if seen then (seen - pointer).Magnitude else math.huge)
	end
	print(`  {id}: while it zooms in the place strays {strayed} px from the pointer at most`)
	check(strayed < 40, `{id}: what is zoomed at stays under the pointer on the way: {strayed} px`)
	-- The same for places near the edges, where the land falls away steeply
	local worstWay, worstEnd, worstAt = 0, 0, ""
	local followed, covered = 0, 0
	for _, across in { -0.85, -0.5, 0, 0.5, 0.85 } do
		for _, along in { -0.85, -0.5, 0, 0.5, 0.85 } do
			orbit = CityOrbit.new(id, SCREENS.Computer)
			CityOrbit.Whole(orbit)
			CityOrbit.Settle(orbit)
			local x, z = middle.X + across * half.X, middle.Z + along * half.Y
			local there = Vector3.new(x, CityOrbit.Ground(id, x, z), z)
			local at = shown(orbit, there)
			if at == nil or (CityOrbit.Under(orbit, orbit.Goal, at) - there).Magnitude > CELL / 4 then
				continue -- behind the mountain
			end
			-- As the view tilts lower a brow may come before the place: then the pointer is on the brow, and holds that
			local function inSight()
				local seen = shown(orbit, there)
				return seen ~= nil and (CityOrbit.Under(orbit, orbit.Goal, seen) - there).Magnitude < CELL / 4
			end
			followed += 1
			local way, sight = 0, true
			for frame = 1, 140 do
				if frame <= 64 and frame % 8 == 1 and not inSight() then
					sight = false
					break
				end
				if frame <= 64 and frame % 8 == 1 then
					CityOrbit.Zoom(orbit, 0.88, at)
				end
				CityOrbit.Step(orbit, 1 - math.exp(-6 / 60))
				local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), there)
				way = math.max(way, if seen then (seen - at).Magnitude else math.huge)
			end
			worstWay = math.max(worstWay, way)
			if not sight then
				covered += 1
				continue
			end
			CityOrbit.Settle(orbit)
			local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), there)
			local left = if seen then (seen - at).Magnitude else math.huge
			if left > worstEnd then
				local pan = orbit.Goal.Pan
				worstEnd = left
				worstAt = `{across}, {along}: slid to {pan.X / half.X}, {pan.Y / half.Y}, tilt {orbit.Goal.Pitch}`
			end
		end
	end
	print(
		`  {id}: all over the district it strays {worstWay} px on the way and {worstEnd} px at the end ({worstAt}); {covered} of {followed} places went behind a brow`
	)
	check(followed - covered >= 8, `{id}: enough places were followed to the end: {followed - covered}`)
	check(worstEnd < 12, `{id}: near the edges too, what is zoomed at ends under the pointer: {worstEnd} px`)
	check(worstWay < 60, `{id}: and does not swing far on the way: {worstWay} px`)
	-- A house: its roof stays under the pointer, not the ground behind it; by wheel and by pinch
	for _, pinched in { false, true } do
		local roofWay, roofEnd, roofAt, roofs = 0, 0, "", 0
		for _, spot in { Vector2.new(0, 0), Vector2.new(-0.5, 0.4), Vector2.new(0.6, -0.3), Vector2.new(0.4, 0.6) } do
			orbit = CityOrbit.new(id, SCREENS.Computer)
			local x, z = middle.X + spot.X * half.X, middle.Z + spot.Y * half.Y
			local high = 3 * CELL
			local level = CityOrbit.Ground(id, x, z) + high
			orbit.Roof = function(atX, atZ)
				-- Level, whatever the slope: else its near part would hide its middle
				return if math.abs(atX - x) < 1.5 * CELL and math.abs(atZ - z) < 1.5 * CELL
					then math.max(0, level - CityOrbit.Ground(id, atX, atZ))
					else 0
			end
			CityOrbit.Settle(orbit)
			local top = Vector3.new(x, CityOrbit.Ground(id, x, z) + high, z)
			local at = shown(orbit, top)
			local eye = CityOrbit.Frame(orbit, orbit.Goal).Position
			local ground = CityOrbit.Under(orbit, orbit.Goal, at)
			if (ground - eye).Magnitude < (top - eye).Magnitude - CELL then
				continue -- the mountain hides it from the start
			end
			roofs += 1
			local fingers, wide = CityOrbit.Fingers(), 60
			for frame = 1, 140 do
				if frame <= 64 and frame % 8 == 1 then
					if pinched then
						local a, b = Vector2.new(wide, 0), Vector2.new(wide / 0.88, 0)
						CityOrbit.Pinch(orbit, fingers, at - a, at + a, at - b, at + b)
						wide /= 0.88
					else
						CityOrbit.Zoom(orbit, 0.88, at)
					end
				end
				CityOrbit.Step(orbit, 1 - math.exp(-6 / 60))
				local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), top)
				roofWay = math.max(roofWay, if seen then (seen - at).Magnitude else math.huge)
			end
			CityOrbit.Settle(orbit)
			local seen = CityOrbit.Pixel(orbit, CityOrbit.Frame(orbit), top)
			local left = if seen then (seen - at).Magnitude else math.huge
			if left > roofEnd then
				local tilt, far = CityOrbit.Clear(orbit, orbit.Goal)
				roofEnd = left
				roofAt =
					`{spot}: at {seen} for {at}, rise {orbit.Goal.Rise}, asked {orbit.Goal.Pitch} from {orbit.Goal.Distance}, stands {tilt} from {far}`
			end
		end
		local how = if pinched then "pinched" else "with the wheel"
		print(
			`  {id}: a roof zoomed at {how} strays {roofWay} px on the way and {roofEnd} px at the end ({roofAt}); {roofs} roofs`
		)
		check(roofs >= 2, `{id}: enough roofs were in sight: {roofs}`)
		-- On a shelf the view stops at its narrow ends, so a roof near one drifts a little
		local most = if GridConfig.Grids[id].Pack then 50 else 12
		check(roofEnd < most, `{id}: a roof zoomed at {how} ends where it was: {roofEnd} px`)
		check(roofWay < math.max(25, most), `{id}: and stays near on the way: {roofWay} px`)
	end
	-- The sky, or land far beside the district, does not carry the view away
	orbit = CityOrbit.new(id, SCREENS.Computer)
	CityOrbit.Turn(orbit, 0, -90)
	local start = table.clone(orbit.Goal)
	CityOrbit.Zoom(orbit, 0.88, Vector2.new(SCREENS.Computer.Center.X, 2))
	check(
		(orbit.Goal.Pan - start.Pan).Magnitude <= start.Distance * 0.12 * RULES.ZoomReach + 1e-6,
		`{id}: zooming at the sky slides the view only a little`
	)
	-- Pulled in before the golem's stone, the first turn of the wheel counts
	for yaw = 0, 330, 30 do
		orbit = CityOrbit.new(id, SCREENS.Computer)
		CityOrbit.Whole(orbit)
		orbit.Goal.Yaw = yaw
		local _, seenFrom = CityOrbit.Clear(orbit, orbit.Goal)
		CityOrbit.Zoom(orbit, 0.88)
		check(
			orbit.Goal.Distance <= math.max(orbit.Near, seenFrom * 0.88) + 1e-6,
			`{id} {yaw}: one turn of the wheel comes nearer than the eye was`
		)
	end
	-- A new screen keeps what the player chose
	CityOrbit.Zoom(orbit, 0.7)
	local distance = orbit.Goal.Distance
	CityOrbit.SetScreen(orbit, SCREENS.Upright)
	check(orbit.Goal.Distance == distance, `{id}: a new screen keeps the player's zoom`)
	local fresh = CityOrbit.new(id, view)
	CityOrbit.SetScreen(fresh, SCREENS.Computer)
	check(fresh.Goal.Distance == fresh.First, `{id}: and an untouched view opens as that screen does`)
end

print(`Orbit: {passed} checks passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
