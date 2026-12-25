--!strict
-- Small life of the Windy Downs: sheep that graze in flocks and make way for a golem, and larks that sing in the wind.
-- It also moves what the wind moves, each player's own copy: the sails of the mills (parts named "Sails"), the wheat
-- (parts named "Wheat", see World/Places/DownsThings), and the breath of the sleeper, pale streaks from his mouth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage.Shared.Config
local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, HOME = "WorldDownsFolk", "WorldHomeFolk" -- art/world/downsfolk.py, homefolk.py

local rgb = Color3.fromRGB
local BREATH = Vector3.new(-0.27, 0, 0.963).Unit -- where his breath goes to
local ACROSS = Vector3.new(-BREATH.Z, 0, BREATH.X)
local WOOL = { rgb(255, 255, 255), rgb(255, 246, 226), rgb(244, 236, 222) }

local built = 0

-- A model whose PrimaryPart is an unseen part at the feet, looking along -Z. Counts what is built, for the colours.
local function body(name: string): Model
	built += 1
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.Transparency = 1
	root.Size = Vector3.one
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root
	return model
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- ---------------------------------------------------------------- what the wind moves

local MIDDLE = Vector3.new(-1330, 40, 1400)
local AWAY = 900 -- studs from MIDDLE: beyond it nothing here moves
local LOOK = 3 -- seconds between two looks for sails and wheat, which come and go with the distance
local TURN = 0.55 -- radians a second of the sails
local WAVES_NEAR = 240 -- studs from the camera in which the wheat waves
local WAVE_LONG, WAVE_SPEED = 62, 24 -- studs from one gust to the next, studs a second
local MOUTH = Vector3.new(-1306, 100, 1328)
local STREAKS = 6
local STREAK_TIME = 11 -- seconds of one breath
local STREAK_WAY = 230

type Rest = { Foot: CFrame, Off: CFrame }
local sails: { [BasePart]: Rest } = {}
local wheat: { [BasePart]: CFrame } = {}
local streaks: { BasePart } = {}
local breath: Folder? = nil
local looked = -math.huge

local function lookFor(root: Instance?)
	for _, item in if root then root:GetDescendants() else {} do
		if not item:IsA("BasePart") then
			continue
		end
		if item.Name == "Wheat" and wheat[item] == nil then
			wheat[item] = item.CFrame
		elseif item.Name == "Sails" and sails[item] == nil then
			-- The sails turn about their hub, which is not the middle of the part
			local data = Models.Data("WorldDowns", "MillSails")
			local off = CFrame.new(data.At * (item.Size.Y / data.Size.Y))
			sails[item] = { Foot = item.CFrame * off:Inverse(), Off = off }
		end
	end
end

local function look()
	for part in sails do
		if part.Parent == nil then
			sails[part] = nil
		end
	end
	for part in wheat do
		if part.Parent == nil then
			wheat[part] = nil
		end
	end
	local island = workspace:FindFirstChild("Island")
	if island then
		lookFor(island:FindFirstChild("Downs"))
		lookFor(island:FindFirstChild("Gathers"))
		local deeds = island:FindFirstChild("Deeds")
		lookFor(deeds and deeds:FindFirstChild("DownsKite"))
	end
end

-- Leans with the breath when a gust runs through, about the edge of the piece that lies on the ground
local function waved(rest: CFrame, clock: number): CFrame
	local at = rest.Position
	local phase = (at:Dot(BREATH) - clock * WAVE_SPEED) / WAVE_LONG * 2 * math.pi + at:Dot(ACROSS) * 0.012
	local gust = math.max(0, math.sin(phase)) ^ 2
	local lean = gust * 0.05 + math.sin(clock * 2.6 + at.X * 0.3) * 0.008
	return CFrame.new(at + BREATH * gust * 0.5) * CFrame.fromAxisAngle(-ACROSS, -lean) * rest.Rotation
end

