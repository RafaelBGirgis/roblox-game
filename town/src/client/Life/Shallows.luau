--!strict
-- Small life of the Coral Shallows: shoals that scatter from the golem's feet, crabs that dig in, turtles that come
-- to look, gulls that wheel over it, dolphins that leap, and jellyfish that glow at night. See OVERWORLD.md, "Life".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldShallowsFolk" -- art/world/shallowsfolk.py

local rgb = Color3.fromRGB
local FISH = { rgb(255, 158, 84), rgb(255, 208, 92), rgb(96, 170, 240), rgb(255, 128, 168) }
local JELLY = { rgb(255, 150, 220), rgb(130, 236, 255), rgb(190, 160, 255) }

local CRAB_HIGH = 2 -- its middle above the sand; dug in, only the eyes look out

local built = 0

-- One model as a creature or a part of it; its own middle is at `at`, its front looks to -Z. The first is the PrimaryPart.
local function body(model: Model, name: string, scale: number, tint: Color3?, at: Vector3?): BasePart
	local middle = Models.Data(SET, name).At * scale
	local frame = CFrame.new((at or Vector3.zero) - middle)
	local part = Models.Place(model, SET, name, frame, scale, { Tint = tint, Name = "Body" })
	if model.PrimaryPart == nil then
		model.PrimaryPart = part
	end
	return part
end

local function creature(name: string): Model
	built += 1
	local model = Instance.new("Model")
	model.Name = name
	return model
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- 0..1 of the way from `from` to `to` in `dt` seconds at this rate
local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * math.clamp(dt, 0, 1))
end

-- A frame at `at` that looks where it went since the last one, or keeps looking where it looked.
local function heading(state: LifeConfig.State, at: Vector3): CFrame
	local way = flat(at - state.At.Position)
	if way.Magnitude < 0.01 then
		way = flat(state.At.LookVector)
	end
	if way.Magnitude < 0.01 then
		way = Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
	end
	return CFrame.lookAt(at, at + way.Unit)
end

-- Where a thing that lives at `home` goes to be `room` studs from the golem: an offset from home, eased in Memory.
local function shy(
	state: LifeConfig.State,
	dt: number,
	golem: Vector3,
	room: number,
	flee: number,
	back: number
): Vector3
	local push: Vector3 = state.Memory.Push or Vector3.zero
	local from = flat(state.Home - golem)
	local want = Vector3.zero
	if from.Magnitude < room then
		local way = if from.Magnitude > 0.5
			then from.Unit
			else Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
		want = way * (room - from.Magnitude) * 1.3
	end
	push = push:Lerp(want, ease(if want.Magnitude > push.Magnitude then flee else back, dt))
	state.Memory.Push = push
	return push
end

-- An offset from home toward the golem while it is within `sight`, never more than `reach` and stopping `short` of it.
local function curious(
	state: LifeConfig.State,
	dt: number,
	golem: Vector3,
	sight: number,
	reach: number,
	short: number,
	rate: number
): Vector3
	local pull: Vector3 = state.Memory.Pull or Vector3.zero
	local to = flat(golem - state.Home)
	local want = Vector3.zero
	if to.Magnitude < sight and to.Magnitude > short then
		want = to.Unit * math.min(reach, to.Magnitude - short)
	end
	pull = pull:Lerp(want, ease(rate, dt))
	state.Memory.Pull = pull
	return pull
end

