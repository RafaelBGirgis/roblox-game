--!strict
-- Small life of the Weeping Fen: herons that take off when the golem comes, frogs that plop under, marsh chicks that
-- waddle after it in a row, dragonflies that come to look at its head, and glowflies that make room for it at night.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local SET = "WorldFenFolk" -- art/world/fenfolk.py
local SURFACE = WorldConfig.WaterLevel

local function creature(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

-- Puts models of the set together at one foot. The middle of the first is where the creature is.
local function made(model: Model, scale: number, first: string, tint: Color3?): (name: string) -> BasePart
	local foot = CFrame.new(-Models.Data(SET, first).At * scale)
	model.PrimaryPart = Models.Place(model, SET, first, foot, scale, { Tint = tint, Name = "Body" })
	return function(name: string): BasePart
		return Models.Place(model, SET, name, foot, scale)
	end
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
local function buildHeron(): Model
	local model = creature("Heron")
	made(model, 1, "Heron")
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
local FROGS = { rgb(128, 214, 92), rgb(92, 204, 150), rgb(190, 222, 88) }
local FROG_HIGH = 1.1 -- of its middle over the water
local built = 0 -- the next one gets the next colour

local function buildFrog(): Model
	local model = creature("Frog")
	built += 1
	made(model, 0.3, "FrogSkin", FROGS[1 + built % #FROGS])("FrogFace")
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
		result = facing(spot + Vector3.new(0, FROG_HIGH + bob, 0), -away, state.At)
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
		local at = from:Lerp(to, share) + Vector3.new(0, FROG_HIGH + math.sin(share * math.pi) * 5, 0)
		result = facing(at, to - from, state.At) * CFrame.Angles(0.8 - share * 1.6, 0, 0)
		if share >= 1 then
			memory.Spot = to
			mode, timer = "Under", 0
		end
	else
		-- Only its eyes would show; it waits until the golem is gone
		local sunk = math.min(1, timer / 0.4)
		result = state.At.Rotation + spot + Vector3.new(0, FROG_HIGH - sunk * 3.4, 0)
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
local function buildChick(): Model
	local model = creature("MarshChick")
	made(model, 0.9, "Chick")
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
	local at = spot + Vector3.new(0, (if swims then 1.2 else 1.85) + hop, 0)
	return facing(at, if moving then step else toGolem, state.At) * CFrame.Angles(0, 0, waddle)
end

-- Dragonfly: darts from point to point over the reeds. A golem's head is the most interesting thing it has seen.
local FLY_BODY = { rgb(74, 196, 226), rgb(255, 120, 96), rgb(150, 220, 96) }
local function buildDragonfly(): Model
	local model = creature("Dragonfly")
	built += 1
	made(model, 1, "Dragonfly", FLY_BODY[1 + built % 3])("DragonflyWings").Transparency = 0.2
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
	local function light(wide: number, clear: number): Part
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * wide
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material = Enum.Material.Neon
		part.Color = GLOW
		part.Transparency = clear
		part.Parent = model
		return part
	end
	model.PrimaryPart = light(1.1, 0)
	light(3, 0.8)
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
		{ Name = "Heron", Meshes = SET, Most = 4, Apart = 170, Where = "Ground", Build = buildHeron, Move = moveHeron },
		{ Name = "Frog", Meshes = SET, Most = 10, Apart = 60, Where = "Water", Build = buildFrog, Move = moveFrog },
		{
			Name = "MarshChick",
			Meshes = SET,
			Most = 6,
			Apart = 90,
			Where = "Ground",
			Build = buildChick,
			Move = moveChick,
		},
		{
			Name = "Dragonfly",
			Meshes = SET,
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
