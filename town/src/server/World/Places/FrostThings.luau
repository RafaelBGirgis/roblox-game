--!strict
-- What stands on the Frostcrown more than once: firs, boulders, houses, cairns, poles, ice, the giants' stair. The looks are
-- the models of art/world/frostcrown.py; what a golem bumps into are plain parts nobody sees.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local FrostThings = {}

local SOLID: Kit.Props = { Name = "Solid", Transparency = 1, Collide = true }
local UNSEEN = Color3.new(1, 1, 1)

-- A model of this area with its foot at `frame`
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

function FrostThings.Solid(folder: Instance, frame: CFrame, size: Vector3): Part
	return Kit.Box(folder, frame, size, UNSEEN, SOLID)
end

-- Upright at (x, z), sunk a little, its front towards (toX, toZ). It stands on the lowest ground within `wide`, so that
-- nothing hangs in the air on a slope.
function FrostThings.Facing(x: number, z: number, toX: number, toZ: number, wide: number): CFrame
	local low = Land.HeightAt(x, z)
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		low = math.min(low, Land.HeightAt(x + math.cos(angle) * wide, z + math.sin(angle) * wide))
	end
	local at = Vector3.new(x, low, z)
	return CFrame.lookAt(at, Vector3.new(toX, low, toZ))
end

