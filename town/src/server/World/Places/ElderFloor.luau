--!strict
-- The floor of Elderwood: moss mounds, fern beds as high as a golem's knee, mushroom families with somebody
-- living in the biggest, giant trunks to walk up or under, big leaves along the brook, and the lights of tiny people.
local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local COLORS = ElderTrees.Colors
local limb = ElderTrees.Limb

local ElderFloor = {}

local MOSS = { rgb(48, 116, 66), rgb(170, 198, 84), rgb(58, 132, 104), rgb(142, 184, 72) }
local DEEP = { rgb(34, 90, 62), rgb(42, 102, 54), rgb(32, 84, 76) }
local LEAF = { rgb(86, 164, 96), rgb(112, 182, 90) }
local FUZZ: Kit.Props = { Name = "Moss", Material = Enum.Material.Grass }
local FROND: Kit.Props = { Name = "Fern", Material = Enum.Material.Grass, Shape = Enum.PartType.Wedge }
local SOFT: Kit.Props = { Name = "Leaf", Material = Enum.Material.Grass }
local BARK: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local WOOD: Kit.Props = { Name = "Branch", Material = Enum.Material.Wood }
local NEON: Kit.Props = { Name = "Lantern", Material = Enum.Material.Neon }

local function glow(part: BasePart, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = COLORS.Glow
	light.Range = range
	light.Brightness = brightness
	light.Parent = part
end

-- A soft hump, `wide` across and `high` above the ground: one ball, most of it under the ground. Feet sink into it.
function ElderFloor.Moss(parent: Instance, at: Vector3, wide: number, high: number, color: Color3): Part
	local radius = (wide * wide / 4 + high * high) / (2 * high)
	return Kit.Ball(parent, at + Vector3.new(0, high - radius, 0), radius, color, FUZZ)
end

-- Some humps that grew into each other, the biggest in the middle. `count` parts.
function ElderFloor.Mounds(parent: Instance, at: Vector3, wide: number, count: number, deep: boolean, dice: Kit.Dice)
	local turn = dice.Range(0, 7)
	local colors = if deep then DEEP else MOSS
	for index = 1, count do
		local share = if index == 1 then 1 else dice.Range(0.42, 0.7)
		local out = if index == 1 then 0 else wide * dice.Range(0.42, 0.62)
		local angle = turn + index * 2.3
		local x, z = at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out
		if index == 1 or Field.IsFree(x, z, wide * share * 0.4) then
			local foot = Field.At(x, z)
			if foot.Y > -5 then
				ElderFloor.Moss(parent, foot, wide * share, wide * share * dice.Range(0.14, 0.2), dice.Pick(colors))
			end
		end
	end
end

-- A thick bed of ferns on its own dark hump, about `wide` across: three fronds as long as a golem's leg. 4 parts.
function ElderFloor.FernBed(parent: Instance, at: Vector3, wide: number, dice: Kit.Dice)
	ElderFloor.Moss(parent, at, wide * 1.3, wide * 0.15, dice.Pick(DEEP))
	local turn = dice.Range(0, 7)
	local color = dice.Pick(COLORS.Fern)
	for index = 1, 3 do
		local long = wide * (if index == 2 then 0.66 else 0.5)
		Kit.Box(
			parent,
			CFrame.new(at + Vector3.new(0, wide * 0.06, 0))
				* CFrame.Angles(0, turn + index * 2.1 + dice.Range(-0.3, 0.3), 0)
				* CFrame.Angles(-dice.Range(0.55, 0.95), 0, 0)
				* CFrame.new(0, long / 2, 0)
				* CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(0.8, long, long * 0.7),
			Kit.Shade(color, index * 0.05 - 0.12),
			FROND
		)
	end
end

local function shroom(parent: Instance, foot: Vector3, height: number, cap: Color3, dice: Kit.Dice): CFrame
	local tilt = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.12, 0.12), dice.Range(0, 6), dice.Range(-0.12, 0.12))
	Kit.Disc(parent, tilt * CFrame.new(0, -1, 0), height * 0.12, height * 0.74 + 1, COLORS.Cream, { Name = "Stem" })
	local wide = height * dice.Range(0.4, 0.5)
	Kit.Disc(parent, tilt * CFrame.new(0, height * 0.66, 0), wide, height * 0.16, cap, { Name = "Cap" })
	if height > 18 then
		Kit.Disc(
			parent,
			tilt * CFrame.new(0, height * 0.81, 0),
			wide * 0.64,
			height * 0.13,
			Kit.Shade(cap, 0.12),
			{ Name = "Cap" }
		)
	end
	return tilt
