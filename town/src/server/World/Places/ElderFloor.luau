--!strict
-- The floor of Elderwood: moss mounds, fern beds as high as a golem's knee, mushroom families with somebody
-- living in the biggest, giant trunks to walk up or under, big leaves along the brook, and the lights of tiny people.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)
local HamletRules = require(ReplicatedStorage.Shared.HamletRules)
local Models = require(ReplicatedStorage.Shared.Models)

local rgb = Color3.fromRGB
local SET, NATURE = "WorldElderwood", "WorldNature"

local ElderFloor = {}

local WHITE = Color3.new(1, 1, 1)
local MOSS = { WHITE, rgb(255, 248, 190), rgb(214, 255, 226), rgb(244, 255, 214) }
local DEEP = { rgb(206, 250, 226), rgb(220, 255, 214) }
local BLOOMS = { rgb(196, 160, 255), rgb(255, 214, 110), rgb(255, 158, 190), rgb(170, 220, 255) }

local function bed(parent: Instance, name: string, at: Vector3, wide: number, tints: { Color3 }, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		name,
		Field.Frame(at.X, at.Z, dice.Range(0, 7), 0.8),
		Vector3.new(wide, wide * dice.Range(0.85, 1.2), wide),
		{ Tint = dice.Pick(tints) }
	)
end

-- Some humps that grew into each other, the biggest in the middle, `wide` across. Feet sink into them.
function ElderFloor.Mounds(parent: Instance, at: Vector3, wide: number, count: number, deep: boolean, dice: Kit.Dice)
	local turn = dice.Range(0, 7)
	for index = 1, count do
		local out = if index == 1 then 0 else wide * 0.6
		local x, z = at.X + math.cos(turn + index * 2.3) * out, at.Z + math.sin(turn + index * 2.3) * out
		local share = if index == 1 then 1 else dice.Range(0.45, 0.7)
		if index == 1 or (Field.IsFree(x, z, wide * share * 0.4) and Field.At(x, z).Y > -5) then
			bed(parent, "MossMound", Field.At(x, z), wide * share / 40, if deep then DEEP else MOSS, dice)
		end
	end
end

-- A thick bed of ferns on its own hump, about `wide` across: fronds as long as a golem's leg.
function ElderFloor.FernBed(parent: Instance, at: Vector3, wide: number, dice: Kit.Dice)
	if HamletRules.OnGround(at.X, at.Z, wide * 0.7) then
		for _ = 1, 3 do -- what `bed` would have thrown, so that the wood around stays as it is
			dice.Range(0, 1)
		end
		return
	end
	bed(parent, "FernBed", at, wide / 34, MOSS, dice)
end

-- What fills the ground between all that: one thing at a time, each its own kind.
function ElderFloor.Filler(parent: Instance, at: Vector3, index: number, dice: Kit.Dice)
	local kind = index % 9
	local frame = Field.Frame(at.X, at.Z, dice.Range(0, 7), 0.8)
	if kind == 0 or kind == 4 then
		ElderFloor.FernBed(parent, at, dice.Range(20, 32), dice)
	elseif kind == 1 or kind == 6 then
		ElderFloor.Mounds(parent, at, dice.Range(26, 46), 1, false, dice)
	elseif kind == 2 then
		ElderTrees.Mushroom(parent, at, dice.Range(8, 15), index, dice)
	elseif kind == 3 then
		Models.Place(parent, NATURE, "Bush", frame, dice.Range(2.4, 3.8), { Shadow = true })
	elseif kind == 5 then
		Models.Place(parent, NATURE, "Fern", frame, dice.Range(3.5, 5.5), { Tint = dice.Pick(MOSS) })
	elseif kind == 7 then
		Models.Place(parent, NATURE, "Carpet", frame, dice.Range(1.8, 2.8), { Tint = dice.Pick(BLOOMS) })
	else
		Models.Place(parent, NATURE, if index % 2 == 0 then "Stump" else "Rock", frame, dice.Range(2, 3.4))
	end
end

