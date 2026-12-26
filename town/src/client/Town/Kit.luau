--!strict
-- The toy box: turns a list of simple shapes (in body units) into parts that ride on a body part.
--
-- One root part is welded to the body and everything else to the root, so the whole thing follows the animation
-- without lag, and moving it (a shake, a drop) is a single Weld.C0. Named joints are bits that turn or bob.
-- With no body part the shapes are anchored instead (previews, ghosts).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MeshConfig = require(Shared.Config.MeshConfig)
local Meshes = require(Shared.Meshes)
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = {}

-- "Rock1" to "Rock6" are boulders with their face towards -Z (art/rocks). From "LeftShoulder" on: the golem's mountains and
-- what lies on them, the set LandMountains (art/land): ask for them only while it is there (City/Mountain). From "Cliff1"
-- on: meshes of a cavern's rock (art/cavern, MeshConfig.Shapes)
export type Shape =
	"Block"
	| "Wedge"
	| "Cylinder"
	| "Ball"
	| "Ellipsoid"
	| "Rock1"
	| "Rock2"
	| "Rock3"
	| "Rock4"
	| "Rock5"
	| "Rock6"
	| "LeftShoulder"
	| "RightShoulder"
	| "Crown"
	| "LeftCliff1"
	| "LeftCliff2"
	| "LeftCliff3"
	| "RightCliff1"
	| "RightCliff2"
	| "RightCliff3"
	| "BackCliff1"
	| "BackCliff2"
	| "BackCliff3"
	| "Lane"
	| "Stream"
	| "StreamBend"
	| "Bank"
	| "Knoll"
	| "KnollSide"
	| "KnollCorner"
	| "Stone"
	| "Cliff1"
	| "Cliff2"
	| "Cliff3"
	| "Nose"
	| "Nook"
	| "Top1"
	| "Top2"
	| "Slope"
	| "Roof1"
	| "Roof2"
	| "Crag1"
	| "Crag2"
	| "Boulder1"
	| "Boulder2"
	| "Rubble"
	| "Spire"
	| "Rib"
	| "Heart"
-- Levels of detail: 1 = blocks from far away, 2 = low, 3 = medium, 4 = high. A shape names the smallest level it is
-- part of, and with `Until` the largest one: a plain stand-in for what the higher levels draw with more parts.
export type Level = number

export type Spec = {
	Shape: Shape,
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Level: Level,
	Until: Level?,
	Tag: string?, -- "Window" and "Glow" (light up at night), "Lit" (always), "Crystal", "Wall", "Roof", "Water"
	Joint: string?,
	Transparency: number?,
	Material: Enum.Material?,
	Key: string?, -- which shape it is in a thing that is redrawn (Kit.Redraw)
}

export type Options = {
	Level: Level?,
	Until: Level?,
	Tag: string?,
	Joint: string?,
	Transparency: number?,
	Material: Enum.Material?,
}

export type Item = { Spec: Spec, Part: BasePart, Weld: Weld? }

export type Handle = {
	Model: Model,
	Items: { Item },
	Root: Item,
	JointRoots: { [string]: Item },
	Pivots: { [string]: CFrame },
	Origin: CFrame, -- body units, from the body part's centre
	Scale: number,
	BodyPart: BasePart?,
	Night: boolean,
	Placed: boolean, -- its parts have been put in place once; from then on only the welds move them
}

-- Sketch ----------------------------------------------------------------------------------------------------------

local Sketch = {}
Sketch.__index = Sketch
type SketchData = {
	Specs: { Spec },
	Pivots: { [string]: CFrame },
	Detail: Level,
	Key: string?, -- goes onto every shape drawn from now on, together with its number under that key
	Named: string?,
	Count: number,
}
export type Sketch = typeof(setmetatable({} :: SketchData, Sketch))

function Kit.Sketch(): Sketch
	return setmetatable({ Specs = {}, Pivots = {}, Detail = 4, Count = 0 } :: SketchData, Sketch)
end