local function blow(clock: number)
	local folder = breath
	if folder == nil or folder.Parent == nil then
		local new = Instance.new("Folder")
		new.Name = "DownsBreath"
		new.Parent = workspace
		breath = new
		table.clear(streaks)
		for index = 1, STREAKS do
			streaks[index] = Models.Place(new, SET, "BreathStreak", CFrame.new(MOUTH), 0.9 + index % 3 * 0.3, {
				Name = "Streak",
				Transparency = 1,
			})
		end
	end
	-- He breathes out for half of the time; the streaks sink from his lips over the roofs of the village
	for index, part in streaks do
		local own = (clock / STREAK_TIME - index * 0.075) % 1 / 0.6
		if own >= 1 then
			part.Transparency = 1
			continue
		end
		local far = STREAK_WAY * (1 - (1 - own) ^ 1.6)
		local side = ((index * 0.618) % 1 - 0.5) * (8 + far * 0.4)
		local drop = 48 * (1 - math.exp(-far / 110))
		local at = MOUTH + BREATH * far + ACROSS * side - Vector3.new(0, drop + index % 3 * 3, 0)
		local ahead = BREATH
			+ ACROSS * ((index * 0.618) % 1 - 0.5) * 0.4
			- Vector3.new(0, 0.44 * math.exp(-far / 110), 0)
		Models.Move(part, CFrame.lookAt(at, at + ahead))
		part.Transparency = 1 - 0.42 * math.sin(math.pi * own)
	end
end

local function windStep()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	if (eye - MIDDLE).Magnitude > AWAY then
		if breath then
			breath:Destroy()
			breath = nil
		end
		return
	end
	local clock = os.clock()
	if clock - looked > LOOK then
		looked = clock
		look()
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for part, rest in sails do
		local angle = (clock * TURN + rest.Foot.X * 0.1) % (2 * math.pi)
		table.insert(parts, part)
		table.insert(frames, rest.Foot * CFrame.Angles(0, 0, angle) * rest.Off)
	end
	for part, rest in wheat do
		if (rest.Position - eye).Magnitude < WAVES_NEAR then
			table.insert(parts, part)
			table.insert(frames, waved(rest, clock))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	blow(clock)
end

if RunService.IsClient and RunService:IsClient() and RunService.Heartbeat then
	RunService.Heartbeat:Connect(windStep)
end

-- ---------------------------------------------------------------- creatures

local SEES, RUNS, SPEED = 60, 40, 24
local FLOCK = 120 -- studs between two flocks
-- Where they rather graze: the pastures of World/Regions/Downs and the fold
local PASTURES = {
	Vector3.new(-1640, 0, 1430),
	Vector3.new(-1010, 0, 1510),
	Vector3.new(-1250, 0, 990),
	Vector3.new(-1215, 0, 1350),
}
-- No sheep on the sleeper, in the village or before Larkmoor: { x, z, radius }
local NOT_HERE = { { -1378, 1290, 175 }, { -1398, 1398, 66 }, { -1304, 1725, 75 }, { -1330, 1400, 24 } }

local function isPasture(at: Vector3): boolean
	for _, spot in NOT_HERE do
		if flat(at - Vector3.new(spot[1], 0, spot[2])).Magnitude < spot[3] then
			return false
		end
	end
	return true
end

-- The sheep whose homes lie near each other graze together
local function grazing(home: Vector3): Vector3
	local middle = Vector3.new(math.round(home.X / FLOCK) * FLOCK, 0, math.round(home.Z / FLOCK) * FLOCK)
	for _, pasture in PASTURES do
		if flat(home - pasture).Magnitude < FLOCK then
			middle = pasture
		end
	end
	local at = middle + flat(home - middle) * 0.28
	return if isPasture(at) then at else flat(home)
end

