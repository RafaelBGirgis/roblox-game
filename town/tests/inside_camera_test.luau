--!nonstrict
-- The camera over the city (Shared/InsideCamera): where it stands, how it slides, turns and zooms, and that it never
-- leaves the grid.
return function(h)
	local Grid = h.load("Grid")
	local Inside = h.load("Inside")
	local InsideCamera = h.load("InsideCamera")
	local InsideConfig = h.load("Config/InsideConfig")
	local InsideGround = h.load("InsideGround")
	local expect, test, check = h.expect, h.test, h.check
	local ABOVE = InsideConfig.Above

	local function vec(x, y, z)
		local made = Inside.Frame("Chest") * 1
		made.X, made.Y, made.Z = x, y, z
		return made
	end
	local floor = { Low = vec(-100, 0, -60), High = vec(100, 40, 60), Wall = false, Out = -1 }
	local wall = { Low = vec(-120, -100, -80), High = vec(120, 140, 80), Wall = true, Out = -1 }
	local backWall = { Low = vec(-120, -100, -80), High = vec(120, 140, 80), Wall = true, Out = 1 }
	local function length(a, b)
		local x, y, z = a.X - b.X, a.Y - b.Y, a.Z - b.Z
		return math.sqrt(x * x + y * y + z * z)
	end
	-- Where a place is in the picture: to the right and up, in studs at its distance, and how far before the camera
	local function seen(eye, focus, place)
		local fx, fy, fz = focus.X - eye.X, focus.Y - eye.Y, focus.Z - eye.Z
		local far = math.sqrt(fx * fx + fy * fy + fz * fz)
		fx, fy, fz = fx / far, fy / far, fz / far
		-- right = forward x up
		local rx, ry, rz = -fz, 0, fx
		local wide = math.sqrt(rx * rx + rz * rz)
		rx, rz = rx / wide, rz / wide
		local ux, uy, uz = ry * fz - rz * fy, rz * fx - rx * fz, rx * fy - ry * fx
		local px, py, pz = place.X - eye.X, place.Y - eye.Y, place.Z - eye.Z
		return px * rx + py * ry + pz * rz, px * ux + py * uy + pz * uz, px * fx + py * fy + pz * fz
	end

	test("over a floor the camera looks about 55 degrees down, from as far as it is zoomed", function()
		local view = InsideCamera.Start(floor, vec(10, 3, 20))
		expect(view.U).toBe(10)
		expect(view.V).toBe(20)
		expect(view.Zoom).toBe(ABOVE.Zoom)
		local eye, focus = InsideCamera.Pose(floor, view, 5)
		expect(focus.X).toBe(10)
		expect(focus.Y).toBe(5)
		expect(focus.Z).toBe(20)
		expect(length(eye, focus)).toBeNear(view.Zoom, 1e-6)
		local down = math.deg(math.asin((eye.Y - focus.Y) / view.Zoom))
		expect(down).toBeNear(ABOVE.Pitch, 1e-6)
		check(ABOVE.Pitch >= 45 and ABOVE.Pitch <= 65, "about 55 degrees")
		-- Straight on it looks to the golem's front, -Z, with X to the right of the picture
		check(eye.Z > focus.Z and math.abs(eye.X - focus.X) < 1e-6, "it stands behind what it looks at")
		local right, up, before = seen(eye, focus, vec(20, 5, 20))
		check(right > 9.9 and math.abs(up) < 1e-6 and before > 0, "X is to the right")
		right, up = seen(eye, focus, vec(10, 5, 10))
		check(math.abs(right) < 1e-6 and up > 0, "-Z is up the picture")
	end)

	test("sliding moves the picture the way it says, however the view is turned", function()
		for _, yaw in { 0, 37, 90, 180, -120 } do
			local view = InsideCamera.Turn(floor, InsideCamera.Start(floor, vec(0, 0, 0)), yaw)
			local eye, focus = InsideCamera.Pose(floor, view, 0)
			local slid = InsideCamera.Slide(floor, view, 8, 0)
			local right, up = seen(eye, focus, vec(slid.U, 0, slid.V))
			check(math.abs(right - 8) < 1e-6 and math.abs(up) < 1e-6, `to the right at {yaw} degrees`)
			slid = InsideCamera.Slide(floor, view, 0, 8)
			right, up = seen(eye, focus, vec(slid.U, 0, slid.V))
			check(math.abs(right) < 1e-6 and up > 0, `ahead at {yaw} degrees`)
			expect(length(vec(slid.U, 0, slid.V), focus)).toBeNear(8, 1e-6)
		end
	end)

	test("a drag takes the ground under the finger along", function()
		local view = InsideCamera.Start(floor, vec(0, 0, 0))
		local perPixel = InsideCamera.PerPixel(view, ABOVE.FieldOfView, 720)
		expect(perPixel).toBeNear(2 * view.Zoom * math.tan(math.rad(ABOVE.FieldOfView) / 2) / 720, 1e-9)
		-- To the right: what was in the middle is right of it now, so the view went left
		local dragged = InsideCamera.Drag(floor, view, 100, 0, perPixel)
		expect(dragged.U).toBeNear(-100 * perPixel, 1e-6)
		expect(dragged.V).toBeNear(0, 1e-6)
		-- Down the picture: the view goes ahead, and further than across, because the ground is seen aslant
		dragged = InsideCamera.Drag(floor, view, 0, 100, perPixel)
		expect(dragged.U).toBeNear(0, 1e-6)
		expect(dragged.V).toBeNear(-100 * perPixel / math.sin(math.rad(ABOVE.Pitch)), 1e-6)
		-- The place under the finger really stays under it: in the middle of the picture, across
		local eye, focus = InsideCamera.Pose(floor, InsideCamera.Drag(floor, view, 100, 0, perPixel), 0)
		local right = seen(eye, focus, vec(0, 0, 0))
		expect(right / perPixel).toBeNear(100, 1e-3)
	end)

	test("the view never leaves the grid, and zooms only so far", function()
		local view = InsideCamera.Start(floor, vec(5000, 0, -5000))
		expect(view.U).toBe(100)
		expect(view.V).toBe(-60)
		for _ = 1, 50 do
			view = InsideCamera.Slide(floor, view, 40, 40)
			view = InsideCamera.Turn(floor, view, 33)
			view = InsideCamera.Drag(floor, view, -300, 500, 0.4)
			check(view.U >= -100 and view.U <= 100 and view.V >= -60 and view.V <= 60, "out of the grid")
			check(view.Yaw >= -180 and view.Yaw <= 180, "the angle runs away")
		end
		for _ = 1, 60 do
			view = InsideCamera.Zoom(floor, view, ABOVE.WheelZoom)
		end
		expect(view.Zoom).toBe(ABOVE.ZoomMin)
		for _ = 1, 60 do
			view = InsideCamera.Zoom(floor, view, 1 / ABOVE.WheelZoom)
		end
		expect(view.Zoom).toBe(ABOVE.ZoomMax)
		check(ABOVE.ZoomMin < ABOVE.Zoom and ABOVE.Zoom < ABOVE.ZoomMax and ABOVE.WheelZoom < 1, "the zoom's limits")
		-- No number that is none gets through a clamp of good ones
		local same = InsideCamera.Clamp(floor, view)
		expect(same.U).toBe(view.U)
		expect(same.Zoom).toBe(view.Zoom)
	end)

	test("a wall of rooms is looked at from before its open side, and turned only a little", function()
		for _, area in { wall, backWall } do
			local view = InsideCamera.Start(area, vec(30, 55, 0))
			expect(view.U).toBe(30)
			expect(view.V).toBe(55)
			local eye, focus = InsideCamera.Pose(area, view, 999)
			local front = if area.Out < 0 then area.Low.Z else area.High.Z
			expect(focus.Z).toBe(front)
			expect(focus.Y).toBe(55)
			check((eye.Z - front) * area.Out > 0, "the camera stands outside the rooms")
			check(eye.Y > focus.Y, "a little from above")
			expect(length(eye, focus)).toBeNear(view.Zoom, 1e-6)
			-- Sliding goes along the wall: to the right of the picture, and up
			local slid = InsideCamera.Slide(area, view, 6, 0)
			local right = seen(eye, focus, vec(slid.U, slid.V, front))
			check(right > 5.9, "to the right of the picture")
			slid = InsideCamera.Slide(area, view, 0, 6)
			expect(slid.V).toBe(61)
			expect(slid.U).toBe(30)
			-- It can't go round to the side or the back of the rock
			local turned = InsideCamera.Turn(area, view, 500)
			check(math.abs(turned.Yaw) <= ABOVE.WallTurn, "turned too far")
			for _, degrees in { -ABOVE.WallTurn, ABOVE.WallTurn } do
				local side = InsideCamera.Turn(area, view, degrees)
				local sideEye = InsideCamera.Pose(area, side, 0)
				check((sideEye.Z - front) * area.Out > 0, "the camera went into the rock")
			end
			-- And stays on the wall
			local far = InsideCamera.Slide(area, view, 9000, 9000)
			check(far.U >= area.Low.X and far.U <= area.High.X and far.V == area.High.Y, "off the wall")
		end
	end)

	test("two fingers pinch, twist and slide", function()
		-- Apart: nearer, so the factor for the distance is below 1
		local factor, degrees, right, down = InsideCamera.Fingers(100, 100, 200, 100, 50, 100, 250, 100)
		expect(factor).toBeNear(0.5, 1e-9)
		expect(degrees).toBeNear(0, 1e-9)
		expect(right).toBeNear(0, 1e-9)
		expect(down).toBeNear(0, 1e-9)
		-- Together they slide
		factor, degrees, right, down = InsideCamera.Fingers(100, 100, 200, 100, 130, 80, 230, 80)
		expect(factor).toBeNear(1, 1e-9)
		expect(degrees).toBeNear(0, 1e-9)
		expect(right).toBeNear(30, 1e-9)
		expect(down).toBeNear(-20, 1e-9)
		-- A quarter turn to the right on the screen (Y goes down there) turns the camera a quarter to the left, so that
		-- the picture goes round with the fingers
		factor, degrees = InsideCamera.Fingers(100, 100, 200, 100, 100, 100, 100, 200)
		expect(factor).toBeNear(1, 1e-9)
		expect(degrees).toBeNear(-90, 1e-9)
		local view = InsideCamera.Start(floor, vec(0, 0, 0))
		local eye, focus = InsideCamera.Pose(floor, InsideCamera.Turn(floor, view, degrees), 0)
		local toRight, up = seen(eye, focus, vec(10, 0, 0)) -- was to the right of the middle
		check(math.abs(toRight) < 1e-6 and up < 0, "what was on the right is below now, as the fingers went")
		-- Fingers that touch tell nothing
		factor, degrees = InsideCamera.Fingers(100, 100, 102, 100, 100, 100, 100, 103)
		expect(factor).toBe(1)
		expect(degrees).toBe(0)
	end)

	test("the view glides to where it was asked to be, the short way round", function()
		local now = { U = 0, V = 0, Yaw = 170, Zoom = 100 }
		local aim = { U = 50, V = -20, Yaw = -170, Zoom = 60 }
		local step = InsideCamera.Glide(now, aim, 1 / 60)
		check(step.U > 0 and step.U < 50 and step.V < 0 and step.Zoom < 100 and step.Zoom > 60, "a step on the way")
		check(step.Yaw > 170 or step.Yaw < -170, "it turns through 180, not back through 0")
		for _ = 1, 600 do
			now = InsideCamera.Glide(now, aim, 1 / 60)
		end
		expect(now.U).toBeNear(50, 1e-3)
		expect(now.V).toBeNear(-20, 1e-3)
		expect(now.Zoom).toBeNear(60, 1e-3)
		expect(now.Yaw).toBeNear(-170, 1e-3)
		-- No time, no move; a long frame never shoots past
		local still = InsideCamera.Glide({ U = 1, V = 2, Yaw = 3, Zoom = 40 }, aim, 0)
		expect(still.U).toBe(1)
		local jump = InsideCamera.Glide({ U = 0, V = 0, Yaw = 0, Zoom = 100 }, aim, 10)
		check(jump.U <= 50 and jump.Zoom >= 60, "past the goal")
	end)

	test("every grid of the kingdom gives the camera a box to stay in", function()
		for _, id in Grid.Ids do
			local low, high = Inside.Room(id)
			local isWall, out = InsideGround.Wall(id)
			expect(isWall).toBe(Grid.Of(id).Kind == "Cave")
			check(out == 1 or out == -1, id)
			local area = { Low = low, High = high, Wall = isWall, Out = out }
			check(high.X > low.X and high.Y > low.Y and high.Z > low.Z, id)
			local middle = vec((low.X + high.X) / 2, (low.Y + high.Y) / 2, (low.Z + high.Z) / 2)
			local view = InsideCamera.Start(area, middle)
			local eye, focus = InsideCamera.Pose(area, view, low.Y)
			check(eye.X == eye.X and eye.Y == eye.Y and eye.Z == eye.Z, id)
			check(focus.X >= low.X and focus.X <= high.X, id)
			if isWall then
				-- From before the open side, the way Shared/Inside has its unseen front wall
				check((eye.Z - (low.Z + high.Z) / 2) * out > 0, `{id}: the camera is on the shut side`)
			else
				check(eye.Y > focus.Y + 20, `{id}: not from above`)
			end
		end
	end)
end
