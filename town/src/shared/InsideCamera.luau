--!strict
-- The camera over the city (HERO.md and CAVERNS.md, view "Above"): about 55 degrees down over the grid the hero is in,
-- slid with a drag, the keys or a finger, turned with Q and E or two fingers, zoomed with the wheel or a pinch, and never
-- further than the grid reaches. Pure numbers in the stage's own space (studs from the stage's origin), so the tests run
-- it; InsideController adds the stage's origin and hands the two places to CFrame.lookAt.
--
-- A grid is a floor (a deck, a cavern) or a wall of rooms (a cave of KINGDOM.md). Over a floor the view turns all the
-- way round. A wall is looked at from before its open side, nearly level, and the view turns only a little to each side.
local InsideConfig = require(script.Parent.Config.InsideConfig)

local ABOVE = InsideConfig.Above

-- The box of a grid, as Inside.Room gives it. `Wall`: its cells stand upright, along X and Y, and `Out` (-1 or 1) is the
-- way along Z to its open side. Else they lie flat, along X and Z.
export type Area = { Low: Vector3, High: Vector3, Wall: boolean, Out: number }
-- What the camera looks at, on the floor (U along X, V along Z) or on the wall (U along X, V along Y), how far it is
-- turned in degrees, and how far away it is in studs
export type View = { U: number, V: number, Yaw: number, Zoom: number }

local InsideCamera = {}

local function wrapped(degrees: number): number
	return (degrees + 180) % 360 - 180
end

-- The way the camera looks, level: an angle from -Z towards +X, in radians
local function heading(area: Area, view: View): number
	local base = if area.Wall and area.Out < 0 then math.pi else 0
	return base + math.rad(view.Yaw)
end

local function pitch(area: Area): number
	return math.rad(if area.Wall then ABOVE.WallPitch else ABOVE.Pitch)
end

-- The same view, within what is allowed: over the grid, not too near and not too far, a wall not from the side
function InsideCamera.Clamp(area: Area, view: View): View
	local low, high = area.Low, area.High
	local yaw = wrapped(view.Yaw)
	return {
		U = math.clamp(view.U, low.X, high.X),
		V = if area.Wall then math.clamp(view.V, low.Y, high.Y) else math.clamp(view.V, low.Z, high.Z),
		Yaw = if area.Wall then math.clamp(yaw, -ABOVE.WallTurn, ABOVE.WallTurn) else yaw,
		Zoom = math.clamp(view.Zoom, ABOVE.ZoomMin, ABOVE.ZoomMax),
	}
end