local Sheep: LifeConfig.Kind = {
	Name = "Sheep",
	Meshes = SET,
	Most = 14,
	Apart = 26,
	Where = "Ground",
	Build = function(): Model
		local model = body("Sheep")
		local name = if built % 3 == 0 then "Sheep" else "SheepGrazing"
		Models.Place(model, SET, name, CFrame.identity, 0.94 + built % 4 * 0.05, { Tint = WOOL[1 + built % #WOOL] })
		return model
	end,
	Move = function(state, dt, golem): CFrame
		local memory = state.Memory
		local rest: Vector3 = memory.Rest or grazing(state.Home)
		memory.Rest = rest
		local offset: Vector3 = memory.Offset or Vector3.zero
		local facing: Vector3 = memory.Facing or Vector3.new(math.cos(state.Seed * 40), 0, math.sin(state.Seed * 40))
		local from = flat(rest + offset - golem)
		local step = Vector3.zero
		if from.Magnitude < SEES and from.Magnitude > 0.01 then
			-- Away from the golem, a little to its own side, so that the flock opens
			local side = Vector3.new(-from.Z, 0, from.X).Unit * (state.Seed - 0.5) * 0.9
			step = (from.Unit + side).Unit * SPEED * dt
			memory.Calm = state.Clock + 2 + state.Seed * 3
		elseif state.Clock > (memory.Calm or 0) and offset.Magnitude > 1 then
			step = -offset.Unit * math.min(SPEED * 0.2 * dt, offset.Magnitude)
		end
		local moving = step.Magnitude > 0
		if moving then
			offset += step
			if offset.Magnitude > RUNS then
				offset = offset.Unit * RUNS
			end
			facing = facing:Lerp(step.Unit, math.min(1, dt * 7))
			facing = if facing.Magnitude < 0.01 then step.Unit else facing.Unit
		end
		memory.Offset, memory.Facing = offset, facing
		local at = rest + offset
		local hop = if moving then math.abs(math.sin(state.Clock * 9 + state.Seed * 6)) * 0.7 else 0
		local nod = if moving then 0 else math.max(0, math.sin(state.Clock * 0.6 + state.Seed * 20)) * 0.12
		local ground = Vector3.new(at.X, Land.StandAt(at.X, at.Z) + hop, at.Z)
		return CFrame.lookAt(ground, ground + facing) * CFrame.Angles(-nod, 0, 0)
	end,
}

-- A lark stands in the air against the wind and sings; it climbs when a golem comes near.
local Lark: LifeConfig.Kind = {
	Name = "Lark",
	Meshes = HOME,
	Most = 5,
	Apart = 96,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = body("Lark")
		Models.Place(model, HOME, "Lark", CFrame.identity, 0.7)
		return model
	end,
	Move = function(state, dt, golem): CFrame
		local memory = state.Memory
		local clock = state.Clock + state.Seed * 30
		local near = (state.Home - golem).Magnitude < 70
		local lift: number = memory.Lift or 0
		lift += ((if near then 34 else 0) - lift) * math.min(1, dt * 0.9)
		memory.Lift = lift
		local at = state.Home
			+ Vector3.new(0, lift + math.abs(math.sin(clock * 1.7)) * 4, 0)
			+ ACROSS * math.sin(clock * 0.45) * 8
			- BREATH * math.cos(clock * 0.3) * 5
		return CFrame.lookAt(at, at - BREATH)
			* CFrame.Angles(math.sin(clock * 14) * 0.12, 0, math.sin(clock * 19) * 0.3)
	end,
}

local Region: LifeConfig.Region = {
	Kinds = { Sheep, Lark },
	Sounds = {
		{ Key = "LifeWind", Volume = 1, Speed = 1 },
		{ Key = "LifeHighWind", Volume = 0.6, Speed = 1.1 },
		{ Key = "LifeGust", Volume = 0.9, Speed = 0.85, Every = { 9, 20 } },
		{ Key = "LifeTrill", Volume = 0.9, Speed = 1.15, Night = false, Every = { 6, 15 } }, -- larks
		{ Key = "LifeCricket", Volume = 0.8, Speed = 0.9, Night = true, Every = { 4, 10 } },
	},
}

return Region
