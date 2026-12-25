--!strict
-- Small life of Elderwood: squirrels that carry things away from the golem, songbirds that settle on its head,
-- owls that turn to watch it at night, and seed lights that drift after it in the dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)

local rgb = Color3.fromRGB

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = shape or Enum.PartType.Ball
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Parent = model
	return part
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
local function buildSquirrel(): Model
	local model = Instance.new("Model")
	model.Name = "Squirrel"
	local fur = rgb(214, 112, 62)
	local body = piece(model, "Body", Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, 1.2, 0), fur)
	piece(model, "Head", Vector3.new(1.7, 1.7, 1.7), CFrame.new(0, 2.5, -1), fur)
	piece(
		model,
		"Tail",
		Vector3.new(1.8, 3.4, 1.8),
		CFrame.new(0, 2.6, 1.5) * CFrame.Angles(0.35, 0, 0),
		rgb(238, 150, 84)
	)
	piece(model, "Belly", Vector3.new(1.5, 1.6, 1), CFrame.new(0, 1.2, -0.9), rgb(250, 232, 204))
	piece(model, "Carried", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 1.9, -1.9), rgb(176, 124, 66))
	model.PrimaryPart = body
	return model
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
	local at = home + Vector3.new(math.cos(angle) * out, 1.2 + hop, math.sin(angle) * out)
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
	local model = Instance.new("Model")
	model.Name = "Songbird"
	local body = piece(model, "Body", Vector3.new(1.8, 1.6, 2.2), CFrame.new(), rgb(96, 164, 226))
	piece(model, "Breast", Vector3.new(1.4, 1.2, 1.3), CFrame.new(0, -0.25, -0.5), rgb(255, 214, 96))
	piece(
		model,
		"WingLeft",
		Vector3.new(2.2, 0.3, 1.3),
		CFrame.new(-1.6, 0.2, 0),
		rgb(72, 132, 204),
		Enum.PartType.Block
	)
	piece(
		model,
		"WingRight",
		Vector3.new(2.2, 0.3, 1.3),
		CFrame.new(1.6, 0.2, 0),
		rgb(72, 132, 204),
		Enum.PartType.Block
	)
	piece(model, "Beak", Vector3.new(0.5, 0.5, 0.8), CFrame.new(0, 0.1, -1.3), rgb(255, 150, 60), Enum.PartType.Block)
	model.PrimaryPart = body
	return model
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
	local model = Instance.new("Model")
	model.Name = "Owl"
	local feathers = rgb(176, 138, 104)
	local body = piece(model, "Body", Vector3.new(3.6, 4.4, 3.4), CFrame.new(), feathers)
	piece(model, "Face", Vector3.new(2.8, 2.4, 1.2), CFrame.new(0, 0.9, -1.3), rgb(248, 232, 204))
	local glow = rgb(255, 222, 110)
	local left = piece(model, "EyeLeft", Vector3.new(0.9, 0.9, 0.9), CFrame.new(-0.65, 1.1, -1.8), glow)
	local right = piece(model, "EyeRight", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0.65, 1.1, -1.8), glow)
	left.Material = Enum.Material.Neon
	right.Material = Enum.Material.Neon
	piece(
		model,
		"Tuft",
		Vector3.new(3, 0.9, 1),
		CFrame.new(0, 2.3, -0.3),
		Color3.fromRGB(132, 98, 76),
		Enum.PartType.Block
	)
	model.PrimaryPart = body
	return model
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
	local model = Instance.new("Model")
	model.Name = "SeedLight"
	local core = piece(model, "Core", Vector3.new(1.3, 1.3, 1.3), CFrame.new(), rgb(180, 255, 190))
	core.Material = Enum.Material.Neon
	for index = 1, 2 do
		local fluff = piece(
			model,
			"Fluff",
			Vector3.new(2.2, 0.2, 0.7),
			CFrame.new(0, 1, 0) * CFrame.Angles(0, index * math.pi / 2, 0.5),
			rgb(240, 255, 236),
			Enum.PartType.Block
		)
		fluff.Transparency = 0.35
	end
	model.PrimaryPart = core
	return model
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

local Kinds: { LifeConfig.Kind } = {
	{
		Name = "Squirrel",
		Most = 10,
		Apart = 95,
		Where = "Ground",
		Night = false,
		Build = buildSquirrel,
		Move = moveSquirrel,
	},
	{ Name = "Songbird", Most = 8, Apart = 130, Where = "Air", Night = false, Build = buildBird, Move = moveBird },
	{ Name = "Owl", Most = 6, Apart = 150, Where = "Air", Night = true, Build = buildOwl, Move = moveOwl },
	{ Name = "SeedLight", Most = 16, Apart = 70, Where = "Air", Night = true, Build = buildSeed, Move = moveSeed },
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
