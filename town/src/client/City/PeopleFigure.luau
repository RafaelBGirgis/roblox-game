--!strict
-- The body of one tiny person (or sheep, or cart): a few parts, plain or meshes, that can be dressed anew, so that nobody has to
-- be made again when they change what they carry or when the camera comes nearer.
--
-- The first part is welded to a body part of the golem, the others to the first. Moving is one Weld.C0, so nobody ever
-- lags behind however fast the golem runs. Parts that are not shown are out of the world and cost nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityStyle = require(Shared.Config.CityStyle)
local Types = require(Shared.Config.CityMeshes.Types)

export type Shape = "Block" | "Ball" | "Cylinder"
export type Wear = {
	Shape: Shape,
	Size: Vector3, -- body units
	At: CFrame, -- from the figure's middle
	Color: Color3,
	From: number, -- the least look it is part of: 1 far, 2 some, 3 whole
	Mesh: BasePart?, -- a mesh to copy in place of the plain shape
	Glow: boolean?, -- a lamp
	Joint: Vector3?, -- where it bends (a shoulder, a hip), from the figure's middle
}
type Slot = { Part: BasePart, Mesh: BasePart?, Weld: Weld, Wear: Wear?, Color: Color3?, Shown: boolean, Home: CFrame }
export type Figure = {
	Slots: { Slot },
	Look: number, -- 0 not shown
	Scale: number,
	Body: BasePart?,
	Offset: CFrame?, -- from that part's middle, in studs; nil when it is the middle
	Pose: CFrame, -- studs
	Folder: Instance?,
	Shown: number, -- parts in the world
}

local PeopleFigure = {}

-- A cylinder lies along X; this puts it upright
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

function PeopleFigure.New(): Figure
	return {
		Slots = {},
		Look = 0,
		Scale = 1,
		Pose = CFrame.identity,
		Shown = 0,
	}
end

function PeopleFigure.Upright(diameter: number, height: number, at: CFrame, color: Color3, from: number): Wear
	return {
		Shape = "Cylinder",
		Size = Vector3.new(height, diameter, diameter),
		At = at * UPRIGHT,
		Color = color,
		From = from,
	}
end

local function newPart(mesh: BasePart?): BasePart
	local part: BasePart
	if mesh then
		part = mesh:Clone()
	else
		local plain = Instance.new("Part")
		plain.TopSurface = Enum.SurfaceType.Smooth
		plain.BottomSurface = Enum.SurfaceType.Smooth
		part = plain
	end
	part.Anchored = false
	part.Name = "Person"
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.RootPriority = -127 -- never become the root of the body it rides on
	part.Material = Enum.Material.SmoothPlastic
	return part
end

local function newSlot(): Slot
	local part = newPart(nil)
	local weld = Instance.new("Weld")
	weld.Part1 = part
	weld.Parent = part
	return { Part = part, Weld = weld, Shown = false, Home = CFrame.identity }
end

local SHAPES: { [Shape]: Enum.PartType } =
	{ Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }

-- What a slot shows from now on. Only for slots that are out of the world.
local function put(slot: Slot, wear: Wear)
	slot.Wear = wear
	if slot.Mesh ~= wear.Mesh then
		local old = slot.Part
		local part = newPart(wear.Mesh)
		slot.Weld.Part1 = part
		slot.Weld.Parent = part
		local sign = old:FindFirstChild("Name")
		if sign then
			sign.Parent = part
		end
		old:Destroy()
		slot.Part, slot.Mesh, slot.Color = part, wear.Mesh, nil
	end
	slot.Part.Material = if wear.Glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if wear.Mesh == nil then
		(slot.Part :: Part).Shape = SHAPES[wear.Shape]
	end
	if slot.Color ~= wear.Color then
		slot.Color = wear.Color
		slot.Part.Color = wear.Color
	end
end

-- The wears of a model from Blender (Meshed.Pieces), `size` body units to its unit. `base`: its ground from the figure's
-- middle. The first carries the others and is all that is seen from afar.
function PeopleFigure.FromMeshes(
	pieces: { { Piece: Types.Piece, Mesh: BasePart } },
	size: number,
	base: CFrame,
	color: Color3
): { Wear }
	local wears: { Wear } = {}
	local colors: { [string]: Color3 } = CityStyle.Colors
	for index, entry in pieces do
		local piece = entry.Piece
		wears[index] = {
			Shape = "Block",
			Size = piece.Size * size,
			At = base * CFrame.new(piece.At * size),
			Color = if piece.Glow then colors[piece.Name] elseif piece.Glass then colors.Window else color,
			From = if index == 1 then 1 else 2,
			Mesh = entry.Mesh,
			Glow = piece.Glow,
			Joint = if piece.Pivot then (base * CFrame.new(piece.Pivot * size)).Position else nil,
		}
	end
	return wears
end

