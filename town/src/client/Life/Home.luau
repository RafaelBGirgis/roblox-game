--!strict
-- Small life of the Waking Meadow: butterflies that come to look at a golem, rabbits that run from it and duck into
-- the grass, larks that climb and sing above it, and glowflies at night. Calm, bright, nothing that startles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)

local rgb = Color3.fromRGB
local WINGS = { rgb(255, 150, 170), rgb(255, 220, 96), rgb(150, 200, 255), rgb(196, 150, 250), rgb(255, 255, 250) }
local FUR = { rgb(236, 226, 206), rgb(190, 156, 124), rgb(250, 250, 246) }
local built = 0

local function piece(model: Model, offset: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Parent = model
	return part
end

local function creature(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	built += 1
	return model
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Looks from `at` along `way`; a way without length keeps the old heading.
local function facing(state: LifeConfig.State, at: Vector3, way: Vector3): CFrame
	local level = flat(way)
	if level.Magnitude < 0.01 then
		level = flat(state.At.LookVector)
	end
	if level.Magnitude < 0.01 then
		level = Vector3.zAxis
	end
	return CFrame.lookAt(at, at + level.Unit)
end

-- Goes toward `goal` at no more than `speed`; remembers where it is.
local function glide(state: LifeConfig.State, goal: Vector3, speed: number, dt: number): (Vector3, Vector3)
	local at: Vector3 = state.Memory.At or state.Home
	local step = goal - at
	local far = step.Magnitude
	if far > 0.001 then
		at += step.Unit * math.min(far, speed * dt)
	end
	state.Memory.At = at
	return at, step
end

local Butterfly: LifeConfig.Kind = {
	Name = "Butterfly",
	Most = 12,
	Apart = 64,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = creature("Butterfly")
		local color = WINGS[1 + built % #WINGS]
		model.PrimaryPart = piece(model, CFrame.new(), Vector3.new(0.5, 0.5, 2.6), rgb(84, 66, 70))
		for _, side in { -1, 1 } do
			local wing = CFrame.Angles(0, 0, side * 0.6) * CFrame.new(side * 1.7, 0, 0)
			piece(model, wing * CFrame.new(0, 0, -0.5), Vector3.new(3, 0.15, 2.2), color)
			piece(
				model,
				wing * CFrame.new(-side * 0.3, 0, 1),
				Vector3.new(2, 0.15, 1.4),
				color:Lerp(Color3.new(1, 1, 1), 0.35)
			)
		end
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local t = state.Clock * (0.5 + state.Seed * 0.3) + state.Seed * 40
		-- A lazy figure of eight low over the flowers
		local low = state.Home - Vector3.new(0, 9, 0)
		local goal = low + Vector3.new(math.sin(t) * 14, math.sin(t * 2.3) * 2.5, math.sin(t * 2) * 8)
		local near = flat(golem - state.Home).Magnitude
		if near < 85 then
			-- Curious: circles the golem's head for a while
			goal = golem
				+ Vector3.new(math.cos(t * 1.6) * 10, 9 + math.sin(t * 3) * 3 + state.Seed * 8, math.sin(t * 1.6) * 10)
		end
		local at, step = glide(state, goal, 16, dt)
		local flap = math.sin(state.Clock * 17 + state.Seed * 9) * 0.45
		return facing(state, at + Vector3.new(0, math.abs(flap) * 0.8, 0), step) * CFrame.Angles(0.25, 0, flap)
	end,
}

local Rabbit: LifeConfig.Kind = {
	Name = "Rabbit",
	Most = 10,
	Apart = 84,
	Where = "Ground",
	Build = function(): Model
		local model = creature("Rabbit")
		local fur = FUR[1 + built % #FUR]
		model.PrimaryPart = piece(model, CFrame.new(), Vector3.one * 3.2, fur, Enum.PartType.Ball)
		piece(model, CFrame.new(0, 1.5, -1.5), Vector3.one * 2.2, fur, Enum.PartType.Ball)
		for _, side in { -1, 1 } do
			piece(
				model,
				CFrame.new(side * 0.55, 3.4, -1.3) * CFrame.Angles(0.25, 0, side * 0.12),
				Vector3.new(0.6, 2.6, 0.4),
				fur
			)
		end
		piece(model, CFrame.new(0, 0.3, 1.7), Vector3.one * 1.1, rgb(255, 255, 255), Enum.PartType.Ball)
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local at: Vector3 = memory.At or state.Home
		local from = flat(at - golem)
		local goal, speed = state.Home, 9
		if flat(golem - state.Home).Magnitude < 75 then
			-- Away from the golem, but never far from the burrow
			local away = if from.Magnitude > 0.1 then from.Unit else Vector3.xAxis
			goal, speed = state.Home + away * 38, 46
		else
			local hour = math.floor(state.Clock / 7 + state.Seed * 10)
			local turn = hour * 2.4 + state.Seed * 6
			goal = state.Home + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 12
		end
		local spot, step = glide(state, Vector3.new(goal.X, 0, goal.Z), speed, dt)
		local moving = flat(step).Magnitude > 0.5
		-- Close to a golem it ducks down until only the ears show
		local duck = if flat(spot - golem).Magnitude < 34 then 1 else 0
		memory.Duck = (memory.Duck or 0) + (duck - (memory.Duck or 0)) * math.min(1, dt * 6)
		local hop = if moving then math.abs(math.sin(state.Clock * (if speed > 20 then 12 else 6))) * 1.8 else 0
		local nibble = if moving then 0 else math.sin(state.Clock * 5 + state.Seed * 7) * 0.08
		local ground = Land.HeightAt(spot.X, spot.Z)
		local y = ground + 1.5 + hop * (1 - memory.Duck) - memory.Duck * 3.3
		return facing(state, Vector3.new(spot.X, y, spot.Z), step) * CFrame.Angles(nibble - hop * 0.12, 0, 0)
	end,
}

local Lark: LifeConfig.Kind = {
	Name = "Lark",
	Most = 5,
	Apart = 170,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = creature("Lark")
		local brown = rgb(176, 134, 92)
		model.PrimaryPart = piece(model, CFrame.new(), Vector3.one * 1.8, brown, Enum.PartType.Ball)
		piece(model, CFrame.new(0, 0.1, 0.2), Vector3.new(6, 0.2, 1.5), rgb(206, 170, 124))
		piece(model, CFrame.new(0, 0, 1.5), Vector3.new(0.9, 0.2, 1.8), brown)
		piece(model, CFrame.new(0, -0.2, -0.2), Vector3.one * 1.3, rgb(250, 240, 220), Enum.PartType.Ball)
		piece(model, CFrame.new(0, 0.1, -1.1), Vector3.new(0.3, 0.3, 0.7), rgb(255, 196, 72))
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		-- Climbs in a spiral while a golem is below, and sinks back when it has gone
		local wanted = if flat(golem - state.Home).Magnitude < 110 then 34 else 0
		local up: number = memory.Up or 0
		up += math.clamp(wanted - up, -6 * dt, 9 * dt)
		memory.Up = up
		local t = state.Clock * 0.8 + state.Seed * 30
		local wide = 20 - up * 0.3
		local at = state.Home + Vector3.new(math.cos(t) * wide, up + math.sin(t * 3) * 1.2, math.sin(t) * wide)
		local way = Vector3.new(-math.sin(t), 0, math.cos(t))
		local flap = math.sin(state.Clock * 14) * 0.3
		return CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, -0.35 + flap)
	end,
}

local Glowfly: LifeConfig.Kind = {
	Name = "Glowfly",
	Most = 12,
	Apart = 58,
	Where = "Air",
	Night = true,
	Build = function(): Model
		local model = creature("Glowfly")
		local core = piece(model, CFrame.new(), Vector3.one * 0.9, rgb(255, 236, 150), Enum.PartType.Ball)
		core.Material = Enum.Material.Neon
		model.PrimaryPart = core
		local halo = piece(model, CFrame.new(), Vector3.one * 2.6, rgb(255, 244, 190), Enum.PartType.Ball)
		halo.Material = Enum.Material.Neon
		halo.Transparency = 0.8
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local t = state.Clock * 0.35 + state.Seed * 50
		local low = state.Home - Vector3.new(0, 8, 0)
		local goal = low + Vector3.new(math.sin(t * 1.3) * 9, math.sin(t * 2.1) * 3, math.cos(t) * 9)
		if flat(golem - state.Home).Magnitude < 70 then
			-- Gathers around the golem like a slow crown of lights
			local turn = t * 0.9 + state.Seed * math.pi * 2
			goal = golem
				+ Vector3.new(math.cos(turn) * 13, 6 + state.Seed * 14 + math.sin(t * 2) * 2, math.sin(turn) * 13)
		end
		local at = glide(state, goal, 9, dt)
		return CFrame.new(at)
	end,
}

local Life: LifeConfig.Region = {
	Kinds = { Butterfly, Rabbit, Lark, Glowfly },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.5, Speed = 1 },
		{ Key = "LifeLeaves", Volume = 0.35, Speed = 0.9, Night = false },
		{ Key = "LifeChirp", Volume = 0.8, Speed = 1, Night = false, Every = { 5, 14 } },
		{ Key = "LifeTrill", Volume = 0.7, Speed = 1.1, Night = false, Every = { 14, 34 } },
		{ Key = "LifeBell", Volume = 0.7, Speed = 0.8, Every = { 28, 70 } }, -- the wind-bell on its hill
		{ Key = "LifeCricket", Volume = 0.7, Speed = 1, Night = true, Every = { 3, 9 } },
		{ Key = "LifeOwl", Volume = 0.5, Speed = 1.1, Night = true, Every = { 35, 80 } },
	},
}

return Life
