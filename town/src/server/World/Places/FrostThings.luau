--!strict
-- What stands on the Frostcrown: snowy firs, ice, ponds, huts, bunting, the rope lift, the way up and the beacon by the
-- summit. The looks are the models of art/world/frostcrown.py; what a golem bumps into are plain parts nobody sees.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RedCraft = require(script.Parent.RedCraft)

local rgb = Color3.fromRGB

local FrostThings = {}

local Colors = {
	Warm = rgb(255, 196, 104),
	Orange = rgb(255, 138, 62),
	Cabins = { rgb(255, 120, 104), rgb(255, 214, 96), rgb(128, 200, 255) },
	Huts = { rgb(255, 255, 255), rgb(255, 238, 214), rgb(232, 244, 255) },
	Leaves = { rgb(255, 255, 255), rgb(236, 255, 240), rgb(232, 250, 255) },
}
FrostThings.Colors = table.freeze(Colors)

local SOLID: Kit.Props = { Name = "Solid", Transparency = 1, Collide = true }
local UNSEEN = Color3.new(1, 1, 1)
local CROWN = Vector3.new(1337, 440, 58) -- the foot of the beacon
local LOW_NEEDLE = 30

-- A model of this region with its foot at `frame`
function FrostThings.Put(
	folder: Instance,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	options: Models.Options?
): BasePart
	return Models.Place(folder, "WorldFrostcrown", name, frame, scale, options or { Shadow = true })
end
local put = FrostThings.Put

-- A real light where the model's glowing pieces are
function FrostThings.Shine(part: BasePart, color: Color3, range: number, brightness: number)
	local glow = part:FindFirstChild("Glow")
	RedCraft.Light(if glow and glow:IsA("BasePart") then glow else part, color, range, brightness)
end

-- What a golem bumps into: nobody sees it
function FrostThings.Solid(folder: Instance, frame: CFrame, size: Vector3): Part
	return Kit.Box(folder, frame, size, UNSEEN, SOLID)
end

function FrostThings.SolidDrum(folder: Instance, foot: Vector3, radius: number, height: number): Part
	return Kit.Drum(folder, foot, radius, height, UNSEEN, SOLID)
end

-- A model that hangs or lies between two points along its length (`long` studs in the model), such as a rope
function FrostThings.Between(folder: Instance, name: string, from: Vector3, to: Vector3, long: number, thick: number?)
	local wide = thick or 1
	return put(
		folder,
		name,
		CFrame.lookAt((from + to) / 2, to),
		Vector3.new(wide, wide, (to - from).Magnitude / long),
		{}
	)
end

-- `cold` 0 is a green pine of the valley; the more of it, the more snow lies on the firs.
function FrostThings.Pine(folder: Instance, foot: Vector3, height: number, cold: number, dice: Kit.Dice)
	local lean = CFrame.new(foot)
		* CFrame.Angles(dice.Range(-0.05, 0.05), dice.Range(0, math.pi * 2), dice.Range(-0.05, 0.05))
	local kind, wide = dice.Range(0, 1), dice.Range(0.92, 1.12)
	local options: Models.Options = { Shadow = true, Tint = dice.Pick(Colors.Leaves), Name = "Leaves" }
	if cold < 0.35 and kind > 0.45 + cold then
		local size = height / 24
		Models.Place(folder, "WorldNature", "Pine", lean, Vector3.new(size * wide, size, size * wide), options)
	elseif kind < 0.55 then
		local size = height / 30
		put(folder, "FirSnowy", lean, Vector3.new(size * wide, size, size * wide), options)
	else
		local size = height / 33
		put(folder, "FirSlim", lean, Vector3.new(size * wide, size, size * wide), options)
	end
end

function FrostThings.Boulder(folder: Instance, foot: Vector3, size: number, dice: Kit.Dice)
	local turn = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.12, 0.12), dice.Range(0, 6), dice.Range(-0.12, 0.12))
	local high = size * dice.Range(0.75, 1.1)
	put(folder, "Boulder", turn, Vector3.new(size, high, size) / 21, { Shadow = size > 7 })
	if size > 9 then
		FrostThings.Solid(folder, turn * CFrame.new(0, high * 0.25, 0), Vector3.new(size, high * 0.8, size * 0.8))
	end
