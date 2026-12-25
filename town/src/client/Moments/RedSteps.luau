--!strict
-- Steam Hour in the Red Steps: eight stone pipes rise out of the terraces around the waystone, from the low step to the
-- high one, and play like an organ: each lets off a column of steam taller than any golem, one after the other, in
-- tunes; a tiny conductor waves at them from a rock. At the end, all at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Deeds = require(ReplicatedStorage.Shared.Config.Deeds.RedSteps)
local Land = require(ReplicatedStorage.Shared.World.Land)

local rgb = Color3.fromRGB
local ROCK, ROCK_LIGHT, ROCK_DARK = rgb(214, 124, 82), rgb(240, 178, 126), rgb(168, 82, 60)
local BRONZE, EMBER, WARM, STEAM = rgb(236, 172, 72), rgb(255, 112, 48), rgb(255, 214, 130), rgb(255, 250, 244)
local CLOTH, SKIN = rgb(66, 168, 170), rgb(250, 214, 170)

local PIPES = 8
local MIDDLE = Vector3.new(-894, 0, 2294) -- the waystone
local FIRST, APART = 112, 14.5 -- degrees about it
local RINGS = { 132, 150, 114, 168, 96 } -- studs out, tried in this order
local CLEAR = 52 -- from deed steps
local BEAT = 0.42 -- seconds
local LIFE = 2.6 -- of one column
local RISE = 0.32 -- seconds until a column stands
local UP, ENDING = 0.05, 0.9 -- shares: pipes come up; from ENDING on everything blows together
-- Pipe numbers, low to high; 0 is a rest, 9 all of them
local TUNE = {
	{ 1, 2, 3, 4, 5, 6, 7, 8 },
	{ 8, 0, 6, 0, 4, 0, 2, 0 },
	{ 1, 3, 2, 4, 3, 5, 4, 6 },
	{ 5, 7, 6, 8, 0, 8, 0, 9 },
	{ 1, 5, 2, 6, 3, 7, 4, 8 },
	{ 8, 7, 6, 5, 4, 3, 2, 1 },
	{ 1, 1, 5, 5, 6, 6, 5, 0 },
	{ 4, 4, 3, 3, 2, 2, 9, 0 },
}

type Pipe = {
	Foot: Vector3,
	Tall: number, -- of the pipe
	High: number, -- of its steam
	Wide: number,
	Fired: number, -- clock
	Body: { BasePart },
	Homes: { CFrame },
	Glow: BasePart,
	Jet: BasePart,
	Puffs: { BasePart },
	Sparks: ParticleEmitter?,
}
type State = {
	Pipes: { Pipe },
	Beat: number,
	Play: (key: string, at: Vector3) -> (),
	Baton: BasePart?,
	BatonHome: CFrame,
}

local states: { [Folder]: State } = setmetatable({}, { __mode = "k" }) :: any

