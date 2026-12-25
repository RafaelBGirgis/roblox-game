--!strict
-- Pure geometry for the building camera and for picking plots with a thumb. No Roblox services.
local ViewMath = {}

export type Point = { Key: number, Base: Vector2, Top: Vector2 }

-- How far away the camera must stand for every point to land inside the free part of the screen.
-- Points are relative to what the camera looks at, in the body's axes; the answer is in the same unit.
function ViewMath.FitDistance(
	points: { Vector3 },
	yaw: number,
	pitch: number,
	fovDegrees: number,
	viewHeight: number,
	free: Vector2, -- pixels, margins taken off
	nearest: number
): number
	local perPixel = math.tan(math.rad(fovDegrees) / 2) / (viewHeight / 2)
	local wide = math.max(40, free.X / 2) * perPixel
	local high = math.max(40, free.Y / 2) * perPixel
	local flat = Vector3.new(math.sin(math.rad(yaw)), 0, -math.cos(math.rad(yaw)))
	local back = flat * math.cos(math.rad(pitch)) + Vector3.new(0, math.sin(math.rad(pitch)), 0)
	local right = Vector3.new(0, 1, 0):Cross(flat)
	local up = back:Cross(right)
	local distance = nearest
	for _, point in points do
		local towards = point:Dot(back)
		distance =
			math.max(distance, math.abs(point:Dot(right)) / wide + towards, math.abs(point:Dot(up)) / high + towards)
	end
	return distance
end

-- What the building camera goes around: the body, upright, while the thing looked at stands as the body does. A cave
-- that lies down with its limb, as a seated golem's shins do, opens to the sky: the more its open side (the part's
-- front or back) looks up or down, between the sines `from` and `to`, the more the camera goes around the cave's own
-- axes instead, so that it still looks into the opening and the cave's rows are level on the screen. Also returns
-- how much the cave lies, 0..1.
function ViewMath.Facing(body: CFrame, part: CFrame, from: number, to: number): (CFrame, number)
	local share = math.clamp((math.abs(part.LookVector.Y) - from) / (to - from), 0, 1)
	local lies = share * share * (3 - 2 * share)
	return if lies > 0 then body:Lerp(part.Rotation, lies) else body, lies
end

-- The camera's pitch over a cave that lies down (`lies` as ViewMath.Facing gives it). Up such a cave is towards the
-- body that its limb hangs on: a seated golem's shins end under his chest. A camera that rose would go into the chest
-- or the head, so it leans out over the far end instead, by `least` degrees or more.
function ViewMath.LiePitch(pitch: number, lies: number, least: number): number
	return pitch + (-math.max(pitch, least) - pitch) * lies
end

