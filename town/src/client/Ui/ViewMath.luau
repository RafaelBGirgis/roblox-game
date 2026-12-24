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

-- Where the camera stands to see `target` in the middle of the free rectangle.
-- `yaw` 0 looks at the body's face; `offset` is from the middle of the screen to that of the free part, in pixels.
function ViewMath.Orbit(
	target: Vector3,
	facing: CFrame, -- the body's rotation; it looks along -Z
	yaw: number,
	pitch: number,
	distance: number,
	fovDegrees: number,
	viewHeight: number,
	offset: Vector2
): CFrame
	local flat = facing:VectorToWorldSpace(
		Vector3.new(math.sin(math.rad(yaw)), 0, -math.cos(math.rad(yaw))) * math.cos(math.rad(pitch))
	)
	local direction = flat + Vector3.new(0, math.sin(math.rad(pitch)), 0)
	local look = CFrame.lookAt(target + direction * distance, target)
	local studsPerPixel = math.tan(math.rad(fovDegrees) / 2) * distance / (viewHeight / 2)
	return look * CFrame.new(-offset.X * studsPerPixel, offset.Y * studsPerPixel, 0)
end

-- How many degrees `Orbit` ends up beside the yaw it was given, because the free part is beside the middle of the
-- screen. Take it off again to stand straight in front of something with walls, such as a room.
function ViewMath.Sideways(offsetX: number, fovDegrees: number, viewHeight: number): number
	return math.deg(math.atan(offsetX * math.tan(math.rad(fovDegrees) / 2) / (viewHeight / 2)))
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
