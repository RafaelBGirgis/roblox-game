--!strict
-- Small life of Giants' Rest: it is quiet here, and what lives here is not afraid of stone that walks. Wrens fly up and
-- settle again, pebble mice pretend to be pebbles, hares sit up to look, and at night the dusk moths keep a golem company.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)

local rgb = Color3.fromRGB
local v3 = Vector3.new

local function part(model: Model, shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3): Part
	local piece = Instance.new("Part")
	piece.Shape = shape
	piece.Size = size
	piece.CFrame = offset
	piece.Color = color
	piece.Material = Enum.Material.SmoothPlastic
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Parent = model
	if not model.PrimaryPart then
		model.PrimaryPart = piece
	end
	return piece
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
	Most = 12,
	Apart = 70,
	Where = "Ground",
	Night = false,
	Build = function(): Model
		local model = Instance.new("Model")
		model.Name = "StoneWren"
		local body = part(model, Enum.PartType.Ball, v3(2.6, 2.6, 2.6), CFrame.new(0, 1.3, 0), rgb(252, 250, 244))
		part(model, Enum.PartType.Ball, v3(1.7, 1.7, 1.7), body.CFrame * CFrame.new(0, 1, -1), rgb(252, 250, 244))
		part(model, Enum.PartType.Block, v3(0.4, 0.4, 1), body.CFrame * CFrame.new(0, 0.9, -2.1), rgb(255, 168, 70))
		for _, side in { -1, 1 } do
			local wing = body.CFrame * CFrame.new(side * 1.6, 0.3, 0.3) * CFrame.Angles(0, 0, side * 0.5)
			part(model, Enum.PartType.Block, v3(2.2, 0.3, 1.6), wing, rgb(196, 190, 174))
		end
		return model
	end,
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
		return facing(at, v3(-ring.Z, 0, ring.X)) * CFrame.Angles(up * 0.2, 0, math.sin(state.Clock * 9) * up * 0.25)
	end,
}

-- Pebble mice: grey and round. They trot about; when a golem is near they tuck in and are a pebble.
local Mouse: LifeConfig.Kind = {
	Name = "PebbleMouse",
	Most = 10,
	Apart = 55,
	Where = "Ground",
	Build = function(): Model
		local model = Instance.new("Model")
		model.Name = "PebbleMouse"
		local body = part(model, Enum.PartType.Ball, v3(2.4, 2.4, 2.4), CFrame.new(0, 1, 0), rgb(158, 156, 148))
		part(model, Enum.PartType.Ball, v3(1.4, 1.4, 1.4), body.CFrame * CFrame.new(0, 0.2, -1.3), rgb(172, 170, 160))
		for _, side in { -1, 1 } do
			local ear = body.CFrame * CFrame.new(side * 0.6, 0.9, -1.2)
			part(model, Enum.PartType.Ball, v3(0.8, 0.8, 0.8), ear, rgb(232, 178, 170))
		end
		part(model, Enum.PartType.Block, v3(0.25, 0.25, 2), body.CFrame * CFrame.new(0, -0.5, 1.9), rgb(232, 178, 170))
		return model
	end,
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
		return facing(at + v3(0, bob - hide * 0.9, 0), way) * CFrame.Angles(-hide * 0.5, 0, 0)
	end,
}

-- Long-eared hares: curious. They come a little way after a golem that walks by, and stop at a polite distance.
local Hare: LifeConfig.Kind = {
	Name = "RestHare",
	Most = 8,
	Apart = 95,
	Where = "Ground",
	Build = function(): Model
		local model = Instance.new("Model")
		model.Name = "RestHare"
		local body = part(model, Enum.PartType.Ball, v3(3.4, 3.4, 3.4), CFrame.new(0, 1.6, 0), rgb(214, 196, 164))
		local head =
			part(model, Enum.PartType.Ball, v3(2.2, 2.2, 2.2), body.CFrame * CFrame.new(0, 1.7, -1), rgb(222, 206, 176))
		for _, side in { -1, 1 } do
			local ear = head.CFrame * CFrame.new(side * 0.5, 1.9, 0.2) * CFrame.Angles(0.15, 0, side * -0.12)
			part(model, Enum.PartType.Block, v3(0.6, 2.8, 0.4), ear, rgb(222, 206, 176))
		end
		part(model, Enum.PartType.Ball, v3(1.2, 1.2, 1.2), body.CFrame * CFrame.new(0, -0.3, 1.7), rgb(252, 250, 244))
		return model
	end,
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
		return facing(at + v3(0, hop, 0), look) * CFrame.Angles(sit, 0, 0)
	end,
}

-- Dusk moths: pale lights that drift over the meadow at night and gather round a golem like a slow crown.
local Moth: LifeConfig.Kind = {
	Name = "DuskMoth",
	Most = 14,
	Apart = 60,
	Where = "Air",
	Night = true,
	Build = function(): Model
		local model = Instance.new("Model")
		model.Name = "DuskMoth"
		local body = part(model, Enum.PartType.Ball, v3(1.2, 1.2, 1.2), CFrame.new(), rgb(206, 196, 255))
		body.Material = Enum.Material.Neon
		for _, side in { -1, 1 } do
			local wing = CFrame.new(side * 1.1, 0.2, 0) * CFrame.Angles(0, 0, side * 0.6)
			local piece = part(model, Enum.PartType.Block, v3(1.8, 0.15, 1.3), wing, rgb(236, 232, 255))
			piece.Transparency = 0.25
		end
		return model
	end,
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
