--!strict
-- The Old Whale of the Coral Shallows: a whale as long as two golems are tall swims slow rounds in the deep water
-- east of Low Tide. It blows, waves a flipper at a golem that comes near, and every half minute it dives and lifts
-- its tail high out of the sea. On its back it carries a tiny village of its own, lantern and all: it is one of us.
-- Four stiff pieces (body, tail, two flippers), a spout and a ring of foam; where it is follows from `share` alone,
-- so everybody sees the same whale. OVERWORLD.md, "Moments".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MomentConfig = require(ReplicatedStorage.Shared.Config.MomentConfig)

local rgb = Color3.fromRGB
local BLUE, DEEP, BELLY = rgb(84, 128, 190), rgb(62, 98, 160), rgb(250, 240, 220)
local WHITE, DARK, PINK = rgb(255, 255, 255), rgb(40, 44, 66), rgb(255, 160, 176)
local SHELL, WOOD, RED, GLOW = rgb(244, 232, 206), rgb(150, 104, 70), rgb(236, 88, 78), rgb(255, 216, 120)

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
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X

type Piece = { { Part: BasePart, Offset: CFrame } }

local body: Piece, tail: Piece, finLeft: Piece, finRight: Piece = {}, {}, {}, {}
local column: Part? = nil
local puffs: { Part } = {}
local foam: Part? = nil
local spray: ParticleEmitter? = nil
local splash: ParticleEmitter? = nil
local wake: ParticleEmitter? = nil
local sound: ((key: string, at: Vector3) -> ())? = nil
local blown, slapped, sung = -1, -1, -1 -- the cycle in which each was last heard

