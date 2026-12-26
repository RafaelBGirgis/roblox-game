--!strict
-- What a hero looks like (HERO.md, "The hero"). As soon as the meshes are there: the figure modelled in Blender, in pieces on
-- the body's own joints (HeroRig), and nothing of the body is seen. Until then, and for good if they never come: the
-- body in the hero's colours with a kit sketched from plain parts, like the golem's stones. The kinds are in
-- InsideConfig.Heroes.
--
--     local worn = HeroLook.Begin(character, humanoid, size?)   remembers the body as it is, already that many times as big
--     HeroLook.Wear(worn, kind)                          dresses it; again when the kind changes or the meshes arrive
--     HeroLook.End(worn)                                 everything is again as it was at Begin
--
-- Between Begin and End nobody else may change the size of the body (Model:ScaleTo).
local Figures = require(script.Parent.Config.CityMeshes.Hero)
local HeroRig = require(script.Parent.HeroRig)
local InsideConfig = require(script.Parent.Config.InsideConfig)
local Meshes = require(script.Parent.Meshes)
local Types = require(script.Parent.Config.CityMeshes.Types)

type Hero = InsideConfig.Hero

-- A body that is dressed as a hero, and what it was before
export type Worn = {
	Character: Model,
	Humanoid: Humanoid,
	Colors: BodyColors?, -- taken out: it would paint over the hero's
	Was: { { Item: Instance, Property: string, Value: any } }, -- in the order of the changes
	Size: number, -- of the body, times a player's
	Meshed: boolean, -- wears the figure from Blender now
}

local HeroLook = {
	Folder = "Hero", -- holds the kit or the pieces, inside the character
	Set = "CityHero", -- of Shared/Meshes
}

-- Own parts of the body that go on colliding under a figure, as Roblox has it for an R15 body. Arms and legs hang on
-- joints that came down, so unseen feet reach into the ground: they never collide.
local SOLID = { HumanoidRootPart = true, LowerTorso = true, UpperTorso = true, Head = true }

-- One part of a thing: where it is from the middle of the body part that holds it (studs on a body of ordinary size),
-- how big, and how much lighter or darker than the thing's colour
type Bit = { At: CFrame, Size: Vector3, Shade: number?, Material: Enum.Material?, Glow: boolean? }

local function at(x: number, y: number, z: number, tiltX: number?, tiltZ: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(tiltX or 0), 0, math.rad(tiltZ or 0))
end
local v = Vector3.new

