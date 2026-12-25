--!strict
-- Small life of Giants' Rest: it is quiet here, and what lives here is not afraid of stone that walks. Wrens fly up and
-- settle again, pebble mice pretend to be pebbles, hares sit up to look, and at night the dusk moths keep a golem company.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldRestFolk"
local v3 = Vector3.new

-- One model of art/world/restfolk.py as the whole creature
local function creature(name: string, mesh: string): () -> Model
	return function(): Model
		local model = Instance.new("Model")
		model.Name = name
		model.PrimaryPart = Models.Place(model, SET, mesh, CFrame.identity, 1, { Name = "Body" })
		return model
	end
end

-- A creature is moved by the middle of its body; this puts its feet at `frame` instead
local function standing(frame: CFrame, mesh: string): CFrame
	return frame * CFrame.new(Models.Data(SET, mesh).At)
end

local function flat(from: Vector3, to: Vector3): (Vector3, number)
	local line = v3(to.X - from.X, 0, to.Z - from.Z)
	local far = line.Magnitude
	return if far > 0.01 then line / far else Vector3.xAxis, far
end

-- Looks along `way` from `at`; never fails when the way is straight up or nothing.
local function facing(at: Vector3, way: Vector3): CFrame
	local level = v3(way.X, 0, way.Z)
	return if level.Magnitude < 0.01 then CFrame.new(at) else CFrame.lookAt(at, at + level)
end

-- 0 far away, 1 when the golem is right there
local function near(far: number, from: number, to: number): number
	return math.clamp((from - far) / (from - to), 0, 1)
end

-- Stone wrens: sit on the ground in a round little heap; fly up in a ring when a golem comes, come down when it stands still.
local Wren: LifeConfig.Kind = {
	Name = "StoneWren",
	Meshes = SET,
	Most = 12,
	Apart = 70,
	Where = "Ground",
	Night = false,
	Build = creature("StoneWren", "Wren"),
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local _, far = flat(state.Home, golem)
		-- How high it is in the air, 0..1: up fast, down slowly
		local up: number = memory.Up or 0
		local want = near(far, 75, 45)
		up += math.clamp(want - up, -dt * 0.35, dt * 1.6)
		memory.Up = up
		local turn = state.Seed * 6.28 + state.Clock * (0.5 + state.Seed * 0.4)
		local ring = v3(math.cos(turn), 0, math.sin(turn))
		local hop = math.abs(math.sin(state.Clock * 3 + state.Seed * 9)) * 0.5 * (1 - up)
		local at = state.Home
			+ ring * (3 + up * 22)
			+ v3(0, hop + up * (16 + state.Seed * 10) + math.sin(state.Clock * 9) * up * 0.6, 0)
		return standing(
			facing(at, v3(-ring.Z, 0, ring.X)) * CFrame.Angles(up * 0.2, 0, math.sin(state.Clock * 9) * up * 0.25),
			"Wren"
		)
	end,
}

-- Pebble mice: grey and round. They trot about; when a golem is near they tuck in and are a pebble.
local Mouse: LifeConfig.Kind = {
	Name = "PebbleMouse",
	Meshes = SET,
	Most = 10,
	Apart = 55,
	Where = "Ground",
	Build = creature("PebbleMouse", "Mouse"),
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local _, far = flat(state.Home, golem)
		local hide: number = memory.Hide or 0
		hide += math.clamp(near(far, 60, 40) - hide, -dt * 0.5, dt * 4)
		memory.Hide = hide
		-- Its own clock stands still while it hides, so that it does not jump when it comes out
		local clock: number = (memory.Clock or 0) + dt * (1 - hide)
		memory.Clock = clock
		local turn = state.Seed * 6.28 + clock * 0.7
		local wide = 6 + state.Seed * 6
		local at = state.Home + v3(math.cos(turn) * wide, 0, math.sin(turn * 1.3) * wide * 0.6)
		local way = v3(-math.sin(turn) * wide, 0, math.cos(turn * 1.3) * wide * 0.78)
		local bob = math.abs(math.sin(clock * 7)) * 0.35 * (1 - hide)
		return standing(facing(at + v3(0, bob - hide * 0.9, 0), way) * CFrame.Angles(-hide * 0.5, 0, 0), "Mouse")
	end,
}

