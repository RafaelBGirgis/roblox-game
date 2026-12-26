--!strict
-- The body of one tiny person (or sheep, or cart): a few parts, plain or meshes, that can be dressed anew, so that nobody has to
-- be made again when they change what they carry or when the camera comes nearer.
--
-- Nothing is joined to the golem: with thousands of parts on him, changing one joint costs 20 to 35 microseconds (measured in
-- Studio on 2026-12-25). Move, Turn and Bend only note where things are; PeopleFigure.Place puts all of them there in one go,
-- once per frame before the picture is drawn, so nobody lags behind however fast the golem runs. Parts that are not shown
-- are out of the world and cost nothing.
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
type Slot = {
	Part: BasePart,
	Mesh: BasePart?,
	Wear: Wear?,
	Color: Color3?,
	Shown: boolean,
	Home: CFrame, -- from the first part, in studs, at rest
	At: CFrame, -- and now
}
export type Figure = {
	Slots: { Slot },
	Look: number, -- 0 not shown
	Scale: number,
	Body: BasePart?,
	Offset: CFrame?, -- from that part's middle, in studs; nil when it is the middle
	Pose: CFrame, -- studs
	Folder: Instance?,
	Shown: number, -- parts in the world
	Moved: boolean, -- since they were last put in place
	Base: CFrame?, -- where the body part was then
	First: CFrame, -- the first part from the figure's middle, in studs
}

local PeopleFigure = {}

local out: { [Figure]: boolean } = {} -- all that have parts in the world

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
		Moved = false,
		First = CFrame.identity,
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
	part.Anchored = true
	part.Name = "Person"
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	return part
end

local function newSlot(): Slot
	return { Part = newPart(nil), Shown = false, Home = CFrame.identity, At = CFrame.identity }
end

local SHAPES: { [Shape]: Enum.PartType } =
	{ Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }

-- What a slot shows from now on. Only for slots that are out of the world.
local function put(slot: Slot, wear: Wear)
	slot.Wear = wear
	if slot.Mesh ~= wear.Mesh then
		local old = slot.Part
		local part = newPart(wear.Mesh)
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

-- Where the first part is, with the body part at `base`
local function rootAt(figure: Figure, base: CFrame): CFrame
	local place = if figure.Offset then figure.Offset * figure.Pose else figure.Pose
	return base * place * figure.First
end

-- Puts the parts in and out of the world as the look asks for
local function refresh(figure: Figure)
	local body, folder = figure.Body, figure.Folder
	local look = if body and folder then figure.Look else 0
	local first = if figure.Slots[1] then figure.Slots[1].Wear else nil
	local scale = figure.Scale
	if first then
		figure.First = scaled(first.At, scale)
	end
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
		if not wanted or wear == nil or body == nil or first == nil then
			slot.Part.Parent = nil
			continue
		end
		slot.Part.Size = wear.Size * scale
		slot.Home = if index == 1 then CFrame.identity else scaled(first.At:Inverse() * wear.At, scale)
		slot.At = slot.Home
		slot.Part.CFrame = rootAt(figure, body.CFrame) * slot.At
		slot.Part.Parent = folder
	end
	figure.Shown = shown
	figure.Moved = true
	out[figure] = if shown > 0 then true else nil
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

-- Where the figure's middle is, in body units, and how it is turned
function PeopleFigure.Move(figure: Figure, x: number, y: number, z: number, pitch: number, yaw: number, roll: number)
	local scale = figure.Scale
	local pose = CFrame.fromEulerAnglesYXZ(pitch, yaw, roll) + Vector3.new(x * scale, y * scale, z * scale)
	figure.Pose = pose
	figure.Moved = true
end

local function rest(figure: Figure, slot: Slot)
	if slot.At ~= slot.Home then
		slot.At = slot.Home
		figure.Moved = true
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
		rest(figure, slot)
		return
	end
	local first = figure.Slots[1].Wear :: Wear
	slot.At = scaled(first.At:Inverse() * motion, figure.Scale)
	figure.Moved = true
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
		rest(figure, slot)
		return
	end
	local first = figure.Slots[1].Wear :: Wear
	local around = CFrame.new(joint)
	slot.At = scaled(first.At:Inverse() * around * turn * around:Inverse() * wear.At, figure.Scale)
	figure.Moved = true
end

local parts: { BasePart } = {}
local places: { CFrame } = {}

-- Puts everybody who moved, or whose golem did, where they are now. Once per frame, after all of the above.
function PeopleFigure.Place()
	table.clear(parts)
	table.clear(places)
	local bases: { [BasePart]: CFrame } = {}
	for figure in out do
		local body = figure.Body
		if body == nil then
			continue
		end
		local base = bases[body]
		if base == nil then
			base = body.CFrame
			bases[body] = base
		end
		if not figure.Moved and base == figure.Base then
			continue
		end
		figure.Moved, figure.Base = false, base
		local root = rootAt(figure, base)
		for _, slot in figure.Slots do
			if slot.Shown then
				table.insert(parts, slot.Part)
				table.insert(places, root * slot.At)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Everybody in the world: for tests
function PeopleFigure.All(): { [Figure]: boolean }
	return out
end

function PeopleFigure.Destroy(figure: Figure)
	for _, slot in figure.Slots do
		slot.Part:Destroy()
	end
	out[figure] = nil
	figure.Slots = {}
	figure.Look, figure.Shown = 0, 0
end

return table.freeze(PeopleFigure)