-- -Z is the front. A torso is 2 x 1.6 x 1, a head 1.2 each way, a hand 1 x 0.3 x 1.
local SKETCHES: { [string]: { Bit } } = {
	Hair = {
		{ At = at(0, 0.52, 0.04), Size = v(1.3, 0.4, 1.3) },
		{ At = at(0, 0.1, 0.56), Size = v(1.3, 0.9, 0.26), Shade = -0.08 },
	},
	Hat = {
		{ At = at(0, 0.74, 0), Size = v(1.8, 0.12, 1.8), Material = Enum.Material.Fabric },
		{ At = at(0, 1.02, 0), Size = v(1.04, 0.5, 1.04), Shade = 0.06, Material = Enum.Material.Fabric },
	},
	Moss = { { At = at(0.28, 1.31, 0.12), Size = v(0.56, 0.14, 0.46), Material = Enum.Material.Grass } },
	Crown = {
		{ At = at(0, 0.78, 0), Size = v(1.3, 0.16, 1.3), Glow = true },
		{ At = at(0.52, 1, 0.52), Size = v(0.18, 0.36, 0.18), Glow = true },
		{ At = at(-0.52, 1, 0.52), Size = v(0.18, 0.36, 0.18), Glow = true },
		{ At = at(0.52, 1, -0.52), Size = v(0.18, 0.36, 0.18), Glow = true },
		{ At = at(-0.52, 1, -0.52), Size = v(0.18, 0.36, 0.18), Glow = true },
	},
	Cloak = {
		{ At = at(0, 0.76, 0.04), Size = v(2.3, 0.26, 1.24), Material = Enum.Material.Fabric },
		{ At = at(0, -0.62, 0.62, -4), Size = v(2.1, 2.6, 0.16), Shade = -0.06, Material = Enum.Material.Fabric },
	},
	Apron = {
		{ At = at(0, -0.6, -0.58), Size = v(1.5, 2, 0.12), Material = Enum.Material.Fabric },
		{ At = at(0, 0.5, -0.58), Size = v(0.9, 0.5, 0.1), Shade = 0.08, Material = Enum.Material.Fabric },
	},
	Coat = {
		{ At = at(0, -0.5, 0.58), Size = v(2.14, 2.3, 0.14), Material = Enum.Material.Fabric },
		{ At = at(0.8, -0.5, -0.58), Size = v(0.52, 2.3, 0.14), Material = Enum.Material.Fabric },
		{ At = at(-0.8, -0.5, -0.58), Size = v(0.52, 2.3, 0.14), Material = Enum.Material.Fabric },
	},
	Collar = { { At = at(0, 0.8, 0), Size = v(1.5, 0.2, 1.16), Material = Enum.Material.Fabric } },
	Tablet = { { At = at(0, 0.05, 0.76, 0, 8), Size = v(1, 1.3, 0.14), Material = Enum.Material.Slate } },
	Jerkin = { { At = at(0, -0.04, 0), Size = v(2.12, 1.7, 1.12), Material = Enum.Material.Leather } },
	Robe = {
		{ At = at(0, -0.04, 0), Size = v(2.12, 1.7, 1.12), Material = Enum.Material.Fabric },
		{ At = at(0, -1.3, 0), Size = v(2.16, 1.1, 1.16), Shade = -0.05, Material = Enum.Material.Fabric },
	},
	Sash = {
		{ At = at(0, 0, 0), Size = v(2.1, 0.3, 1.1), Material = Enum.Material.Fabric },
		{ At = at(0.5, -0.5, -0.58), Size = v(0.3, 0.8, 0.1), Shade = -0.08, Material = Enum.Material.Fabric },
	},
	Belt = {
		{ At = at(0, 0, 0), Size = v(2.1, 0.26, 1.1), Material = Enum.Material.Leather },
		{ At = at(0, 0, -0.58), Size = v(0.3, 0.3, 0.08), Shade = 0.3, Material = Enum.Material.Metal },
	},
	Sleeve = { { At = at(0, -0.36, 0), Size = v(1.1, 0.46, 1.1), Material = Enum.Material.Fabric } },
	Gloves = { { At = at(0, 0, 0), Size = v(1.1, 0.4, 1.1), Material = Enum.Material.Leather } },
	Trowel = {
		{ At = at(0, -0.2, -0.3), Size = v(0.16, 0.16, 0.5), Shade = -0.4, Material = Enum.Material.Wood },
		{ At = at(0, -0.2, -0.8), Size = v(0.4, 0.06, 0.6), Material = Enum.Material.Metal },
	},
	Lantern = {
		{ At = at(0, -0.6, 0), Size = v(0.5, 0.6, 0.5), Glow = true },
		{ At = at(0, -0.25, 0), Size = v(0.6, 0.1, 0.6), Shade = -0.5, Material = Enum.Material.Metal },
	},
	Quill = { { At = at(0, -0.1, -0.45, 20), Size = v(0.06, 0.06, 0.9) } },
	Hammer = {
		{ At = at(0, -0.15, -0.5), Size = v(0.18, 0.18, 1.2), Shade = -0.6, Material = Enum.Material.Wood },
		{ At = at(0, -0.15, -1.1), Size = v(0.8, 0.5, 0.5), Glow = true },
	},
	Chisel = { { At = at(0, -0.15, -0.45), Size = v(0.14, 0.14, 0.9), Material = Enum.Material.Metal } },
}

local function shaded(color: Color3, amount: number): Color3
	return if amount >= 0
		then color:Lerp(Color3.new(1, 1, 1), math.min(1, amount))
		else color:Lerp(Color3.new(0, 0, 0), math.min(1, -amount))
end

-- The hero of a kind of golem; of the first kind when there is no such kind
function HeroLook.Of(kind: string): Hero
	return InsideConfig.Heroes[kind] or InsideConfig.Heroes.Fieldstone
end

-- The colour of every part of the body, by its R15 name
function HeroLook.Colors(kind: string): { [string]: Color3 }
	local hero = HeroLook.Of(kind)
	local colors: { [string]: Color3 } = {
		Head = hero.Skin,
		UpperTorso = hero.Top,
		LowerTorso = hero.Bottom,
	}
	for _, side in { "Left", "Right" } do
		colors[side .. "UpperArm"] = hero.Top
		colors[side .. "LowerArm"] = hero.Top
		colors[side .. "Hand"] = hero.Skin
		colors[side .. "UpperLeg"] = hero.Bottom
		colors[side .. "LowerLeg"] = hero.Bottom
		colors[side .. "Foot"] = shaded(hero.Bottom, -0.35)
	end
	return colors
end

local function addLight(part: BasePart, color: Color3)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 0.8
	light.Range = 14
	light.Shadows = false
	light.Parent = part
end