-- Long-eared hares: curious. They come a little way after a golem that walks by, and stop at a polite distance.
local Hare: LifeConfig.Kind = {
	Name = "RestHare",
	Meshes = SET,
	Most = 8,
	Apart = 95,
	Where = "Ground",
	Build = creature("RestHare", "Hare"),
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local way, far = flat(state.Home, golem)
		-- Up to 60 studs from home towards the golem, and never nearer to it than 38
		local out = if far < 150 then math.clamp(far - 38, 0, 60) else 0
		local goal = state.Home + way * out
		local at: Vector3 = memory.At or state.Home
		local step, left = flat(at, goal)
		local speed = math.min(left, 26 * dt)
		at += step * speed
		at = v3(at.X, state.Home.Y, at.Z)
		memory.At = at
		local moving = left > 1
		local hop = if moving then math.abs(math.sin(state.Clock * 8)) * 2.2 else 0
		-- Standing still, it sits up and looks at the golem
		local look = if moving then step else flat(at, golem)
		local sit = if moving then 0 else 0.35 + math.sin(state.Clock * 1.3 + state.Seed * 6) * 0.05
		return standing(facing(at + v3(0, hop, 0), look) * CFrame.Angles(sit, 0, 0), "Hare")
	end,
}

-- Dusk moths: pale lights that drift over the meadow at night and gather round a golem like a slow crown.
local Moth: LifeConfig.Kind = {
	Name = "DuskMoth",
	Meshes = SET,
	Most = 14,
	Apart = 60,
	Where = "Air",
	Night = true,
	Build = creature("DuskMoth", "Moth"),
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local _, far = flat(state.Home, golem)
		local drawn: number = memory.Drawn or 0
		drawn += math.clamp(near(far, 110, 50) - drawn, -dt * 0.25, dt * 0.4)
		memory.Drawn = drawn
		local turn = state.Seed * 6.28 + state.Clock * (0.35 + state.Seed * 0.3)
		local drift = state.Home
			+ v3(math.cos(turn) * 10, math.sin(state.Clock * 0.8 + state.Seed * 5) * 3, math.sin(turn * 0.7) * 10)
		-- Round the golem, at the height of its home in the air; at most 110 studs from home
		local ring = golem + v3(math.cos(turn * 1.6) * 24, 0, math.sin(turn * 1.6) * 24)
		ring = v3(ring.X, drift.Y, ring.Z)
		local at = drift:Lerp(ring, drawn)
		return facing(at, v3(-math.sin(turn), 0, math.cos(turn)))
			* CFrame.Angles(0, 0, math.sin(state.Clock * 12) * 0.3)
	end,
}

local Region: LifeConfig.Region = {
	Kinds = { Wren, Mouse, Hare, Moth },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.7, Speed = 0.9 },
		{ Key = "LifeHum", Volume = 0.8, Speed = 1 },
		{ Key = "LifeChirp", Volume = 0.7, Speed = 0.9, Night = false, Every = { 9, 22 } },
		{ Key = "LifeChime", Volume = 0.5, Speed = 0.7, Every = { 25, 55 } },
		{ Key = "LifeRumble", Volume = 0.4, Speed = 0.8, Every = { 50, 110 } }, -- somebody very big, breathing out
		{ Key = "LifeOwl", Volume = 0.7, Speed = 1, Night = true, Every = { 18, 40 } },
		{ Key = "LifeCricket", Volume = 0.6, Speed = 0.9, Night = true, Every = { 5, 12 } },
	},
}

return table.freeze(Region)
