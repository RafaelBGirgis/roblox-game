--!strict
-- While somebody builds, scenery between the camera and their body fades away, on their own screen only.
-- Leaves cannot be found with rays (CanQuery is off), so this compares places. Only the island's scenery, not its ground.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UiConfig = require(Shared.Config.UiConfig)

type Thing = { Part: BasePart, At: Vector3, Reach: number, Top: number }

local ClearView = {}

local VIEW = UiConfig.ClearView
local things: { Thing }? = nil -- the scenery stands still, so it is listed once each time building starts
local hidden: { [BasePart]: number } = {} -- 0..1, how far gone
local blocking: { [BasePart]: boolean } = {}
local looked = 0

-- Only what is near: the overworld has more than ten thousand parts, and a body that builds sits still
local function list(target: Vector3): { Thing }
	local found: { Thing } = {}
	local island = workspace:FindFirstChild("Island")
	if island == nil then
		return found
	end
	for _, folder in island:GetChildren() do
		if table.find(VIEW.Keep, folder.Name) then
			continue
		end
		for _, part in folder:GetDescendants() do
			if
				part:IsA("BasePart")
				and part.Transparency < 1
				and (part.Position - target).Magnitude < VIEW.Reach + part.Size.Magnitude / 2
			then
				local turn, half = part.CFrame, part.Size / 2
				local up = math.abs(turn.XVector.Y) * half.X
					+ math.abs(turn.YVector.Y) * half.Y
					+ math.abs(turn.ZVector.Y) * half.Z
				table.insert(
					found,
					{ Part = part, At = part.Position, Reach = half.Magnitude, Top = part.Position.Y + up }
				)
			end
		end
	end
	return found
end

-- Whether the part reaches into the cone from the eye to a circle of `radius` around the target
local function inTheWay(thing: Thing, eye: Vector3, target: Vector3, radius: number): boolean
	local line = target - eye
	local along = math.clamp((thing.At - eye):Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
	if (eye + line * along - thing.At).Magnitude > thing.Reach + radius then
		return false
	end
	local half = thing.Part.Size / 2
	for step = 0, VIEW.Steps do
		local share = step / VIEW.Steps
		local place = thing.Part.CFrame:PointToObjectSpace(eye + line * share)
		local outside = place - place:Max(-half):Min(half)
		if outside.Magnitude < radius * math.max(share, VIEW.EyeShare) then
			return true
		end
	end
	return false
end

-- Every frame. Without a target everything comes back. `floor` is the height below which nothing is in the way.
function ClearView.Step(dt: number, eye: Vector3, target: Vector3?, radius: number, floor: number)
	if target == nil then
		things = nil
		table.clear(blocking)
		if next(hidden) == nil then
			return
		end
	elseif os.clock() - looked > VIEW.LookSeconds then
		looked = os.clock()
		local all = things or list(target)
		things = all
		table.clear(blocking)
		for _, thing in all do
			if thing.Top > floor and inTheWay(thing, eye, target, radius) then
				blocking[thing.Part] = true
				hidden[thing.Part] = hidden[thing.Part] or 0
			end
		end
	end
	local change = dt / VIEW.FadeSeconds
	for part, gone in hidden do
		gone = math.clamp(gone + (if blocking[part] then change else -change), 0, 1)
		part.LocalTransparencyModifier = gone
		hidden[part] = if gone > 0 or blocking[part] then gone else nil
	end
end

return ClearView