local function turned(x: number, z: number, dice: Kit.Dice, sink: number): CFrame
	return CFrame.new(Field.At(x, z) - Vector3.new(0, sink, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
end

function FrostThings.Fir(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local young = size < 0.62
	local frame = turned(x, z, dice, 0.6)
	put(folder, if young then "FirYoung" else "Fir", frame, if young then size * 2.1 else size, { Shadow = true })
end

function FrostThings.Boulder(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = turned(x, z, dice, size * 0.8)
	put(folder, "Boulder", frame, size, { Shadow = size > 0.4 })
	if size > 0.6 then
		FrostThings.Solid(folder, frame * CFrame.new(0, 5 * size, 0), Vector3.new(16, 10, 12) * size)
	end
end

local CHIMNEYS: { [string]: Vector3 } = {
	HouseSmall = Vector3.new(-1.85, 13.4, 1.9),
	HouseTall = Vector3.new(-2, 17, 2.1),
}

-- A lived-in house: smoke stands over its chimney
function FrostThings.House(folder: Instance, kind: string, x: number, z: number, toX: number, toZ: number): BasePart
	local frame = FrostThings.Facing(x, z, toX, toZ, 5)
	local chimney = Kit.Box(folder, frame * CFrame.new(CHIMNEYS[kind]), Vector3.one, UNSEEN, {
		Name = "Chimney",
		Transparency = 1,
	})
	local smoke = Instance.new("ParticleEmitter")
	smoke.Rate = 1.6
	smoke.Lifetime = NumberRange.new(9, 12)
	smoke.Speed = NumberRange.new(3, 4)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(3, 3)
	smoke.Size = NumberSequence.new(1.2, 5.5)
	smoke.Transparency = NumberSequence.new(0.55, 1)
	smoke.Color = ColorSequence.new(Color3.fromRGB(214, 220, 230), Color3.fromRGB(236, 240, 246))
	smoke.Parent = chimney
	return put(folder, kind, frame, 1, { Name = "House", Shadow = true })
end

-- The lowest and the highest ground under a round foot
local function under(x: number, z: number, wide: number): (number, number)
	local low: number = Land.HeightAt(x, z)
	local high: number = low
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		local ground: number = Land.HeightAt(x + math.cos(angle) * wide, z + math.sin(angle) * wide)
		low, high = math.min(low, ground), math.max(high, ground)
	end
	return low, high
end

local CAIRN_FOOT = 3 -- at size 1: from its middle to the edge of its foot
local CAIRN_SPREAD = 1.6 -- studs between the lowest and the highest ground under it that are flat enough
local CAIRN_RINGS, CAIRN_STEP = 12, 3 -- so many rings, so many studs apart, it looks for flatter ground around its place

local BOULDER_HIGH, BOULDER_TOP = 15.4, 12.1 -- of the model at size 1, and its top over its middle

-- On a cliff it would hang in the air or vanish in the snow, so it goes to the nearest flat ground beside the stair.
function FrostThings.WayCairn(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local angle, size = dice.Range(0, math.pi * 2), dice.Range(1.2, 1.6)
	local bestX, bestZ, best = x, z, math.huge
	for ring = 0, CAIRN_RINGS do
		for turn = 0, if ring == 0 then 0 else 15 do
			local way = turn / 8 * math.pi
			local px, pz = x + math.cos(way) * ring * CAIRN_STEP, z + math.sin(way) * ring * CAIRN_STEP
			local low, high = under(px, pz, CAIRN_FOOT * size)
			local worse = math.max(0, high - low - CAIRN_SPREAD) + ring * 0.1
			if worse < best and Land.StairGap(px, pz) > 6 then
				bestX, bestZ, best = px, pz, worse
			end
		end
	end
	local low, high = under(bestX, bestZ, CAIRN_FOOT * size)
	local foot = low - 0.2
	if high - low > CAIRN_SPREAD + 1 then
		-- No flat ground near: it stands on a rock that rises out of the slope
		foot = high - 0.4
		local tall = (foot + 1.2 - (low - 2)) / BOULDER_HIGH
		local rock = CFrame.new(bestX, foot + 1.2 - BOULDER_TOP * tall, bestZ) * CFrame.Angles(0, angle, 0)
		put(folder, "Boulder", rock, Vector3.new(0.45 * size, tall, 0.54 * size))
	end
	put(folder, "WayCairn", CFrame.new(bestX, foot, bestZ) * CFrame.Angles(0, angle, 0), size)
end

-- A stretch of the giants' stair (Land.Stair), on piers where the ground falls away under it. One walks on it.
function FrostThings.Ramp(folder: Instance, line: Land.Ramp)
	local from, to = line.From, line.To
	local long = (to - from).Magnitude
	local way = CFrame.lookAt(from, to)
	local function slab(name: string, down: number, wide: number, high: number, head: number, tail: number)
		local part = FrostThings.Solid(
			folder,
			way * CFrame.new(0, down, (head - long - tail) / 2),
			Vector3.new(wide, high, long + head + tail)
		)
		part.Name = name
		part:AddTag("Stair") -- to walk on, not in the way (WalkService, Land.FootAt)
	end
	slab("Ramp", -2.4, 34, 6, line.Head, line.Tail)
	slab("RampStone", -6.4, 29, 5, math.min(2, line.Head), math.min(2, line.Tail))
	local head, tail = math.min(4, line.Head), math.min(4, line.Tail)
	local count = math.max(1, math.round(long / 44))
	local each = (long + head + tail) / count
	for index = 1, count do
		local turn = if index % 2 == 0 then math.pi else 0
		put(
			folder,
			"Ramp",
			way * CFrame.new(0, 0, head - each * (index - 0.5)) * CFrame.Angles(0, turn, 0),
			Vector3.new(1, 1, each / 40)
		)
	end
	local flat = CFrame.lookAt(Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)).Rotation
	local function pier(at: Vector3, foot: number)
		local high = at.Y - 6 - foot
		if high > 9 then
			local frame = flat + Vector3.new(at.X, foot, at.Z)
			put(folder, "Pier", frame, Vector3.new(1, high / 30, 1))
			FrostThings.Solid(folder, frame * CFrame.new(0, high / 2, 0), Vector3.new(25, high, 9)).Name = "Pier"
		end
	end
	if line.Landing then
		-- One pier, right under its outer end, down to the lowest ground there
		local at = to + (to - from).Unit * (tail - 5.5)
		pier(at, FrostThings.Facing(at.X, at.Z, at.X, at.Z - 1, 14).Position.Y - 2)
		return
	end
	local piers = math.max(1, math.floor(long / 24))
	for index = 1, piers do
		local at = from:Lerp(to, (index - 0.5) / piers)
		pier(at, Land.HeightAt(at.X, at.Z) - 7)
	end
end

return table.freeze(FrostThings)
