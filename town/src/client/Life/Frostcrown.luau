--!strict
-- Small life of the Frostcrown: ibex in small bands on the slopes, that lift their heads, let a golem come close and then
-- climb a little higher; snow hares at the woods; and dry snow that the wind carries over the ridge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldFrostcrownFolk"
local IBEX = 1.15 -- 4.6 studs to the shoulder: a villager reaches to it
local WIND = Vector3.new(0.94, 0, 0.34)
local STEEP = 1.4 -- rise over run where even an ibex turns back

-- One model as the whole creature; its middle is where the creature is
local function creature(name: string, model: string, scale: number): Model
	local made = Instance.new("Model")
	made.Name = name
	local at = Models.Data(SET, model).At
	made.PrimaryPart = Models.Place(made, SET, model, CFrame.new(-at * scale), scale, { Name = "Body" })
	return made
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- With its feet on the ground at (x, z), `up` over it, looking along `way`; the feet follow the slope
local function standing(x: number, z: number, middle: number, up: number, way: Vector3): CFrame
	local ground = Land.StandAt(x, z)
	local look = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	local rise = Land.StandAt(x + look.X * 2, z + look.Z * 2) - Land.StandAt(x - look.X * 2, z - look.Z * 2)
	local at = Vector3.new(x, ground + up, z)
	return CFrame.lookAt(at, at + look)
		* CFrame.Angles(math.atan(math.clamp(rise / 4, -0.8, 0.8)), 0, 0)
		* CFrame.new(0, middle, 0)
end

local function middleOf(model: string, scale: number): number
	return Models.Data(SET, model).At.Y * scale
end

-- Bands: homes lie apart, so each home is a band's place and the animal's own seed says where in it it stands
local function ibex(name: string, model: string, most: number, apart: number): LifeConfig.Kind
	local middle = middleOf(model, IBEX)
	return {
		Name = name,
		Meshes = SET,
		Most = most,
		Apart = apart,
		Where = "Ground",
		Build = function(): Model
			return creature(name, model, IBEX)
		end,
		Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
			local memory = state.Memory
			local x: number, z: number = memory.X or state.Home.X, memory.Z or state.Home.Z
			local way: Vector3 = memory.Way or Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
			local from = Vector3.new(x - golem.X, 0, z - golem.Z)
			local home = flat(state.Home) - Vector3.new(x, 0, z)
			local speed, bound = 0, 0
			local wanted = way
			if from.Magnitude < 58 and home.Magnitude < 60 then
				-- Up the slope and away, in long leaps
				local dx, dz =
					Land.StandAt(x + 4, z) - Land.StandAt(x - 4, z), Land.StandAt(x, z + 4) - Land.StandAt(x, z - 4)
				wanted = (if from.Magnitude > 0.1 then from.Unit else Vector3.xAxis) + Vector3.new(dx, 0, dz) * 0.06
				speed, bound = 30, math.abs(math.sin(state.Clock * 6)) * 2.2
			elseif from.Magnitude < 105 then
				wanted = -from -- stands and looks
			else
				local beat = (state.Clock * 0.12 + state.Seed * 5) % 3
				if beat < 0.8 then
					local turn = math.floor(state.Clock * 0.04 + state.Seed * 5) * 2.4
					wanted = Vector3.new(math.cos(turn), 0, math.sin(turn)) + home * 0.05
					speed = 3.4
				end
			end
			if wanted.Magnitude > 0.01 then
				way = flat(way:Lerp(wanted.Unit, math.min(1, dt * 4)))
				way = if way.Magnitude > 0.01 then way.Unit else wanted.Unit
			end
			local nx, nz = x + way.X * speed * dt, z + way.Z * speed * dt
			if speed > 0 and Land.SlopeAt(nx, nz) < STEEP and Land.WaterAt(nx, nz) == nil then
				x, z = nx, nz
			end
			memory.X, memory.Z, memory.Way = x, z, way
			local step = if speed > 0 and bound == 0 then math.abs(math.sin(state.Clock * 5)) * 0.15 else bound
			return standing(x, z, middle, step, way)
		end,
	}
end

local HARE_MIDDLE = middleOf("SnowHare", 0.62)
local Hare: LifeConfig.Kind = {
	Name = "SnowHare",
	Meshes = SET,
	Most = 8,
	Apart = 95,
	Where = "Ground",
	Build = function(): Model
		return creature("SnowHare", "SnowHare", 0.62)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local x: number, z: number = memory.X or state.Home.X, memory.Z or state.Home.Z
		local way: Vector3 = memory.Way or Vector3.new(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
		local away = Vector3.new(x - golem.X, 0, z - golem.Z)
		local home = flat(state.Home) - Vector3.new(x, 0, z)
		local hop = 0
		if away.Magnitude < 62 and home.Magnitude < 55 then
			way = ((if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) + Vector3.new(
				math.sin(state.Clock * 3 + state.Seed * 9),
				0,
				0
			) * 0.4).Unit
			x += way.X * 42 * dt
			z += way.Z * 42 * dt
			hop = math.abs(math.sin(state.Clock * 9)) * 2
		elseif away.Magnitude < 100 then
			hop = -0.4 -- sits flat in the snow
		else
			local beat = (state.Clock * 0.5 + state.Seed * 7) % 4
			if beat < 1.6 then
				local turn = state.Clock * 0.7 + state.Seed * 20
				way = (Vector3.new(math.cos(turn), 0, math.sin(turn)) + home * 0.04).Unit
				x += way.X * 7 * dt
				z += way.Z * 7 * dt
				hop = math.abs(math.sin(beat * 5.9))
			end
		end
		memory.X, memory.Z, memory.Way = x, z, way
		return standing(x, z, HARE_MIDDLE, hop, way)
	end,
}

local Flurry: LifeConfig.Kind = {
	Name = "Snowflake",
	Meshes = SET,
	Most = 10,
	Apart = 80,
	Where = "Air",
	Build = function(): Model
		return creature("Snowflake", "Snowflake", 1)
	end,
	Move = function(state: LifeConfig.State, _dt: number, golem: Vector3): CFrame
		-- 120 studs with the wind, low over the snow, then again; round a golem in the way
		local run = (state.Clock * (14 + state.Seed * 10) + state.Seed * 120) % 120 - 60
		local at = state.Home + WIND * run
		local low = Land.StandAt(at.X, at.Z) + 4 + state.Seed * 7 + math.sin(state.Clock * 1.7 + state.Seed * 9) * 2
		at = Vector3.new(at.X, math.clamp(low, state.Home.Y - 60, state.Home.Y + 60), at.Z)
		local far = flat(golem - at).Magnitude
		if far < 60 then
			local push = 1 - far / 60
			at += Vector3.new(-WIND.Z, 0, WIND.X) * push * (if state.Seed > 0.5 then 34 else -34)
		end
		local spin = state.Clock * 1.1 + state.Seed * 6
		return CFrame.new(at) * CFrame.Angles(spin * 0.3, spin, 0)
	end,
}

local life: LifeConfig.Region = {
	Kinds = { ibex("Ibex", "Ibex", 6, 115), ibex("IbexGrazing", "IbexGrazing", 5, 130), Hare, Flurry },
	Sounds = {
		{ Key = "LifeHighWind", Volume = 1, Speed = 1 },
		{ Key = "LifeGust", Volume = 0.9, Speed = 1.1, Every = { 9, 22 } },
		{ Key = "LifeIce", Volume = 0.8, Speed = 1, Every = { 7, 18 } },
		{ Key = "LifeChirp", Volume = 0.6, Speed = 1.2, Every = { 10, 26 }, Night = false },
	},
}

return life