local Shoal: LifeConfig.Kind = {
	Name = "Shoal",
	Meshes = SET,
	Most = 12,
	Apart = 58,
	Where = "Water",
	Build = function(): Model
		local model = creature("Shoal")
		local color = FISH[built % #FISH + 1]
		for _, spot in { Vector3.new(0, 0, 0), Vector3.new(4.5, -0.6, 5), Vector3.new(-4, 0.5, 7.5) } do
			body(model, "ReefFish", 1.05, color, spot)
		end
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local push = shy(state, dt, golem, 52, 4.5, 0.5)
		local turn = state.Clock * (0.5 + state.Seed * 0.3) + state.Seed * 40
		local at = state.Home
			+ push
			+ Vector3.new(math.cos(turn) * 9, -1.7 + math.sin(turn * 2.3) * 0.4, math.sin(turn) * 9)
		return heading(state, at)
	end,
}

local Crab: LifeConfig.Kind = {
	Name = "Crab",
	Meshes = SET,
	Most = 8,
	Apart = 64,
	Where = "Ground",
	Build = function(): Model
		local model = creature("Crab")
		body(model, "Crab", 1)
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local away = flat(golem - state.Home).Magnitude
		-- Digs in when the ground shakes, and looks out again a while after
		local down: number = memory.Down or 0
		down += ((if away < 42 then 1 else 0) - down) * ease(if away < 42 then 6 else 0.8, dt)
		memory.Down = down
		local walk: number = (memory.Walk or state.Seed * 20) + dt * (1 - down) * 0.9
		memory.Walk = walk
		local axis = Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
		local at = state.Home + axis * math.sin(walk) * 4 + Vector3.new(0, CRAB_HIGH - down * 2.4, 0)
		-- Crabs walk sideways; one that is watched keeps its claws to the watcher
		local face = if away < 110 and away > 1 then flat(golem - state.Home).Unit else axis:Cross(Vector3.yAxis)
		return CFrame.lookAt(at, at + face)
	end,
}

local Turtle: LifeConfig.Kind = {
	Name = "Turtle",
	Meshes = SET,
	Most = 5,
	Apart = 125,
	Where = "Water",
	Build = function(): Model
		local model = creature("Turtle")
		body(model, "Turtle", 1)
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		-- Comes over to see what the big thing is, and swims rings around it
		local pull = curious(state, dt, golem, 120, 80, 24, 0.45)
		local turn = state.Clock * 0.32 + state.Seed * 30
		local at = state.Home
			+ pull
			+ Vector3.new(
				math.cos(turn) * 15,
				-2.6 + math.sin(state.Clock * 0.9 + state.Seed * 9) * 0.5,
				math.sin(turn) * 15
			)
		return heading(state, at)
	end,
}

local Gull: LifeConfig.Kind = {
	Name = "Gull",
	Meshes = SET,
	Most = 6,
	Apart = 140,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = creature("Gull")
		body(model, "Gull", 1)
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		-- Gulls gather over anything that might stir up fish
		local pull = curious(state, dt, golem, 170, 120, 0.5, 0.7)
		local way = if state.Seed < 0.5 then 1 else -1
		local turn = (state.Clock * 0.75 + state.Seed * 50) * way
		local ring = 24 + state.Seed * 14
		local at = state.Home
			+ pull
			+ Vector3.new(
				math.cos(turn) * ring,
				math.sin(state.Clock * 0.6 + state.Seed * 12) * 3,
				math.sin(turn) * ring
			)
		return heading(state, at) * CFrame.Angles(0, 0, way * -0.35)
	end,
}

local Jelly: LifeConfig.Kind = {
	Name = "Jelly",
	Meshes = SET,
	Most = 9,
	Apart = 70,
	Where = "Water",
	Night = true,
	Build = function(): Model
		local model = creature("Jelly")
		local bell = body(model, "Jelly", 1, JELLY[built % #JELLY + 1])
		bell.Material = Enum.Material.Neon
		bell.Transparency = 0.2
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		-- Drifts out of the way, slowly, and bobs
		local push = shy(state, dt, golem, 34, 1.2, 0.3)
		local beat = state.Clock * 1.1 + state.Seed * 20
		local at = state.Home
			+ push
			+ Vector3.new(math.cos(beat * 0.2) * 5, -1.2 + math.sin(beat) * 1.3, math.sin(beat * 0.2) * 5)
		return CFrame.new(at) * CFrame.Angles(0, beat * 0.15, 0)
	end,
}

local Dolphin: LifeConfig.Kind = {
	Name = "Dolphin",
	Meshes = SET,
	Most = 3,
	Apart = 190,
	Where = "Water",
	Build = function(): Model
		local model = creature("Dolphin")
		body(model, "Dolphin", 1)
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		-- Rounds in the water near the golem, and every so often a leap out of it
		local pull = curious(state, dt, golem, 150, 90, 34, 0.5)
		local turn = state.Clock * 0.55 + state.Seed * 30
		local beat = (state.Clock / 5 + state.Seed) % 1
		local leap = if beat < 0.3 then beat / 0.3 else 0
		local high = math.sin(leap * math.pi) * 8
		local at = state.Home + pull + Vector3.new(math.cos(turn) * 22, -1.6 + high, math.sin(turn) * 22)
		local pitch = if leap > 0 then math.cos(leap * math.pi) * 0.75 else 0
		return heading(state, at) * CFrame.Angles(pitch, 0, 0)
	end,
}

local Life: LifeConfig.Region = {
	Kinds = { Shoal, Crab, Turtle, Gull, Jelly, Dolphin },
	Sounds = {
		{ Key = "LifeSurf", Volume = 1, Speed = 1 },
		{ Key = "LifeTrill", Volume = 0.8, Speed = 0.62, Night = false, Every = { 7, 19 } }, -- gulls
		{ Key = "LifeSplash", Volume = 0.7, Speed = 1.1, Every = { 9, 24 } },
		{ Key = "LifePlop", Volume = 0.6, Speed = 1.3, Every = { 5, 14 } },
		{ Key = "LifeChime", Volume = 0.6, Speed = 0.8, Night = true, Every = { 11, 26 } },
	},
}

return Life
