--!strict
-- Small life of Elderwood: red deer, a stag among the hinds, that lift their heads and trot out of the golem's way, and
-- jays between the trees.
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

-- Jay: circles over its home, and round the golem when that comes near.
local function buildJay(): Model
	return creature("Jay", 1.5)
end

local function moveJay(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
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

-- Deer: grazes round its home, head up when a golem comes, and trots out of its way in long soft bounds.
local DEER = 1.35

local function buildStag(): Model
	return creature("Stag", DEER * 1.12)
end

local function buildHind(): Model
	return creature("Hind", DEER)
end

local function moveDeer(state: LifeConfig.State, dt: number, golem: Vector3, high: number): CFrame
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
		-- Another patch of grass every ten seconds or so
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
	local ground = Land.StandAt(at.X, at.Z)
	local place = Vector3.new(at.X, ground + high + hop, at.Z)
	local before = state.At
	local now = facing(place, if moving then step elseif shy then -away else before.LookVector, before)
	-- Turns softly
	local look = flat(before.LookVector):Lerp(flat(now.LookVector), math.min(1, dt * 6))
	local tilt = -bow + (if shy and moving then math.cos(stride) * 0.1 else 0)
	return facing(place, look, now) * CFrame.Angles(tilt, 0, 0)
end

local function moveStag(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	return moveDeer(state, dt, golem, above("Stag", DEER * 1.12))
end

local function moveHind(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
	return moveDeer(state, dt, golem, above("Hind", DEER))
end

local Kinds: { LifeConfig.Kind } = {
	{ Name = "Stag", Meshes = SET, Most = 3, Apart = 210, Where = "Ground", Build = buildStag, Move = moveStag },
	{ Name = "Hind", Meshes = SET, Most = 9, Apart = 95, Where = "Ground", Build = buildHind, Move = moveHind },
	{
		Name = "Jay",
		Meshes = SET,
		Most = 6,
		Apart = 140,
		Where = "Air",
		Night = false,
		Build = buildJay,
		Move = moveJay,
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
	{ Key = "LifeChime", Volume = 0.5, Speed = 0.7, Night = true, Every = { 18, 40 } },
}

local Life: LifeConfig.Region = { Kinds = Kinds, Sounds = Sounds }

return Life
