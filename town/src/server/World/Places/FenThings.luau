--!strict
-- What stands in the Weeping Fen: the Weeping One at his pool, the clay yard, walks and boats, reed belts, and what older giants
-- and the first people left. Models of art/world/fen.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE, MARKS = "WorldFen", "WorldNature", "WorldMarks"
local SURFACE = WorldConfig.WaterLevel
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
local rgb = Color3.fromRGB
local SPRAY = rgb(232, 242, 240)
local UNSEEN: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }

local FenThings = {
	Dark = rgb(105, 98, 82), -- a rune that sleeps
	Awake = rgb(127, 230, 242),
}

-- Where the Weeping One kneels, looking south over his pool. Everything of him is modelled in this frame.
FenThings.Sleeper = CFrame.lookAt(Vector3.new(-908, -2, 34), Vector3.new(-908, -2, 134))
-- In his frame: where the tears leave his eyes, the water in his hands, and the pool under his fingers
local EYES = { Vector3.new(16, 111, -58), Vector3.new(-14, 113, -56) }
local HANDS, POOL = Vector3.new(0, 57, -80), Vector3.new(0, -3.5, -113)

function FenThings.Facing(x: number, z: number, toX: number, toZ: number, up: number?): CFrame
	local at = Field.At(x, z) + Vector3.new(0, up or 0, 0)
	return CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
end

-- An unseen source of particles
local function source(parent: Instance, frame: CFrame, size: Vector3, name: string): ParticleEmitter
	local part = Kit.Box(parent, frame, size, SPRAY, { Name = name, Transparency = 1 })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Water"
	emitter.Texture = SMOKE
	emitter.Color = ColorSequence.new(SPRAY)
	emitter.LightInfluence = 1
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = part
	return emitter
end

