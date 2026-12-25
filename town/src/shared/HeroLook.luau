--!strict
-- What a hero looks like (HERO.md, "The hero"): the colours of the body and the kit it wears, sketched from plain parts
-- that are welded on, like the golem's stones. No asset is used. The kinds and their colours are in InsideConfig.Heroes.
local InsideConfig = require(script.Parent.Config.InsideConfig)

type Hero = InsideConfig.Hero

local HeroLook = {
	Folder = "Hero", -- holds the kit, inside the character
}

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

local function addBit(folder: Folder, holder: BasePart, name: string, color: Color3, glows: boolean, bit: Bit)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = bit.Size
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
	part.CFrame = holder.CFrame * bit.At
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.C0 = bit.At
	weld.Part0, weld.Part1 = holder, part
	weld.Parent = part
	if bit.Glow and glows then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = 0.8
		light.Range = 14
		light.Shadows = false
		light.Parent = part
	end
	part.Parent = folder
end

-- Welds the kit of this kind's hero onto a body of ordinary size (R15); a kit it has already is replaced. The body's own
-- colours are the caller's business (HeroLook.Colors).
function HeroLook.Dress(character: Model, kind: string): Folder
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
			addBit(folder, holder, name, color, glows, bit)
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