-- The view to begin with: over the place `at` (the hero's), straight on
function InsideCamera.Start(area: Area, at: Vector3, zoom: number?): View
	return InsideCamera.Clamp(area, {
		U = at.X,
		V = if area.Wall then at.Y else at.Z,
		Yaw = 0,
		Zoom = zoom or ABOVE.Zoom,
	})
end

-- How far away the camera is so that so many studs of floor fill the picture, whose width is `aspect` times its height
function InsideCamera.ZoomFor(area: Area, span: number, aspect: number): number
	local wanted = math.clamp(span, ABOVE.SpanLeast, ABOVE.SpanMost) * ABOVE.SpanRoom
	local half = math.tan(math.rad(ABOVE.FieldOfView) / 2)
	-- Seen aslant the floor is less high in the picture than it is wide
	return wanted / (2 * half) * math.max(math.sin(pitch(area)), 1 / math.max(aspect, 0.1))
end

-- Where the camera stands and what it looks at. `height` is that of the ground under the view on a floor; a wall is
-- looked at on its open side.
function InsideCamera.Pose(area: Area, view: View, height: number): (Vector3, Vector3)
	local a, p = heading(area, view), pitch(area)
	local focus = if area.Wall
		then Vector3.new(view.U, view.V, if area.Out < 0 then area.Low.Z else area.High.Z)
		else Vector3.new(view.U, height, view.V)
	local level = math.cos(p) * view.Zoom
	local eye =
		Vector3.new(focus.X - math.sin(a) * level, focus.Y + math.sin(p) * view.Zoom, focus.Z + math.cos(a) * level)
	return eye, focus
end

-- Slides the view by so many studs to the right of the picture and upwards in it (ahead on a floor, up on a wall)
function InsideCamera.Slide(area: Area, view: View, right: number, ahead: number): View
	local a = heading(area, view)
	local moved = table.clone(view)
	if area.Wall then
		moved.U += (if math.cos(a) >= 0 then 1 else -1) * right
		moved.V += ahead
	else
		moved.U += math.cos(a) * right + math.sin(a) * ahead
		moved.V += math.sin(a) * right - math.cos(a) * ahead
	end
	return InsideCamera.Clamp(area, moved)
end

-- Studs that a pixel is wide at the place the camera looks at, for a picture `tall` pixels high
function InsideCamera.PerPixel(view: View, fieldOfView: number, tall: number): number
	return 2 * view.Zoom * math.tan(math.rad(fieldOfView) / 2) / math.max(tall, 1)
end

-- A drag of so many pixels (to the right, and down) takes the ground along with it. Seen aslant, a pixel up the picture
-- is more ground than one across it.
function InsideCamera.Drag(area: Area, view: View, pixelsRight: number, pixelsDown: number, perPixel: number): View
	local steep = if area.Wall then math.cos(pitch(area)) else math.sin(pitch(area))
	return InsideCamera.Slide(area, view, -pixelsRight * perPixel, pixelsDown * perPixel / math.max(steep, 0.2))
end

-- Turns the view; above 0 the camera goes round to the right, so the picture turns to the left
function InsideCamera.Turn(area: Area, view: View, degrees: number): View
	local turned = table.clone(view)
	turned.Yaw += degrees
	return InsideCamera.Clamp(area, turned)
end

-- Nearer (below 1) or further away
function InsideCamera.Zoom(area: Area, view: View, factor: number): View
	local zoomed = table.clone(view)
	zoomed.Zoom *= factor
	return InsideCamera.Clamp(area, zoomed)
end

-- Two fingers, where they were and where they are now, in pixels: how much they zoom (a factor for View.Zoom), how far
-- they turn the picture with them (degrees for Turn) and how far their middle moved (pixels for Drag). Fingers that
-- nearly touch neither zoom nor turn.
function InsideCamera.Fingers(
	ax: number,
	ay: number,
	bx: number,
	by: number,
	toAx: number,
	toAy: number,
	toBx: number,
	toBy: number
): (number, number, number, number)
	local wasX, wasY, isX, isY = bx - ax, by - ay, toBx - toAx, toBy - toAy
	local was, is = math.sqrt(wasX * wasX + wasY * wasY), math.sqrt(isX * isX + isY * isY)
	local factor, degrees = 1, 0
	if was > ABOVE.TwistLeast and is > ABOVE.TwistLeast then
		factor = was / is
		-- On the screen Y goes down, so a turn to the right there is a growing angle; the camera goes the other way round
		degrees = -wrapped(math.deg(math.atan2(isY, isX) - math.atan2(wasY, wasX)))
	end
	return factor, degrees, (toAx + toBx - ax - bx) / 2, (toAy + toBy - ay - by) / 2
end

-- The view on its way to the one that was asked for, `dt` seconds later. Turns the short way round.
function InsideCamera.Glide(now: View, aim: View, dt: number): View
	local share = 1 - math.exp(-math.max(dt, 0) * ABOVE.Glide)
	return {
		U = now.U + (aim.U - now.U) * share,
		V = now.V + (aim.V - now.V) * share,
		Yaw = wrapped(now.Yaw + wrapped(aim.Yaw - now.Yaw) * share),
		Zoom = now.Zoom + (aim.Zoom - now.Zoom) * share,
	}
end

return table.freeze(InsideCamera)
