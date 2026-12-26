--!strict
-- Small life of the Waking Meadow: rabbits at the wood's edge that run from a golem and duck into the grass, larks that
-- climb and sing above it, glowflies at night, and by day a few people of Little Yawn on their way along its lanes. Calm,
-- nothing that startles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local HamletKit = require(script.Parent.Parent.HamletKit)

local SET = "WorldHomeFolk"
local RABBIT = LifeConfig.Rabbit
-- The model is moved by its middle: so far that is above its feet
local RABBIT_MIDDLE = Models.Data(SET, "Rabbit").Size.Y / 2 * RABBIT.Scale

local rgb = Color3.fromRGB
local FUR = { rgb(166, 130, 96), rgb(144, 110, 80), rgb(182, 150, 116) } -- the browns of wild rabbits
local LARK_SCALE = 0.8
local WOODS: { [string]: boolean } =
	{ Oak = true, Oak2 = true, Birch = true, Maple = true, Blossom = true, Apple = true }
local WOOD_WITHIN = 90 -- studs: a rabbit's home moves to the nearest tree no further than this
local WOOD_EDGE = 12 -- studs from the trunk to where it feeds
local LOOK_AGAIN = 8 -- seconds between two looks for trees
local built = 0

-- One model of art/world/homefolk.py as the whole creature; its middle is where the creature is
local function body(model: Model, name: string, scale: number, tint: Color3?): BasePart
	local data = Models.Data(SET, name)
	local part = Models.Place(model, SET, name, CFrame.new(-data.At * scale), scale, { Tint = tint, Name = "Body" })
	model.PrimaryPart = part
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

-- Turns what was looking along memory.Way towards `way`, at most `most` radians a second, and says how well it looks there
-- already: 1 straight at it, -1 away from it.
local function turning(state: LifeConfig.State, way: Vector3, most: number, dt: number): (Vector3, number)
	local memory = state.Memory
	local old: Vector3 = memory.Way or flat(state.At.LookVector)
	local want = flat(way)
	if old.Magnitude < 0.01 then
		old = Vector3.zAxis
	end
	if want.Magnitude < 0.01 then
		return old, 1
	end
	local from, to = math.atan2(old.X, old.Z), math.atan2(want.X, want.Z)
	local left = (to - from + math.pi) % (math.pi * 2) - math.pi
	local angle = from + math.clamp(left, -most * dt, most * dt)
	local now = Vector3.new(math.sin(angle), 0, math.cos(angle))
	memory.Way = now
	return now, now:Dot(want.Unit)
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

-- Where the trees of the meadow stand, as far as they are loaded
local trees: { Vector3 } = {}
local looked = -math.huge

local function findTrees()
	if os.clock() - looked < LOOK_AGAIN then
		return
	end
	looked = os.clock()
	pcall(function()
		local island = workspace:FindFirstChild("Island")
		local land = island and island:FindFirstChild("Home")
		if not land then
			return
		end
		local found: { Vector3 } = {}
		for _, item in land:GetDescendants() do
			local model = item:GetAttribute("Model")
			if
				item:IsA("BasePart")
				and type(model) == "string"
				and WOODS[string.match(model, "^WorldNature/(.+)$") or ""]
			then
				table.insert(found, item.CFrame.Position)
			end
		end
		trees = found
	end)
end

-- Where a rabbit lives: at the edge of the nearest wood, on the side of the home it was given. Without a tree near it
-- stays where it is.
local function warren(state: LifeConfig.State): Vector3
	local known: Vector3? = state.Memory.Warren
	if known then
		return known
	end
	findTrees()
	local best: Vector3?, least = nil, WOOD_WITHIN
	for _, tree in trees do
		local far = flat(tree - state.Home).Magnitude
		if far < least then
			best, least = tree, far
		end
	end
	local place = state.Home
	if best then
		local out = flat(state.Home - best)
		local way = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
		local x, z = best.X + way.X * WOOD_EDGE, best.Z + way.Z * WOOD_EDGE
		if Land.WaterAt(x, z) == nil then
			place = Vector3.new(x, Land.StandAt(x, z), z)
		end
	end
	state.Memory.Warren = place
	return place
end

