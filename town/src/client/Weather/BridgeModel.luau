--!strict
-- One rope bridge between two moving points: planks, ropes, lanterns and tiny traffic.
-- `Update` places everything; it is cheap enough to run each frame for a bridge or two.
local BridgeModel = {}
BridgeModel.__index = BridgeModel

local PLANKS = 18
local ROPES = 9 -- pieces per side
local WALKERS = 4
local WIDTH = 0.46 -- body units
local RAIL = 0.3
local SAG = 0.1 -- share of the length

local rgb = Color3.fromRGB
local WOOD = { rgb(196, 146, 94), rgb(178, 128, 80), rgb(210, 162, 108) }
local ROPE = rgb(240, 220, 176)
local GLOW = rgb(255, 208, 116)
local SHIRTS = { rgb(236, 94, 84), rgb(70, 160, 210), rgb(250, 190, 70), rgb(140, 196, 96) }
local SKIN = rgb(250, 212, 170)

export type BridgeModel = typeof(setmetatable(
	{} :: {
		Folder: Folder,
		Scale: number,
		Length: number,
		Planks: { Part },
		Ropes: { { Part } },
		Posts: { Part },
		Lanterns: { Part },
		Bodies: { Part },
		Heads: { Part },
		Parts: { BasePart },
		Frames: { CFrame },
	},
	BridgeModel
))

function BridgeModel.new(parent: Instance, scale: number): BridgeModel
	local folder = Instance.new("Folder")
	folder.Name = "Bridge"
	local all: { BasePart } = {}
	local function add(size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
		local part = Instance.new("Part")
		part.Shape = shape or Enum.PartType.Block
		part.Size = size * scale
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = folder
		table.insert(all, part)
		return part
	end

	local self = setmetatable({
		Folder = folder,
		Scale = scale,
		Length = 0,
		Planks = {},
		Ropes = { {}, {} },
		Posts = {},
		Lanterns = {},
		Bodies = {},
		Heads = {},
		Parts = all,
		Frames = {}, -- filled by Update: exactly one per part, or BulkMoveTo refuses
	}, BridgeModel)

	for index = 1, PLANKS do
		table.insert(self.Planks, add(Vector3.new(WIDTH, 0.05, 0.1), WOOD[index % #WOOD + 1], Enum.Material.Wood))
	end
	for _, side in self.Ropes do
		for _ = 1, ROPES do
			table.insert(side, add(Vector3.new(0.035, 0.035, 0.1), ROPE))
		end
	end
	for index = 1, 4 do
		table.insert(self.Posts, add(Vector3.new(0.07, 0.5, 0.07), WOOD[2], Enum.Material.Wood))
		local lantern = add(Vector3.one * 0.13, GLOW, Enum.Material.Neon, Enum.PartType.Ball)
		if index % 2 == 1 then
			local light = Instance.new("PointLight")
			light.Color = GLOW
			light.Range = 3 * scale
			light.Brightness = 1.2
			light.Parent = lantern
		end
		table.insert(self.Lanterns, lantern)
	end
	for index = 1, WALKERS do
		table.insert(self.Bodies, add(Vector3.new(0.075, 0.1, 0.06), SHIRTS[(index - 1) % #SHIRTS + 1]))
		table.insert(self.Heads, add(Vector3.one * 0.075, SKIN, nil, Enum.PartType.Ball))
	end
	folder.Parent = parent
	return self
end

local function pointAt(from: Vector3, to: Vector3, along: number, sag: number): Vector3
	return from:Lerp(to, along) - Vector3.new(0, 4 * along * (1 - along) * sag, 0)
end

local function frameBetween(a: Vector3, b: Vector3): CFrame
	return if (b - a).Magnitude > 1e-3 then CFrame.lookAt((a + b) / 2, b) else CFrame.new(a)
end

-- `rolledOut` 0..1: the part that is not out yet sits in a roll at the free end. `clock` moves the traffic.
function BridgeModel.Update(self: BridgeModel, from: Vector3, to: Vector3, rolledOut: number, clock: number)
	local scale = self.Scale
	local length = math.max((to - from).Magnitude, 0.1)
	local sag = length * SAG * rolledOut
	-- Bodies sway a little all the time; pieces are only resized when it shows.
	if math.abs(length - self.Length) > self.Length * 0.03 then
		self.Length = length
		local curve = length * 1.04
		for _, plank in self.Planks do
			plank.Size = Vector3.new(WIDTH * scale, 0.05 * scale, curve / PLANKS * 0.8)
		end
		for _, side in self.Ropes do
			for _, rope in side do
				rope.Size = Vector3.new(0.035 * scale, 0.035 * scale, curve / ROPES * 1.03)
			end
		end
	end

	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local ahead = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local across = Vector3.new(-ahead.Z, 0, ahead.X)
	local tip = pointAt(from, to, rolledOut, sag)
	local rollRadius = scale * (0.06 + 0.24 * (1 - rolledOut))
	local rollCenter = tip + Vector3.new(0, rollRadius, 0)

	local frames = self.Frames
	local count = 0
	local function place(frame: CFrame)
		count += 1
		frames[count] = frame
	end
	-- A piece from `a` to `b` (shares of the bridge), or its place in the roll
	local function piece(a: number, b: number, offset: Vector3)
		if b <= rolledOut + 1e-3 then
			place(frameBetween(pointAt(from, to, a, sag), pointAt(from, to, b, sag)) + offset)
		else
			local turn = (a - rolledOut) * 26
			local around = ahead * math.sin(turn) - Vector3.new(0, math.cos(turn), 0)
			place(
				CFrame.lookAt(rollCenter + around * rollRadius, rollCenter + around * rollRadius + across)
						* CFrame.Angles(0, math.pi / 2, turn)
					+ Vector3.new(offset.X, 0, offset.Z)
			)
		end
	end

	-- The order must match the order parts were made in `new`.
	for index = 1, PLANKS do
		piece((index - 1) / PLANKS, index / PLANKS, Vector3.zero)
	end
	for side = -1, 1, 2 do
		local offset = across * side * WIDTH / 2 * scale + Vector3.new(0, RAIL * scale, 0)
		for index = 1, ROPES do
			piece((index - 1) / ROPES, index / ROPES, offset)
		end
	end
	for index = 1, 4 do
		local atEnd = index > 2
		local side = if index % 2 == 1 then 1 else -1
		local base = (if atEnd then tip else from) + across * side * WIDTH / 2 * scale
		place(CFrame.new(base + Vector3.new(0, 0.22 * scale, 0)))
		place(CFrame.new(base + Vector3.new(0, 0.53 * scale, 0)))
	end
	for index = 1, WALKERS do
		-- Back and forth, each at their own pace, keeping to the right
		local phase = (clock * (0.09 + index * 0.012) + index * 0.29) % 2
		local forward = phase < 1
		local along = math.min(if forward then phase else 2 - phase, rolledOut)
		local lane = across * (if forward then 0.09 else -0.09) * scale
		local hop = math.abs(math.sin(clock * 9 + index)) * 0.03
		local foot = pointAt(from, to, along, sag) + lane + Vector3.new(0, (0.03 + hop) * scale, 0)
		local heading = if forward then ahead else -ahead
		place(CFrame.lookAt(foot + Vector3.new(0, 0.05 * scale, 0), foot + Vector3.new(0, 0.05 * scale, 0) + heading))
		place(CFrame.new(foot + Vector3.new(0, 0.135 * scale, 0)))
	end
	workspace:BulkMoveTo(self.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function BridgeModel.Destroy(self: BridgeModel)
	self.Folder:Destroy()
end

return BridgeModel
