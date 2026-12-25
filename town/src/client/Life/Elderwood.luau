--!strict
-- Small life of Elderwood: squirrels that carry things away from the golem, songbirds that settle on its head,
-- deer that lift their heads and trot out of its way, owls that turn to watch it at night, fireflies over the ferns, and
-- seed lights that drift after it in the dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldElderwoodFolk"

-- One model of art/world/elderwoodfolk.py as the whole creature; its middle is where the creature is.
local function creature(name: string, scale: number): Model
	local made = Instance.new("Model")
	made.Name = name
	local foot = CFrame.new(-Models.Data(SET, name).At * scale)
	made.PrimaryPart = Models.Place(made, SET, name, foot, scale, { Name = "Body" })
	return made
end

-- How high the middle of a model is above its feet
local function above(name: string, scale: number): number
	return Models.Data(SET, name).At.Y * scale
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Looks along `way`, or keeps looking where it did when there is no way to speak of.
local function facing(at: Vector3, way: Vector3, before: CFrame): CFrame
	local level = flat(way)
	if level.Magnitude < 0.01 then
		return before.Rotation + at
	end
	return CFrame.lookAt(at, at + level)
end

-- Squirrel: red, with a tail as big as itself and an acorn (or a tiny person's lost hat) held up in front.
local SQUIRREL = 0.95

local function buildSquirrel(): Model
	return creature("Squirrel", SQUIRREL)
end

-- Sits and looks at the golem; when it comes near, runs round its home in hops, then comes back to look again.
local function moveSquirrel(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local home = state.Home
	local away = flat(home - golem)
	local distance = away.Magnitude
	local run: number = memory.Run or 0
	if distance < 55 and run <= 0 then
		run = 2.2 + state.Seed * 1.5
		memory.Turn = if state.Seed > 0.5 then 1 else -1
		memory.From = math.atan2(away.Z, away.X)
	end
	local out, hop = 0, 0
	local angle: number = memory.From or state.Seed * 6.28
	if run > 0 then
		run = math.max(0, run - dt)
		local share = 1 - run / (2.2 + state.Seed * 1.5)
		angle += share * 4.4 * (memory.Turn or 1)
		out = math.sin(share * math.pi) * 26
		hop = math.abs(math.sin(state.Clock * 11)) * 1.6
	end
	memory.Run = run
	local at = home + Vector3.new(math.cos(angle) * out, above("Squirrel", SQUIRREL) + hop, math.sin(angle) * out)
	if run > 0 then
		local next = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * (memory.Turn or 1)
		return facing(at, next, state.At)
	end
	-- At rest: sits up, nose to the golem, and bobs now and then
	local bob = math.max(0, math.sin(state.Clock * 2 + state.Seed * 9)) * 0.3
	return facing(at + Vector3.new(0, bob, 0), -away, state.At)
end

-- Songbird: round, yellow breast. Circles over its home and comes down to ride above a golem that stands still.
local function buildBird(): Model
	return creature("Songbird", 1)
end

local function moveBird(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local home = state.Home
	local near = flat(golem - home).Magnitude < 90
	-- 0 circles over home, 1 circles over the golem
	local share: number = memory.Share or 0
	share = math.clamp(share + (if near then dt * 0.35 else -dt * 0.5), 0, 1)
	memory.Share = share
	local speed = 0.9 + state.Seed * 0.5
	local angle = state.Clock * speed + state.Seed * 6.28
	local radius = 22 - share * 12
	local middle = home:Lerp(Vector3.new(golem.X, math.max(home.Y, golem.Y + 30), golem.Z), share * 0.85)
	local at = middle
		+ Vector3.new(
			math.cos(angle) * radius,
			math.sin(state.Clock * 1.7 + state.Seed * 5) * 3,
			math.sin(angle) * radius
		)
	local way = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local flap = math.sin(state.Clock * 14) * 0.25
	return CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, 0.35 + flap * 0.4)
end

-- Owl: sits still in the air where a branch would be, and only its whole round self turns to keep the golem in sight.
local function buildOwl(): Model
	return creature("Owl", 1)
end

local function moveOwl(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local home = state.Home
	local to = flat(golem - home)
	local wanted = if to.Magnitude > 1 then math.atan2(to.X, to.Z) + math.pi else state.Seed * 6.28
	local turn: number = memory.Turn or wanted
	-- Turns slowly, the short way round
	local gap = (wanted - turn + math.pi) % (2 * math.pi) - math.pi
	turn += gap * math.min(1, dt * 1.6)
	memory.Turn = turn
	-- Leans its head to one side when the golem is right below
	local tilt = if to.Magnitude < 45 then math.sin(state.Clock * 0.8 + state.Seed * 4) * 0.35 else 0
	local sway = math.sin(state.Clock * 0.6 + state.Seed * 7) * 0.4
	return CFrame.new(home + Vector3.new(0, sway, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, tilt)
end

-- Seed light: a glowing seed with two little wings of fluff. Drifts after the golem like a tail of lanterns.
local function buildSeed(): Model
	return creature("SeedLight", 1)
end

local function moveSeed(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local home = state.Home
	local to = golem - home
	local level = flat(to)
	-- Follows up to 70 studs from home, and keeps a polite distance from the golem itself
	local pull = if level.Magnitude < 130 then math.clamp(level.Magnitude - 24, 0, 70) else 0
	local drift: number = memory.Drift or 0
	drift += (pull - drift) * math.min(1, dt * 0.7)
	memory.Drift = drift
	local way = if level.Magnitude > 0.1 then level.Unit else Vector3.zAxis
	local wobble = state.Clock * 0.7 + state.Seed * 6.28
	local at = home
		+ way * drift
		+ Vector3.new(math.cos(wobble) * 5, math.sin(wobble * 1.3) * 4, math.sin(wobble * 0.8) * 5)
	return CFrame.new(at) * CFrame.Angles(0, state.Clock * 1.5 + state.Seed * 6, 0)
end

-- Deer: grazes round its home, head up when a golem comes, and trots out of its way in long soft bounds.
local DEER = 0.9

local function buildDeer(): Model
	return creature("Deer", DEER)
end

local function moveDeer(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local home = state.Home
	local at: Vector3 = memory.At or home
	local away = flat(at - golem)
	local shy = flat(golem - home).Magnitude < 80
	local goal, speed = home, 5
	if shy then
		goal = home + (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 34
		speed = 30
	else
		-- Another patch of clover every ten seconds or so
		local turn = math.floor(state.Clock / 11 + state.Seed * 10) * 2.4 + state.Seed * 6
		goal = home + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 14
	end
	local step = flat(goal - at)
	local moving = step.Magnitude > 0.6
	if moving then
		at += step.Unit * math.min(step.Magnitude, speed * dt)
	end
	memory.At = at
	local stride = state.Clock * (if shy then 9 else 4)
	local hop = if moving then math.abs(math.sin(stride)) * (if shy then 1.8 else 0.25) else 0
	-- Bows to the grass while it stands undisturbed; when it stands before a golem it looks at it
	local bow: number = memory.Bow or 0
	local wanted = if moving or shy then 0 else math.max(0, math.sin(state.Clock * 0.7 + state.Seed * 9)) * 0.22
	bow += (wanted - bow) * math.min(1, dt * 3)
	memory.Bow = bow
	local ground = Land.HeightAt(at.X, at.Z)
	local place = Vector3.new(at.X, ground + above("Deer", DEER) + hop, at.Z)
	local before = state.At
	local now = facing(place, if moving then step elseif shy then -away else before.LookVector, before)
	-- Turns softly
	local look = flat(before.LookVector):Lerp(flat(now.LookVector), math.min(1, dt * 6))
	local tilt = -bow + (if shy and moving then math.cos(stride) * 0.1 else 0)
	return facing(place, look, now) * CFrame.Angles(tilt, 0, 0)
end

-- Fireflies: a handful together, low over the ferns; they close in on a golem's knees and wander on.
local function buildFireflies(): Model
	return creature("Fireflies", 1)
end

local function moveFireflies(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local turn = state.Clock * 0.4 + state.Seed * 40
	local goal = state.Home + Vector3.new(math.sin(turn * 1.3) * 10, math.sin(turn * 2.1) * 3 - 7, math.cos(turn) * 10)
	if flat(golem - state.Home).Magnitude < 65 then
		goal = golem + Vector3.new(math.cos(turn) * 15, math.sin(turn * 2) * 3 - 6, math.sin(turn) * 15)
	end
	local at: Vector3 = memory.At or goal
	at = at:Lerp(goal, math.min(1, dt * 0.8))
	memory.At = at
	return CFrame.new(at) * CFrame.Angles(math.sin(turn * 3) * 0.3, turn * 1.7, 0)
end

local Kinds: { LifeConfig.Kind } = {
	{
		Name = "Squirrel",
		Meshes = SET,
		Most = 10,
		Apart = 95,
		Where = "Ground",
		Night = false,
		Build = buildSquirrel,
		Move = moveSquirrel,
	},
	{
		Name = "Songbird",
		Meshes = SET,
		Most = 8,
		Apart = 130,
		Where = "Air",
		Night = false,
		Build = buildBird,
		Move = moveBird,
	},
	{
		Name = "Owl",
		Meshes = SET,
		Most = 6,
		Apart = 150,
		Where = "Air",
		Night = true,
		Build = buildOwl,
		Move = moveOwl,
	},
	{
		Name = "SeedLight",
		Meshes = SET,
		Most = 16,
		Apart = 70,
		Where = "Air",
		Night = true,
		Build = buildSeed,
		Move = moveSeed,
	},
	{ Name = "Deer", Meshes = SET, Most = 5, Apart = 150, Where = "Ground", Build = buildDeer, Move = moveDeer },
	{
		Name = "Fireflies",
		Meshes = SET,
		Most = 7,
		Apart = 90,
		Where = "Air",
		Night = true,
		Build = buildFireflies,
		Move = moveFireflies,
	},
}

local Sounds: { LifeConfig.Sound } = {
	{ Key = "LifeLeaves", Volume = 1, Speed = 0.85 },
	{ Key = "LifeWind", Volume = 0.5, Speed = 1.1 },
	{ Key = "LifeKnock", Volume = 1, Speed = 1, Night = false, Every = { 9, 24 } }, -- a woodpecker, far up
	{ Key = "LifeTrill", Volume = 0.9, Speed = 0.9, Night = false, Every = { 6, 15 } },
	{ Key = "LifeChirp", Volume = 0.7, Speed = 1.15, Night = false, Every = { 11, 26 } },
	{ Key = "LifeOwl", Volume = 1, Speed = 1, Night = true, Every = { 12, 28 } },
	{ Key = "LifeCricket", Volume = 0.7, Speed = 0.8, Night = true, Every = { 5, 12 } },
	{ Key = "LifeChime", Volume = 0.5, Speed = 0.7, Night = true, Every = { 18, 40 } }, -- the mushrooms, perhaps
}

local Life: LifeConfig.Region = { Kinds = Kinds, Sounds = Sounds }

return Life
