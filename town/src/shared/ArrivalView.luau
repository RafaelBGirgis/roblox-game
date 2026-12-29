--!strict
-- The first look after a journey from the map: where the camera stands, for CameraController, and whether anything of the
-- scenery is in its way, for TravelService, which looks for a spot where nothing is. Scenery cannot be found with rays or
-- overlaps (CanQuery is off, Shared/Models), so it is compared as boxes. Studs. Pure but for `List`.
local TravelConfig = require(script.Parent.Config.TravelConfig)
local UiConfig = require(script.Parent.Config.UiConfig)

export type Box = { Frame: CFrame, Half: Vector3 }

local ArrivalView = {}

local SLOPE = 0.35 -- how far the camera behind a golem looks down, for each stud forwards
local SHEER = 0.5 -- what is more transparent than this hides nothing

-- Which way a camera looks that stands `distance` from a golem's head and sees a place over his shoulder, for screens too
-- narrow for both beside each other. `place` counts from the head. Angles in degrees: the camera looks down by `pitch`,
-- and the place is `aside` right of the middle. From there a place far off in body lengths, as for a small golem, would
-- be near the top, under the bars. So the camera looks down less, until the place is no more than `rise` above the
-- middle; then it is over the head and not beside it, and needs less of `aside` as well.
function ArrivalView.OverShoulder(place: Vector3, distance: number, pitch: number, aside: number, rise: number): Vector3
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

-- Which way the camera looks. `facing` is level and of length 1; `place` counts from the head, nil for no journey. `factor`
-- is above 1 on narrow screens (ViewMath.WalkFactor). `slope`: how far it looks down for each stud forwards.
function ArrivalView.Direction(
	facing: Vector3,
	place: Vector3?,
	distance: number,
	factor: number,
	slope: number?
): Vector3
	if place and factor > 1 and place.Magnitude < UiConfig.ArriveReach then
		return ArrivalView.OverShoulder(
			place,
			distance,
			UiConfig.ArrivePitch,
			UiConfig.ArriveAside,
			UiConfig.ArriveRise
		)
	end
	return (facing - Vector3.new(0, slope or SLOPE, 0)).Unit
end

-- What stands under `root` and can be seen, near enough to `center` to matter. A model that waits for its mesh is an
-- invisible part until then (Shared/Models).
function ArrivalView.List(root: Instance, center: Vector3, reach: number): { Box }
	local list: { Box } = {}
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local frame, half = part.CFrame, part.Size / 2
		if
			(frame.Position - center).Magnitude < reach + half.Magnitude
			and (part.Transparency < SHEER or (part:GetAttribute("Model") and not part:GetAttribute("Sheer")))
		then
			table.insert(list, { Frame = frame, Half = half })
		end
	end
	return list
end

-- Whether the straight way between two points comes nearer than `room` to the box
function ArrivalView.Hits(box: Box, from: Vector3, to: Vector3, room: number): boolean
	local a, b = box.Frame:PointToObjectSpace(from), box.Frame:PointToObjectSpace(to)
	local first, last = 0, 1 -- the share of the way that lies inside, cut down one axis after the other
	for _, axis in { { a.X, b.X, box.Half.X }, { a.Y, b.Y, box.Half.Y }, { a.Z, b.Z, box.Half.Z } } do
		local start, way, half = axis[1], axis[2] - axis[1], axis[3] + room
		if math.abs(way) < 1e-6 then
			if math.abs(start) > half then
				return false
			end
		else
			local one, two = (-half - start) / way, (half - start) / way
			first = math.max(first, math.min(one, two))
			last = math.min(last, math.max(one, two))
			if first > last then
				return false
			end
		end
	end
	return true
end

-- Whether the camera sees a golem of this scale that arrives at `at` on the ground, on wide screens and on upright phones.
-- `heightAt` is the height of the ground.
function ArrivalView.IsClear(
	boxes: { Box },
	heightAt: (x: number, z: number) -> number,
	at: Vector3,
	facing: Vector3,
	place: Vector3,
	scale: number
): boolean
	local head = at + Vector3.new(0, (UiConfig.WalkRoot + UiConfig.WalkHeight) * scale, 0)
	for _, factor in { 1, UiConfig.WalkNarrowMost } do
		local distance = UiConfig.WalkDistance * scale * factor
		local back = -ArrivalView.Direction(facing, place - head, distance, factor)
		local eye = head + back * distance
		for step = 1, UiConfig.ArriveSteps do
			local point = head:Lerp(eye, step / UiConfig.ArriveSteps)
			if point.Y < heightAt(point.X, point.Z) + UiConfig.ArriveRoom then
				return false
			end
		end
		local near = head + back * scale -- what touches the golem's own body does not hide it
		for _, box in boxes do
			if ArrivalView.Hits(box, near, eye, UiConfig.ArriveRoom) then
				return false
			end
		end
	end
	return true
end

-- Whether a golem of this scale has room for his arms at `at` on the ground: no cliff, trunk or hillside reaches into them.
function ArrivalView.HasRoom(
	boxes: { Box },
	heightAt: (x: number, z: number) -> number,
	at: Vector3,
	facing: Vector3,
	scale: number
): boolean
	local arms = TravelConfig.Arms
	local side = Vector3.new(-facing.Z, 0, facing.X)
	for _, hand in { -1, 1 } do
		local out = at + side * hand * (arms.Half + arms.Room) * scale
		if heightAt(out.X, out.Z) > at.Y + (arms.Heights[1] - arms.Room) * scale then
			return false
		end
	end
	for _, height in arms.Heights do
		local middle = at + Vector3.new(0, height * scale, 0)
		local left, right = middle - side * arms.Half * scale, middle + side * arms.Half * scale
		for _, box in boxes do
			if ArrivalView.Hits(box, left, right, arms.Room * scale) then
				return false
			end
		end
	end
	return true
end

return table.freeze(ArrivalView)
