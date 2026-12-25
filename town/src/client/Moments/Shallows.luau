--!strict
-- The Old Whale of the Coral Shallows: a whale as long as two golems are tall swims slow rounds in the deep water
-- east of Low Tide. It blows, waves a flipper at a golem that comes near, and every half minute it dives and lifts
-- its tail high out of the sea. On its back it carries a tiny village of its own, lantern and all: it is one of us.
-- Stiff models (body, village, tail, two flippers), a spout and a ring of foam; where it is follows from `share` alone,
-- so everybody sees the same whale. OVERWORLD.md, "Moments".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MomentConfig = require(ReplicatedStorage.Shared.Config.MomentConfig)

local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldShallowsFolk" -- art/world/shallowsfolk.py

local rgb = Color3.fromRGB
local WHITE, GLOW = rgb(255, 255, 255), rgb(255, 216, 120)

local MIDDLE = Vector3.new(1235, 0, 2950) -- of its round: the sea is 38 studs deep all about
local ROUND = 150 -- studs from the middle
local SPEED = 13 -- studs a second
local WATER = -6
local FLOAT = 2 -- the body's middle above the water when it cruises: eyes and smile show
local CYCLE = 30 -- seconds: cruise, blow, cruise, dive with the tail up
local BLOW_AT, BLOW_LONG = 6, 4
local DIVE_AT, DIVE_LONG = 17, 11
local SLAP_AT = DIVE_AT + 7.6 -- the tail comes down
local GREET = 420 -- studs: nearer golems are waved at
local TAIL_AT = CFrame.new(0, 0, 44)
local SPOUT_AT = CFrame.new(0, 16, -19)
local VILLAGE_AT = CFrame.new(0, 16.6, 1)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X

local whale: { Body: BasePart, Village: BasePart, Tail: BasePart, Left: BasePart, Right: BasePart }? = nil
local column: BasePart? = nil
local puffs: { BasePart } = {}
local foam: Part? = nil
local spray: ParticleEmitter? = nil
local splash: ParticleEmitter? = nil
local wake: ParticleEmitter? = nil
local sound: ((key: string, at: Vector3) -> ())? = nil
local blown, slapped, sung = -1, -1, -1 -- the cycle in which each was last heard

local function water(folder: Folder, name: string): BasePart
	return Models.Place(folder, SET, name, CFrame.new(MIDDLE), 1, { Transparency = 1 })
end

local function emitter(
	part: BasePart,
	name: string,
	rate: number,
	speed: NumberRange,
	life: NumberRange
): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Enabled = false
	made.Rate = rate
	made.Speed = speed
	made.Lifetime = life
	made.SpreadAngle = Vector2.new(16, 16)
	made.Acceleration = Vector3.new(0, -40, 0)
	made.EmissionDirection = Enum.NormalId.Top
	made.Color = ColorSequence.new(WHITE, WHITE)
	made.LightEmission = 0.3
	made.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	made.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	made.Parent = part
	return made
end

local function smooth(share: number): number
	local x = math.clamp(share, 0, 1)
	return x * x * (3 - 2 * x)
end

-- 0 outside from..to, 1 between the two eased ends of `edge` seconds
local function window(now: number, from: number, to: number, edge: number): number
	return smooth((now - from) / edge) * smooth((to - now) / edge)
end

local function Start(folder: Folder, play: (key: string, at: Vector3) -> ())
	puffs = {}
	blown, slapped, sung = -1, -1, -1
	sound = play
	local there = CFrame.new(MIDDLE - Vector3.new(0, 60, 0))
	local made = {
		Body = Models.Place(folder, SET, "WhaleBody", there),
		Village = Models.Place(folder, SET, "WhaleVillage", there),
		Tail = Models.Place(folder, SET, "WhaleTail", there),
		Left = Models.Place(folder, SET, "WhaleFin", there),
		Right = Models.Place(folder, SET, "WhaleFin", there),
	}
	whale = made
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 40
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = made.Village:FindFirstChild("Glow") or made.Village
	local spout = water(folder, "Puff")
	column = spout
	for _ = 1, 3 do
		table.insert(puffs, water(folder, "Puff"))
	end
	-- The foam is a flat round of water
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = false, false, false, false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = WHITE
	ring.Size = Vector3.new(0.4, 58, 58)
	ring.CFrame = CFrame.new(MIDDLE)
	ring.Transparency = 1
	ring.Parent = folder
	foam = ring
	spray = emitter(spout, "Spray", 60, NumberRange.new(50, 70), NumberRange.new(1.2, 2))
	splash = emitter(made.Tail, "Splash", 80, NumberRange.new(30, 55), NumberRange.new(1, 1.8))
	wake = emitter(ring, "Wake", 14, NumberRange.new(4, 9), NumberRange.new(1.5, 2.5));
	(wake :: ParticleEmitter).SpreadAngle = Vector2.new(80, 80)
end