end

-- A family of mushrooms: one as tall as a golem's hip, the children round it, and in the foot of the big one a door
-- and a window with a light on. 11 parts.
function ElderFloor.Family(parent: Instance, at: Vector3, pick: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "MushroomFamily")
	local cap = COLORS.Caps[pick % #COLORS.Caps + 1]
	local height = dice.Range(26, 36)
	local tilt = shroom(folder, at, height, cap, dice)
	local turn = dice.Range(0, 7)
	for index, share in { 0.56, 0.38, 0.24 } do
		local angle = turn + index * 1.45 + dice.Range(-0.25, 0.25)
		local out = height * (0.36 + index * 0.07)
		local x, z = at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out
		local foot = Field.At(x, z)
		if foot.Y > -5 and Field.IsFree(x, z, 2) then
			shroom(folder, foot, height * share, Kit.Shade(cap, index * 0.05 - 0.08), dice)
		end
	end
	local stem = height * 0.12
	Kit.Box(
		folder,
		tilt * CFrame.new(0, 1.7, -stem + 0.1),
		Vector3.new(1.9, 3.4, 0.5),
		rgb(150, 96, 62),
		{ Name = "Door" }
	)
	local window =
		Kit.Box(folder, tilt * CFrame.new(stem * 0.55, 6.2, -stem * 0.8), Vector3.new(1.3, 1.3, 0.8), COLORS.Glow, NEON)
	glow(window, 26, 0.8)
end

-- A string of the tiny people's lanterns between two twigs, from one point to another. 7 parts.
function ElderFloor.Lanterns(parent: Instance, from: Vector3, to: Vector3, high: number)
	local folder = Kit.Folder(parent, "TinyLanterns")
	local up = Vector3.new(0, high, 0)
	Kit.Beam(folder, from - up * 0.2, from + up, 0.5, rgb(150, 110, 76), WOOD)
	Kit.Beam(folder, to - up * 0.2, to + up, 0.5, rgb(150, 110, 76), WOOD)
	Kit.Beam(folder, from + up * 0.92, to + up * 0.92, 0.22, rgb(96, 76, 60), WOOD)
	for index = 1, 4 do
		local share = (index - 0.5) / 4
		local sag = math.sin(share * math.pi) * high * 0.16
		local ball =
			Kit.Ball(folder, from:Lerp(to, share) + up * 0.86 - Vector3.new(0, sag, 0), 0.85, COLORS.Glow, NEON)
		if index == 2 then
			glow(ball, 30, 0.9)
		end
	end
end

-- A giant that fell on a rock: golems walk up it to look out, small ones walk under it, and the tiny people have
-- hung their lanterns along its back. `to` is the high end. 17 parts.
function ElderFloor.Leaning(parent: Instance, from: Vector3, to: Vector3, radius: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "LeaningTrunk")
	local color = COLORS.Bark[1]
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local way, long = flat.Unit, flat.Magnitude
	local rise = long * 0.42
	local low = from + Vector3.new(0, radius * 0.3, 0)
	local high = Vector3.new(to.X, math.max(from.Y, to.Y) + rise, to.Z)
	limb(folder, low, high, radius, color, BARK)
	limb(
		folder,
		high - (high - low).Unit * 1.5,
		high + (high - low).Unit * 0.8,
		radius * 0.86,
		rgb(222, 180, 128),
		WOOD
	)
	-- The rock it lies on, well apart from where the trunk meets the ground
	local rest = from + way * long * 0.9
	local ground = Field.At(rest.X, rest.Z)
	local under = low:Lerp(high, 0.9).Y - radius
	local size = math.max(under - ground.Y, 12) * 1.12
	Kit.Box(
		folder,
		CFrame.new(ground + Vector3.new(0, size * 0.42, 0)) * CFrame.Angles(0.1, dice.Range(0, 6), -0.12),
		Vector3.new(size * 0.95, size, size * 0.85),
		dice.Pick(COLORS.Stone),
		{ Name = "Rock", Material = Enum.Material.Slate, Collide = true, Shadow = true }
	)
	ElderFloor.Moss(folder, ground + way * size * 0.5, size * 1.5, size * 0.3, MOSS[1])
	-- The roots it tore out, and moss on its back
	local side = Vector3.new(-way.Z, 0, way.X)
	for index = -1, 1, 2 do
		limb(
			folder,
			low,
			low - way * radius * 1.1 + side * index * radius * 1.7 + Vector3.new(0, radius * (1.9 - math.abs(index)), 0),
			radius * 0.26,
			color,
			WOOD
		)
	end
	local along = CFrame.lookAt(low, high)
	for index, share in { 0.22, 0.5 } do
		Kit.Box(
			folder,
			along * CFrame.new((index - 1.5) * radius * 0.5, radius * 0.9, -(high - low).Magnitude * share),
			Vector3.new(radius * 1.1, radius * 0.24, radius * dice.Range(2.4, 3.6)),
			COLORS.Moss,
			FUZZ
		)
	end
	local top = Vector3.new(0, radius * 0.98, 0)
	ElderFloor.Lanterns(folder, low:Lerp(high, 0.5) + top, low:Lerp(high, 0.84) + top, 4.5)
end

-- What likes wet feet: round leaves as big as shields on bent stalks, and a fern between them. 3 or 6 parts.
function ElderFloor.BrookLeaves(parent: Instance, at: Vector3, fern: boolean, dice: Kit.Dice)
	local turn = dice.Range(0, 7)
	for index = 1, 3 do
		local angle = turn + index * 2.1 + dice.Range(-0.3, 0.3)
		local out = dice.Range(3, 7)
		local high = dice.Range(3, 8) + index
		local frame = CFrame.new(at + Vector3.new(math.cos(angle) * out, high, math.sin(angle) * out))
			* CFrame.Angles(0, -angle, 0)
			* CFrame.Angles(0, 0, -dice.Range(0.25, 0.55))
		Kit.Disc(parent, frame, dice.Range(4.5, 7.5), 0.7, Kit.Shade(dice.Pick(LEAF), index * 0.04 - 0.08), SOFT)
	end
	if fern then
		ElderTrees.Fern(parent, at, dice.Range(10, 15), dice)
	end
end

-- The dark heart round the Elder: a ring of deep moss and ferns under a close roof of young trees, with the sun
-- coming through in three places.
function ElderFloor.Heart(
	parent: Instance,
	x: number,
	z: number,
	dice: Kit.Dice,
	shaft: (at: Vector3, radius: number) -> ()
)
	local turn = dice.Range(0, 7)
	local count = 9
	for index = 1, count do
		local angle = turn + index * math.pi * 2 / count + dice.Range(-0.12, 0.12)
		local out = if index % 2 == 0 then dice.Range(92, 108) else dice.Range(128, 150)
		local px, pz = x + math.cos(angle) * out, z + math.sin(angle) * out
		local foot = Field.At(px, pz)
		if foot.Y < -3 or not Field.IsFree(px, pz, 12) then
			continue
		end
		if index % 3 == 0 then
			shaft(foot, dice.Range(9, 13))
		else
			ElderTrees.Young(parent, foot, dice.Range(84, 112), dice)
			if index % 2 == 0 then
				ElderFloor.FernBed(parent, foot + Vector3.new(14, 0, -10), dice.Range(26, 32), dice)
			else
				ElderFloor.Mounds(parent, foot, dice.Range(50, 66), 1, true, dice)
			end
		end
	end
end

return table.freeze(ElderFloor)