-- Puts the parts in and out of the world as the look asks for. Everything is in its place before its weld takes hold:
-- a weld that finds its part elsewhere could drag the golem along.
local function refresh(figure: Figure)
	local body, folder = figure.Body, figure.Folder
	local look = if body and folder then figure.Look else 0
	local root = figure.Slots[1]
	local scale = figure.Scale
	local shown = 0
	for index, slot in figure.Slots do
		local wear = slot.Wear
		local wanted = wear ~= nil and wear.From <= look
		if wanted then
			shown += 1
		end
		if wanted == slot.Shown then
			continue
		end
		slot.Shown = wanted
		if not wanted or wear == nil or body == nil then
			slot.Part.Parent = nil
			continue
		end
		slot.Part.Size = wear.Size * scale
		if index == 1 then
			local place = if figure.Offset then figure.Offset * figure.Pose else figure.Pose
			slot.Weld.Part0 = body
			slot.Weld.C0 = place
			slot.Weld.C1 = scaled(wear.At, scale):Inverse()
			slot.Part.CFrame = body.CFrame * place * scaled(wear.At, scale)
		else
			local first = root.Wear :: Wear
			slot.Home = scaled(first.At:Inverse() * wear.At, scale)
			slot.Weld.Part0 = root.Part
			slot.Weld.C0 = slot.Home
			slot.Part.CFrame = root.Part.CFrame * slot.Home
		end
		slot.Part.Parent = folder
	end
	figure.Shown = shown
end

-- Clothes for the whole figure; the first is the one that is always shown.
function PeopleFigure.Dress(figure: Figure, wears: { Wear })
	PeopleFigure.Hide(figure)
	for index, wear in wears do
		local slot = figure.Slots[index]
		if slot == nil then
			slot = newSlot()
			figure.Slots[index] = slot
		end
		put(slot, wear)
	end
	for index = #wears + 1, #figure.Slots do
		figure.Slots[index].Wear = nil
	end
end

-- Another thing in their hands, or nothing. What is not shown yet appears with the next Show.
function PeopleFigure.Give(figure: Figure, index: number, wear: Wear?)
	local slot = figure.Slots[index]
	if slot == nil then
		if wear == nil then
			return
		end
		slot = newSlot()
		figure.Slots[index] = slot
	end
	if slot.Shown then
		slot.Shown = false
		slot.Part.Parent = nil
	end
	if wear then
		put(slot, wear)
	else
		slot.Wear = nil
	end
	refresh(figure)
end

-- How many parts a look would take
function PeopleFigure.Cost(figure: Figure, look: number): number
	local count = 0
	for _, slot in figure.Slots do
		local wear = slot.Wear
		if wear and wear.From <= look then
			count += 1
		end
	end
	return count
end

function PeopleFigure.SetLook(figure: Figure, look: number)
	if figure.Look ~= look then
		figure.Look = look
		refresh(figure)
	end
end

-- On another part of the golem, or on the same one at another size.
function PeopleFigure.Ride(figure: Figure, body: BasePart?, offset: CFrame?, scale: number, folder: Instance?)
	if figure.Body == body and figure.Scale == scale and figure.Folder == folder then
		return
	end
	PeopleFigure.Hide(figure)
	figure.Body, figure.Offset, figure.Scale, figure.Folder = body, offset, scale, folder
end

function PeopleFigure.Hide(figure: Figure)
	figure.Look = 0
	refresh(figure)
end

-- Where the figure's middle is, in body units, and how it is turned: this is all that happens in a frame.
function PeopleFigure.Move(figure: Figure, x: number, y: number, z: number, pitch: number, yaw: number, roll: number)
	local scale = figure.Scale
	local pose = CFrame.fromEulerAnglesYXZ(pitch, yaw, roll) + Vector3.new(x * scale, y * scale, z * scale)
	figure.Pose = pose
	local root = figure.Slots[1]
	if root.Shown then
		root.Weld.C0 = if figure.Offset then figure.Offset * pose else pose
	end
end

-- Moves the arms or a tool: `motion` turns it around `pivot` (from the figure's middle), nil puts it back.
function PeopleFigure.Turn(figure: Figure, index: number, motion: CFrame?)
	local slot = figure.Slots[index]
	local wear = if slot then slot.Wear else nil
	if wear == nil or not slot.Shown then
		return
	end
	if motion == nil then
		slot.Weld.C0 = slot.Home
		return
	end
	local first = figure.Slots[1].Wear :: Wear
	slot.Weld.C0 = scaled(first.At:Inverse() * motion, figure.Scale)
end

-- Bends an arm or a leg in its joint; nil puts it back.
function PeopleFigure.Bend(figure: Figure, index: number, turn: CFrame?)
	local slot = figure.Slots[index]
	local wear = if slot then slot.Wear else nil
	if wear == nil or not slot.Shown then
		return
	end
	local joint = wear.Joint
	if turn == nil or joint == nil then
		slot.Weld.C0 = slot.Home
		return
	end
	local first = figure.Slots[1].Wear :: Wear
	local around = CFrame.new(joint)
	slot.Weld.C0 = scaled(first.At:Inverse() * around * turn * around:Inverse() * wear.At, figure.Scale)
end

function PeopleFigure.Destroy(figure: Figure)
	for _, slot in figure.Slots do
		slot.Part:Destroy()
	end
	figure.Slots = {}
	figure.Look, figure.Shown = 0, 0
end

return table.freeze(PeopleFigure)
