--!strict
-- Who stands behind something, in a battle seen from above: men whom a tower, a roof, a tree or a golem covers shine through it in
-- their side's colour. Models cannot be found with rays, so this compares boxes. One Highlight for each side holds them all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AboveMath = require(Shared.AboveMath)
local FieldConfig = require(Shared.Config.FieldConfig)

local SHINE = FieldConfig.Above.Shine

type Box = { At: Vector3, Reach: number, Frame: CFrame, Half: Vector3, Part: BasePart }
export type Golem = { X: number, Y: number, Z: number, Radius: number }

local Behind = {}

function Behind.new(parent: Instance, colorOf: (side: number) -> Color3)
	local behind = {}
	local boxes: { Box }? = nil
	local models: { [number]: Model } = {}

	-- The field stands still: listed once. Only what is big enough to cover a man
	local function all(): { Box }
		local known = boxes
		if known then
			return known
		end
		local list: { Box } = {}
		local land = workspace:FindFirstChild("Battlefield")
		if land == nil then
			return list
		end
		for _, part in land:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 0.5 then
				local size = part.Size
				if size.Y > SHINE.High and math.max(size.X, size.Z) > SHINE.Wide then
					-- Models don't fill the corners of their boxes
					local half = size / 2 * Vector3.new(SHINE.Fill, 1, SHINE.Fill)
					local pieces = AboveMath.Boxes(part.Name)
					if pieces then
						for _, piece in pieces do
							local frame = part.CFrame * CFrame.new(size * Vector3.new(piece[1], piece[2], piece[3]))
							local own = size * Vector3.new(piece[4], piece[5], piece[6])
							table.insert(
								list,
								{ At = frame.Position, Reach = own.Magnitude, Frame = frame, Half = own, Part = part }
							)
						end
						continue
					end
					table.insert(
						list,
						{ At = part.Position, Reach = half.Magnitude, Frame = part.CFrame, Half = half, Part = part }
					)
				end
			end
		end
		boxes = list
		return list
	end

	-- What could cover somebody near a spot
	function behind.Near(at: Vector3, eye: Vector3, room: number): { Box }
		local found: { Box } = {}
		local line = eye - at
		local long = line.Magnitude
		local way = line / math.max(long, 0.01)
		for _, box in all() do
			local along = math.clamp((box.At - at):Dot(way), 0, long)
			if (at + way * along - box.At).Magnitude < box.Reach + room and box.Part.Parent then
				table.insert(found, box)
			end
		end
		return found
	end

	function behind.Covered(at: Vector3, eye: Vector3, near: { Box }, golems: { Golem }): boolean
		for _, golem in golems do
			if AboveMath.BehindGolem(at, eye, golem) then
				return true
			end
		end
		for _, box in near do
			local from, to = box.Frame:PointToObjectSpace(at), box.Frame:PointToObjectSpace(eye)
			if AboveMath.Crosses(from, to, box.Half) then
				return true
			end
		end
		return false
	end

	-- Where the men of a side are put who shine
	function behind.Of(side: number): Model
		local model: Model? = models[side]
		if not model then
			local color = colorOf(side)
			local made = Instance.new("Model")
			made.Name = `Behind{side}`
			local light = Instance.new("Highlight")
			light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			light.FillColor = color
			light.FillTransparency = SHINE.Clear
			light.OutlineColor = color:Lerp(Color3.new(1, 1, 1), 0.85)
			light.OutlineTransparency = 0.1
			light.Adornee = made
			light.Parent = made
			made.Parent = parent
			models[side], model = made, made
		end
		return model :: Model
	end
	return behind
end

return Behind
