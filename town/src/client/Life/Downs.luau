--!strict
-- Small life of the Windy Downs: sheep that flock away from a golem, hares, larks, lost kites and thistledown.
-- It also turns the sails of the mills (models named "Sails", see World/Places/DownsThings), each player's own copy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(Config.LifeConfig)
local WeatherConfig = require(Config.WeatherConfig)

local rgb = Color3.fromRGB
local WIND = WeatherConfig.WindWay.Unit
local ACROSS = Vector3.new(-WIND.Z, 0, WIND.X)
local WOOL = rgb(250, 246, 234)
local FACE = rgb(74, 62, 66)
local KITES = { rgb(236, 88, 82), rgb(72, 158, 214), rgb(255, 196, 64), rgb(168, 118, 214) }

local SHEEP_SEES, SHEEP_RUNS, SHEEP_SPEED = 80, 46, 30
local HARE_SEES, HARE_RUNS, HARE_SPEED = 62, 70, 64
local MILL_TURN = 0.5 -- radians a second, the giant one; small ones are quicker
local MILL_LOOK = 3 -- seconds between two looks for sails

local function part(model: Model, frame: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Material = Enum.Material.SmoothPlastic
	made.Shape = shape or Enum.PartType.Block
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Parent = model
	return made
end

-- A model whose PrimaryPart is an unseen part at the feet, looking along -Z.
local function body(name: string): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local root = part(model, CFrame.identity, Vector3.one, FACE)
	root.Transparency = 1
	model.PrimaryPart = root
	return model, root
end

local function onGround(x: number, z: number): Vector3
	return Vector3.new(x, Land.HeightAt(x, z), z)
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Sails: found again every few seconds (far mills come and go), turned once a frame, whichever creature is moved first.
local sails: { Model } = {}
local rests: { [Model]: CFrame } = {}
local speeds: { [Model]: number } = {}
local looked, turned = -math.huge, 0
local function turnSails()
	local now = os.clock()
	if now - turned < 1 / 70 then
		return
	end
	turned = now
	if now - looked > MILL_LOOK then
		looked = now
		table.clear(sails)
		local island = workspace:FindFirstChild("Island")
		local region = island and island:FindFirstChild("Downs")
		if region then
			for _, item in region:GetDescendants() do
				if item:IsA("Model") and item.Name == "Sails" and item.PrimaryPart then
					table.insert(sails, item)
					if rests[item] == nil then
						rests[item] = item:GetPivot()
						-- Small sails spin faster than a giant's
						speeds[item] = MILL_TURN * math.clamp(60 / item:GetExtentsSize().Y, 1, 4)
					end
				end
			end
		end
		for model in rests do
			if model.Parent == nil then
				rests[model] = nil
				speeds[model] = nil
			end
		end
	end
	for _, model in sails do
		local rest = rests[model]
		if rest and model.Parent then
			model:PivotTo(rest * CFrame.Angles(0, 0, (now * (speeds[model] or MILL_TURN)) % (2 * math.pi)))
		end
	end
end
local function withSails(move: (LifeConfig.State, number, Vector3) -> CFrame)
	return function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		pcall(turnSails) -- never in the way of the creature
		return move(state, dt, golem)
	end
end

-- Walks on the ground: `Offset` from home is kept in Memory, and comes back when nothing frightens it.
local function flee(
	state: LifeConfig.State,
	dt: number,
	golem: Vector3,
	sees: number,
	runs: number,
	speed: number,
	lean: number -- 0..1: which side of "straight away" it takes
): (Vector3, Vector3, boolean)
	local memory = state.Memory
	local offset: Vector3 = memory.Offset or Vector3.zero
	local facing: Vector3 = memory.Facing or Vector3.new(math.cos(state.Seed * 40), 0, math.sin(state.Seed * 40))
	local here = state.Home + offset
	local from = flat(here - golem)
	local scared = from.Magnitude < sees
	local step = Vector3.zero
	if scared and from.Magnitude > 0.01 then
		-- Away from the golem, a little to its own side so that a flock opens like a curtain
		local side = Vector3.new(-from.Z, 0, from.X).Unit * (lean - 0.5) * 0.9
		step = (from.Unit + side).Unit * speed * dt
		memory.Calm = state.Clock + 2 + state.Seed * 3
	elseif state.Clock > (memory.Calm or 0) and offset.Magnitude > 1 then
		step = -offset.Unit * math.min(speed * 0.25 * dt, offset.Magnitude)
	end
	if step.Magnitude > 0 then
		offset += step
		if offset.Magnitude > runs then
			offset = offset.Unit * runs
		end
		facing = facing:Lerp(step.Unit, math.min(1, dt * 8))
		if facing.Magnitude < 0.01 then
			facing = step.Unit
		end
	end
	memory.Offset, memory.Facing = offset, facing.Unit
	return state.Home + offset, facing.Unit, step.Magnitude > 0
end

local Sheep: LifeConfig.Kind = {
	Name = "Sheep",
	Most = 14,
	Apart = 26,
	Where = "Ground",
	Build = function(): Model
		local model, root = body("Sheep")
		local frame = root.CFrame
		part(model, frame * CFrame.new(0, 1, 0), Vector3.new(2, 2, 3.6), FACE)
		part(model, frame * CFrame.new(0, 3, 1.1), Vector3.one * 4.1, WOOL, Enum.PartType.Ball)
		part(model, frame * CFrame.new(0, 3.2, -0.9), Vector3.one * 3.8, WOOL, Enum.PartType.Ball)
		part(model, frame * CFrame.new(0, 3.7, -3.1) * CFrame.Angles(-0.25, 0, 0), Vector3.new(1.5, 1.6, 2.3), FACE)
		return model
	end,
	Move = withSails(function(state, dt, golem): CFrame
		local at, facing, moving = flee(state, dt, golem, SHEEP_SEES, SHEEP_RUNS, SHEEP_SPEED, state.Seed)
		local ground = onGround(at.X, at.Z)
		-- Runs in little bounds; grazing, it nods
		local hop = if moving then math.abs(math.sin(state.Clock * 11 + state.Seed * 6)) * 1.3 else 0
		local nod = if moving then 0 else math.max(0, math.sin(state.Clock * 0.7 + state.Seed * 20)) * 0.22
		return CFrame.lookAt(ground + Vector3.new(0, hop, 0), ground + Vector3.new(0, hop, 0) + facing)
			* CFrame.Angles(-nod, 0, 0)
	end),
}

local Hare: LifeConfig.Kind = {
	Name = "Hare",
	Most = 6,
	Apart = 64,
	Where = "Ground",
	Build = function(): Model
		local model, root = body("Hare")
		local frame = root.CFrame
		local fur = rgb(196, 150, 104)
		part(model, frame * CFrame.new(0, 1.2, 0.3), Vector3.new(2.6, 2.2, 2.2), fur, Enum.PartType.Ball)
		part(model, frame * CFrame.new(0, 2.3, -0.8), Vector3.one * 1.5, fur, Enum.PartType.Ball)
		part(model, frame * CFrame.new(-0.35, 3.7, -0.6) * CFrame.Angles(0.2, 0, 0.12), Vector3.new(0.4, 2.2, 0.6), fur)
		part(model, frame * CFrame.new(0.35, 3.7, -0.6) * CFrame.Angles(0.2, 0, -0.12), Vector3.new(0.4, 2.2, 0.6), fur)
		part(model, frame * CFrame.new(0, 1.3, 1.5), Vector3.one * 0.9, WOOL, Enum.PartType.Ball)
		return model
	end,
	Move = withSails(function(state, dt, golem): CFrame
		-- Zigzags: the side it runs to changes every half second
		local keep = state.Seed
		local zig = if math.floor(state.Clock * 2 + keep * 7) % 2 == 0 then 1.6 else -0.6
		local at, facing, moving = flee(state, dt, golem, HARE_SEES, HARE_RUNS, HARE_SPEED, zig)
		local ground = onGround(at.X, at.Z)
		local hop = if moving then math.abs(math.sin(state.Clock * 9)) * 3 else 0
		-- Sitting, it stands up now and then to look at the golem
		local up = if moving then -0.2 else math.max(0, math.sin(state.Clock * 0.5 + keep * 30)) * 0.5
		return CFrame.lookAt(ground + Vector3.new(0, hop, 0), ground + Vector3.new(0, hop, 0) + facing)
			* CFrame.Angles(up, 0, 0)
	end),
}

-- A kite that got away. It hangs in the wind over its home; when a golem comes, it comes down to fly round its head.
local Kite: LifeConfig.Kind = {
	Name = "LostKite",
	Most = 5,
	Apart = 120,
	Where = "Air",
	Build = function(): Model
		local model, root = body("LostKite")
		local frame = root.CFrame
		local flatways = frame * CFrame.Angles(0, 0, math.pi / 4)
		part(model, flatways, Vector3.new(5, 5, 0.3), KITES[1])
		part(model, flatways * CFrame.new(1.25, 1.25, 0), Vector3.new(2.5, 2.5, 0.4), KITES[3])
		part(model, flatways * CFrame.new(-1.25, -1.25, 0), Vector3.new(2.5, 2.5, 0.4), KITES[2])
		part(model, frame * CFrame.new(0, -4.6, 1.2) * CFrame.Angles(0.5, 0, 0), Vector3.new(0.4, 3.4, 0.4), KITES[3])
		part(model, frame * CFrame.new(0, -7, 3) * CFrame.Angles(0.9, 0, 0), Vector3.new(1.2, 2.6, 0.3), KITES[1])
		return model
	end,
	Move = withSails(function(state, dt, golem): CFrame
		local memory = state.Memory
		local clock = state.Clock + state.Seed * 50
		-- A lying eight across the wind, and tugs along it
		local hang = state.Home
			+ ACROSS * math.sin(clock * 0.6) * 14
			+ Vector3.new(0, math.sin(clock * 1.2) * 5, 0)
			+ WIND * math.sin(clock * 0.37) * 6
		local away = flat(state.Home - golem).Magnitude
		local want = hang
		if away < 90 then
			local angle = clock * 1.1
			want = golem + Vector3.new(math.cos(angle) * 22, 16 + math.sin(clock * 2) * 3, math.sin(angle) * 22)
		end
		local at: Vector3 = memory.At or hang
		at = at:Lerp(want, math.min(1, dt * 1.6))
		memory.At = at
		-- Its face looks into the wind, tipped back, and rocks
		return CFrame.lookAt(at, at - WIND + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.sin(clock * 2.3) * 0.35)
	end),
}

-- A lark that stands in the air and sings; it climbs when a golem's head comes near.
local Lark: LifeConfig.Kind = {
	Name = "Lark",
	Most = 5,
	Apart = 96,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model, root = body("Lark")
		local frame = root.CFrame
		local brown = rgb(170, 132, 96)
		part(model, frame, Vector3.new(1.1, 1.1, 2), brown, Enum.PartType.Ball)
		part(model, frame * CFrame.new(-1.3, 0.2, 0) * CFrame.Angles(0, 0, 0.4), Vector3.new(2.2, 0.2, 1.2), brown)
		part(model, frame * CFrame.new(1.3, 0.2, 0) * CFrame.Angles(0, 0, -0.4), Vector3.new(2.2, 0.2, 1.2), brown)
		part(model, frame * CFrame.new(0, 0.1, 1.3), Vector3.new(0.6, 0.15, 1.2), rgb(250, 240, 218))
		return model
	end,
	Move = withSails(function(state, dt, golem): CFrame
		local memory = state.Memory
		local clock = state.Clock + state.Seed * 30
		local near = (state.Home - golem).Magnitude < 70
		local lift: number = memory.Lift or 0
		lift += ((if near then 34 else 0) - lift) * math.min(1, dt * 0.9)
		memory.Lift = lift
		-- Hangs against the wind, fluttering up and sinking
		local at = state.Home
			+ Vector3.new(0, lift + math.abs(math.sin(clock * 1.7)) * 4, 0)
			+ ACROSS * math.sin(clock * 0.45) * 8
			- WIND * math.cos(clock * 0.3) * 5
		return CFrame.lookAt(at, at - WIND) * CFrame.Angles(math.sin(clock * 14) * 0.12, 0, math.sin(clock * 19) * 0.3)
	end),
}

-- Thistledown that the wind carries in long rounds; a golem that passes pulls it along in a whirl.
local Down: LifeConfig.Kind = {
	Name = "Thistledown",
	Most = 10,
	Apart = 44,
	Where = "Air",
	Build = function(): Model
		local model, root = body("Thistledown")
		part(model, root.CFrame, Vector3.one * 1.5, rgb(255, 252, 244), Enum.PartType.Ball).Transparency = 0.25
		part(model, root.CFrame * CFrame.new(0, -1.1, 0), Vector3.new(0.2, 1.2, 0.2), rgb(206, 178, 84))
		return model
	end,
	Move = withSails(function(state, dt, golem): CFrame
		local memory = state.Memory
		local clock = state.Clock * (0.5 + state.Seed * 0.3) + state.Seed * 60
		-- Quick with the wind, slow on the way back, low over the grass
		local along = math.sin(clock) + math.sin(clock * 2) * 0.3
		local want = state.Home
			+ WIND * along * 26
			+ ACROSS * math.cos(clock * 0.8) * 9
			+ Vector3.new(0, -8 + math.sin(clock * 1.9) * 4, 0)
		local from = want - golem
		if flat(from).Magnitude < 36 then
			local angle = state.Clock * 3 + state.Seed * 6
			want = golem + Vector3.new(math.cos(angle) * 16, 8 + math.sin(angle * 0.7) * 10, math.sin(angle) * 16)
		end
		local at: Vector3 = memory.At or want
		at = at:Lerp(want, math.min(1, dt * 2.4))
		memory.At = at
		return CFrame.new(at) * CFrame.Angles(math.sin(clock * 3) * 0.4, clock, 0)
	end),
}

local Region: LifeConfig.Region = {
	Kinds = { Sheep, Hare, Kite, Lark, Down },
	Sounds = {
		{ Key = "LifeWind", Volume = 1, Speed = 1 },
		{ Key = "LifeHighWind", Volume = 0.6, Speed = 1.1 },
		{ Key = "LifeGust", Volume = 0.9, Speed = 1, Every = { 8, 20 } },
		{ Key = "LifeChime", Volume = 0.7, Speed = 0.8, Every = { 14, 34 } }, -- the wind harps
		{ Key = "LifeFlutter", Volume = 0.8, Speed = 0.9, Every = { 11, 26 } }, -- kites and flags
		{ Key = "LifeTrill", Volume = 0.9, Speed = 1.15, Night = false, Every = { 6, 15 } }, -- larks
		{ Key = "LifeCricket", Volume = 0.8, Speed = 0.9, Night = true, Every = { 4, 10 } },
	},
}

return Region