local function make(
	folder: Folder,
	piece: Piece?,
	offset: CFrame,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = color
	part.CFrame = offset
	part.Parent = folder
	if piece then
		table.insert(piece, { Part = part, Offset = offset })
	end
	return part
end

local function ball(
	folder: Folder,
	piece: Piece,
	at: Vector3,
	across: number,
	color: Color3,
	material: Enum.Material?
): Part
	return make(folder, piece, CFrame.new(at), Vector3.one * across, color, Enum.PartType.Ball, material)
end

-- A point on a ball of the body: `turn` from straight ahead (-Z) to the right, `rise` up from level.
local function on(middle: Vector3, radius: number, turn: number, rise: number): Vector3
	return middle
		+ Vector3.new(math.sin(turn) * math.cos(rise), math.sin(rise), -math.cos(turn) * math.cos(rise)) * radius
end

-- A flat disc lying on a ball, at `at` with the ball's middle at `middle`
local function disc(folder: Folder, piece: Piece, middle: Vector3, at: Vector3, across: number, color: Color3)
	local frame = CFrame.lookAt(at, at + (at - middle)) * CFrame.Angles(0, math.pi / 2, 0)
	make(folder, piece, frame, Vector3.new(0.7, across, across), color, Enum.PartType.Cylinder)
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

local HEAD = Vector3.new(0, 0, -30)

local function buildBody(folder: Folder)
	-- Balls along the spine, fat in front and thin to the tail: the whole body (6), and a pale chin and belly (2)
	local spine = { { -30, 30 }, { -14, 34 }, { 2, 34 }, { 18, 29 }, { 31, 21 }, { 41, 14 } }
	for _, bead in spine do
		ball(folder, body, Vector3.new(0, 0, bead[1]), bead[2], BLUE)
	end
	ball(folder, body, Vector3.new(0, -4.6, -31), 27, BELLY)
	ball(folder, body, Vector3.new(0, -3.6, -8), 31, BELLY)
	-- One drum through the thick of it, so that it reads as one smooth back
	make(
		folder,
		body,
		CFrame.new(0, 0, -8) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(34, 33, 33),
		BLUE,
		Enum.PartType.Cylinder
	)
	for _, side in { -1, 1 } do
		-- A big kind eye, a smile that curls up at its end, a rosy cheek (5 a side)
		local eye = on(HEAD, 13.6, side * 1.02, 0.5)
		ball(folder, body, eye, 4.4, WHITE)
		ball(folder, body, on(HEAD, 15.1, side * 1.0, 0.5), 2.4, DARK)
		local corners =
			{ on(HEAD, 15, side * 0.45, -0.1), on(HEAD, 15, side * 0.95, -0.08), on(HEAD, 15, side * 1.35, 0.12) }
		for index = 1, 2 do
			local from, to = corners[index], corners[index + 1]
			local frame = CFrame.lookAt((from + to) / 2, to)
			make(folder, body, frame, Vector3.new(0.9, 1.1, (to - from).Magnitude + 0.6), DARK)
		end
		disc(folder, body, HEAD, on(HEAD, 14.9, side * 1.55, 0.3), 4.6, PINK)
	end
	-- Barnacles and the blowhole (5)
	local shoulders, back = Vector3.new(0, 0, -14), Vector3.new(0, 0, 2)
	ball(folder, body, on(shoulders, 17, 0.9, 0.8), 2.6, SHELL)
	ball(folder, body, on(shoulders, 17, 1.2, 0.62), 1.7, SHELL)
	ball(folder, body, on(HEAD, 15, -0.5, 0.75), 2.2, SHELL)
	ball(folder, body, on(Vector3.new(0, 0, 18), 14.5, 2.4, 0.8), 2.4, SHELL)
	disc(folder, body, shoulders, on(shoulders, 16.9, 0, 1.3), 3.4, DARK)
	-- The village on its back: a hut, a flag, a lantern, three who wave (11)
	local top = back + Vector3.new(0, 16.6, 0)
	make(folder, body, CFrame.new(top + Vector3.new(0, 1.3, 3)), Vector3.new(3.4, 2.8, 3.4), SHELL)
	ball(folder, body, top + Vector3.new(0, 2.9, 3), 4.2, RED)
	make(
		folder,
		body,
		CFrame.new(top + Vector3.new(0, 4.2, -3)) * UPRIGHT,
		Vector3.new(9, 0.4, 0.4),
		WOOD,
		Enum.PartType.Cylinder
	)
	make(folder, body, CFrame.new(top + Vector3.new(0, 7.6, -1.4)), Vector3.new(0.2, 1.8, 2.8), RED)
	local lantern = ball(folder, body, top + Vector3.new(0, 9, -3), 1.5, GLOW, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 40
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = lantern
	for index, place in { Vector3.new(-3.6, 0, -1), Vector3.new(3.8, 0, 0.5), Vector3.new(-2.6, 0, 6.5) } do
		local foot = top + place - Vector3.new(0, 0.5, 0)
		local cloth = ({ rgb(255, 200, 72), rgb(96, 190, 140), rgb(252, 250, 244) })[index]
		make(folder, body, CFrame.new(foot + Vector3.new(0, 0.8, 0)), Vector3.new(0.9, 1.6, 0.7), cloth)
		ball(folder, body, foot + Vector3.new(0, 2, 0), 1, rgb(240, 200, 160))
	end
end

local function buildTail(folder: Folder)
	ball(folder, tail, Vector3.new(0, 0, 3), 10, BLUE)
	make(
		folder,
		tail,
		CFrame.new(0, 0, 9) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(14, 8, 8),
		BLUE,
		Enum.PartType.Cylinder
	)
	for _, side in { -1, 1 } do
		-- Each fluke: a big disc and a smaller one swept back
		make(
			folder,
			tail,
			CFrame.new(side * 9, 0, 19) * UPRIGHT,
			Vector3.new(2.6, 22, 22),
			BLUE,
			Enum.PartType.Cylinder
		)
		make(
			folder,
			tail,
			CFrame.new(side * 19, 0, 24) * UPRIGHT,
			Vector3.new(2.2, 13, 13),
			DEEP,
			Enum.PartType.Cylinder
		)
	end
end

local function buildFin(folder: Folder, piece: Piece, side: number)
	make(folder, piece, CFrame.new(side * 8, 0, 2) * CFrame.Angles(0, side * -0.25, 0), Vector3.new(15, 1.8, 8), DEEP)
	make(folder, piece, CFrame.new(side * 16, 0, 4.2) * UPRIGHT, Vector3.new(1.8, 9, 9), DEEP, Enum.PartType.Cylinder)
end

local function place(piece: Piece, frame: CFrame)
	for _, item in piece do
		item.Part.CFrame = frame * item.Offset
	end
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
	body, tail, finLeft, finRight, puffs = {}, {}, {}, {}, {}
	blown, slapped, sung = -1, -1, -1
	sound = play
	buildBody(folder)
	buildTail(folder)
	buildFin(folder, finLeft, -1)
	buildFin(folder, finRight, 1)
	local spout = make(folder, nil, CFrame.new(MIDDLE), Vector3.new(1, 3, 3), WHITE, Enum.PartType.Cylinder)
	spout.Transparency = 1
	column = spout
	for _ = 1, 3 do
		local puff = make(folder, nil, CFrame.new(MIDDLE), Vector3.one, WHITE, Enum.PartType.Ball)
		puff.Transparency = 1
		table.insert(puffs, puff)
	end
	local ring = make(folder, nil, CFrame.new(MIDDLE), Vector3.new(0.4, 58, 58), WHITE, Enum.PartType.Cylinder)
	ring.Transparency = 1
	foam = ring
	spray = emitter(spout, "Spray", 60, NumberRange.new(50, 70), NumberRange.new(1.2, 2))
	splash = emitter(tail[1].Part, "Splash", 80, NumberRange.new(30, 55), NumberRange.new(1, 1.8))
	wake = emitter(ring, "Wake", 14, NumberRange.new(4, 9), NumberRange.new(1.5, 2.5));
	(wake :: ParticleEmitter).SpreadAngle = Vector2.new(80, 80)
end

local function Step(_folder: Folder, share: number, _clock: number, golem: Vector3)
	local spout, ring = column, foam
	if spout == nil or ring == nil or #body == 0 then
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
	place(body, frame)

	-- The tail beats slowly; in a dive it is lifted high, held, and brought down with a slap
	local lift = window(phase, DIVE_AT + 2, SLAP_AT + 0.6, 2.2)
	local beat = math.sin(now * 1.5) * 0.2 * (1 - lift)
	local tailFrame = frame * TAIL_AT * CFrame.Angles(beat - lift * 0.75, 0, 0)
	place(tail, tailFrame)

	-- Flippers row gently; the one on the golem's side waves when the golem is near
	local toGolem = frame:PointToObjectSpace(golem)
	local near = if (golem - at).Magnitude < GREET and dive < 0.2 then 1 else 0
	for side = -1, 1, 2 do
		local wave = if toGolem.X * side > 0 then near * (0.95 + math.sin(now * 3.2) * 0.4) else 0
		local row = 0.18 + math.sin(now * 1.1 + side) * 0.14
		local shoulder = frame * CFrame.new(side * 14, -4, -17) * CFrame.Angles(0, side * -0.35, side * (wave - row))
		place(if side < 0 then finLeft else finRight, shoulder)
	end

	-- The blow: a white column that shoots up and three puffs that drift off it
	local blow = if here > 0.9 then phase - BLOW_AT else -1
	local base = frame * SPOUT_AT
	local blowing = blow >= 0 and blow < BLOW_LONG
	if blowing then
		local rise = smooth(blow / 0.5)
		local fade = smooth((blow - 1.4) / (BLOW_LONG - 1.4))
		local high = 6 + rise * 40
		spout.Size = Vector3.new(high, 3 + rise * 2.5, 3 + rise * 2.5)
		spout.CFrame = CFrame.new(base.Position + Vector3.new(0, high / 2, 0)) * UPRIGHT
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
	body, tail, finLeft, finRight, puffs = {}, {}, {}, {}, {}
	column, foam, spray, splash, wake, sound = nil, nil, nil, nil, nil, nil
end

return { Start = Start, Step = Step, Stop = Stop }