local function addBit(
	folder: Folder,
	holder: BasePart,
	name: string,
	color: Color3,
	glows: boolean,
	bit: Bit,
	size: number
)
	local place = bit.At.Rotation + bit.At.Position * size
	local part = Instance.new("Part")
	part.Name = name
	part.Size = bit.Size * size
	part.Color = shaded(color, bit.Shade or 0)
	part.Material = if bit.Glow and glows then Enum.Material.Neon else bit.Material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.RootPriority = -127 -- never the root of the body it hangs on
	-- In place before it is joined: moving a joined part would move the whole body
	part.CFrame = holder.CFrame * place
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.C0 = place
	weld.Part0, weld.Part1 = holder, part
	weld.Parent = part
	if bit.Glow and glows then
		addLight(part, color)
	end
	part.Parent = folder
end

-- Welds the sketched kit of this kind's hero onto a body (R15), of ordinary size or `size` times as big; a kit it has already is replaced. The
-- body's own colours are the caller's business (HeroLook.Colors).
function HeroLook.Dress(character: Model, kind: string, size: number?): Folder
	local hero = HeroLook.Of(kind)
	HeroLook.Undress(character)
	local folder = Instance.new("Folder")
	folder.Name = HeroLook.Folder
	local function wear(name: string, on: string, color: Color3, glows: boolean)
		local holder = character:FindFirstChild(on)
		if holder == nil or not holder:IsA("BasePart") then
			return
		end
		for _, bit in SKETCHES[name] or {} do
			addBit(folder, holder, name, color, glows, bit, size or 1)
		end
	end
	wear("Hair", "Head", hero.Hair, false)
	for _, piece in hero.Kit do
		wear(piece.Name, piece.On, piece.Color, piece.Glows == true)
	end
	folder:SetAttribute("Kind", kind)
	folder.Parent = character
	return folder
end

function HeroLook.Undress(character: Model)
	local kit = character:FindFirstChild(HeroLook.Folder)
	if kit then
		kit:Destroy()
	end
end

-- The figure ---------------------------------------------------------------------------------------------------

-- One end of a joint: a property of the Motor6D itself, or the place of an attachment where the engine joins bodies with
-- AnimationConstraints
type End = { Item: Instance, Property: string }
type Motor = { Joint: HeroRig.Joint, C0: End }

local function motorOf(item: Instance): Motor?
	if item:IsA("Motor6D") then
		local a, b = item.Part0, item.Part1
		if a and b then
			return {
				Joint = { Part0 = a.Name, Part1 = b.Name, C0 = item.C0, C1 = item.C1 },
				C0 = { Item = item, Property = "C0" },
			}
		end
	elseif item:IsA("AnimationConstraint") then
		local first, second = item.Attachment0, item.Attachment1
		local a, b = first and first.Parent, second and second.Parent
		if first and second and a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			return {
				Joint = { Part0 = a.Name, Part1 = b.Name, C0 = first.CFrame, C1 = second.CFrame },
				C0 = { Item = first, Property = "CFrame" },
			}
		end
	end
	return nil
end

-- The joints of a body as they are now, and where to write a new place for each. nil when it has no root.
function HeroLook.Rig(character: Model): (HeroRig.Rig?, { [string]: End })
	local ends: { [string]: End } = {}
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil, ends
	end
	local joints: { [string]: HeroRig.Joint } = {}
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			for _, item in part:GetChildren() do
				local motor = motorOf(item)
				if motor then
					joints[item.Name] = motor.Joint
					ends[item.Name] = motor.C0
				end
			end
		end
	end
	return { Root = root.Name, RootHigh = root.Size.Y, Joints = joints }, ends
end

local function change(worn: Worn, item: Instance, property: string, value: any)
	table.insert(worn.Was, { Item = item, Property = property, Value = (item :: any)[property] });
	(item :: any)[property] = value
end