local function faded(clear: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, clear),
		NumberSequenceKeypoint.new(0.7, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Water that runs down along something: long pale drops, one after the other
local function falling(parent: Instance, frame: CFrame, wide: number, far: number, rate: number)
	local drops = source(parent, frame, Vector3.new(wide, 0.4, 1), "Fall")
	local speed = 46
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Speed = NumberRange.new(speed * 0.9, speed)
	drops.Lifetime = NumberRange.new(far / speed)
	drops.Rate = rate
	drops.Rotation = NumberRange.new(0)
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Size = NumberSequence.new(1.6, 2.6)
	drops.Squash = NumberSequence.new(-2)
	drops.Transparency = faded(0.35)
end

-- Fog that lies over still water and hardly moves
function FenThings.Mist(parent: Instance, x: number, z: number, wide: number, up: number?)
	local at = Vector3.new(x, SURFACE + (up or 3), z)
	local mist = source(parent, CFrame.new(at), Vector3.new(wide, 1, wide), "Mist")
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Speed = NumberRange.new(0.2, 0.9)
	mist.Acceleration = Vector3.new(0.12, 0, 0.05)
	mist.Lifetime = NumberRange.new(11, 16)
	mist.Rate = 1.3
	mist.RotSpeed = NumberRange.new(-5, 5)
	mist.Size = NumberSequence.new(wide * 0.3, wide * 0.55)
	mist.Transparency = faded(0.88)
end

function FenThings.WeepingOne(folder: Instance)
	local frame = FenThings.Sleeper
	local giant = Field.Landmark(folder, "The Weeping One")
	Models.Place(giant, SET, "SleeperBody", frame, 1, { Shadow = true })
	Models.Place(giant, SET, "SleeperHead", frame, 1, { Shadow = true })
	-- Dark until the village grows: client/Hamlets/Fen wakes them on the screen of the player who helped
	for index = 0, 3 do
		local rune = Models.Place(giant, SET, `SleeperRune{index}_glow`, frame, 1, {
			Name = `Rune{index}`,
			Tint = if index == 0 then FenThings.Awake else FenThings.Dark,
		})
		if index > 0 then
			rune.Material = Enum.Material.Plaster
		end
	end
	Models.Place(giant, SET, "SleeperTears", frame, 1, { Name = "Tears", Transparency = 0.28 })
	for _, eye in EYES do
		falling(giant, frame * CFrame.new(eye), 1.4, eye.Y - HANDS.Y, 9)
	end
	falling(giant, frame * CFrame.new(POOL.X, HANDS.Y, -110), 17, HANDS.Y - POOL.Y, 26)
	local spray = source(giant, frame * CFrame.new(POOL), Vector3.new(20, 1, 8), "Spray")
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Speed = NumberRange.new(3, 7)
	spray.SpreadAngle = Vector2.new(50, 50)
	spray.Lifetime = NumberRange.new(2.5, 4.5)
	spray.Rate = 9
	spray.Size = NumberSequence.new(6, 20)
	spray.Transparency = faded(0.72)
	-- What a golem bumps into
	for _, solid in
		{
			{ Vector3.new(0, 52, 26), Vector3.new(112, 150, 74) },
			{ Vector3.new(46, 12, -42), Vector3.new(46, 52, 106) },
			{ Vector3.new(-46, 12, -42), Vector3.new(46, 52, 106) },
			{ Vector3.new(72, 62, -10), Vector3.new(34, 104, 56) },
			{ Vector3.new(-72, 62, -10), Vector3.new(34, 104, 56) },
			{ Vector3.new(0, 48, -78), Vector3.new(90, 20, 44) },
		}
	do
		Kit.Box(giant, frame * CFrame.new(solid[1]), solid[2], SPRAY, UNSEEN)
	end
end

-- A stone that listens, 17 high at size 1, with two runes. Dark ones are lit by whoever helps there (client/Deeds/Fen).
function FenThings.Listener(parent: Instance, frame: CFrame, size: number, name: string?, awake: boolean?)
	Models.Place(parent, SET, "Listener", frame, size, { Shadow = true })
	local rune = Models.Place(parent, SET, "ListenerRune_glow", frame, size, {
		Name = name or "Rune",
		Tint = if awake then FenThings.Awake else FenThings.Dark,
	})
	if not awake then
		rune.Material = Enum.Material.Plaster
	end
end

-- Reeds in clumps along a shore: from { x, z } in the water look outwards between two angles (degrees, 0 east, 90 south) and
-- plant where the water ends.
function FenThings.Shore(
	parent: Instance,
	x: number,
	z: number,
	from: number,
	to: number,
	clumps: number,
	isOpen: (x: number, z: number, radius: number) -> boolean,
	dice: Kit.Dice
)
	for clump = 1, clumps do
		local angle = math.rad(from + (to - from) * (clump - 0.5 + dice.Range(-0.35, 0.35)) / clumps)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		for out = 0, 170, 3 do
			local at = Field.At(x + way.X * out, z + way.Z * out)
			if at.Y <= SURFACE - 1.6 then
				continue
			end
			local side = Vector3.new(-way.Z, 0, way.X)
			for piece = -1, 1 do
				local spot = at + side * piece * dice.Range(4, 7) + way * dice.Range(-4, 1)
				local foot = Field.At(spot.X, spot.Z)
				if foot.Y > SURFACE - 5 and foot.Y < SURFACE + 3 and isOpen(spot.X, spot.Z, 2) then
					local size = dice.Range(0.95, 1.5) * (if piece == 0 then 1.2 else 0.9)
					local low = math.max(foot.Y, SURFACE - 1.5)
					local frame = CFrame.new(foot.X, low, foot.Z) * CFrame.Angles(0, dice.Range(0, 6.2), 0)
					Models.Place(parent, SET, "ReedBed", frame, size)
				end
			end
			break
		end
	end
end

-- The clay yard on the east shore: kiln, bricks that dry, a boat to bring them over
function FenThings.ClayYard(parent: Instance)
	Models.Place(parent, SET, "Kiln", FenThings.Facing(-842, 200, -870, 196, -0.1), 1.35, { Shadow = true })
	Models.Place(parent, SET, "BrickRack", FenThings.Facing(-852, 172, -872, 180, 0), 1.25, { Shadow = true })
	Models.Place(parent, SET, "BrickRack", FenThings.Facing(-846, 222, -872, 212, 0), 1.25, { Shadow = true })
	local smoke = source(parent, CFrame.new(Field.At(-842, 200) + Vector3.new(0, 11.6, 0)), Vector3.one, "Smoke")
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Color = ColorSequence.new(rgb(196, 200, 194))
	smoke.Speed = NumberRange.new(3, 5)
	smoke.Acceleration = Vector3.new(0.5, 0, 0.3)
	smoke.Lifetime = NumberRange.new(6, 9)
	smoke.Rate = 1.6
	smoke.Size = NumberSequence.new(2, 11)
	smoke.Transparency = faded(0.68)
	for _, lump in { { -858, 184, 2.4 }, { -853, 187, 1.7 }, { -861, 189, 1.3 } } do
		Models.Place(parent, SET, "ClayLump", FenThings.Facing(lump[1], lump[2], -900, 150), lump[3])
	end
end

-- Planks from { x, z } to { x, z }, `deck` studs over the water, and a boat at their end
function FenThings.Landing(parent: Instance, x: number, z: number, toX: number, toZ: number)
	local from = Vector3.new(x, SURFACE + 2.6, z)
	local way = (Vector3.new(toX, from.Y, toZ) - from).Unit
	local count = math.max(1, math.round((Vector3.new(toX, from.Y, toZ) - from).Magnitude / 12))
	for piece = 0, count - 1 do
		local at = from + way * piece * 12
		Models.Place(parent, SET, "Walk", CFrame.lookAt(at, at + way), 1)
	end
	local side = Vector3.new(-way.Z, 0, way.X)
	local mooring = from + way * (count * 12 - 5) + side * 4.6
	local boat = Vector3.new(mooring.X, SURFACE - 0.2, mooring.Z)
	Models.Place(parent, SET, "Punt", CFrame.lookAt(boat, boat + way), 1.15, { Shadow = true })
end

-- Two walls of the drying ground are gone, the roofs too: what is left of the first village stands round its tower
function FenThings.DrownedTower(
	folder: Instance,
	base: CFrame,
	isOpen: (number, number, number) -> boolean,
	dice: Kit.Dice
)
	local at = base.Position
	local tower = CFrame.new(at) * CFrame.Angles(0, 2.2, 0)
	Models.Place(folder, SET, "Tower", tower, 1.25, { Shadow = true })
	Kit.Box(folder, tower * CFrame.new(1.5, 16, 0), Vector3.new(21, 46, 21), SPRAY, UNSEEN)
	for _, ruin in
		{
			{ "Arch", 27, 8, 1.7, 0.5 },
			{ "Pillar", 24, -13, 1.6, 1 },
			{ "Pillar", 34, -8, 1.3, 2 },
			{ "Stub", 38, 14, 2.2, 0.3 },
			{ "Stub", 17, 26, 2, 1.9 },
		}
	do
		local x, z = at.X + (ruin[2] :: number), at.Z + (ruin[3] :: number)
		local foot = Field.At(x, z) - Vector3.new(0, 0.8, 0)
		local frame = CFrame.new(foot) * CFrame.Angles(0.04, ruin[5] :: number, 0.05)
		Models.Place(folder, MARKS, ruin[1] :: string, frame, ruin[4] :: number, { Shadow = true })
	end
	FenThings.Listener(folder, FenThings.Facing(at.X + 45, at.Z - 6, at.X + 80, at.Z, -0.4), 0.8, "Rune", true)
	FenThings.Shore(folder, at.X - 6, at.Z, 60, 350, 15, isOpen, dice)
	FenThings.Mist(folder, at.X, at.Z, 60, 4)
end

function FenThings.StoneFoot(folder: Instance, base: CFrame)
	-- Turned to the sea in the west
	local frame = base * CFrame.Angles(0, math.pi + 0.35, 0)
	Models.Place(folder, SET, "StoneFoot", frame * CFrame.new(0, -0.5, 0), 1.35, { Shadow = true })
	Kit.Box(folder, frame * CFrame.new(0, 18, 12), Vector3.new(24, 38, 24), SPRAY, UNSEEN)
	Kit.Box(folder, frame * CFrame.new(0, 6, -12), Vector3.new(24, 13, 26), SPRAY, UNSEEN)
	for _, stone in { { 26, 14, 0.55, 1 }, { -27, 4, 0.4, 2.5 }, { 19, 32, 0.35, 4 } } do
		local spot = frame * Vector3.new(stone[1], 0, stone[2])
		local at = CFrame.new(Field.At(spot.X, spot.Z) - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, stone[4], 0)
		Models.Place(folder, NATURE, "Boulder", at, stone[3], { Shadow = true })
	end
	local rune = base * Vector3.new(20, 0, -26)
	FenThings.Listener(folder, FenThings.Facing(rune.X, rune.Z, 0, rune.Z, -0.4), 0.85, "Rune", true)
end

function FenThings.IsDry(x: number, z: number): boolean
	return Land.HeightAt(x, z) > SURFACE + 1.5
end

return table.freeze(FenThings)
