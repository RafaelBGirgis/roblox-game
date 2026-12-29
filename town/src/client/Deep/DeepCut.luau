--!strict
-- Cuts away what stands between the camera of the mine and the hero: walls, columns, pillars, the posts of a lift. They fade
-- out while they are in the way and come back afterwards. Nothing of the game changes by it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Feel = require(ReplicatedStorage:WaitForChild("Shared").Config.Deep.Feel)

local CUT = Feel.Camera.Cut
local STEPS = 6 -- between solid and gone, so that parts are not written to every frame
local SHORT = 9 -- studs before the hero where the look ends: the wall behind their back stays

type Screen = { Part: BasePart, Reach: number, Gone: number, Written: number, Hides: boolean }

local DeepCut = {}

local screens: { Screen } = {}
local counted = -1 -- pieces of the level when they were last looked through
local since = 0

-- Whether the line from `from` to `to` meets a box that is `margin` bigger on every side.
function DeepCut.Meets(frame: CFrame, size: Vector3, from: Vector3, to: Vector3, margin: number): boolean
	local a, b = frame:PointToObjectSpace(from), frame:PointToObjectSpace(to)
	local starts, ends, sizes = { a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, { size.X, size.Y, size.Z }
	local first, last = 0, 1
	for axis = 1, 3 do
		local start = starts[axis]
		local way, half = ends[axis] - start, sizes[axis] / 2 + margin
		if math.abs(way) < 1e-4 then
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

local function gather(home: Instance, ground: number)
	local pieces = home:GetChildren()
	if #pieces == counted then
		return
	end
	counted = #pieces
	local known: { [Instance]: Screen } = {}
	for _, screen in screens do
		known[screen.Part] = screen
	end
	table.clear(screens)
	for _, item in pieces do
		if item:IsA("BasePart") and item.Name ~= "Roof" then
			local reach = item.Size.Magnitude / 2
			if known[item] then
				table.insert(screens, known[item])
			elseif reach * 2 > CUT.High * 0.8 and item.CFrame.Position.Y + reach > ground + CUT.High then
				-- What lies flat hides nobody
				local low = math.abs(item.CFrame.UpVector.Y) > 0.9 and item.Size.Y < 4
				if not low then
					table.insert(screens, { Part = item, Reach = reach, Gone = 0, Written = 0, Hides = false })
				end
			end
		end
	end
end

function DeepCut.Clear()
	table.clear(screens)
	counted = -1
end

-- Every frame. `home`: the folder that holds the level; `feet`: where the hero stands.
function DeepCut.Step(dt: number, home: Instance, eye: Vector3, feet: Vector3)
	since += dt
	if since >= CUT.Every then
		since = 0
		gather(home, feet.Y)
		local chest = feet + Vector3.yAxis * 9
		local way = eye - chest
		local to = chest + way.Unit * math.min(SHORT, way.Magnitude / 2)
		for _, screen in screens do
			local part = screen.Part
			local off = part.CFrame.Position - eye
			local near = off.X * off.X + off.Z * off.Z < (CUT.Within + screen.Reach) ^ 2
			screen.Hides = near and DeepCut.Meets(part.CFrame, part.Size, eye, to, CUT.Margin)
		end
	end
	for _, screen in screens do
		local goal = if screen.Hides then 1 else 0
		if screen.Gone ~= goal then
			local step = dt * CUT.Speed
			screen.Gone = if goal == 1 then math.min(1, screen.Gone + step) else math.max(0, screen.Gone - step)
			local clear = math.floor(screen.Gone * STEPS + 0.5) / STEPS
			if clear ~= screen.Written then
				screen.Written = clear
				screen.Part.LocalTransparencyModifier = clear
			end
		end
	end
end

return table.freeze(DeepCut)
