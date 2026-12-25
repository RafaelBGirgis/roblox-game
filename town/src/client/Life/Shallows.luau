--!strict
-- Small life of the Coral Shallows: shoals that scatter from the golem's feet, crabs that dig in, turtles that come
-- to look, gulls that wheel over it, and jellyfish that glow at night. See OVERWORLD.md, "Life".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)

local rgb = Color3.fromRGB
local FISH = { rgb(255, 158, 84), rgb(255, 208, 92), rgb(96, 170, 240), rgb(255, 128, 168) }
local JELLY = { rgb(255, 150, 220), rgb(130, 236, 255), rgb(190, 160, 255) }
local SIDEWAYS = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder along the body
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing

local built = 0

local function piece(
	model: Model,
	offset: CFrame,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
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
	Most = 12,
	Apart = 58,
	Where = "Water",
	Build = function(): Model
		local model = creature("Shoal")
		local color = FISH[built % #FISH + 1]
		local spots = { Vector3.new(0, 0, 0), Vector3.new(4.5, -0.6, 5), Vector3.new(-4, 0.5, 7.5) }
		for index, spot in spots do
			local body =
				piece(model, CFrame.new(spot) * SIDEWAYS, Vector3.new(4.6, 2.2, 2.2), color, Enum.PartType.Cylinder)
			piece(
				model,
				CFrame.new(spot + Vector3.new(0, 0, 3)) * CFrame.Angles(0, 0, math.pi / 4),
				Vector3.new(1.7, 1.7, 0.5),
				rgb(255, 250, 236)
			)
			if index == 1 then
				model.PrimaryPart = body
			end
		end
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local push = shy(state, dt, golem, 52, 4.5, 0.5)
		local turn = state.Clock * (0.5 + state.Seed * 0.3) + state.Seed * 40
		local at = state.Home
			+ push
			+ Vector3.new(math.cos(turn) * 9, -1.7 + math.sin(turn * 2.3) * 0.4, math.sin(turn) * 9)
		return heading(state, at) * SIDEWAYS
	end,
}

local Crab: LifeConfig.Kind = {
	Name = "Crab",
	Most = 8,
	Apart = 64,
	Where = "Ground",
	Build = function(): Model
		local model = creature("Crab")
		local red = rgb(240, 100, 84)
		model.PrimaryPart =
			piece(model, CFrame.new(0, 0, 0) * UPRIGHT, Vector3.new(1.8, 5.4, 5.4), red, Enum.PartType.Cylinder)
		for side = -1, 1, 2 do
			piece(model, CFrame.new(side * 3.4, 0.7, -2), Vector3.one * 2.3, rgb(255, 132, 100), Enum.PartType.Ball)
			piece(model, CFrame.new(side * 1.1, 1.7, -1.8), Vector3.one * 1, rgb(255, 255, 255), Enum.PartType.Ball)
		end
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
		local at = state.Home + axis * math.sin(walk) * 4 + Vector3.new(0, 0.9 - down * 1.7, 0)
		-- Crabs walk sideways; one that is watched keeps its claws to the watcher
		local face = if away < 110 and away > 1 then flat(golem - state.Home).Unit else axis:Cross(Vector3.yAxis)
		return CFrame.lookAt(at, at + face) * UPRIGHT
	end,
}

local Turtle: LifeConfig.Kind = {
	Name = "Turtle",
	Most = 5,
	Apart = 125,
	Where = "Water",
	Build = function(): Model
		local model = creature("Turtle")
		local shell, skin = rgb(72, 168, 130), rgb(150, 208, 120)
		model.PrimaryPart = piece(model, CFrame.new(0, 0, 0), Vector3.one * 9, shell, Enum.PartType.Ball)
		piece(model, CFrame.new(0, 0.2, -5.6), Vector3.one * 3.2, skin, Enum.PartType.Ball)
		for side = -1, 1, 2 do
			piece(
				model,
				CFrame.new(side * 4.8, -0.6, -2.6) * CFrame.Angles(0, side * -0.5, 0),
				Vector3.new(4.2, 0.7, 2.2),
				skin
			)
			piece(
				model,
				CFrame.new(side * 4.2, -0.6, 3.2) * CFrame.Angles(0, side * 0.5, 0),
				Vector3.new(3, 0.7, 1.8),
				skin
			)
		end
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
	Most = 6,
	Apart = 140,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = creature("Gull")
		local white, grey = rgb(255, 255, 255), rgb(196, 206, 220)
		model.PrimaryPart =
			piece(model, CFrame.new(0, 0, 0) * SIDEWAYS, Vector3.new(6.5, 2.6, 2.6), white, Enum.PartType.Cylinder)
		piece(model, CFrame.new(0, 0.7, -3.8), Vector3.one * 2.3, white, Enum.PartType.Ball)
		piece(model, CFrame.new(0, 0.5, -5.3), Vector3.new(0.7, 0.6, 1.6), rgb(255, 196, 72))
		for side = -1, 1, 2 do
			piece(
				model,
				CFrame.new(side * 5, 0.9, 0.3) * CFrame.Angles(0, 0, side * 0.22),
				Vector3.new(8.5, 0.4, 2.8),
				grey
			)
		end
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
		return heading(state, at) * CFrame.Angles(0, 0, way * -0.35) * SIDEWAYS
	end,
}

local Jelly: LifeConfig.Kind = {
	Name = "Jelly",
	Most = 9,
	Apart = 70,
	Where = "Water",
	Night = true,
	Build = function(): Model
		local model = creature("Jelly")
		local color = JELLY[built % #JELLY + 1]
		local bell = piece(model, CFrame.new(0, 0, 0), Vector3.one * 4.6, color, Enum.PartType.Ball, Enum.Material.Neon)
		bell.Transparency = 0.2
		model.PrimaryPart = bell
		for index = 0, 2 do
			local angle = index * 2.1
			piece(
				model,
				CFrame.new(math.cos(angle) * 1.2, -3.6, math.sin(angle) * 1.2) * UPRIGHT,
				Vector3.new(4.4, 0.6, 0.6),
				color,
				Enum.PartType.Cylinder,
				Enum.Material.Neon
			)
		end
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

local Life: LifeConfig.Region = {
	Kinds = { Shoal, Crab, Turtle, Gull, Jelly },
	Sounds = {
		{ Key = "LifeSurf", Volume = 1, Speed = 1 },
		{ Key = "LifeTrill", Volume = 0.8, Speed = 0.62, Night = false, Every = { 7, 19 } }, -- gulls
		{ Key = "LifeSplash", Volume = 0.7, Speed = 1.1, Every = { 9, 24 } },
		{ Key = "LifePlop", Volume = 0.6, Speed = 1.3, Every = { 5, 14 } },
		{ Key = "LifeChime", Volume = 0.6, Speed = 0.8, Night = true, Every = { 11, 26 } },
	},
}

return Life
