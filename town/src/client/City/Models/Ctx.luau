--!strict
-- What a model is drawn with. A module in this folder returns { [kind]: (ctx: Ctx.Ctx) -> () }, and Models.Build calls it.
--
-- Everything is in cells. The origin is the middle of the footprint on the ground, the front looks to -Z, and nothing may
-- leave ctx.Fit (W wide, D deep, H high; in a cave D is at most 3). Colours are names from CityStyle.Colors.
--
--   ctx.Rank      3 = Full, 2 = Simple, 1 = Block: draw 8-22, 3-5 and 1-2 parts
--   ctx:Block / Wedge / Cylinder / Ball(name, size, cframe, color, material?)   return the part
--       Wedge: high side at +Z. Cylinder: size is (width, height, width) and it stands upright in `cframe`. Ball: any
--       size, so it can be an egg or a flat cap.
--   ctx.At(x, y, z, rx?, ry?, rz?)   a place, turned by degrees
--   ctx:Window(size, cframe)         glass that lights up at night
--   ctx:Gable(width, depth, rise, cframe, roof, wall, eaves?)   pitched roof on wall tops, gable to the front (5 parts at Full, else 2)
--   ctx:Peak(width, depth, cframe, roof)   the same roof as one part, width / 2 high, sunk into the walls: for Block. Keep it a little
--       shallower than the walls, or its lower half shows
--   ctx:Smoke(cframe)                where smoke leaves a chimney
--   ctx:In(cframe, draw)             everything in `draw` is placed relative to `cframe`
--   ctx:Spin(part, axis, pivot?) / ctx:Sway(part, axis, degrees, pivot?)   the renderer moves it: it multiplies the part's
--       Weld.C0 by a turn round the attribute "Spin" (axis x pace) or "Sway" (axis x degrees). Not the first part.
--   ctx:On(part, draw)               everything in `draw` moves along with `part`
--   ctx:Pick(list), ctx.Random:NextNumber(from?, to?), :NextInteger(from, to)   the same for the same seed
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityConfig)
local CityStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.CityStyle)
local Meshes = require(ReplicatedStorage:WaitForChild("Shared").Meshes)
local Shade = require(script.Parent.Shade)

export type Detail = "Full" | "Simple" | "Block"
export type Place = "Deck" | "Cave"
export type Fit = { W: number, D: number, H: number }

-- Speaks like Roblox's Random, but gives the same numbers everywhere
local Dice = {}
Dice.__index = Dice
export type Dice = typeof(setmetatable({} :: { State: number }, Dice))

function Dice.NextNumber(self: Dice, from: number?, to: number?): number
	self.State = (self.State * 16807 + 11) % 2147483647
	local low = from or 0
	return low + self.State / 2147483647 * ((to or 1) - low)
end

function Dice.NextInteger(self: Dice, from: number, to: number): number
	return math.min(to, from + math.floor(self:NextNumber() * (to - from + 1)))
end

local Ctx = {}
Ctx.__index = Ctx

type Data = {
	Kind: string,
	Level: number,
	Detail: Detail,
	Rank: number,
	Place: Place,
	Cave: boolean,
	Fit: Fit,
	Random: Dice,
	Model: Model,
	Cell: number,
	-- Inner matters
	Root: BasePart?,
	Base: CFrame,
	Carrier: BasePart?,
	Drawn: { [BasePart]: CFrame }, -- where it was asked for, in cells
}
export type Ctx = typeof(setmetatable({} :: Data, Ctx))

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local SHADOWS: { [string]: number } = CityStyle.Shadows :: any
local RANKS: { [string]: number } = { Full = 3, Simple = 2, Block = 1 }