local Rabbit: LifeConfig.Kind = {
	Name = "Rabbit",
	Meshes = SET,
	Most = 10,
	Apart = 84,
	Where = "Ground",
	Build = function(): Model
		local model = creature("Rabbit")
		body(model, "Rabbit", RABBIT.Scale, FUR[1 + built % #FUR])
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local home = warren(state)
		local at: Vector3 = memory.At or home
		memory.At = at
		local from = flat(at - golem)
		local goal, speed = home, 9
		if flat(golem - home).Magnitude < 75 then
			-- Away from the golem, but never far from the wood
			local away = if from.Magnitude > 0.1 then from.Unit else Vector3.xAxis
			goal, speed = home + away * 38, 46
		else
			local hour = math.floor(state.Clock / 7 + state.Seed * 10)
			local turn = hour * 2.4 + state.Seed * 6
			goal = home + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 12
		end
		-- It turns before it runs: slow while it still looks elsewhere
		local ahead = Vector3.new(goal.X, 0, goal.Z) - flat(at)
		local moving = ahead.Magnitude > 0.5
		local way, straight = turning(state, if moving then ahead else Vector3.zero, if speed > 20 then 11 else 5, dt)
		local spot = glide(state, Vector3.new(goal.X, 0, goal.Z), speed * math.clamp(straight, 0.08, 1), dt)
		-- Close to a golem it presses itself flat into the grass
		local duck = if not moving and flat(spot - golem).Magnitude < 50 then 1 else 0
		memory.Duck = (memory.Duck or 0) + (duck - (memory.Duck or 0)) * math.min(1, dt * 6)
		local beat = math.abs(math.sin(state.Clock * (if speed > 20 then 12 else 6)))
		memory.Hop = (memory.Hop or 0) + ((if moving then 1 else 0) - (memory.Hop or 0)) * math.min(1, dt * 8)
		local hop = beat * memory.Hop * RABBIT.Hop
		local nibble = if moving then 0 else math.sin(state.Clock * 5 + state.Seed * 7) * 0.08
		local y = Land.StandAt(spot.X, spot.Z) + RABBIT_MIDDLE + hop - memory.Duck * RABBIT.Duck
		return CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(spot.X, y, spot.Z) + way)
			* CFrame.Angles(nibble - hop * 0.2, 0, 0)
	end,
}

local Lark: LifeConfig.Kind = {
	Name = "Lark",
	Meshes = SET,
	Most = 5,
	Apart = 170,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = creature("Lark")
		body(model, "Lark", LARK_SCALE)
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
		local function light(wide: number, color: Color3, clear: number): Part
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * wide
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Material = Enum.Material.Neon
			part.Color = color
			part.Transparency = clear
			part.Parent = model
			return part
		end
		model.PrimaryPart = light(0.9, rgb(255, 236, 150), 0)
		light(2.6, rgb(255, 244, 190), 0.8)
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

-- People on the lanes ------------------------------------------------------------------------------------------------

local FOLK_SCALE = 2.5 / 1.6 -- villagers are 2.5 studs tall, the model 1.6
local FOLK_MIDDLE = Models.Data(SET, "FolkA").Size.Y / 2 * FOLK_SCALE
local STROLL = 2.4 -- studs a second
local REST = 7 -- seconds they stand at each end of their way
local COATS = { rgb(158, 92, 68), rgb(120, 130, 84), rgb(116, 128, 138) }

type Lane = { Points: { Vector3 }, Along: { number }, Long: number }

local function lane(points: { Vector3 }): Lane
	local along, long = { 0 }, 0
	for index = 2, #points do
		long += (points[index] - points[index - 1]).Magnitude
		along[index] = long
	end
	return { Points = points, Along = along, Long = long }
end

local lanes: { Lane } = {}
do
	local base = HamletKit.Base("Home")
	if base then
		-- From the sign into the village, round the green on the side without the fire, to the houses behind it
		local inside: { Vector3 } = { flat(base * Vector3.new(0.8, 0, -37)), flat(base * Vector3.new(0.2, 0, -10)) }
		for step = 1, 7 do
			local angle = math.pi - step / 8 * math.pi
			table.insert(inside, flat(base * Vector3.new(math.sin(angle) * 9.4, 0, 2 + math.cos(angle) * 9.4)))
		end
		table.insert(inside, flat(base * Vector3.new(0, 0, 17)))
		table.insert(lanes, lane(inside))
	end
	-- To Old Moss's feet, and out to the woodcutters: roads of Config/Areas/Home
	table.insert(lanes, lane({ Vector3.new(-56, 0, -89), Vector3.new(-30, 0, -84), Vector3.new(-5, 0, -79) }))
	table.insert(lanes, lane({ Vector3.new(-62, 0, -84), Vector3.new(-100, 0, -53), Vector3.new(-160, 0, -89) }))
end

local function onLane(way: Lane, far: number): Vector3
	for index = 2, #way.Points do
		if far <= way.Along[index] or index == #way.Points then
			local from, to = way.Along[index - 1], way.Along[index]
			return way.Points[index - 1]:Lerp(way.Points[index], math.clamp((far - from) / (to - from), 0, 1))
		end
	end
	return way.Points[1]
end

local walkers = 0

local Villager: LifeConfig.Kind = {
	Name = "Villager",
	Meshes = SET,
	Most = 3,
	Apart = 50,
	Where = "Ground",
	Night = false,
	Build = function(): Model
		local model = creature("Villager")
		local coat = COATS[1 + built % #COATS]
		body(model, "FolkA", FOLK_SCALE, coat)
		local head = CFrame.new(-Models.Data(SET, "FolkA").At * FOLK_SCALE) * CFrame.new(0, 1.25 * FOLK_SCALE, 0)
		Models.Place(model, SET, "Head", head, FOLK_SCALE, { Tint = rgb(238, 200, 164), Name = "Head" })
		Models.Place(model, SET, "FolkHat", head, FOLK_SCALE, { Tint = rgb(232, 202, 132), Name = "Hat" })
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		if memory.Lane == nil then
			walkers += 1
			local index = 1 + walkers % #lanes
			memory.Lane = lanes[index]
			memory.Far = state.Seed * lanes[index].Long
			memory.Step = 1
			memory.Wait = 0
		end
		local mine: Lane = memory.Lane
		local at = onLane(mine, memory.Far)
		local near = flat(golem - at)
		local goes = false
		local look: Vector3
		if near.Magnitude < 26 then
			look = near -- stands still and looks up at the golem
		elseif memory.Wait > 0 then
			memory.Wait -= dt
			look = Vector3.zero
		else
			look = onLane(mine, math.clamp(memory.Far + memory.Step * 1.5, 0, mine.Long)) - at
			goes = true
		end
		local way, straight = turning(state, look, 2.6, dt)
		if goes then
			memory.Far += memory.Step * STROLL * math.max(straight, 0) * dt
			if (memory.Far >= mine.Long - 0.1 and memory.Step > 0) or (memory.Far <= 0.1 and memory.Step < 0) then
				memory.Step = -memory.Step
				memory.Wait = REST
			end
			at = onLane(mine, memory.Far)
		end
		memory.Gait = (memory.Gait or 0) + ((if goes then 1 else 0) - (memory.Gait or 0)) * math.min(1, dt * 5)
		local beat = state.Clock * 6
		local y = Land.StandAt(at.X, at.Z) + FOLK_MIDDLE + math.abs(math.sin(beat)) * 0.12 * memory.Gait
		local from = Vector3.new(at.X, y, at.Z)
		return CFrame.lookAt(from, from + way) * CFrame.Angles(0, 0, math.sin(beat) * 0.05 * memory.Gait)
	end,
}

local Life: LifeConfig.Region = {
	Kinds = { Villager, Rabbit, Lark, Glowfly },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.5, Speed = 1 },
		{ Key = "LifeLeaves", Volume = 0.35, Speed = 0.9, Night = false },
		{ Key = "LifeChirp", Volume = 0.8, Speed = 1, Night = false, Every = { 5, 14 } },
		{ Key = "LifeTrill", Volume = 0.7, Speed = 1.1, Night = false, Every = { 14, 34 } },
		{ Key = "LifeCricket", Volume = 0.7, Speed = 1, Night = true, Every = { 3, 9 } },
		{ Key = "LifeOwl", Volume = 0.5, Speed = 1.1, Night = true, Every = { 35, 80 } },
	},
}

return Life