local function Step(_folder: Folder, share: number, _clock: number, golem: Vector3)
	local spout, ring, it = column, foam, whale
	if spout == nil or ring == nil or it == nil then
		return
	end
	local long = MomentConfig.Long
	local now = math.clamp(share, 0, 1) * long
	local cycle, phase = math.floor(now / CYCLE), now % CYCLE
	-- It comes up from the deep at the start and goes down again at the end
	local here = smooth(now / 7) * smooth((long - now) / 9)
	local dive = window(phase, DIVE_AT, DIVE_AT + DIVE_LONG, 3.5)
	local angle = now * SPEED / ROUND + 0.6
	local at = MIDDLE + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ROUND
	local ahead = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local height = WATER + FLOAT + math.sin(now * 0.7) * 1.6 - dive * 13 - (1 - here) * 44
	local pitch = math.sin(now * 0.7 + 1.2) * 0.04 - dive * 0.46 + (1 - smooth((long - now) / 9)) * -0.5
	local roll = math.sin(now * 0.45) * 0.05
	local frame = CFrame.lookAt(at + Vector3.new(0, height, 0), at + Vector3.new(0, height, 0) + ahead)
		* CFrame.Angles(pitch, 0, roll)
	Models.Move(it.Body, frame)
	Models.Move(it.Village, frame * VILLAGE_AT)

	-- The tail beats slowly; in a dive it is lifted high, held, and brought down with a slap
	local lift = window(phase, DIVE_AT + 2, SLAP_AT + 0.6, 2.2)
	local beat = math.sin(now * 1.5) * 0.2 * (1 - lift)
	local tailFrame = frame * TAIL_AT * CFrame.Angles(beat - lift * 0.75, 0, 0)
	Models.Move(it.Tail, tailFrame)

	-- Flippers row gently; the one on the golem's side waves when the golem is near
	local toGolem = frame:PointToObjectSpace(golem)
	local near = if (golem - at).Magnitude < GREET and dive < 0.2 then 1 else 0
	for side = -1, 1, 2 do
		local wave = if toGolem.X * side > 0 then near * (0.95 + math.sin(now * 3.2) * 0.4) else 0
		local row = 0.18 + math.sin(now * 1.1 + side) * 0.14
		local shoulder = frame * CFrame.new(side * 14, -4, -17) * CFrame.Angles(0, side * -0.35, side * (wave - row))
		-- The flipper was modelled for the right side; rolled over it is the left one
		if side < 0 then
			Models.Move(it.Left, shoulder * CFrame.Angles(0, 0, math.pi))
		else
			Models.Move(it.Right, shoulder)
		end
	end

	-- The blow: a white column that shoots up and three puffs that drift off it
	local blow = if here > 0.9 then phase - BLOW_AT else -1
	local base = frame * SPOUT_AT
	local blowing = blow >= 0 and blow < BLOW_LONG
	if blowing then
		local rise = smooth(blow / 0.5)
		local fade = smooth((blow - 1.4) / (BLOW_LONG - 1.4))
		local high = 6 + rise * 40
		spout.Size = Vector3.new(4 + rise * 3.5, high, 4 + rise * 3.5)
		spout.CFrame = CFrame.new(base.Position + Vector3.new(0, high / 2, 0))
		spout.Transparency = 0.25 + fade * 0.75
		for index, puff in puffs do
			local out = CFrame.Angles(0, index * 2.1 + cycle, 0) * Vector3.new(4 + blow * 3.5, 0, 0)
			puff.Size = Vector3.one * (7 + rise * 5 + blow * 2 - index)
			puff.CFrame = CFrame.new(base.Position + Vector3.new(0, high - 2 + index * 1.5 + blow * 2, 0) + out)
			puff.Transparency = 0.3 + fade * 0.7
		end
	else
		spout.Transparency = 1
		spout.CFrame = base
		for _, puff in puffs do
			puff.Transparency = 1
		end
	end
	if spray then
		spray.Enabled = blowing and blow < 1.6
	end

	-- Foam on the water where it breaks the surface, and the splash of the tail
	local slap = phase - SLAP_AT
	ring.CFrame = CFrame.new(at.X, WATER + 0.3, at.Z) * UPRIGHT
	ring.Size = Vector3.new(0.4, 58 + math.sin(now * 2) * 4, 58 + math.sin(now * 2) * 4)
	ring.Transparency = 1 - here * (0.3 - dive * 0.12)
	if wake then
		wake.Enabled = here > 0.5
	end
	if splash then
		splash.Enabled = here > 0.9 and slap >= 0 and slap < 0.9
	end

	-- Each sound once a cycle, at the place of the whale
	local play = sound
	if play and here > 0.9 then
		if blowing and blown ~= cycle then
			blown = cycle
			play("LifeGust", base.Position)
			play("LifeSplash", base.Position)
		end
		if slap >= 0 and slap < 1 and slapped ~= cycle then
			slapped = cycle
			play("LifeSplash", tailFrame.Position)
			play("LifeRumble", tailFrame.Position)
		end
		if phase > 12 and phase < 13 and sung ~= cycle then
			sung = cycle
			play("LifeOwl", at) -- its low, slow song
		end
	end
end

local function Stop(_folder: Folder)
	whale, puffs = nil, {}
	column, foam, spray, splash, wake, sound = nil, nil, nil, nil, nil, nil
end

return { Start = Start, Step = Step, Stop = Stop }