-- Dresses the body in the figure from Blender; false, and nothing has changed, when that can't be now
local function wearFigure(worn: Worn, kind: string): boolean
	Meshes.Want(HeroLook.Set) -- the server has them made, if nobody has asked yet
	local hero = HeroLook.Of(kind)
	local figure = (Figures :: Types.Manifest)[hero.Figure]
	local meshes = Meshes.Find(HeroLook.Set)
	if figure == nil or meshes == nil then
		return false
	end
	local character = worn.Character
	local rig, ends = HeroLook.Rig(character)
	local fit = if rig
		then HeroRig.Fit(rig, figure, InsideConfig.Cell * worn.Size, InsideConfig.Hero.LeastHip * worn.Size, hero.Hold)
		else nil
	if fit == nil then
		return false
	end
	local made: { { Part: BasePart, Holder: BasePart, Piece: HeroRig.Piece } } = {}
	for _, piece in fit.Pieces do
		local template, holder = meshes:FindFirstChild(piece.Mesh), character:FindFirstChild(piece.On)
		if not (template and template:IsA("BasePart") and holder and holder:IsA("BasePart")) then
			return false
		end
		table.insert(made, { Part = template:Clone(), Holder = holder, Piece = piece })
	end

	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then
			change(worn, item, "Transparency", 1)
			if not SOLID[item.Name] then
				change(worn, item, "CanCollide", false)
			end
		elseif item:IsA("Decal") then
			change(worn, item, "Transparency", 1) -- the avatar's face
		end
	end
	for name, frame in fit.C0 do
		change(worn, ends[name].Item, ends[name].Property, frame)
	end
	change(worn, worn.Humanoid, "AutomaticScalingEnabled", false) -- or it would set the HipHeight back
	change(worn, worn.Humanoid, "HipHeight", fit.HipHeight)

	local folder = Instance.new("Folder")
	folder.Name = HeroLook.Folder
	for _, one in made do
		local part, piece = one.Part, one.Piece
		part.Name = piece.Name
		part.Size = piece.Size
		part.Color = Color3.new(1, 1, 1) -- the mesh brings its own colours
		part.Transparency = 0
		part.Anchored, part.Massless, part.RootPriority = false, true, -127
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = true
		part.CFrame = one.Holder.CFrame * piece.Offset
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.C0 = piece.Offset
		weld.Part0, weld.Part1 = one.Holder, part
		weld.Parent = part
		for _, thing in hero.Kit do
			if thing.Glows and piece.Name == (if thing.On == "Head" then "Head" else "Tool") then
				addLight(part, thing.Color)
			end
		end
		part.Parent = folder
	end
	folder.Parent = character
	return true
end

-- The body itself in the hero's colours, with the sketched kit
local function wearSketch(worn: Worn, kind: string)
	local character = worn.Character
	local colors = HeroLook.Colors(kind)
	for _, part in character:GetChildren() do
		local color = colors[part.Name]
		if part:IsA("BasePart") and color then
			change(worn, part, "Color", color)
			change(worn, part, "Material", Enum.Material.SmoothPlastic)
			change(worn, part, "Transparency", 0)
			for _, item in part:GetChildren() do
				if item:IsA("Decal") then
					change(worn, item, "Transparency", 0)
				end
			end
		end
	end
	HeroLook.Dress(character, kind, worn.Size)
end

local function undo(worn: Worn)
	HeroLook.Undress(worn.Character)
	for index = #worn.Was, 1, -1 do
		local was = worn.Was[index];
		(was.Item :: any)[was.Property] = was.Value
	end
	table.clear(worn.Was)
	worn.Meshed = false
end

-- Remembers a body before it becomes a hero. `size`: what it was scaled to, 1 when it is as big as a player's
function HeroLook.Begin(character: Model, humanoid: Humanoid, size: number?): Worn
	local colors = character:FindFirstChildOfClass("BodyColors")
	if colors then
		colors.Parent = nil
	end
	return { Character = character, Humanoid = humanoid, Colors = colors, Was = {}, Size = size or 1, Meshed = false }
end

-- Dresses the body as the hero of this kind, with the best there is now. What it wore before comes off first.
function HeroLook.Wear(worn: Worn, kind: string)
	undo(worn)
	worn.Meshed = wearFigure(worn, kind)
	if not worn.Meshed then
		wearSketch(worn, kind)
	end
	local folder = worn.Character:FindFirstChild(HeroLook.Folder)
	if folder then
		folder:SetAttribute("Kind", kind)
		folder:SetAttribute("Meshed", worn.Meshed)
	end
end

-- The body is again as it was at Begin
function HeroLook.End(worn: Worn)
	undo(worn)
	local colors = worn.Colors
	worn.Colors = nil
	if colors then
		colors.Parent = worn.Character
	end
end

-- The turn (Transform) of a joint as this kind's figure can show it: the animation's own for all but hips and shoulders
function HeroLook.Turn(kind: string, joint: string, turn: CFrame): CFrame
	local swing, all = HeroLook.Of(kind).Swing, InsideConfig.Hero
	if joint == "LeftHip" or joint == "RightHip" then
		return HeroRig.Limit(turn, if joint == "LeftHip" then -1 else 1, swing.LegFront, swing.LegBack, all.LegOut)
	elseif joint == "LeftShoulder" then
		return HeroRig.Limit(turn, -1, all.ArmFront, all.ArmBack, all.ArmOut)
	elseif joint == "RightShoulder" then
		return HeroRig.Limit(turn, 1, swing.ToolFront, swing.ToolBack, all.ArmOut)
	end
	return turn
end

-- Has every thing that a hero wears a sketch? For the tests.
function HeroLook.Missing(): { string }
	local missing: { string } = {}
	for _, hero in InsideConfig.Heroes do
		for _, piece in hero.Kit do
			if SKETCHES[piece.Name] == nil and not table.find(missing, piece.Name) then
				table.insert(missing, piece.Name)
			end
		end
	end
	return missing
end

return table.freeze(HeroLook)
