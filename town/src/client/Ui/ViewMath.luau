--!strict
-- Pure geometry for the building camera and for picking plots with a thumb. No Roblox services.
local ViewMath = {}

export type Point = { Key: number, Base: Vector2, Top: Vector2 }

-- How many times further back the camera stands while walking, on a screen of this size. `narrow` and `most` are of UiConfig.
function ViewMath.WalkFactor(size: Vector2, narrow: number, most: number): number
	if size.X < 1 or size.Y < 1 then
		return 1 -- no screen yet
	end
	return math.clamp(narrow * size.Y / size.X, 1, most)
end

-- Which way a camera looks that stands `distance` from a golem's head and sees a place over his shoulder, for screens too
-- narrow for both beside each other. `place` counts from the head. Angles in degrees: the camera looks down by `pitch`,
-- and the place is `aside` right of the middle. From there a place far off in body lengths, as for a small golem, would
-- be near the top, under the bars. So the camera looks down less, until the place is no more than `rise` above the
-- middle; then it is over the head and not beside it, and needs less of `aside` as well.
function ViewMath.OverShoulder(place: Vector3, distance: number, pitch: number, aside: number, rise: number): Vector3
	local far = math.sqrt(place.X * place.X + place.Z * place.Z)
	if far < 1 then
		return Vector3.new(0, 0, -1)
	end
	local most = math.rad(pitch)
	local high = math.tan(math.rad(rise))
	local down, turn = most, 0
	for _ = 1, 8 do -- the two depend on each other, a little
		local ahead = far * math.cos(turn)
		-- The pitch at which the place is exactly `rise` above the middle: a * sin - b * cos = high * distance
		local a, b = ahead + high * place.Y, high * ahead - place.Y
		local share = high * distance / math.sqrt(a * a + b * b)
		down = if share < 1 then math.clamp(math.asin(share) + math.atan2(b, a), 0, most) else most
		local depth = distance + ahead * math.cos(down) - place.Y * math.sin(down)
		local side = math.rad(aside) * down / most
		turn = math.asin(math.clamp(math.tan(side) * depth / far, 0, 1))
	end
	local x, z = place.X / far, place.Z / far
	local a, b, flat = math.cos(turn), math.sin(turn), math.cos(down)
	return Vector3.new((x * a + z * b) * flat, -math.sin(down), (z * a - x * b) * flat)
end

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

export type LeanRules = {
	Least: number, -- body units: no lower than this over the ground
	Out: number, -- degrees to the side for a body unit further away than OutFrom
	OutFrom: number,
	OutMost: number,
	Whole: number, -- degrees: a limb that leans as far as this is seen all of that from the side
}

-- What is added to the camera's yaw and pitch before a cave whose limb leans but does not lie: a seated golem props
-- himself on his arms, and their caves look down at the ground before him. The camera goes down (or up) with them and
-- sees them nearly as squarely as those that stand upright, but it stays over the ground, and from further away it
-- looks past the leg that lies before them, from the outer side. `opening` is where the cave's open side looks, `at`
-- what the camera looks at: from the body's axis in the body's own axes, with Y from the ground; all in body units.
function ViewMath.Lean(
	pitch: number,
	opening: Vector3,
	lies: number,
	at: Vector3,
	distance: number,
	rules: LeanRules
): (number, number)
	local lean = math.deg(math.asin(math.clamp(opening.Y, -1, 1))) * (1 - lies)
	if lean >= 0 then
		return 0, lean
	end
	local lowest = -math.deg(math.asin(math.clamp((at.Y - rules.Least) / distance, -1, 1)))
	local out = math.clamp((distance - rules.OutFrom) * rules.Out, 0, rules.OutMost) * math.min(1, -lean / rules.Whole)
	return if at.X < 0 then -out else out, math.min(0, math.max(lean, lowest - pitch))
end

-- Part of the way from one place of the camera to another that looks at another side of the body: around the body, not
-- through it. `axis` is a point on the body's upright axis; halfway round it keeps `clear` further away from that. Also
-- returns how far round it goes, in radians: given back as `before` it keeps going that way, although the goal moves.
function ViewMath.Swing(
	from: CFrame,
	to: CFrame,
	axis: Vector3,
	clear: number,
	share: number,
	before: number?
): (CFrame, number)
	local a, b = from.Position - axis, to.Position - axis
	local wideA, wideB = math.sqrt(a.X * a.X + a.Z * a.Z), math.sqrt(b.X * b.X + b.Z * b.Z)
	local turnA = math.atan2(a.X, a.Z)
	local around = (math.atan2(b.X, b.Z) - turnA + math.pi) % (math.pi * 2) - math.pi
	if before then
		around += math.round((before - around) / (math.pi * 2)) * math.pi * 2
	end
	if share >= 1 then
		return to, around
	end
	local turn = turnA + around * share
	local wide = wideA
		+ (wideB - wideA) * share
		+ math.sin(math.pi * share) * clear * math.min(1, math.abs(around) / math.pi)
	local at = axis + Vector3.new(math.sin(turn) * wide, a.Y + (b.Y - a.Y) * share, math.cos(turn) * wide)
	-- It turns the way it goes, so that it looks at the body all the time
	local pitchA, yawA, rollA = from:ToOrientation()
	local pitchB, yawB, rollB = to:ToOrientation()
	local yaw = (yawB - yawA + math.pi) % (math.pi * 2) - math.pi
	if math.abs(around) > math.pi / 2 then
		yaw += math.round((around - yaw) / (math.pi * 2)) * math.pi * 2
	end
	local roll = (rollB - rollA + math.pi) % (math.pi * 2) - math.pi
	local turned = CFrame.fromOrientation(pitchA + (pitchB - pitchA) * share, yawA + yaw * share, rollA + roll * share)
	return CFrame.new(at) * turned, around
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