-- Leaves only what belongs to a level of detail.
function Kit.Reduce(sketch: Sketch, level: Level)
	local kept: { Spec } = {}
	for _, spec in sketch.Specs do
		if spec.Level <= level and level <= (spec.Until or 4) then
			table.insert(kept, spec)
		end
	end
	sketch.Specs = kept
	sketch.Detail = level
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- A place: position in body units, then turns in degrees around X, Y and Z.
function Kit.At(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

function Sketch.Add(self: Sketch, shape: Shape, size: Vector3, at: CFrame, color: Color3, options: Options?)
	local o: Options = options or {}
	local key: string? = nil
	if self.Key then
		self.Count = if self.Key == self.Named then self.Count + 1 else 1
		self.Named = self.Key
		key = self.Key .. "." .. self.Count
	end
	table.insert(self.Specs, {
		Shape = shape,
		Size = size,
		At = at,
		Color = color,
		Level = o.Level or 4,
		Until = o.Until,
		Tag = o.Tag,
		Joint = o.Joint,
		Transparency = o.Transparency,
		Material = o.Material,
		Key = key,
	})
end

function Sketch.Block(self: Sketch, x: number, y: number, z: number, at: CFrame, color: Color3, options: Options?)
	self:Add("Block", Vector3.new(x, y, z), at, color, options)
end

-- High side towards +Z, sloping down to -Z.
function Sketch.Wedge(self: Sketch, x: number, y: number, z: number, at: CFrame, color: Color3, options: Options?)
	self:Add("Wedge", Vector3.new(x, y, z), at, color, options)
end

-- Upright, unless `at` tips it.
function Sketch.Drum(self: Sketch, diameter: number, height: number, at: CFrame, color: Color3, options: Options?)
	self:Add("Cylinder", Vector3.new(height, diameter, diameter), at * UPRIGHT, color, options)
end

function Sketch.Ball(self: Sketch, diameter: number, at: CFrame, color: Color3, options: Options?)
	self:Add("Ball", Vector3.one * diameter, at, color, options)
end

function Sketch.Blob(self: Sketch, x: number, y: number, z: number, at: CFrame, color: Color3, options: Options?)
	self:Add("Ellipsoid", Vector3.new(x, y, z), at, color, options)
end

-- Building parts --------------------------------------------------------------------------------------------------

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

-- The smallest thing (cubic body units) that casts a shadow at each level of detail
local SHADOW_FROM = { 0.05, 0.02, 0.006, 0.003 }

local function paint(part: BasePart, spec: Spec, detail: Level)
	local size = spec.Size
	local clear = (spec.Transparency or 0) > 0
	part.Name = spec.Tag or spec.Shape
	part.Color = spec.Color
	part.Material = if spec.Tag == "Lit" then Enum.Material.Neon else spec.Material or Enum.Material.SmoothPlastic
	part.Transparency = spec.Transparency or 0
	part.CastShadow = spec.Level <= 2 and size.X * size.Y * size.Z > SHADOW_FROM[detail] and not clear
end

local PLAIN: { [string]: boolean } = { Block = true, Wedge = true, Cylinder = true, Ball = true, Ellipsoid = true }

-- A mesh out of MeshConfig.Shapes, or what stands in for it
local function modelled(shape: Shape): BasePart?
	local known = MeshConfig.Shapes[shape]
	if known == nil then
		return nil
	end
	local mesh = Meshes.Get(known.Set, shape)
	if mesh then
		local part = mesh:Clone()
		part.Anchored = false
		return part
	end
	local part = Instance.new("Part")
	if known.StandIn ~= "Block" then
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Scale = if known.StandIn == "None" then Vector3.zero else Vector3.one
		round.Parent = part
	end
	return part
end

-- A shape from Blender, or nil if it is none. Without its mesh (Shared.Rocks, or the set LandMountains) it is a plain block.
function Kit.Mesh(shape: Shape): BasePart?
	local made = modelled(shape)
	if made then
		return made
	end
	if PLAIN[shape] then
		return nil
	end
	local boulder = string.sub(shape, 1, 4) == "Rock"
	local rocks = if boulder then Shared:FindFirstChild("Rocks") else nil
	local mesh = if boulder
		then (if rocks then rocks:FindFirstChild(shape) else nil)
		else Meshes.Get("LandMountains", shape)
	if mesh and mesh:IsA("MeshPart") then
		local part = mesh:Clone()
		part.Anchored = false
		return part
	end
	local part = Instance.new("Part")
	if boulder then
		part:SetAttribute("Rock", shape)
	end
	return part
end

local function makePart(spec: Spec, detail: Level): BasePart
	local part: BasePart
	local shaped = Kit.Mesh(spec.Shape)
	if shaped then
		part = shaped
	elseif spec.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		if spec.Shape == "Cylinder" then
			plain.Shape = Enum.PartType.Cylinder
		elseif spec.Shape == "Ball" then
			plain.Shape = Enum.PartType.Ball
		elseif spec.Shape == "Ellipsoid" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
		end
		part = plain
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.RootPriority = -127 -- never become the root of the body it rides on
	paint(part, spec, detail)
	return part
end

local function weldTo(part: BasePart, base: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
	return weld
end

-- Puts every size and offset in place. Parts that hang on a body are moved by their welds alone: setting the CFrame
-- of a welded part would drag the whole giant along. `grow` swells the thing around its own origin (the pop of a finished house).
function Kit.SetScale(handle: Handle, scale: number, grow: number?)
	local inner = scale * (grow or 1)
	handle.Scale = scale
	local rootAt = handle.Root.Spec.At
	local base = scaled(handle.Origin, scale)
	local world = if handle.BodyPart then handle.BodyPart.CFrame else CFrame.identity
	for _, item in handle.Items do
		local spec = item.Spec
		item.Part.Size = spec.Size * inner
		local weld = item.Weld
		-- Once it rides on a body in the world only the weld may move it: setting the CFrame of a welded part moves
		-- everything it is welded to, and that is the giant.
		if weld == nil or not handle.Placed then
			item.Part.CFrame = world * base * scaled(spec.At, inner)
		end
		if weld then
			local jointRoot = if spec.Joint then handle.JointRoots[spec.Joint] else nil
			if item == handle.Root then
				weld.C0 = base * scaled(spec.At, inner)
			elseif jointRoot and jointRoot ~= item then
				weld.C0 = scaled(jointRoot.Spec.At:Inverse() * spec.At, inner)
			else
				weld.C0 = scaled(rootAt:Inverse() * spec.At, inner)
			end
		end
	end
	handle.Placed = true
end

function Kit.Build(sketch: Sketch, name: string, scale: number, origin: CFrame, bodyPart: BasePart?): Handle
	local model = Instance.new("Model")
	model.Name = name
	local items: { Item } = {}
	local jointRoots: { [string]: Item } = {}
	local root: Item? = nil
	for _, spec in sketch.Specs do
		local item: Item = { Spec = spec, Part = makePart(spec, sketch.Detail) }
		table.insert(items, item)
		if spec.Joint == nil then
			root = root or item
		elseif jointRoots[spec.Joint] == nil then
			jointRoots[spec.Joint] = item
		end
	end
	assert(root, `{name} has no fixed part`)
	for _, item in items do
		local part = item.Part
		if bodyPart == nil then
			part.Anchored = true
		elseif item == root then
			item.Weld = weldTo(part, bodyPart)
		else
			local joint = item.Spec.Joint
			local jointRoot = if joint then jointRoots[joint] else nil
			item.Weld = weldTo(part, if jointRoot and jointRoot ~= item then jointRoot.Part else root.Part)
		end
		part.Parent = model
	end
	local handle: Handle = {
		Model = model,
		Items = items,
		Root = root,
		JointRoots = jointRoots,
		Pivots = sketch.Pivots,
		Origin = origin,
		Scale = scale,
		BodyPart = bodyPart,
		Night = false,
		Placed = false,
	}
	Kit.SetScale(handle, scale)
	if bodyPart == nil then
		model.WorldPivot = CFrame.identity -- PivotTo then puts the ground's middle where the caller wants it
	end
	return handle
end

-- Changes a standing thing into what `sketch` shows, and touches only what differs: shapes are told apart by Spec.Key.
-- Where a shape disappears its part becomes one of the new ones, so little is ever created. The first shape is the root
-- and has to stay the same; there are no joints. Returns how many parts were touched.
function Kit.Redraw(handle: Handle, sketch: Sketch): number
	local old: { [string]: Item } = {}
	for _, item in handle.Items do
		old[item.Spec.Key or ""] = item
	end
	local root = handle.Root
	local items: { Item } = { root }
	local new: { Spec } = {}
	local touched = 0
	local rootInverse = root.Spec.At:Inverse()
	local scale = handle.Scale

	local function change(item: Item, spec: Spec)
		local before = item.Spec
		local part, weld = item.Part, item.Weld
		item.Spec = spec
		if before.Size ~= spec.Size then
			part.Size = spec.Size * scale
		end
		if before.At ~= spec.At then
			if weld then
				weld.C0 = scaled(rootInverse * spec.At, scale)
			else
				part.CFrame = scaled(handle.Origin, scale) * scaled(spec.At, scale)
			end
		end
		if
			before.Color ~= spec.Color
			or before.Tag ~= spec.Tag
			or before.Transparency ~= spec.Transparency
			or before.Material ~= spec.Material
			or before.Level ~= spec.Level
			or before.Size ~= spec.Size
		then
			paint(part, spec, sketch.Detail)
		end
	end

	for _, spec in sketch.Specs do
		local key = spec.Key or ""
		local item = old[key]
		if item == nil or item.Spec.Shape ~= spec.Shape then
			table.insert(new, spec)
			continue
		end
		old[key] = nil
		if item == root then
			continue
		end
		local before = item.Spec
		if before.Size ~= spec.Size or before.At ~= spec.At or before.Color ~= spec.Color or before.Tag ~= spec.Tag then
			change(item, spec)
			touched += 1
		end
		table.insert(items, item)
	end
	old[root.Spec.Key or ""] = nil
	local spare: { [Shape]: { Item } } = {}
	for _, item in old do
		local list = spare[item.Spec.Shape] or {}
		spare[item.Spec.Shape] = list
		table.insert(list, item)
	end
	for _, spec in new do
		local list = spare[spec.Shape]
		local item = if list then table.remove(list) else nil
		if item then
			change(item, spec)
		else
			local part = makePart(spec, sketch.Detail)
			part.Size = spec.Size * scale
			local fresh: Item = { Spec = spec, Part = part }
			if handle.BodyPart then
				-- In place before the weld takes hold, or it would drag the body along
				part.CFrame = root.Part.CFrame * scaled(rootInverse * spec.At, scale)
				local weld = Instance.new("Weld")
				weld.C0 = scaled(rootInverse * spec.At, scale)
				weld.Part0 = root.Part
				weld.Part1 = part
				weld.Parent = part
				fresh.Weld = weld
			else
				part.Anchored = true
				part.CFrame = scaled(handle.Origin, scale) * scaled(spec.At, scale)
			end
			part.Parent = handle.Model
			item = fresh
		end
		touched += 1
		table.insert(items, item :: Item)
	end
	for _, list in spare do
		for _, item in list do
			item.Part:Destroy()
			touched += 1
		end
	end
	handle.Items = items
	return touched
end

-- Puts the modelled meshes in where parts stood in for them until now. Returns how many. A part that rides on a body gets a
-- weld of its own before it comes into the world, so nothing moves.
function Kit.Dress(handle: Handle): number
	local dressed = 0
	for _, item in handle.Items do
		local old = item.Part
		if item == handle.Root or MeshConfig.Shapes[item.Spec.Shape] == nil or old:IsA("MeshPart") then
			continue
		end
		local part = modelled(item.Spec.Shape)
		if part == nil or not part:IsA("MeshPart") then
			continue
		end
		part.Name, part.Color, part.Material = old.Name, old.Color, old.Material
		part.Transparency, part.CastShadow = old.Transparency, old.CastShadow
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Massless, part.RootPriority, part.Anchored = true, -127, old.Anchored
		part.Size, part.CFrame = old.Size, old.CFrame
		local weld = item.Weld
		if weld then
			local fresh = Instance.new("Weld")
			fresh.C0, fresh.C1 = weld.C0, weld.C1
			fresh.Part0, fresh.Part1 = weld.Part0, part
			fresh.Parent = part
			item.Weld = fresh
		end
		part.Parent = old.Parent
		item.Part = part
		old:Destroy()
		dressed += 1
	end
	return dressed
end

-- Moves the whole thing relative to its place, in studs.
function Kit.Nudge(handle: Handle, offset: CFrame)
	local weld = handle.Root.Weld
	if weld then
		weld.C0 = scaled(handle.Origin, handle.Scale) * offset * scaled(handle.Root.Spec.At, handle.Scale)
	end
end

-- Out of the world and back in, without building anything anew. Something out of the world costs nothing to draw.
function Kit.Show(handle: Handle, parent: Instance?)
	if parent == nil then
		handle.Model.Parent = nil
	elseif handle.Model.Parent ~= parent then
		-- Like the first time: everything has to be in place before its welds take hold
		handle.Placed = false
		Kit.SetScale(handle, handle.Scale)
		handle.Model.Parent = parent
	end
end

-- Moves a joint around its pivot; the motion's position is in body units.
function Kit.Turn(handle: Handle, joint: string, motion: CFrame)
	local item = handle.JointRoots[joint]
	local pivot = handle.Pivots[joint]
	if item and item.Weld and pivot then
		item.Weld.C0 =
			scaled(handle.Root.Spec.At:Inverse() * pivot * motion * pivot:Inverse() * item.Spec.At, handle.Scale)
	end
end

function Kit.SetNight(handle: Handle, night: boolean)
	handle.Night = night
	for _, item in handle.Items do
		local tag = item.Spec.Tag
		if tag == "Window" or tag == "Glow" then
			item.Part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			item.Part.Color = if night then StyleConfig.WindowNight else item.Spec.Color
		elseif tag == "Crystal" then
			item.Part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

function Kit.Destroy(handle: Handle)
	handle.Model:Destroy()
end

-- The same number between 0 and 1 for the same seed, so a town looks the same on every screen.
function Kit.Hash(seed: number): number
	local value = math.sin(seed * 127.1 + 311.7) * 43758.5453
	return value - math.floor(value)
end

return table.freeze(Kit)