-- Points of a grid as the frame sees them that the camera goes around: an arm with a bent elbow hangs some degrees
-- off the body, and its cave is wider on the screen than the same cave seen squarely.
function ViewMath.Turned(points: { Vector3 }, facing: CFrame, base: CFrame): { Vector3 }
	local turned = table.create(#points) :: { Vector3 }
	for index, point in points do
		turned[index] = facing:VectorToObjectSpace(base:VectorToWorldSpace(point))
	end
	return turned
end

-- Where the camera stands to see `target` in the middle of the free rectangle.
-- `yaw` 0 looks at the body's face; `offset` is from the middle of the screen to that of the free part, in pixels.
-- `pitch` is measured from the ground of `facing`, whose up is up on the screen: for a body that stands, the world's.
function ViewMath.Orbit(
	target: Vector3,
	facing: CFrame, -- the body's rotation, or ViewMath.Facing; it looks along -Z
	yaw: number,
	pitch: number,
	distance: number,
	fovDegrees: number,
	viewHeight: number,
	offset: Vector2
): CFrame
	local direction = facing:VectorToWorldSpace(
		Vector3.new(math.sin(math.rad(yaw)), 0, -math.cos(math.rad(yaw))) * math.cos(math.rad(pitch))
			+ Vector3.new(0, math.sin(math.rad(pitch)), 0)
	)
	local look = CFrame.lookAt(target + direction * distance, target, facing.UpVector)
	local studsPerPixel = math.tan(math.rad(fovDegrees) / 2) * distance / (viewHeight / 2)
	return look * CFrame.new(-offset.X * studsPerPixel, offset.Y * studsPerPixel, 0)
end

-- The distance from which `Orbit` shows every point inside the free rectangle, exactly, also for a flat
-- thing that is seen a little from above. Points are relative to the target.
function ViewMath.FitOrbit(
	points: { Vector3 },
	yaw: number,
	pitch: number,
	fovDegrees: number,
	viewHeight: number,
	offset: Vector2,
	free: Vector2, -- pixels, margins taken off
	nearest: number
): number
	local perUnit = viewHeight / 2 / math.tan(math.rad(fovDegrees) / 2)
	local near, far = nearest, nearest * 32
	for _ = 1, 14 do
		local distance = (near + far) / 2
		local camera =
			ViewMath.Orbit(Vector3.zero, CFrame.identity, yaw, pitch, distance, fovDegrees, viewHeight, offset)
		local fits = true
		for _, point in points do
			local seen = camera:PointToObjectSpace(point)
			if
				seen.Z > -0.01
				or math.abs(seen.X / -seen.Z * perUnit - offset.X) > free.X / 2
				or math.abs(-seen.Y / -seen.Z * perUnit - offset.Y) > free.Y / 2
			then
				fits = false
				break
			end
		end
		if fits then
			far = distance
		else
			near = distance
		end
	end
	return far
end

-- The part of a line that lies inside a rectangle, or nothing.
function ViewMath.Clip(
	from: Vector2,
	to: Vector2,
	area: { X: number, Y: number, W: number, H: number }
): (Vector2?, Vector2?)
	local along = to - from
	local enter, leave = 0, 1
	for _, side in
		{
			{ -along.X, from.X - area.X },
			{ along.X, area.X + area.W - from.X },
			{ -along.Y, from.Y - area.Y },
			{ along.Y, area.Y + area.H - from.Y },
		}
	do
		local speed, room = side[1], side[2]
		if speed == 0 then
			if room < 0 then
				return nil, nil
			end
		elseif speed < 0 then
			enter = math.max(enter, room / speed)
		else
			leave = math.min(leave, room / speed)
		end
	end
	if enter > leave then
		return nil, nil
	end
	return if enter == 0 then from else from + along * enter, if leave == 1 then to else from + along * leave
end

local function toSegment(point: Vector2, a: Vector2, b: Vector2): number
	local along = b - a
	local length = along:Dot(along)
	local t = if length > 0 then math.clamp((point - a):Dot(along) / length, 0, 1) else 0
	return (point - (a + along * t)).Magnitude
end

-- The plot a tap means: the nearest one within reach, however small it looks.
function ViewMath.Nearest(points: { Point }, tap: Vector2, reach: number): number?
	local best: number?, bestDistance = nil, reach
	for _, point in points do
		local distance = toSegment(tap, point.Base, point.Top)
		if distance <= bestDistance then
			best, bestDistance = point.Key, distance
		end
	end
	return best
end

-- The next plot in a direction, for gamepads and arrow keys. Sideways distance counts double.
function ViewMath.Step(points: { Point }, from: number, direction: Vector2): number?
	local origin: Vector2? = nil
	for _, point in points do
		if point.Key == from then
			origin = point.Base
		end
	end
	if origin == nil then
		return if points[1] then points[1].Key else nil
	end
	local best: number?, bestCost = nil, math.huge
	for _, point in points do
		local delta = point.Base - origin
		local forward = delta:Dot(direction)
		if point.Key ~= from and forward > 4 then
			local cost = forward + 2 * math.abs(delta:Dot(Vector2.new(-direction.Y, direction.X)))
			if cost < bestCost then
				best, bestCost = point.Key, cost
			end
		end
	end
	return best
end

return ViewMath
