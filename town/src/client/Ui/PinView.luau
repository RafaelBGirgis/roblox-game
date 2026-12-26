--!strict
-- The request pin: an icon in a round badge whose point turns towards the place, with the distance in giant steps.
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

local PinView = {}

local SIZE = 46
local REACH = 42 -- keeps badge, point and distance inside the bounds

-- Where the pin goes, and which way it points: straight down when the place itself is in view.
function PinView.Clamp(point: Vector2, inFront: boolean, area: Layout.Rect): (Vector2, Vector2)
	local least = Vector2.new(area.X + REACH - 10, area.Y + REACH)
	local most = Vector2.new(area.X + area.W - REACH + 10, area.Y + area.H - REACH)
	local target = point - Vector2.new(0, REACH) -- the badge floats above the spot
	if inFront and target.X >= least.X and target.X <= most.X and target.Y >= least.Y and target.Y <= most.Y then
		return target, Vector2.new(0, 1)
	end
	local center = (least + most) / 2
	local direction = point - center
	if not inFront then
		-- Behind the camera the picture is upside down; keep it low, where "turn round" is.
		direction = Vector2.new(-direction.X, math.abs(direction.Y) + 1)
	end
	if direction.Magnitude < 1 then
		direction = Vector2.new(0, 1)
	end
	direction = direction.Unit
	local half = (most - least) / 2
	local reach = math.min(
		if math.abs(direction.X) > 1e-3 then half.X / math.abs(direction.X) else math.huge,
		if math.abs(direction.Y) > 1e-3 then half.Y / math.abs(direction.Y) else math.huge
	)
	return center + direction * math.max(0, reach), direction
end

function PinView.new(root: Frame)
	local pin = Kit.Box({
		Name = "Pin",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(SIZE, SIZE),
		Visible = false,
		Parent = root,
	})
	local point = Kit.new("Frame", {
		Name = "Point",
		BackgroundColor3 = Theme.Persimmon,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		Parent = pin,
	})
	Kit.Corner(point, 4)
	local badge = Kit.new("Frame", {
		Name = "Badge",
		BackgroundColor3 = Theme.Persimmon,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = pin,
	})
	Kit.Corner(badge, SIZE / 2)
	local well = Kit.new("Frame", {
		BackgroundColor3 = Theme.Honey,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(SIZE - 8, SIZE - 8),
		Parent = badge,
	})
	Kit.Corner(well, SIZE / 2)
	local icon = Kit.Box({
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		Parent = well,
	})
	local tag = Kit.Panel({
		Name = "Steps",
		Radius = 8,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(62, 18),
		ZIndex = 3,
		Parent = pin,
	})
	local steps = Kit.Label({
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = tag,
	})

	local view = { Icon = icon }
	function view.SetVisible(visible: boolean)
		pin.Visible = visible
	end
	function view.Set(at: Vector2, direction: Vector2, count: number, time: number)
		local bob = direction * (3 * math.sin(time * 5))
		pin.Position = UDim2.fromOffset(at.X + bob.X, at.Y + bob.Y)
		point.Position = UDim2.new(0.5, direction.X * 21, 0.5, direction.Y * 21)
		point.Rotation = math.deg(math.atan2(direction.Y, direction.X)) + 45
		-- The distance goes on the side the point doesn't use.
		tag.Position = UDim2.new(0.5, 0, 0.5, if direction.Y > 0.3 then -31 else 31)
		steps.Text = if count == 1 then "1 step" else `{count} steps`
	end
	return view
end

return PinView
