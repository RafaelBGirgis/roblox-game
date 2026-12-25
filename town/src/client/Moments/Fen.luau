--!strict
-- The Weeping: the One who kneels in the fen dreams. His runes swell and fade like slow breath, the water falls more
-- strongly from his hands, rings run out over the pool, mist rises, a steady rain comes down, and the herons leave the
-- reeds and circle his bowed head until he is quiet again. 33 parts, 4 emitters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, FOLK = "WorldFen", "WorldFenFolk" -- art/world/fen.py, fenfolk.py
local SURFACE = WorldConfig.WaterLevel
local FACE = Vector3.new(-908, 122, 78) -- before his bowed face
local FALL = Vector3.new(-908, SURFACE, 145) -- where the water from his hands meets the pool
local GIANT = CFrame.lookAt(Vector3.new(-908, -2, 34), Vector3.new(-908, -2, 134)) -- as World/Places/FenThings places him
local BREATH = 13 -- seconds from one breath to the next
local HERONS, RINGS = 9, 12
local RING_TIME, RING_WIDE = 9, 64 -- seconds that a ring lives, and its radius at the end
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- both ship with Roblox
local DROP = "rbxasset://textures/particles/sparkles_main.dds"
local rgb = Color3.fromRGB
local WATER, CYAN = rgb(222, 238, 238), rgb(127, 230, 242)

type Heron = { Part: BasePart, Late: number, High: number, Wide: number, Pace: number }
type Show = {
	Herons: { Heron },
	Rings: { BasePart },
	Runes: { BasePart },
	Fall: ParticleEmitter,
	Spray: ParticleEmitter,
	Mist: ParticleEmitter,
	Rain: ParticleEmitter,
	Light: PointLight,
	Play: (key: string, at: Vector3) -> (),
	Breath: number, -- the one whose sound was played last
}

local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function source(folder: Folder, name: string, frame: CFrame, size: Vector3, texture: string): ParticleEmitter
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(WATER)
	emitter.LightInfluence = 1
	emitter.LightEmission = 0
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Parent = part
	return emitter
end

