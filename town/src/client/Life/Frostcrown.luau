--!strict
-- Small life of the Frostcrown: snow hares that bolt and then sit very still, finches that ride the wind round a
-- golem's head, snow that the wind carries, and the tiny climbers of the lost expedition, who duck when the ground
-- shakes and wave when it stops.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)

local rgb = Color3.fromRGB
local SNOW = rgb(246, 250, 255)
local WIND = Vector3.new(0.94, 0, 0.34) -- the way the drifts point

local function part(model: Model, offset: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Material = Enum.Material.SmoothPlastic
	made.Shape = shape or Enum.PartType.Block
	made.Size = size
	made.CFrame = offset
	made.Color = color
	made.Parent = model
	return made
end

local function flat(from: Vector3, to: Vector3): Vector3
	return Vector3.new(to.X - from.X, 0, to.Z - from.Z)
end

-- How much higher the land is at x, z than at the creature's home (which is on the ground, or right above it).
local function rise(state: LifeConfig.State, x: number, z: number): number
	local memory = state.Memory
	local base: number = memory.Ground or Land.HeightAt(state.Home.X, state.Home.Z)
	memory.Ground = base
	return math.clamp(Land.HeightAt(x, z) - base, -60, 60)
end

-- A frame on the ground at x, z, `up` studs over it, looking along `way`.
local function onGround(state: LifeConfig.State, x: number, z: number, up: number, way: Vector3): CFrame
	local at = Vector3.new(x, state.Home.Y + rise(state, x, z) + up, z)
	local look = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	return CFrame.lookAt(at, at + look)
end

local Hare: LifeConfig.Kind = {
	Name = "SnowHare",
	Most = 10,
	Apart = 85,
	Where = "Ground",
	Build = function(): Model
		local model = Instance.new("Model")
		local body = part(model, CFrame.new(0, 0, 0), Vector3.one * 3, SNOW, Enum.PartType.Ball)
		part(model, CFrame.new(0, 1.3, -1.5), Vector3.one * 1.9, SNOW, Enum.PartType.Ball)
		part(model, CFrame.new(-0.5, 3, -1.3) * CFrame.Angles(0.25, 0, 0.12), Vector3.new(0.5, 2.4, 0.8), SNOW)
		part(
			model,
			CFrame.new(0.5, 3, -1.3) * CFrame.Angles(0.25, 0, -0.12),
			Vector3.new(0.5, 2.4, 0.8),
			rgb(255, 214, 214)
		)
		part(model, CFrame.new(0, 0.3, 1.6), Vector3.one * 1.1, rgb(226, 236, 248), Enum.PartType.Ball)
		model.PrimaryPart = body
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local x: number = memory.X or state.Home.X
		local z: number = memory.Z or state.Home.Z
		local way: Vector3 = memory.Way or Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
		local away = flat(golem, Vector3.new(x, 0, z))
		local fromHome = flat(state.Home, Vector3.new(x, 0, z))
		local hop = 0
		if away.Magnitude < 70 and fromHome.Magnitude < 55 then
			-- Bolts away from the golem, in long hops
			way = (away.Unit + Vector3.new(math.sin(state.Clock * 3 + state.Seed * 9), 0, 0) * 0.4).Unit
			x += way.X * 46 * dt
			z += way.Z * 46 * dt
			hop = math.abs(math.sin(state.Clock * 9)) * 3.2
		elseif away.Magnitude < 110 then
			-- Sits flat in the snow and hopes: ears down
			hop = -0.9
		else
			-- Hops about near home, with rests between
			local beat = (state.Clock * 0.5 + state.Seed * 7) % 4
			if beat < 1.6 then
				local back = flat(Vector3.new(x, 0, z), state.Home)
				local turn = state.Clock * 0.7 + state.Seed * 20
				way = (Vector3.new(math.cos(turn), 0, math.sin(turn)) + back * 0.04).Unit
				x += way.X * 9 * dt
				z += way.Z * 9 * dt
				hop = math.abs(math.sin(beat * 5.9)) * 1.6
			end
		end
		memory.X, memory.Z, memory.Way = x, z, way
		return onGround(state, x, z, 1.4 + hop, way)
	end,
}

local Finch: LifeConfig.Kind = {
	Name = "FrostFinch",
	Most = 10,
	Apart = 120,
	Where = "Air",
	Night = false,
	Build = function(): Model
		local model = Instance.new("Model")
		local body = part(model, CFrame.new(0, 0, 0), Vector3.new(1.4, 1.4, 2.6), rgb(96, 170, 226))
		part(model, CFrame.new(0, 0.5, -1.5), Vector3.one * 1.3, rgb(250, 248, 240), Enum.PartType.Ball)
		part(model, CFrame.new(-1.7, 0.2, 0) * CFrame.Angles(0, 0, 0.35), Vector3.new(2.6, 0.3, 1.6), rgb(70, 132, 200))
		part(model, CFrame.new(1.7, 0.2, 0) * CFrame.Angles(0, 0, -0.35), Vector3.new(2.6, 0.3, 1.6), rgb(70, 132, 200))
		part(model, CFrame.new(0, 0.5, -2.3), Vector3.new(0.4, 0.4, 0.7), rgb(255, 170, 60))
		model.PrimaryPart = body
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		-- Curious: the nearer the golem, the more of its circle is round the golem instead of round home
		local near = math.clamp(1 - flat(state.Home, golem).Magnitude / 150, 0, 1)
		local share: number = memory.Share or 0
		share += (near - share) * math.min(1, dt * 0.8)
		memory.Share = share
		local middle = state.Home:Lerp(golem + Vector3.new(0, 30 + state.Seed * 30, 0), share * 0.85)
		local turn = state.Clock * (0.7 + state.Seed * 0.5) + state.Seed * 40
		local wide = 16 + state.Seed * 14 + share * 12
		local at = middle
			+ Vector3.new(
				math.cos(turn) * wide,
				math.sin(turn * 2.3) * 3 + math.sin(state.Clock * 11) * 0.5,
				math.sin(turn) * wide
			)
		local ahead = Vector3.new(-math.sin(turn), math.cos(turn * 2.3) * 0.25, math.cos(turn))
		return CFrame.lookAt(at, at + ahead) * CFrame.Angles(0, 0, -0.35)
	end,
}

local Flurry: LifeConfig.Kind = {
	Name = "BlownSnow",
	Most = 12,
	Apart = 70,
	Where = "Air",
	Build = function(): Model
		local model = Instance.new("Model")
		local middle = part(model, CFrame.new(0, 0, 0), Vector3.one * 1.2, SNOW, Enum.PartType.Ball)
		local at = {
			Vector3.new(4, 1.5, -2),
			Vector3.new(-3, -1, 3),
			Vector3.new(1, 3, 5),
			Vector3.new(-5, 2, -4),
			Vector3.new(6, -2, 2),
		}
		for index, offset in at do
			local flake = part(model, CFrame.new(offset), Vector3.one * (0.7 + index * 0.12), SNOW, Enum.PartType.Ball)
			flake.Transparency = 0.15
		end
		model.PrimaryPart = middle
		return model
	end,
	Move = function(state: LifeConfig.State, _dt: number, golem: Vector3): CFrame
		-- Blows 120 studs with the wind, low over the snow, then begins again; a golem in the way makes it swirl round
		local run = (state.Clock * (14 + state.Seed * 10) + state.Seed * 120) % 120 - 60
		local at = state.Home + WIND * run
		at = Vector3.new(
			at.X,
			state.Home.Y
				+ rise(state, at.X, at.Z)
				- 8
				+ state.Seed * 6
				+ math.sin(state.Clock * 1.7 + state.Seed * 9) * 2.5,
			at.Z
		)
		local toGolem = flat(at, golem)
		local spin = state.Clock * 1.4 + state.Seed * 6
		if toGolem.Magnitude < 60 then
			local push = 1 - toGolem.Magnitude / 60
			local side = Vector3.new(-WIND.Z, 0, WIND.X) * (if state.Seed > 0.5 then 1 else -1)
			at += side * push * 34 + Vector3.new(0, push * 22, 0)
			spin += state.Clock * 5 * push
		end
		return CFrame.new(at) * CFrame.Angles(spin * 0.3, spin, 0)
	end,
}

local Climber: LifeConfig.Kind = {
	Name = "LostClimber",
	Most = 8,
	Apart = 150,
	Where = "Ground",
	Build = function(): Model
		local model = Instance.new("Model")
		local body = part(model, CFrame.new(0, 0, 0), Vector3.new(1.2, 1.6, 1), rgb(238, 84, 74))
		part(model, CFrame.new(0, 1.3, 0), Vector3.one * 1.1, rgb(250, 214, 180), Enum.PartType.Ball)
		part(model, CFrame.new(0, 2, 0), Vector3.new(1.2, 0.6, 1.2), rgb(255, 200, 66))
		part(model, CFrame.new(0, 0.2, 0.8), Vector3.new(1, 1.2, 0.7), rgb(132, 90, 62))
		part(model, CFrame.new(0.9, 1.4, 0), Vector3.new(0.2, 3.6, 0.2), rgb(94, 64, 50))
		part(model, CFrame.new(1.6, 2.8, 0), Vector3.new(1.3, 0.8, 0.15), rgb(72, 158, 222))
		model.PrimaryPart = body
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local last: Vector3 = memory.Golem or golem
		local speed = flat(last, golem).Magnitude / math.max(dt, 0.001)
		memory.Golem = golem
		local far = flat(state.Home, golem).Magnitude
		-- How long the golem has stood still nearby
		local still: number = memory.Still or 0
		still = if far < 120 and speed < 4 then still + dt else 0
		memory.Still = still
		local hide: number = memory.Hide or 0
		local wanted = if far < 120 and still < 1.5 then 1 else 0
		hide += (wanted - hide) * math.min(1, dt * 5)
		memory.Hide = hide
		local up = 0.8 - hide * 2.6 -- ducks into the snow up to the hat
		local turn = state.Seed * 6.28
		if far < 120 and still >= 1.5 then
			-- Jumps and waves the flag at the giant
			up += math.abs(math.sin(still * 6)) * 1.6
			local look = flat(state.Home, golem)
			return onGround(state, state.Home.X, state.Home.Z, up, look)
				* CFrame.Angles(0, 0, math.sin(still * 12) * 0.25)
		end
		-- Trudges in a small circle, as the lost do
		local walk = state.Clock * 0.35 + turn
		local x = state.Home.X + math.cos(walk) * 7 * (1 - hide)
		local z = state.Home.Z + math.sin(walk) * 7 * (1 - hide)
		return onGround(
			state,
			x,
			z,
			up + math.abs(math.sin(state.Clock * 5)) * 0.25 * (1 - hide),
			Vector3.new(-math.sin(walk), 0, math.cos(walk))
		)
	end,
}

local Glint: LifeConfig.Kind = {
	Name = "GemGlint",
	Most = 8,
	Apart = 110,
	Where = "Ground",
	Night = true,
	Build = function(): Model
		local model = Instance.new("Model")
		local gem = part(model, CFrame.Angles(0.7, 0, 0.7), Vector3.one * 1.5, rgb(188, 140, 255))
		gem.Material = Enum.Material.Neon
		for index = 1, 3 do
			local turn = index * 2.1
			local spark = part(
				model,
				CFrame.new(math.cos(turn) * 2.6, 0.4 * index - 0.8, math.sin(turn) * 2.6),
				Vector3.one * 0.5,
				rgb(108, 226, 244),
				Enum.PartType.Ball
			)
			spark.Material = Enum.Material.Neon
		end
		model.PrimaryPart = gem
		return model
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		-- Sleeps in the snow; rises and spins when a golem comes close, higher the closer it is
		local memory = state.Memory
		local near = math.clamp(1 - flat(state.Home, golem).Magnitude / 90, 0, 1)
		local lift: number = memory.Lift or 0
		lift += (near - lift) * math.min(1, dt * 1.5)
		memory.Lift = lift
		local up = 0.6 + lift * 14 + math.sin(state.Clock * 2 + state.Seed * 6) * 0.6 * lift
		return CFrame.new(state.Home + Vector3.new(0, up, 0)) * CFrame.Angles(0.7, state.Clock * (0.4 + lift * 3), 0.7)
	end,
}

local life: LifeConfig.Region = {
	Kinds = { Hare, Finch, Flurry, Climber, Glint },
	Sounds = {
		{ Key = "LifeHighWind", Volume = 1, Speed = 1 },
		{ Key = "LifeGust", Volume = 0.9, Speed = 1.1, Every = { 9, 22 } },
		{ Key = "LifeIce", Volume = 0.8, Speed = 1, Every = { 7, 18 } },
		{ Key = "LifeChime", Volume = 0.6, Speed = 1.3, Every = { 14, 34 }, Night = true },
		{ Key = "LifeChirp", Volume = 0.6, Speed = 1.2, Every = { 10, 26 }, Night = false },
	},
}

return life
