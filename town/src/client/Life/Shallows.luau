--!strict
-- Small life of the Coral Shallows: gulls that circle the Wader's head and the harbour in his lee, seals that lie on the
-- skerries and slip into the water when a golem comes, and by day a fishing boat or two under way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET = "WorldShallowsFolk" -- art/world/shallowsfolk.py
local LEVEL = WorldConfig.WaterLevel
local v3 = Vector3.new

-- Round what gulls fly: middle, how far from home they still come to it, how wide the ring is
local HEAD = v3(1129, 128, 2788) -- the Wader's; he looks away from the land
local HARBOUR = v3(952, 34, 2846)
-- The skerries of World/Regions/Shallows: x, z, size
local SKERRIES = {
	{ 1000, 2996, 1.0 },
	{ 1052, 2766, 0.9 },
	{ 640, 2790, 1.1 },
	{ 520, 2700, 0.9 },
	{ 1098, 2500, 1.0 },
}
local ROCK = LEVEL + 1.3 -- the top of them

local function creature(name: string, meshes: { string }, scale: number): Model
	local model = Instance.new("Model")
	model.Name = name
	for index, mesh in meshes do
		local part = Models.Place(model, SET, mesh, CFrame.identity, scale, { Name = "Body" })
		if index == 1 then
			model.PrimaryPart = part
		end
	end
	return model
end

-- A creature is moved by the middle of its first part; this puts its foot at `frame` instead
local function standing(frame: CFrame, mesh: string, scale: number): CFrame
	return frame * CFrame.new(Models.Data(SET, mesh).At * scale)
end

local function flat(vector: Vector3): Vector3
	return v3(vector.X, 0, vector.Z)
end

-- 0..1 of the way in `dt` seconds at this rate
local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * math.clamp(dt, 0, 1))
end

local Gull: LifeConfig.Kind = {
	Name = "Gull",
	Meshes = SET,
	Most = 9,
	Apart = 70,
	Where = "Air",
	Night = false,
	Build = function(): Model
		return creature("Gull", { "Gull" }, 0.7)
	end,
	Move = function(state: LifeConfig.State, _dt: number, _golem: Vector3): CFrame
		local home, seed = state.Home, state.Seed
		local middle, ring = home, 20 + seed * 16
		if flat(home - HEAD).Magnitude < 210 and seed < 0.75 then
			middle, ring = HEAD, 34 + seed * 40
		elseif flat(home - HARBOUR).Magnitude < 150 then
			middle, ring = HARBOUR, 26 + seed * 30
		end
		local way = if seed * 7 % 1 < 0.6 then 1 else -1
		-- Wide rounds with the wings held still, the ring itself wandering a little
		local turn = (state.Clock * 9 / ring + seed * 50) * way
		local wander = v3(math.sin(state.Clock * 0.11 + seed * 20), 0, math.cos(state.Clock * 0.09 + seed * 30)) * 8
		local high = math.sin(state.Clock * 0.23 + seed * 12) * 6 + (seed * 13 % 1) * 14
		local at = middle + wander + v3(math.cos(turn) * ring, high, math.sin(turn) * ring)
		local ahead = v3(-math.sin(turn), 0, math.cos(turn)) * way
		return CFrame.lookAt(at, at + ahead) * CFrame.Angles(0, 0, way * -0.3)
	end,
}

local Seal: LifeConfig.Kind = {
	Name = "Seal",
	Meshes = SET,
	Most = 5,
	Apart = 60,
	Where = "Water",
	Build = function(): Model
		return creature("Seal", { "Seal" }, 1)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		if memory.Rock == nil then
			-- The nearest skerry is its own; two on one rock lie beside each other
			local best, far = nil, 170
			for _, rock in SKERRIES do
				local away = flat(v3(rock[1], 0, rock[2]) - state.Home).Magnitude
				if away < far then
					best, far = rock, away
				end
			end
			local side = (state.Seed - 0.5) * 7
			memory.Rock = if best then v3(best[1] + side, ROCK, best[2] + side * 0.4) else false
			memory.Down = if best then 0 else 1
		end
		local rock: any = memory.Rock
		local near = (flat(golem - (rock or state.Home))).Magnitude
		local down: number = memory.Down
		if rock then
			local want = if near < 75 then 1 else 0
			down += (want - down) * ease(if want == 1 then 2.4 else 0.35, dt)
			memory.Down = down
		end
		-- In the water: slow rounds, only the head and the back out of it
		local turn = state.Clock * 0.3 + state.Seed * 30
		local middle = if rock then rock :: Vector3 else state.Home
		local swim = v3(
			middle.X + math.cos(turn) * 22,
			LEVEL - 1.5 + math.sin(state.Clock * 0.8 + state.Seed * 9) * 0.6,
			middle.Z + math.sin(turn) * 22
		)
		local swimming = CFrame.lookAt(swim, swim + v3(-math.sin(turn), 0.12, math.cos(turn)))
		if not rock then
			return standing(swimming, "Seal", 1)
		end
		local angle = state.Seed * 6.28
		local lie = CFrame.new(rock :: Vector3)
			* CFrame.Angles(math.sin(state.Clock * 0.7 + state.Seed * 9) * 0.02, angle, 0)
		if down < 0.01 then
			return standing(lie, "Seal", 1)
		end
		local slip = lie:Lerp(swimming, down)
		return standing(slip + v3(0, math.sin(down * math.pi) * 1.2, 0), "Seal", 1)
	end,
}

-- A boat of Waderslee under way: slowly round its fishing ground, and rocking
local Boat: LifeConfig.Kind = {
	Name = "Boat",
	Meshes = SET,
	Most = 2,
	Apart = 260,
	Where = "Water",
	Night = false,
	Build = function(): Model
		return creature("Boat", { "Boat", "Mast" }, 1)
	end,
	Move = function(state: LifeConfig.State, _dt: number, _golem: Vector3): CFrame
		local memory = state.Memory
		if memory.Ring == nil then
			-- As wide as there is open water all round
			local ring = 6
			for _, wide in { 30, 22, 14 } do
				local open = true
				for step = 0, 11 do
					local angle = step * math.pi / 6
					local x, z = state.Home.X + math.cos(angle) * wide, state.Home.Z + math.sin(angle) * wide
					if Land.HeightAt(x, z) > LEVEL - 2 then
						open = false
					end
				end
				if open then
					ring = wide
					break
				end
			end
			memory.Ring = ring
		end
		local ring: number = memory.Ring
		local turn = state.Clock * 2.2 / ring + state.Seed * 40
		local clock = state.Clock + state.Seed * 60
		local at = v3(
			state.Home.X + math.cos(turn) * ring,
			LEVEL - 0.9 + math.sin(clock * 0.9) * 0.25,
			state.Home.Z + math.sin(turn) * ring
		)
		local frame = CFrame.lookAt(at, at + v3(-math.sin(turn), 0, math.cos(turn)))
			* CFrame.Angles(math.sin(clock * 1.1) * 0.03, 0, math.sin(clock * 0.8) * 0.06)
		return standing(frame, "Boat", 1)
	end,
}

local Life: LifeConfig.Region = {
	Kinds = { Gull, Seal, Boat },
	Sounds = {
		{ Key = "LifeSurf", Volume = 1, Speed = 1 },
		{ Key = "LifeTrill", Volume = 0.7, Speed = 0.62, Night = false, Every = { 8, 21 } }, -- gulls
		{ Key = "LifeSplash", Volume = 0.6, Speed = 1, Every = { 12, 30 } },
		{ Key = "LifeHum", Volume = 0.7, Speed = 0.8, Night = true }, -- he breathes
	},
}

return Life