-- A family of mushrooms: one as tall as a golem's hip, the children round it, and in the foot of the big one a door
-- and a window with a light on.
function ElderFloor.Family(parent: Instance, at: Vector3, pick: number, dice: Kit.Dice)
	local tint = if pick % 4 == 0 then rgb(255, 236, 176) elseif pick % 4 == 2 then rgb(255, 220, 236) else WHITE
	local part = Models.Place(
		parent,
		SET,
		"MushroomFamily",
		CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 7), 0),
		dice.Range(0.9, 1.25),
		{ Shadow = true, Tint = tint }
	)
	ElderTrees.Light(part, 30, 0.8)
end

-- A string of the tiny people's lanterns between two twigs, from one point to another.
function ElderFloor.Lanterns(parent: Instance, from: Vector3, to: Vector3, high: number)
	local part = Models.Place(
		parent,
		SET,
		"TinyLanterns",
		CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude / 20, high / 4, high / 4),
		{ Name = "TinyLanterns" }
	)
	ElderTrees.Light(part, 32, 0.9)
end

-- A giant that fell on a rock: golems walk up it to look out, small ones walk under it, and the tiny people have
-- hung their lanterns along its back. `to` is the high end.
function ElderFloor.Leaning(parent: Instance, from: Vector3, to: Vector3, radius: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "LeaningTrunk")
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local way, long = flat.Unit, flat.Magnitude
	local low = from + Vector3.new(0, radius * 0.3, 0)
	local high = Vector3.new(to.X, math.max(from.Y, to.Y) + long * 0.42, to.Z)
	local lift = Vector3.new(0, radius * 0.62, 0)
	ElderTrees.Fallen(folder, low - lift, high - lift, radius, dice)
	-- The rock it lies on, well apart from where the trunk meets the ground
	local rest = from + way * long * 0.9
	local ground = Field.At(rest.X, rest.Z)
	local under = low:Lerp(high, 0.9).Y - radius
	local size = math.max(under - ground.Y, 12) * 1.12
	local rock = CFrame.new(ground) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(
		folder,
		NATURE,
		"Boulder",
		rock,
		Vector3.new(size / 18, size / 14.5, size / 16),
		{ Name = "Boulder", Shadow = true }
	)
	Kit.Box(
		folder,
		rock * CFrame.new(0, size * 0.42, 0),
		Vector3.new(size * 0.95, size, size * 0.85),
		WHITE,
		{ Name = "Rock", Collide = true, Transparency = 1 }
	)
	bed(folder, "MossMound", Field.At(rest.X + way.X * size * 0.6, rest.Z + way.Z * size * 0.6), size / 30, MOSS, dice)
	local top = Vector3.new(0, radius * 0.98, 0)
	ElderFloor.Lanterns(folder, low:Lerp(high, 0.5) + top, low:Lerp(high, 0.84) + top, 4.5)
end

-- What likes wet feet: round leaves as big as shields on bent stalks, and a fern between them.
function ElderFloor.BrookLeaves(parent: Instance, at: Vector3, fern: boolean, dice: Kit.Dice)
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 7), 0)
	Models.Place(parent, SET, "BrookLeaves", frame, dice.Range(0.9, 1.4), { Tint = dice.Pick(MOSS) })
	if fern then
		ElderTrees.Fern(parent, at + Vector3.new(7, 0, 4), dice.Range(8, 12), dice)
	end
end

-- Roots of the old trees step over the brook. `at` is in the middle of the water, `across` the way over it.
function ElderFloor.BrookRoot(parent: Instance, at: Vector3, across: Vector3, long: number, dice: Kit.Dice)
	local scale = long / 30
	Models.Place(
		parent,
		SET,
		"BrookRoot",
		CFrame.lookAt(at, at + across) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(scale, scale * dice.Range(0.9, 1.2), scale * 1.1),
		{ Shadow = true }
	)
end

-- The heart round the Elder: a ring of moss and ferns under a close roof of young trees, with the sun coming
-- through in three places.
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
