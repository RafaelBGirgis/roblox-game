--!strict
-- Small life of the Weeping Fen: herons that take off when the golem comes, frogs that plop under, marsh chicks that
-- waddle after it in a row, dragonflies that come to look at its head, and glowflies that make room for it at night.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local BALL, BLOCK = Enum.PartType.Ball, Enum.PartType.Block
local SURFACE = WorldConfig.WaterLevel

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: Enum.PartType,
	material: Enum.Material?,
	transparency: number?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = shape
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Transparency = transparency or 0
	part.Parent = model
	return part
end

local function creature(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- 0..1, always the same for the same two numbers
local function chance(seed: number, turn: number): number
	return (math.sin(seed * 127.1 + turn * 311.7) * 43758.5453) % 1
end

local function ease(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Towards `goal` by at most `step`
local function approach(value: number, goal: number, step: number): number
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

-- Looking along `way` from `at`; keeps the old heading when there is no way to speak of
local function facing(at: Vector3, way: Vector3, before: CFrame): CFrame
	local level = flat(way)
	if level.Magnitude < 0.01 then
		return before.Rotation + at
	end
	return CFrame.lookAt(at, at + level)
end

-- Land or water, whichever is on top
local function floorAt(x: number, z: number): (number, boolean)
	local ground = Land.HeightAt(x, z)
	return math.max(ground, SURFACE), ground < SURFACE
end

-- Heron: stands on one spot and nods; takes off when the golem comes near, circles overhead, lands when it has gone.
local HERON, HERON_DARK, BEAK = rgb(214, 226, 238), rgb(120, 146, 176), rgb(255, 176, 66)

local function buildHeron(): Model
	local model = creature("Heron")
	model.PrimaryPart =
		piece(model, "Body", Vector3.new(2.2, 2.2, 4.4), CFrame.new(), HERON, BLOCK, Enum.Material.SmoothPlastic)
	piece(model, "Neck", Vector3.new(0.7, 3.6, 0.7), CFrame.new(0, 2, -2.3) * CFrame.Angles(-0.35, 0, 0), HERON, BLOCK)
	piece(model, "Head", Vector3.one * 1.5, CFrame.new(0, 3.9, -3), HERON_DARK, BALL)
	piece(model, "Beak", Vector3.new(0.45, 0.45, 2.6), CFrame.new(0, 3.8, -4.7), BEAK, BLOCK)
	piece(model, "Wings", Vector3.new(10.5, 0.35, 2.8), CFrame.new(0, 0.9, 0.2), HERON_DARK, BLOCK)
	piece(model, "Legs", Vector3.new(0.9, 4, 0.3), CFrame.new(0, -3, 0.3), BEAK, BLOCK)
	return model
end

local function moveHeron(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local air: number = memory.Air or 0
	local away = flat(golem - state.Home).Magnitude
	local startled = away < 85 or (air > 0 and away < 150)
	air = approach(air, if startled then 1 else 0, dt / 2.8)
	memory.Air = air
	local phase: number = (memory.Phase or state.Seed * 6.28) + dt * 0.55 * (if air > 0 then 1 else 0)
	memory.Phase = phase
	if air <= 0 then
		-- On the ground: now and then it nods at the water
		local nod = math.max(0, math.sin(state.Clock * 0.7 + state.Seed * 9)) ^ 6 * 0.5
		return CFrame.new(state.Home + Vector3.new(0, 5, 0))
			* CFrame.Angles(0, state.Seed * 6.28, 0)
			* CFrame.Angles(-nod, 0, 0)
	end
	local out = 58 * ease(air)
	local at = state.Home
		+ Vector3.new(math.cos(phase) * out, 5 + 36 * ease(air) + math.sin(state.Clock * 3.2), math.sin(phase) * out)
	local way = Vector3.new(-math.sin(phase), 0, math.cos(phase))
	return CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, math.sin(state.Clock * 6.5) * 0.4 * air - 0.25 * air)
end

-- Frog: sits on the water and blinks. Jumps away from the golem, goes under, and comes up when it is quiet again.
local FROG, FROG_LIGHT, EYE = rgb(112, 196, 84), rgb(196, 232, 128), rgb(255, 226, 96)

local function buildFrog(): Model
	local model = creature("Frog")
	model.PrimaryPart = piece(model, "Body", Vector3.one * 2.4, CFrame.new(), FROG, BALL)
	piece(model, "Belly", Vector3.one * 1.9, CFrame.new(0, -0.3, -0.5), FROG_LIGHT, BALL)
	for _, side in { -1, 1 } do
		piece(model, "Eye", Vector3.one * 0.85, CFrame.new(side * 0.65, 1, -0.7), EYE, BALL)
		piece(
			model,
			"Leg",
			Vector3.new(0.7, 0.6, 2),
			CFrame.new(side * 1.2, -0.6, 0.5) * CFrame.Angles(0, side * 0.5, 0),
			FROG,
			BLOCK
		)
	end
	return model
end

local function moveFrog(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local spot: Vector3 = memory.Spot or state.Home
	local mode: string = memory.Mode or "Sit"
	local timer: number = (memory.Timer or 0) + dt
	local away = flat(spot - golem)
	local result: CFrame
	if mode == "Sit" then
		local bob = math.sin(state.Clock * 1.6 + state.Seed * 20) * 0.12
		result = facing(spot + Vector3.new(0, 0.7 + bob, 0), -away, state.At)
		if away.Magnitude < 48 then
			-- Away from the golem, but never far from home
			local way = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local to = spot + way * 14
			if flat(to - state.Home).Magnitude > 34 then
				to = state.Home
					+ Vector3.new(math.cos(state.Seed * 40 + timer), 0, math.sin(state.Seed * 40 + timer)) * 8
			end
			memory.From, memory.To = spot, Vector3.new(to.X, state.Home.Y, to.Z)
			mode, timer = "Jump", 0
		end
	elseif mode == "Jump" then
		local from: Vector3, to: Vector3 = memory.From, memory.To
		local share = math.min(1, timer / 0.6)
		local at = from:Lerp(to, share) + Vector3.new(0, 0.7 + math.sin(share * math.pi) * 5, 0)
		result = facing(at, to - from, state.At) * CFrame.Angles(0.8 - share * 1.6, 0, 0)
		if share >= 1 then
			memory.Spot = to
			mode, timer = "Under", 0
		end
	else
		-- Only its eyes would show; it waits until the golem is gone
		local sunk = math.min(1, timer / 0.4)
		result = state.At.Rotation + spot + Vector3.new(0, 0.7 - sunk * 3.4, 0)
		if away.Magnitude < 70 then
			timer = math.min(timer, 0.5)
		elseif timer > 3 + state.Seed * 3 then
			mode, timer = "Sit", 0
		end
	end
	memory.Mode, memory.Timer = mode, timer
	return result
end

-- Marsh chick: a round yellow bird. It thinks the golem is its mother and waddles (or paddles) after it for a while.
local CHICK, CHICK_WING = rgb(255, 220, 110), rgb(240, 180, 84)

local function buildChick(): Model
	local model = creature("MarshChick")
	model.PrimaryPart = piece(model, "Body", Vector3.one * 2.6, CFrame.new(), CHICK, BALL)
	piece(model, "Head", Vector3.one * 1.7, CFrame.new(0, 1.5, -0.9), CHICK, BALL)
	piece(model, "Beak", Vector3.new(0.6, 0.4, 0.9), CFrame.new(0, 1.4, -1.9), BEAK, BLOCK)
	piece(
		model,
		"Tail",
		Vector3.new(1.1, 0.5, 1.2),
		CFrame.new(0, 0.5, 1.4) * CFrame.Angles(0.6, 0, 0),
		CHICK_WING,
		BLOCK
	)
	piece(model, "Eyes", Vector3.new(1.5, 0.3, 0.3), CFrame.new(0, 1.8, -1.45), rgb(62, 58, 70), BLOCK)
	return model
end

local function moveChick(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local spot: Vector3 = memory.Spot or state.Home
	local toGolem = flat(golem - spot)
	local fromHome = flat(golem - state.Home).Magnitude
	-- Each keeps its own distance, so several of them make a row
	local keep = 16 + state.Seed * 22
	local goal = spot
	if fromHome < 95 and toGolem.Magnitude > 0.1 then
		goal = spot + toGolem.Unit * (toGolem.Magnitude - keep)
	elseif fromHome >= 95 then
		goal = state.Home
	end
	local step = flat(goal - spot)
	local moving = step.Magnitude > 1.5
	if moving then
		spot += step.Unit * math.min(step.Magnitude, dt * (if fromHome < 95 then 20 else 9))
	end
	local height, swims = floorAt(spot.X, spot.Z)
	spot = Vector3.new(spot.X, height, spot.Z)
	memory.Spot = spot
	local waddle = if moving and not swims then math.sin(state.Clock * 14) * 0.22 else 0
	local hop = if moving and not swims then math.abs(math.sin(state.Clock * 14)) * 0.5 else 0
	local at = spot + Vector3.new(0, (if swims then 0.5 else 1.3) + hop, 0)
	return facing(at, if moving then step else toGolem, state.At) * CFrame.Angles(0, 0, waddle)
end

-- Dragonfly: darts from point to point over the reeds. A golem's head is the most interesting thing it has seen.
local FLY_BODY = { rgb(74, 196, 226), rgb(255, 120, 96), rgb(150, 220, 96) }
local WING = rgb(236, 250, 255)
local built = 0 -- the next one gets the next colour

local function buildDragonfly(): Model
	local model = creature("Dragonfly")
	built += 1
	local color = FLY_BODY[1 + built % 3]
	model.PrimaryPart = piece(model, "Body", Vector3.new(0.6, 0.6, 4.2), CFrame.new(), color, BLOCK, Enum.Material.Neon)
	piece(model, "Head", Vector3.one * 1.2, CFrame.new(0, 0.1, -2.3), color, BALL)
	for _, side in { -1, 1 } do
		piece(
			model,
			"Wing",
			Vector3.new(5.4, 0.12, 1.3),
			CFrame.new(0, 0.4, -0.6 + side * 0.7) * CFrame.Angles(0, side * 0.3, 0),
			WING,
			BLOCK,
			Enum.Material.SmoothPlastic,
			0.35
		)
	end
	return model
end

local function dartPoint(seed: number, turn: number, reach: number): Vector3
	local angle, out = chance(seed, turn) * 6.28, 4 + chance(seed + 3, turn) * reach
	return Vector3.new(math.cos(angle) * out, (chance(seed + 7, turn) - 0.5) * 6, math.sin(angle) * out)
end

local function moveDragonfly(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	-- Curious: the middle of its darting moves to the golem's head while that is near
	local head = golem + Vector3.new(0, 16, 0)
	local near = flat(golem - state.Home).Magnitude < 90
	local wanted = if near then head else state.Home
	local middle: Vector3 = memory.Middle or state.Home
	local gap = wanted - middle
	if gap.Magnitude > 0.1 then
		middle += gap.Unit * math.min(gap.Magnitude, dt * 34)
	end
	memory.Middle = middle
	local beat = state.Clock / 1.1 + state.Seed * 10
	local turn = math.floor(beat)
	local reach = if near then 16 else 12
	local from, to = dartPoint(state.Seed, turn, reach), dartPoint(state.Seed, turn + 1, reach)
	-- Half of each beat it hangs still, then it is somewhere else
	local share = ease((beat - turn - 0.5) * 2.6)
	local at = middle + from:Lerp(to, share) + Vector3.new(0, math.sin(state.Clock * 9) * 0.25, 0)
	return facing(at, to - from, state.At)
end

-- Glowfly: a slow light over the fen at night. They drift apart to let the golem through, and close behind it.
local GLOW = rgb(190, 255, 170)

local function buildGlowfly(): Model
	local model = creature("Glowfly")
	model.PrimaryPart = piece(model, "Light", Vector3.one * 1.1, CFrame.new(), GLOW, BALL, Enum.Material.Neon)
	piece(model, "Halo", Vector3.one * 3, CFrame.new(), GLOW, BALL, Enum.Material.Neon, 0.8)
	return model
end

local function moveGlowfly(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	local memory = state.Memory
	local t = state.Clock * 0.35 + state.Seed * 30
	local drift = Vector3.new(math.sin(t) * 9, math.sin(t * 1.7) * 3 - 8, math.cos(t * 0.8) * 9)
	local rest = state.Home + drift
	local away = flat(rest - golem)
	local push: number = memory.Push or 0
	push = approach(push, math.clamp((55 - away.Magnitude) / 55, 0, 1), dt * 1.5)
	memory.Push = push
	local way = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	return CFrame.new(rest + way * push * 26 + Vector3.new(0, push * 7, 0))
end

local Fen: LifeConfig.Region = {
	Kinds = {
		{ Name = "Heron", Most = 4, Apart = 170, Where = "Ground", Build = buildHeron, Move = moveHeron },
		{ Name = "Frog", Most = 10, Apart = 60, Where = "Water", Build = buildFrog, Move = moveFrog },
		{ Name = "MarshChick", Most = 6, Apart = 90, Where = "Ground", Build = buildChick, Move = moveChick },
		{
			Name = "Dragonfly",
			Most = 9,
			Apart = 80,
			Where = "Air",
			Night = false,
			Build = buildDragonfly,
			Move = moveDragonfly,
		},
		{
			Name = "Glowfly",
			Most = 12,
			Apart = 55,
			Where = "Air",
			Night = true,
			Build = buildGlowfly,
			Move = moveGlowfly,
		},
	},
	Sounds = {
		{ Key = "LifeDrip", Volume = 1, Speed = 1 },
		{ Key = "LifeReeds", Volume = 0.8, Speed = 1 },
		{ Key = "LifeCroak", Volume = 1, Speed = 1, Every = { 4, 11 } },
		{ Key = "LifePlop", Volume = 0.9, Speed = 1, Every = { 9, 20 } },
		{ Key = "LifeTrill", Volume = 0.8, Speed = 1.1, Night = false, Every = { 10, 22 } },
		{ Key = "LifeSplash", Volume = 0.7, Speed = 1, Night = false, Every = { 24, 45 } },
		{ Key = "LifeCricket", Volume = 0.9, Speed = 1, Night = true, Every = { 3, 8 } },
		{ Key = "LifeCroak", Volume = 0.8, Speed = 0.8, Night = true, Every = { 6, 14 } },
	},
}

return Fen