local function make(folder: Folder, shape: Enum.PartType, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.Sandstone
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Parent = folder
	return part
end

-- An upright cylinder (its axis is X) standing on `foot`.
local function upright(foot: Vector3, height: number): CFrame
	return CFrame.new(foot + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

local function drum(folder: Folder, foot: Vector3, wide: number, height: number, color: Color3): Part
	return make(folder, Enum.PartType.Cylinder, Vector3.new(height, wide, wide), upright(foot, height), color)
end

-- Level ground off the roads and away from everything a deed needs, as near to the first ring as there is.
local function free(x: number, z: number): boolean
	if Land.SlopeAt(x, z) > 0.3 or Land.HeightAt(x, z) < 4 then
		return false
	end
	local road = Land.RoadAt(x, z)
	if road and road < 24 then
		return false
	end
	for _, deed in Deeds do
		for _, step in deed.Steps do
			if step.X and step.Z and (step.X - x) ^ 2 + (step.Z - z) ^ 2 < CLEAR ^ 2 then
				return false
			end
		end
	end
	return true
end

local function footOf(index: number): Vector3
	local angle = math.rad(FIRST + (index - 1) * APART)
	local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local at = MIDDLE + way * RINGS[1]
	for _, out in RINGS do
		local tried = MIDDLE + way * out
		if free(tried.X, tried.Z) then
			at = tried
			break
		end
	end
	-- Not Land.StandAt: a pipe reaches down into the rock, on a slope too
	return Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	local state: State = { Pipes = {}, Beat = -1, Play = play, Baton = nil, BatonHome = CFrame.new() }
	for index = 1, PIPES do
		local foot = footOf(index)
		-- Low notes are the fat tall pipes with the highest steam; the order of the steps is the order of the keys
		local low = (PIPES - index) / (PIPES - 1)
		local wide, tall = 11 + low * 9, 16 + low * 26
		local body: { BasePart } = {
			drum(folder, foot - Vector3.new(0, 2, 0), wide, tall + 2, if index % 2 == 0 then ROCK else ROCK_DARK),
			drum(folder, foot + Vector3.new(0, tall - 2.5, 0), wide + 3, 4, BRONZE),
		}
		body[2].Material = Enum.Material.Metal
		local glow = drum(folder, foot + Vector3.new(0, tall + 1.6, 0), wide - 1, 0.8, EMBER)
		glow.Material = Enum.Material.Neon
		glow.Name = "Glow"
		table.insert(body, glow)
		local homes = {}
		for slot, part in body do
			homes[slot] = part.CFrame
		end
		local jet = drum(folder, foot + Vector3.new(0, tall, 0), wide * 0.7, 1, STEAM)
		jet.Material = Enum.Material.SmoothPlastic
		jet.Transparency = 1
		local puffs: { BasePart } = {}
		for puff = 1, 3 do
			local ball = make(folder, Enum.PartType.Ball, Vector3.one, CFrame.new(foot), STEAM)
			ball.Material = Enum.Material.SmoothPlastic
			ball.Transparency = 1
			puffs[puff] = ball
		end
		local sparks: ParticleEmitter? = nil
		if index % 2 == 1 then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Enabled = false
			emitter.Rate = 30
			emitter.Lifetime = NumberRange.new(1.2, 2.2)
			emitter.Speed = NumberRange.new(50, 90)
			emitter.SpreadAngle = Vector2.new(14, 14)
			emitter.EmissionDirection = Enum.NormalId.Right -- a cylinder's X: up
			emitter.Acceleration = Vector3.new(0, -30, 0)
			emitter.Color = ColorSequence.new(WARM, EMBER)
			emitter.LightEmission = 1
			emitter.Size = NumberSequence.new(2.4, 0)
			emitter.Parent = glow
			sparks = emitter
		end
		state.Pipes[index] = {
			Foot = foot,
			Tall = tall,
			High = 90 + low * 110,
			Wide = wide,
			Fired = -100,
			Body = body,
			Homes = homes,
			Glow = glow,
			Jet = jet,
			Puffs = puffs,
			Sparks = sparks,
		}
	end
	-- The conductor: on a rock before the middle pipes, ankle high, with a baton as long as he is
	local a, b = state.Pipes[4].Foot, state.Pipes[5].Foot
	local spot = (a + b) / 2 + (MIDDLE - (a + b) / 2) * Vector3.new(1, 0, 1) * 0.24
	local rock = Vector3.new(spot.X, Land.StandAt(spot.X, spot.Z), spot.Z)
	drum(folder, rock - Vector3.new(0, 1, 0), 7, 4, ROCK_LIGHT)
	drum(folder, rock + Vector3.new(0, 3, 0), 1.5, 1.8, CLOTH).Material = Enum.Material.SmoothPlastic
	make(folder, Enum.PartType.Ball, Vector3.one * 1.5, CFrame.new(rock + Vector3.new(0, 5.5, 0)), SKIN)
	local home = CFrame.new(rock + Vector3.new(0.9, 4.6, 0))
	local baton = make(folder, Enum.PartType.Block, Vector3.new(0.3, 2.6, 0.3), home, STEAM)
	baton.Material = Enum.Material.Neon
	state.Baton, state.BatonHome = baton, home
	states[folder] = state
end

local function fire(state: State, pipe: Pipe, clock: number, key: string)
	pipe.Fired = clock
	state.Play(key, pipe.Foot + Vector3.new(0, pipe.Tall, 0))
end

-- One column: it shoots up, its head billows and drifts off while the stem thins.
local function draw(pipe: Pipe, clock: number)
	local age = clock - pipe.Fired
	local live = age >= 0 and age < LIFE
	if pipe.Sparks then
		pipe.Sparks.Enabled = live and age < 0.5
	end
	pipe.Glow.Color = EMBER:Lerp(WARM, if live then math.clamp(1 - age / 0.8, 0, 1) else 0)
	if not live then
		pipe.Jet.Transparency = 1
		for _, puff in pipe.Puffs do
			puff.Transparency = 1
		end
		return
	end
	local grown = math.min(1, age / RISE)
	local eased = 1 - (1 - grown) ^ 3
	local fade = math.clamp((age - RISE) / (LIFE - RISE), 0, 1)
	local high = pipe.High * eased + fade * 26
	local mouth = pipe.Foot + Vector3.new(0, pipe.Tall, 0)
	-- The stem lets go of the pipe as it thins
	local from = high * fade * 0.7
	local thick = pipe.Wide * (0.7 - fade * 0.35)
	pipe.Jet.Size = Vector3.new(math.max(1, high - from), thick, thick)
	pipe.Jet.CFrame = upright(mouth + Vector3.new(0, from, 0), math.max(1, high - from))
	pipe.Jet.Transparency = 0.2 + fade * 0.8
	for slot, puff in pipe.Puffs do
		local size = pipe.Wide * (0.9 + slot * 0.35) * (0.5 + eased * 0.5 + fade * 0.9)
		local drift = Vector3.new(math.sin(pipe.Fired * 7 + slot * 2.1), 0, math.cos(pipe.Fired * 5 + slot * 2.1))
		puff.Size = Vector3.one * size
		puff.CFrame = CFrame.new(mouth + Vector3.new(0, high * (1.02 - (3 - slot) * 0.17), 0) + drift * (4 + fade * 14))
		puff.Transparency = math.min(1, 0.12 + slot * 0.06 + fade * fade * 0.9)
	end
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3)
	local state = states[folder]
	if state == nil then
		return
	end
	-- The pipes come out of the rock when it begins and go back in when it is over
	local out = math.clamp(math.min(share / UP, (1 - share) / (UP * 0.6)), 0, 1)
	local shown = 1 - (1 - out) ^ 2
	for _, pipe in state.Pipes do
		local sunk = Vector3.new(0, -(pipe.Tall + 6) * (1 - shown), 0)
		for slot, part in pipe.Body do
			part.CFrame = pipe.Homes[slot] + sunk
		end
	end
	local beat = math.floor(clock / BEAT)
	if beat ~= state.Beat then
		state.Beat = beat
		if share >= ENDING and share < 1 - UP then
			-- All at once, again and again, as the town was told
			if beat % 6 == 0 then
				for index, pipe in state.Pipes do
					fire(state, pipe, clock + (index - 1) * 0.03, if index == 1 then "LifeRumble" else "LifeGust")
				end
			end
		elseif share > UP and share < ENDING then
			local bar = TUNE[math.floor(beat / 8) % #TUNE + 1]
			local note = bar[beat % 8 + 1]
			if note == 9 then
				for index, pipe in state.Pipes do
					fire(state, pipe, clock, if index % 4 == 1 then "LifeBell" else "LifeGust")
				end
			elseif note > 0 then
				fire(state, state.Pipes[note], clock, if note <= 4 then "LifeGust" else "LifeChime")
			end
		end
	end
	for _, pipe in state.Pipes do
		draw(pipe, clock)
	end
	if state.Baton then
		local swing = math.sin(clock / BEAT * math.pi)
		state.Baton.CFrame = state.BatonHome * CFrame.Angles(0, 0, -0.6 + swing * 0.7) * CFrame.new(0, 1.2, 0)
	end
end

local function stop(folder: Folder)
	states[folder] = nil
	folder:ClearAllChildren()
end

return { Start = start, Step = step, Stop = stop }
