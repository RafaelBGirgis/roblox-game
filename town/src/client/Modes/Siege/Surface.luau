--!strict
-- Places on the stone of the colossus (Config/Modes/SiegeRoutes), for the frames it has at this moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CONFIG = require(Shared.Config.Modes.Siege)
local Colossus = require(Shared.Colossus)
local WAYS = require(Shared.Config.Modes.SiegeRoutes)

local Surface = {}

local function point(frames: Colossus.Frames, entry: { any }, scale: number): (Vector3, Vector3)
	local frame = frames[entry[1]]
	local at = Vector3.new(entry[2], entry[3], entry[4]) * scale
	local out: Vector3 = frame:VectorToWorldSpace(Vector3.new(entry[5], entry[6], entry[7]))
	return frame:PointToWorldSpace(at) :: Vector3, out
end

-- Where on the stone, and the way out of it
function Surface.At(frames: Colossus.Frames, way: number, share: number, scale: number): (Vector3, Vector3)
	local points = WAYS[way].Points
	local along = math.clamp(share, 0, 1) * (#points - 1)
	local index = math.min(math.floor(along), #points - 2)
	local a, outA = point(frames, points[index + 1], scale)
	local b, outB = point(frames, points[index + 2], scale)
	local rest = along - index
	return a:Lerp(b, rest), outA:Lerp(outB, rest).Unit
end

-- The part and the offset (body units) of a node, to hang something there
function Surface.Hook(node: string): (string, Vector3, Vector3)
	for _, way in WAYS do
		local entry = if way.From == node then way.Points[1] elseif way.To == node then way.Points[#way.Points] else nil
		if entry then
			local at: any = entry
			return at[1], Vector3.new(at[2], at[3], at[4]), Vector3.new(at[5], at[6], at[7])
		end
	end
	error(`no way to {node}`)
end

-- How a sieger holds on there: the middle of his body, his face to the stone, or standing where it is level enough
function Surface.Cling(at: Vector3, out: Vector3, scale: number, ahead: Vector3): CFrame
	local flat = Vector3.new(out.X, 0, out.Z)
	local stands = math.clamp((out.Y - 0.45) / 0.35, 0, 1)
	local face = if flat.Magnitude > 0.15 then -flat.Unit else Vector3.new(ahead.X, 0, ahead.Z).Unit
	local hang = CFrame.lookAlong(at + out * CONFIG.Cling * scale, face)
	local stand = CFrame.lookAlong(at + Vector3.new(0, 3 * scale, 0), face)
	return hang:Lerp(stand, stands)
end

return Surface