function Ctx.At(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

function Ctx.new(kind: string, level: number, detail: Detail, seed: number, cell: number, place: Place): Ctx
	local entry = CityConfig[kind]
	local fit: Fit = if entry then entry.Fit else { W = 1, D = 1, H = 1 }
	local model = Instance.new("Model")
	model.Name = kind
	local dice = setmetatable({ State = math.floor(math.abs(seed) * 7919 + 104729) % 2147483647 }, Dice)
	dice:NextNumber()
	return setmetatable(
		{
			Kind = kind,
			Level = level,
			Detail = detail,
			Rank = RANKS[detail] or 3,
			Place = place,
			Cave = place == "Cave",
			Fit = {
				W = fit.W,
				D = if place == "Cave" then math.min(fit.D, CityStyle.CaveDepth) else fit.D,
				H = fit.H,
			},
			Random = dice,
			Model = model,
			Cell = cell,
			Root = nil,
			Base = CFrame.identity,
			Carrier = nil,
			Drawn = {},
		} :: Data,
		Ctx
	)
end

local function weld(part: BasePart, base: BasePart, pivot: CFrame)
	local joint = Instance.new("Weld")
	joint.C0 = base.CFrame:ToObjectSpace(pivot)
	joint.C1 = part.CFrame:ToObjectSpace(pivot)
	joint.Part0 = base
	joint.Part1 = part
	joint.Parent = part
end

local function add(
	self: Ctx,
	part: BasePart,
	name: string,
	size: Vector3,
	turned: CFrame,
	cframe: CFrame,
	color: string,
	material: Enum.Material?
): BasePart
	local cell = self.Cell
	local place = self.Base * cframe
	local at = place * turned
	part.Name = name
	part.Size = size * cell
	part.CFrame = at.Rotation + at.Position * cell
	part.Color = CityStyle.Colors[color] or CityStyle.Colors.Stone
	part.Material = material or CityStyle.Materials[color] or Enum.Material.SmoothPlastic
	part.Transparency = CityStyle.Transparency[color] or 0
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.RootPriority = -127 -- never becomes the root of the body it rides on
	part.Parent = self.Model
	self.Drawn[part] = place
	local root = self.Root
	if root then
		weld(part, self.Carrier or root, part.CFrame)
	else
		self.Root = part
		-- The model's pivot is then the middle of the footprint, wherever its first part is
		part.PivotOffset = part.CFrame:Inverse()
		self.Model.PrimaryPart = part
	end
	return part
end

function Ctx.Block(
	self: Ctx,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: string,
	material: Enum.Material?
): BasePart
	return add(self, Instance.new("Part"), name, size, CFrame.identity, cframe, color, material)
end

function Ctx.Wedge(
	self: Ctx,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: string,
	material: Enum.Material?
): BasePart
	return add(self, Instance.new("WedgePart"), name, size, CFrame.identity, cframe, color, material)
end

function Ctx.Cylinder(
	self: Ctx,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: string,
	material: Enum.Material?
): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return add(self, part, name, Vector3.new(size.Y, size.X, size.Z), UPRIGHT, cframe, color, material)
end

function Ctx.Ball(
	self: Ctx,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: string,
	material: Enum.Material?
): BasePart
	-- A Block is small in the picture and there are many of them (tree tops): Roblox' own sphere has four times the triangles
	local simple = if self.Rank == 1 then Meshes.Get("CityRound", "Ball") else nil
	if simple then
		local ball = simple:Clone()
		ball.Anchored = false -- templates are; one anchored part would hold the whole golem
		return add(self, ball, name, size, CFrame.identity, cframe, color, material)
	end
	local part = Instance.new("Part")
	if size.X == size.Y and size.Y == size.Z then
		part.Shape = Enum.PartType.Ball
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	return add(self, part, name, size, CFrame.identity, cframe, color, material)
end

function Ctx.Window(self: Ctx, size: Vector3, cframe: CFrame): BasePart
	local part = self:Block("Window", size, cframe, "Window")
	part:SetAttribute("Window", true)
	return part
end

-- `cframe` is the middle of the wall tops, `depth` runs from the front to the back
function Ctx.Gable(
	self: Ctx,
	width: number,
	depth: number,
	rise: number,
	cframe: CFrame,
	roof: string,
	wall: string,
	eaves: number?
)
	local half, over = width / 2, eaves or 0.3
	local full = self.Rank >= 3
	for _, side in { -1, 1 } do
		if full then
			self:Wedge(
				"Gable",
				Vector3.new(depth * 0.96, rise, half),
				cframe * Ctx.At(side * half / 2, rise / 2, 0, 0, side * -90),
				wall
			)
			local slope = math.sqrt(half * half + rise * rise)
			local along = CFrame.new(0, rise, 0) * CFrame.Angles(0, 0, -side * math.atan2(rise, half))
			self:Block(
				"Roof",
				Vector3.new(slope + over, 0.22, depth + over * 1.4),
				cframe * along * CFrame.new(side * (slope + over) / 2, 0.1, 0),
				roof
			)
		else
			local reach = half + over * 0.8
			local tall = rise * reach / half + 0.2
			self:Wedge(
				"Roof",
				Vector3.new(depth + over, tall, reach),
				cframe * Ctx.At(side * reach / 2, rise + 0.2 - tall / 2, 0, 0, side * -90),
				roof
			)
		end
	end
	if full then
		local dark = if CityStyle.Colors[roof .. "Dark"] then roof .. "Dark" else roof
		self:Block("Ridge", Vector3.new(0.26, 0.2, depth + over * 1.7), cframe * CFrame.new(0, rise + 0.2, 0), dark)
	end
end

-- The same kind of roof in one part, for far away: always as high as it is wide to one side
function Ctx.Peak(self: Ctx, width: number, depth: number, cframe: CFrame, roof: string): BasePart
	local side = width / math.sqrt(2)
	return self:Block("Roof", Vector3.new(side, side, depth), cframe * Ctx.At(0, 0, 0, 0, 0, 45), roof)
end

function Ctx.Smoke(self: Ctx, cframe: CFrame)
	local root = assert(self.Root, "draw something first")
	local at = self.Base * cframe
	local point = Instance.new("Attachment")
	point.Name = "Smoke"
	point.CFrame = root.CFrame:ToObjectSpace(at.Rotation + at.Position * self.Cell)
	point.Parent = root
end

function Ctx.In(self: Ctx, cframe: CFrame, draw: () -> ())
	local before = self.Base
	self.Base = before * cframe
	draw()
	self.Base = before
end

function Ctx.On(self: Ctx, part: BasePart, draw: () -> ())
	local before = self.Carrier
	self.Carrier = part
	draw()
	self.Carrier = before
end

local function hinge(self: Ctx, part: BasePart, pivot: CFrame?)
	local joint = part:FindFirstChildOfClass("Weld")
	assert(joint, "the first part of a model cannot move")
	local at = if pivot then self.Base * pivot else self.Drawn[part]
	local base = joint.Part0 :: BasePart
	local place = at.Rotation + at.Position * self.Cell
	joint.C0 = base.CFrame:ToObjectSpace(place)
	joint.C1 = part.CFrame:ToObjectSpace(place)
end

-- `axis` is seen from the pivot, which is where the part was drawn unless given; its length is the pace, 1 = normal
function Ctx.Spin(self: Ctx, part: BasePart, axis: Vector3, pivot: CFrame?)
	hinge(self, part, pivot)
	part:SetAttribute("Spin", axis)
end

function Ctx.Sway(self: Ctx, part: BasePart, axis: Vector3, degrees: number, pivot: CFrame?)
	hinge(self, part, pivot)
	part:SetAttribute("Sway", axis * degrees)
end

function Ctx.Pick<T>(self: Ctx, list: { T }): T
	return list[self.Random:NextInteger(1, #list)]
end

-- Called by Models.Build at the end: only the biggest parts cast a shadow
function Ctx.Finish(self: Ctx): Model
	local parts: { { Part: BasePart, Volume: number } } = {}
	for part in self.Drawn do
		if part.Transparency == 0 then
			table.insert(parts, { Part = part, Volume = part.Size.X * part.Size.Y * part.Size.Z })
		end
	end
	table.sort(parts, function(a: { Volume: number }, b: { Volume: number })
		return a.Volume > b.Volume
	end)
	for i = 1, math.min(#parts, SHADOWS[self.Detail]) do
		Shade.Cast(parts[i].Part, self.Cell)
	end
	table.clear(self.Drawn)
	return self.Model
end

return table.freeze(Ctx)
