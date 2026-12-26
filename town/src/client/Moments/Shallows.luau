--!strict
-- The Silver Tide of the Coral Shallows: the Wader stirs in his sleep. Rings run over the water from where his hand rests,
-- herring rise and leap round it in long silver bows, and mist stands on the sea before him. Each breath takes half a
-- minute; where everything is follows from `share` alone, so everybody sees the same.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MomentConfig = require(ReplicatedStorage.Shared.Config.MomentConfig)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local LEVEL = WorldConfig.WaterLevel
-- The hand of World/Places/ShallowsWader on the water
local HAND = CFrame.new(1122, LEVEL, 2802) * CFrame.Angles(0, -math.rad(152), 0) * Vector3.new(73, 0, -118)
local HERRING = 26
local RINGS = 3
local BREATH = 30 -- seconds
local SILVER = Color3.fromRGB(206, 222, 230)
local RUNE = Color3.fromRGB(127, 230, 242)
local FOAM = Color3.fromRGB(226, 244, 246)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X

local fishes: { BasePart } = {}
local rings: { Part } = {}
local shine: PointLight? = nil
local mist: ParticleEmitter? = nil
local drops: ParticleEmitter? = nil
local sound: ((key: string, at: Vector3) -> ())? = nil
local breathed, leapt = -1, -1 -- the breath and the leap that were heard last

local function smooth(share: number): number
	local x = math.clamp(share, 0, 1)
	return x * x * (3 - 2 * x)
end

local function plain(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.Transparency = 1
	part.CFrame = CFrame.new(HAND)
	return part
end

local function emitter(parent: BasePart, name: string, from: number, to: number, clear: number): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Enabled = false
	made.EmissionDirection = Enum.NormalId.Top
	made.Color = ColorSequence.new(FOAM)
	made.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.Parent = parent
	return made
end

local function Start(folder: Folder, play: (key: string, at: Vector3) -> ())
	fishes, rings = {}, {}
	breathed, leapt = -1, -1
	sound = play
	for index = 1, HERRING do
		local fish = Models.Place(folder, "WorldHomeFolk", "Fish", CFrame.new(HAND - Vector3.new(0, 8, 0)), 0.8, {
			Name = "Herring",
			Tint = SILVER,
		})
		fishes[index] = fish
	end
	for index = 1, RINGS do
		local ring = plain("Ring", Vector3.new(0.15, 10, 10), FOAM)
		ring.Shape = Enum.PartType.Cylinder
		ring.Parent = folder
		rings[index] = ring
	end
	local sea = plain("Sea", Vector3.new(130, 1, 130), FOAM)
	sea.CFrame = CFrame.new(HAND)
	sea.Parent = folder
	local fog = emitter(sea, "Mist", 14, 34, 0.86)
	fog.Rate = 5
	fog.Lifetime = NumberRange.new(9, 14)
	fog.Speed = NumberRange.new(0.4, 1.2)
	fog.SpreadAngle = Vector2.new(80, 80)
	mist = fog
	local splash = emitter(sea, "Drops", 0.8, 2.2, 0.35)
	splash.Rate = 40
	splash.Lifetime = NumberRange.new(0.6, 1.1)
	splash.Speed = NumberRange.new(8, 16)
	splash.Acceleration = Vector3.new(0, -34, 0)
	drops = splash
	local light = Instance.new("PointLight")
	light.Color = RUNE
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = sea
	shine = light
end

local function Step(_folder: Folder, share: number, _clock: number, _golem: Vector3)
	local long = MomentConfig.Long
	local now = math.clamp(share, 0, 1) * long
	-- It comes and it goes again
	local here = smooth(now / 12) * smooth((long - now) / 14)
	local breath, phase = math.floor(now / BREATH), now % BREATH
	local swell = 0.5 - 0.5 * math.cos(phase / BREATH * math.pi * 2)

	for index, ring in rings do
		local along = (now / 14 + index / RINGS) % 1
		local wide = 24 + along * 190
		ring.Size = Vector3.new(0.15, wide, wide)
		ring.CFrame = CFrame.new(HAND + Vector3.new(0, 0.1 + index * 0.05, 0)) * UPRIGHT
		ring.Transparency = 1 - here * 0.16 * (1 - along) * smooth(along * 6)
	end

	-- Three shoals in one round, each fish leaping when the wave of the leap comes to it
	for index, fish in fishes do
		local shoal = index % 3
		local own = (index * 0.618) % 1
		local radius = 30 + shoal * 13 + own * 7
		local turn = now * 11 / radius + shoal * 2.1 + own * 1.2
		local beat = (now * 0.42 - own * 0.8 + shoal * 0.33) % 1
		local leap = if beat < 0.42 then beat / 0.42 else -1
		local high = if leap >= 0 then math.sin(leap * math.pi) * (4 + own * 4 + swell * 3) * here else 0
		local pitch = if leap >= 0 then math.cos(leap * math.pi) * 0.9 else 0
		local at = HAND + Vector3.new(math.cos(turn) * radius, high - 1.2 - (1 - here) * 7, math.sin(turn) * radius)
		local ahead = Vector3.new(-math.sin(turn), 0, math.cos(turn))
		Models.Move(fish, CFrame.lookAt(at, at + ahead) * CFrame.Angles(pitch, 0, 0))
	end

	if shine then
		shine.Brightness = here * (0.4 + swell * 1.2)
	end
	if mist then
		mist.Enabled = here > 0.3
	end
	if drops then
		drops.Enabled = here > 0.5
	end

	local play = sound
	if play and here > 0.5 then
		if breathed ~= breath and phase > 4 then
			breathed = breath
			play("LifeRumble", HAND)
		end
		local count = math.floor(now / 3.5)
		if leapt ~= count then
			leapt = count
			play(if count % 3 == 0 then "LifeSplash" else "LifePlop", HAND)
		end
	end
end

local function Stop(_folder: Folder)
	fishes, rings = {}, {}
	shine, mist, drops, sound = nil, nil, nil, nil
end

return { Start = Start, Step = Step, Stop = Stop }