end

-- Three leaning blades of rock with snow on their heads. `foot` is the ground, `height` the tallest; right below the
-- summit in the south-west they stay low, so that the crown of ice is seen from there.
function FrostThings.Needle(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local fromCrown = foot - CROWN
	local before = fromCrown.X < 0 and fromCrown.Z > 0 and Vector3.new(fromCrown.X, 0, fromCrown.Z).Magnitude < 200
	local size = (if before then math.min(height, LOW_NEEDLE) else height) / 60
	local frame = CFrame.new(foot - Vector3.new(0, 3, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	put(folder, "Needle", frame, size)
	for _, blade in { { 1, 0, 60 }, { 13, -7, 42 }, { -12, 8, 30 } } do
		local tall = blade[3] * size
		FrostThings.Solid(
			folder,
			frame * CFrame.new(blade[1] * size, tall * 0.45, blade[2] * size),
			Vector3.new(tall * 0.25, tall * 0.96, tall * 0.25)
		)
	end
end

-- Ice that grew out of the ground, with a gem that glows at its foot
function FrostThings.Crystals(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local size = height / 30
	local wide = size * dice.Range(0.95, 1.25)
	put(folder, "Crystals", CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0), Vector3.new(wide, size, wide))
end

-- A house of the tiny people, about 10 studs tall. Its door looks along the frame's -Z.
function FrostThings.Hut(folder: Instance, x: number, z: number, angle: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, angle, 0)
	local size = Vector3.new(dice.Range(0.85, 1.15), dice.Range(0.9, 1.1), dice.Range(0.9, 1.05))
	put(folder, "Hut", frame, size, { Shadow = true, Tint = dice.Pick(Colors.Huts) })
	put(folder, "Puff", frame * CFrame.new(2.8, 14, 1.6), 0.55, { Name = "Smoke", Transparency = 0.25 })
end

-- A frozen pond with a shore of snow, and a hole somebody fishes in.
function FrostThings.Pond(folder: Instance, x: number, z: number, radius: number, dice: Kit.Dice)
	local top = -math.huge
	for index = 0, 7 do
		local angle = index * math.pi / 4
		top = math.max(top, Field.At(x + math.cos(angle) * radius * 0.8, z + math.sin(angle) * radius * 0.8).Y)
	end
	local at = Vector3.new(x, top, z)
	FrostThings.SolidDrum(folder, at - Vector3.new(0, 6, 0), radius + 3, 6.3)
	FrostThings.SolidDrum(folder, at + Vector3.new(radius * 0.7, -6, radius * 0.4), radius * 0.62 + 3, 6.2)
	local size = radius / 47
	put(
		folder,
		"Lake",
		CFrame.new(at + Vector3.new(radius * 0.22, 0.4, radius * 0.13)) * CFrame.Angles(0, -0.5, 0),
		Vector3.new(size * 1.25, 0.8, size * 1.08),
		{ Name = "Ice" }
	)
	local start = dice.Range(1.8, 2.4)
	for index = 0, 2 do
		local angle = start + index * 1.1
		local out = radius + 3
		FrostThings.Boulder(
			folder,
			at + Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out),
			dice.Range(4, 8.5),
			dice
		)
	end
	put(folder, "Fishing", CFrame.new(at + Vector3.new(-radius * 0.3, 0.5, radius * 0.4)), 1.1, {})
end

-- Strings of small flags between poles; the poles stand on the ground at the points given.
function FrostThings.Bunting(folder: Instance, points: { Vector3 }, high: number)
	for index, foot in points do
		local top = foot + Vector3.new(0, high, 0)
		put(folder, "Post", CFrame.new(foot - Vector3.new(0, 2, 0)), Vector3.new(1, (high + 2.4) / 10, 1), {})
		local following = points[index + 1]
		if following then
			FrostThings.Between(folder, "Bunting", top, following + Vector3.new(0, high, 0), 30)
		end
	end
end

-- The rope lift: a house at each end, posts between, and cabins on the way. `points` are on the ground.
function FrostThings.Lift(folder: Instance, points: { Vector3 }, highs: { number })
	local ends = #points
	local flat = Vector3.new(points[ends].X - points[1].X, 0, points[ends].Z - points[1].Z).Unit
	local face = CFrame.lookAt(Vector3.zero, flat).Rotation
	local tops: { Vector3 } = {}
	for index, foot in points do
		tops[index] = foot + Vector3.new(0, highs[index], 0)
		if index == 1 or index == ends then
			put(folder, "LiftHouse", face + foot, Vector3.new(1, highs[index] / 15, 1))
		else
			put(folder, "Trestle", face + foot, Vector3.new(1, highs[index] / 30, 1))
		end
	end
	for index = 1, ends - 1 do
		for _, side in { -1, 1 } do
			local out = face * Vector3.new(side * 4.2, 0.6, 0)
			FrostThings.Between(folder, "Rope", tops[index] + out, tops[index + 1] + out, 10)
		end
		local side = if index % 2 == 0 then -1 else 1
		local at = tops[index]:Lerp(tops[index + 1], if index == 2 then 0.5 else 0.55)
			+ face * Vector3.new(side * 4.2, -0.2, 0)
		put(folder, "Cabin", face + at, 1.1, { Shadow = true, Tint = Colors.Cabins[index] })
	end
end

-- The fire on the roof of the world. 96 studs tall, seen from every region.
function FrostThings.Beacon(folder: Instance, foot: Vector3)
	put(folder, "Beacon", CFrame.new(foot), 1, { Shadow = true, Name = "Beacon" })
	local fire = Kit.Box(folder, CFrame.new(foot + Vector3.new(0, 72, 0)), Vector3.one, UNSEEN, {
		Name = "Fire",
		Transparency = 1,
	})
	RedCraft.Light(fire, Colors.Warm, 60, 3)
	FrostThings.SolidDrum(folder, foot - Vector3.new(0, 14, 0), 13, 20)
	for index, y in { 6, 24, 41 } do
		FrostThings.SolidDrum(folder, foot + Vector3.new(0, y, 0), 10.4 - index * 1.5, 18)
	end
end

-- A stretch of the way up: slabs under trodden snow from one height to another, on piers where the ground falls away.
function FrostThings.Ramp(folder: Instance, from: Vector3, to: Vector3)
	local long = (to - from).Magnitude
	local way = CFrame.lookAt(from, to)
	FrostThings.Solid(folder, way * CFrame.new(0, -2.4, -long / 2), Vector3.new(34, 6, long + 10)).Name = "Ramp"
	FrostThings.Solid(folder, way * CFrame.new(0, -6.4, -long / 2), Vector3.new(29, 5, long + 4)).Name = "RampStone"
	local count = math.max(1, math.round(long / 44))
	local each = (long + 8) / count
	for index = 1, count do
		local turn = if index % 2 == 0 then math.pi else 0
		put(
			folder,
			"Ramp",
			way * CFrame.new(0, 0, 4 - each * (index - 0.5)) * CFrame.Angles(0, turn, 0),
			Vector3.new(1, 1, each / 40)
		)
	end
	local flat = CFrame.lookAt(Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)).Rotation
	local piers = math.max(1, math.floor(long / 24))
	for index = 1, piers do
		local at = from:Lerp(to, (index - 0.5) / piers)
		local foot = Field.At(at.X, at.Z).Y - 7
		local high = at.Y - 6 - foot
		if high > 9 then
			local frame = flat + Vector3.new(at.X, foot, at.Z)
			put(folder, "Pier", frame, Vector3.new(1, high / 29, 1))
			FrostThings.Solid(folder, frame * CFrame.new(0, high / 2, 0), Vector3.new(25, high, 9)).Name = "Pier"
			if high > 24 then
				FrostThings.Solid(folder, frame * CFrame.new(0, high / 4, 0), Vector3.new(30, high / 2, 13)).Name =
					"Pier"
			end
		end
	end
end

-- Stones on stones with a lamp and a flag, about 20 studs tall, so that the next one is seen from the last.
function FrostThings.Cairn(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, dice.Range(-0.6, 0.6), 0)
	local cairn = put(folder, "Cairn", frame, dice.Range(0.95, 1.1))
	FrostThings.Shine(cairn, Colors.Warm, 44, 1.4)
end

return table.freeze(FrostThings)