local function faded(clear: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, clear),
		NumberSequenceKeypoint.new(0.7, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local fall = source(folder, "Fall", CFrame.new(-908, 55, 143), Vector3.new(26, 1, 3), DROP)
	fall.Orientation = Enum.ParticleOrientation.VelocityParallel
	fall.Speed = NumberRange.new(40, 48)
	fall.Lifetime = NumberRange.new(1.25)
	fall.Size = NumberSequence.new(1.8, 3)
	fall.Squash = NumberSequence.new(-2)
	fall.Transparency = faded(0.25)

	local spray = source(folder, "Spray", CFrame.new(FALL + Vector3.new(0, 1.5, 0)), Vector3.new(26, 1, 10), SMOKE)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Speed = NumberRange.new(5, 11)
	spray.SpreadAngle = Vector2.new(55, 55)
	spray.Lifetime = NumberRange.new(3, 5)
	spray.Rotation = NumberRange.new(0, 360)
	spray.Size = NumberSequence.new(7, 26)
	spray.Transparency = faded(0.72)

	local mist = source(folder, "Mist", CFrame.new(-930, SURFACE + 3, 210), Vector3.new(150, 1, 120), SMOKE)
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Speed = NumberRange.new(0.4, 1.4)
	mist.Lifetime = NumberRange.new(9, 14)
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-6, 6)
	mist.Size = NumberSequence.new(22, 48)
	mist.Transparency = faded(0.84)

	local rain = source(folder, "Rain", CFrame.new(-920, 74, 210), Vector3.new(230, 1, 220), DROP)
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Speed = NumberRange.new(66, 78)
	rain.Lifetime = NumberRange.new(1.05)
	rain.Size = NumberSequence.new(0.9)
	rain.Squash = NumberSequence.new(-2.6)
	rain.Transparency = NumberSequence.new(0.45)

	local lamp = source(folder, "Lamp", CFrame.new(FACE), Vector3.one, SMOKE)
	local light = Instance.new("PointLight")
	light.Color = CYAN
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lamp.Parent
	lamp:Destroy()

	local show: Show = {
		Herons = {},
		Rings = {},
		Runes = {},
		Fall = fall,
		Spray = spray,
		Mist = mist,
		Rain = rain,
		Light = light,
		Play = play,
		Breath = -1,
	}
	-- His own runes once more, a hair larger, so that they shine over the dark ones
	for index = 0, 3 do
		local rune = Models.Place(folder, SET, `SleeperRune{index}_glow`, GIANT, 1.002, {
			Name = "Rune",
			Tint = CYAN,
			Transparency = 1,
		})
		table.insert(show.Runes, rune)
	end
	for index = 1, HERONS do
		table.insert(show.Herons, {
			Part = Models.Place(folder, FOLK, "HeronFlying", CFrame.new(FALL), 1.5, { Name = "Heron" }),
			Late = index * 0.012,
			High = 96 + (index * 0.618) % 1 * 62,
			Wide = 92 + (index * 0.382) % 1 * 44,
			Pace = 0.15 + index % 3 * 0.02,
		})
	end
	for _ = 1, RINGS do
		local ring = Instance.new("Part")
		ring.Name = "Ring"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = false, false, false, false
		ring.Material = Enum.Material.SmoothPlastic
		ring.Color = WATER
		ring.Transparency = 1
		ring.Size = Vector3.new(0.1, 1, 1)
		ring.Parent = folder
		table.insert(show.Rings, ring)
	end
	shows[folder] = show
	play("LifeHum", FACE)
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local whole = smooth(share / 0.06) * (1 - smooth((share - 0.9) / 0.1))
	local count = math.floor(clock / BREATH)
	local breath = 0.5 - 0.5 * math.cos((clock / BREATH - count) * math.pi * 2)
	if whole > 0.2 and show.Breath ~= count then
		show.Breath = count
		show.Play("LifeRumble", FACE)
		show.Play("LifeSplash", FALL)
	end

	for index, rune in show.Runes do
		rune.Transparency = 1 - whole * math.clamp(0.25 + breath * 0.85 - index * 0.05, 0, 1)
	end
	show.Light.Brightness = whole * breath * 1.6
	show.Fall.Rate = whole * (24 + 40 * breath)
	show.Spray.Rate = whole * (7 + 13 * breath)
	show.Mist.Rate = whole * 5
	show.Rain.Rate = whole * 220

	for index, ring in show.Rings do
		local own = (clock / RING_TIME + index / RINGS) % 1
		local wide = 8 + own * RING_WIDE * 2
		ring.Size = Vector3.new(0.1, wide, wide)
		ring.CFrame = CFrame.new(FALL + Vector3.new(0, 0.1 + index * 0.012, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Transparency = 1 - 0.11 * whole * (1 - own) * math.min(1, own * 8)
	end

	-- Out of the reeds, up in a wide turn, round his head, and down again at the end
	for index, heron in show.Herons do
		local up = smooth((share - heron.Late) / 0.12) * (1 - smooth((share - 0.86 - heron.Late * 0.4) / 0.1))
		local angle = index * 0.698 + clock * heron.Pace
		local middle = Vector3.new(-908, 0, 200):Lerp(Vector3.new(-908, 0, 34), up)
		local wide = 74 + (heron.Wide - 74) * up
		local beat = math.sin(clock * 4 + index * 1.3)
		local high = SURFACE + 2 + (heron.High - SURFACE) * up + beat * 0.8 + math.sin(clock * 0.3 + index) * 5 * up
		local at = middle + Vector3.new(math.cos(angle) * wide, high, math.sin(angle) * wide)
		local way = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		Models.Move(heron.Part, CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, beat * 0.18 - 0.2))
		heron.Part.Transparency = if up <= 0.01 then 1 else 0
	end
end

local function stop(folder: Folder): ()
	shows[folder] = nil
	folder:ClearAllChildren()
end

return {
	Start = start,
	Step = step,
	Stop = stop,
}
