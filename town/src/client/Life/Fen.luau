--!strict
-- Small life of the Weeping Fen: herons that fish along the shores, rise when the golem comes and circle over it until it is
-- gone, and teal in twos and threes on the still water. It also lets a soft rain fall round the pool of the Weeping One,
-- on each player's own screen; the heavy rain falls from the clouds (WeatherController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage.Shared.Config
local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)
local WeatherConfig = require(Config.WeatherConfig)
local WorldConfig = require(Config.WorldConfig)

local SET = "WorldFenFolk" -- art/world/fenfolk.py
local SURFACE = WorldConfig.WaterLevel
local rgb = Color3.fromRGB

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function ease(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Towards `goal` by at most `step`
local function approach(value: number, goal: number, step: number): number
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

local function heading(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

-- Which of a heron's two shapes is seen follows from its height: LifeController moves the parts, this only shows one.
local herons: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any

local function dress(model: Model)
	local root = model:FindFirstChild("Root")
	local standing, flying = model:FindFirstChild("Standing"), model:FindFirstChild("Flying")
	if
		not (root and root:IsA("BasePart"))
		or not (standing and standing:IsA("BasePart"))
		or not (flying and flying:IsA("BasePart"))
	then
		return
	end
	local at = root.Position
	local isUp = at.Y > math.max(Land.StandAt(at.X, at.Z), SURFACE - 1.6) + 1.2
	standing.Transparency = if isUp then 1 else 0
	flying.Transparency = if isUp then 0 else 1
end

-- ---------------------------------------------------------------- soft rain

local POOL = Vector3.new(-930, 0, 200)
local FULL, AWAY = 260, 420 -- studs from the pool to which it rains, and at which it has stopped
local CEILING = 300 -- no rain for a camera above this
local RATE = 150 -- drops a second
local OVER, WIDE = 34, 110 -- studs over the camera, and how wide it falls around it
local SPEED = 62

local drizzle: ParticleEmitter? = nil

local function buildDrizzle(): ParticleEmitter
	local part = Instance.new("Part")
	part.Name = "FenDrizzle"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(WIDE, 1, WIDE)
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Speed = NumberRange.new(SPEED * 0.85, SPEED)
	drops.Lifetime = NumberRange.new(1, 1.3)
	drops.Acceleration = Vector3.new(3, 0, 2)
	drops.Size = NumberSequence.new(0.5)
	drops.Squash = NumberSequence.new(-2.4)
	drops.Color = ColorSequence.new(rgb(206, 220, 222))
	drops.LightInfluence = 1
	drops.LightEmission = 0
	drops.Transparency = NumberSequence.new(0.55)
	drops.Rate = 0
	drops.Parent = part
	part.Parent = workspace
	return drops
end

local function rainStep()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local share = 1 - math.clamp((flat(eye - POOL).Magnitude - FULL) / (AWAY - FULL), 0, 1)
	if eye.Y < SURFACE or eye.Y > CEILING then
		share = 0
	end
	local drops = drizzle
	if drops == nil then
		if share == 0 then
			return
		end
		drops = buildDrizzle()
		drizzle = drops
	end
	local made = drops :: ParticleEmitter
	made.Rate = RATE * share * (if UserInputService.TouchEnabled then WeatherConfig.TouchShare else 1)
	if share > 0 then
		-- Rather before the camera than behind it
		local ahead = flat(camera.CFrame.LookVector) * WIDE * 0.35;
		(made.Parent :: Part).CFrame = CFrame.new(eye + ahead + Vector3.new(0, OVER, 0))
	end
end

if RunService.IsClient and RunService:IsClient() and RunService.Heartbeat then
	RunService.Heartbeat:Connect(function()
		for model in herons do
			if model.Parent then
				dress(model)
			end
		end
		rainStep()
	end)
end

-- ---------------------------------------------------------------- creatures

-- One model as the whole creature: its part rests as if its foot were at 0
local function creature(name: string, scale: number): Model
	local model = Instance.new("Model")
	model.Name = name
	model.PrimaryPart = Models.Place(model, SET, name, CFrame.identity, scale, { Name = "Body" })
	return model
end

local SHORE = 90 -- how far from its home a heron looks for the water's edge
local HERON = 1.15

-- A spot in the shallows near `home`, where a heron can stand and fish; its home if there is no water
local function shallows(home: Vector3, seed: number): Vector3
	for turn = 0, 15 do
		local angle = seed * 6.28 + turn * 0.3927
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		for out = 4, SHORE, 4 do
			local at = home + way * out
			local ground = Land.StandAt(at.X, at.Z)
			if ground < SURFACE - 0.2 and ground > SURFACE - 1.5 then
				return Vector3.new(at.X, ground, at.Z)
			end
		end
	end
	return Vector3.new(home.X, Land.StandAt(home.X, home.Z), home.Z)
end

local Heron: LifeConfig.Kind = {
	Name = "Heron",
	Meshes = SET,
	Most = 6,
	Apart = 74,
	Where = "Ground",
	Build = function(): Model
		-- Standing and flying in one: whichever it is not is unseen
		local model = Instance.new("Model")
		model.Name = "Heron"
		local root = Instance.new("Part")
		root.Name = "Root"
		root.Size = Vector3.one
		root.Transparency = 1
		root.CFrame = CFrame.identity
		root.Parent = model
		model.PrimaryPart = root
		Models.Place(model, SET, "Heron", CFrame.identity, HERON, { Name = "Standing" })
		Models.Place(model, SET, "HeronFlying", CFrame.new(0, 3, 0), HERON, { Name = "Flying", Transparency = 1 })
		herons[model] = true
		return model
	end,
	Move = function(state, dt, golem): CFrame
		local memory = state.Memory
		local spot: Vector3 = memory.Spot or shallows(state.Home, state.Seed)
		memory.Spot = spot
		local away = flat(golem - spot).Magnitude
		local air: number = memory.Air or 0
		local startled = away < 62 or (air > 0 and away < 120)
		air = approach(air, if startled then 1 else 0, dt / 3.4)
		memory.Air = air
		if air <= 0 then
			memory.Turn = nil
			-- Still for long, then a slow step of the neck to the water, and up again
			local calm = state.Clock * 0.35 + state.Seed * 9
			local stoop = math.max(0, math.sin(calm)) ^ 8 * 0.42
			local look = state.Seed * 6.28 + math.floor(calm / 6.28) * 0.7
			return CFrame.new(spot) * CFrame.Angles(0, look, 0) * CFrame.Angles(-stoop, 0, 0)
		end
		-- Up and round, wide and slow, and back to the same spot
		local turn: number = (memory.Turn or 0) + dt * 0.42
		memory.Turn = turn
		local out = (34 + state.Seed * 16) * ease(air)
		local angle = state.Seed * 6.28 + turn
		local beat = math.sin(state.Clock * 4.2 + state.Seed * 5)
		local at = spot
			+ Vector3.new(math.cos(angle) * out, (30 + state.Seed * 16) * ease(air) + beat * 0.5, math.sin(angle) * out)
		local way = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		return CFrame.new(at) * CFrame.Angles(0, heading(way), 0) * CFrame.Angles(0, 0, beat * 0.16 - 0.18 * air)
	end,
}

local TEAL = 1.15
local Teal: LifeConfig.Kind = {
	Name = "Teal",
	Meshes = SET,
	Most = 8,
	Apart = 24,
	Where = "Water",
	Build = function(): Model
		return creature("Teal", TEAL)
	end,
	Move = function(state, dt, golem): CFrame
		local memory = state.Memory
		local offset: Vector3 = memory.Offset or Vector3.zero
		local look: number = memory.Look or state.Seed * 6.28
		local spot = state.Home + offset
		local from = flat(spot - golem)
		local slow = state.Clock * 0.14 + state.Seed * 20
		local goal = Vector3.new(math.cos(slow), 0, math.sin(slow * 0.7)) * 9
		local pace = 1.6
		if from.Magnitude < 54 and from.Magnitude > 0.1 then
			goal, pace = offset + from.Unit * 20, 13
		end
		local step = goal - offset
		if step.Magnitude > 0.2 then
			local wanted = offset + step.Unit * math.min(step.Magnitude, pace * dt)
			local to = state.Home + wanted
			-- It stays where it can swim
			if wanted.Magnitude < 60 and Land.StandAt(to.X, to.Z) < SURFACE - 0.8 then
				offset = wanted
				local turn = (heading(step) - look + math.pi) % (2 * math.pi) - math.pi
				look += turn * math.min(1, dt * 3)
			end
		end
		memory.Offset, memory.Look = offset, look
		local at = state.Home + offset
		local dip = math.max(0, math.sin(state.Clock * 0.5 + state.Seed * 12)) ^ 14 * 0.7
		local bob = math.sin(state.Clock * 1.8 + state.Seed * 20) * 0.06
		return CFrame.new(at.X, SURFACE + bob, at.Z) * CFrame.Angles(0, look, 0) * CFrame.Angles(-dip, 0, 0)
	end,
}

local Region: LifeConfig.Region = {
	Kinds = { Heron, Teal },
	Sounds = {
		{ Key = "LifeDrip", Volume = 1, Speed = 1 },
		{ Key = "LifeReeds", Volume = 0.8, Speed = 1 },
		{ Key = "LifeCroak", Volume = 0.7, Speed = 0.8, Every = { 9, 22 } }, -- herons call hoarsely
		{ Key = "LifePlop", Volume = 0.7, Speed = 1, Every = { 9, 20 } },
		{ Key = "LifeSplash", Volume = 0.6, Speed = 0.9, Every = { 24, 45 } },
		{ Key = "LifeCricket", Volume = 0.7, Speed = 0.9, Night = true, Every = { 4, 10 } },
	},
}

return Region
