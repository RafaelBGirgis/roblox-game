--!strict
-- Small life of the Red Steps: herds of wild goats that browse among the thorns and spring away from a golem, and here and
-- there a hawk that hangs on the warm air over the cliffs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldRedStepsFolk"
local GOAT, HAWK = 1.05, 1.5 -- sizes: a goat is 3.4 studs at the back, a villager 2.5
local HERD = 104 -- studs between the middles of two herds
local SHY, CALM, FLIGHT = 58, 92, 74 -- they run from this near, come back from that far, and never run farther
local WALK, RUN = 4.5, 27
local RING, DRIFT = 38, 0.24 -- a hawk's circle and its turns a second (radians)
local COATS = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 104, 80), Color3.fromRGB(255, 236, 214) }
local built = 0

local function creature(name: string, mesh: string, scale: number, tint: Color3?): Model
	local model = Instance.new("Model")
	model.Name = name
	model.PrimaryPart = Models.Place(model, SET, mesh, CFrame.identity, scale, { Name = "Body", Tint = tint })
	return model
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function walkable(x: number, z: number): boolean
	return Land.HeightAt(x, z) > 3 and Land.SlopeAt(x, z) < 0.55
end

-- Goats that live near each other keep together: each has its own place round the middle of the herd
local function pasture(state: LifeConfig.State): Vector3
	local home = state.Home
	local x, z = math.round(home.X / HERD) * HERD, math.round(home.Z / HERD) * HERD
	local turn, out = state.Seed * 40, 6 + state.Seed * 13
	x += math.cos(turn) * out
	z += math.sin(turn) * out
	return if walkable(x, z) then Vector3.new(x, 0, z) else flat(home)
end

-- `mesh` is how it stands: with its head up, or browsing
local function goat(name: string, mesh: string, most: number, apart: number): LifeConfig.Kind
	return {
		Name = name,
		Meshes = SET,
		Most = most,
		Apart = apart,
		Where = "Ground",
		Build = function(): Model
			built += 1
			return creature(name, mesh, GOAT, COATS[1 + built % #COATS])
		end,
		Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
			local memory = state.Memory
			local middle: Vector3 = memory.Middle or pasture(state)
			memory.Middle = middle
			local at: Vector3 = memory.At or middle
			local way: Vector3 = memory.Way or Vector3.new(math.cos(state.Seed * 6.3), 0, math.sin(state.Seed * 6.3))
			local gap = flat(at - golem)
			-- A few steps to the next bush, now and then
			local turn = math.floor(state.Clock / 11 + state.Seed * 5) * 2.4 + state.Seed * 6.3
			local goal, speed = middle + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 5, WALK
			if gap.Magnitude < SHY then
				memory.Fled = true
			elseif gap.Magnitude > CALM then
				memory.Fled = nil
			end
			if memory.Fled then
				local away = if gap.Magnitude > 0.1 then gap.Unit else way
				goal, speed = if gap.Magnitude < SHY then at + away * 16 else at, RUN
				if (goal - middle).Magnitude > FLIGHT then
					goal = at
				end
			end
			local left = goal - at
			local hop = 0
			if left.Magnitude > 0.6 then
				local ahead = at + left.Unit * math.min(left.Magnitude, speed * dt)
				if walkable(ahead.X, ahead.Z) then
					at, way = ahead, way:Lerp(left.Unit, math.min(1, dt * 7))
					hop = math.abs(math.sin(state.Clock * (if memory.Fled then 11 else 5)))
						* (if memory.Fled then 1.3 else 0.12)
				end
			end
			memory.At, memory.Way = at, way
			local foot = Vector3.new(at.X, Land.StandAt(at.X, at.Z) + hop, at.Z)
			local look: Vector3 = if way and way.Magnitude > 0.01 then way else Vector3.zAxis
			return CFrame.lookAt(foot, foot + look) * CFrame.new(Models.Data(SET, mesh).At * GOAT)
		end,
	}
end

local Hawk: LifeConfig.Kind = {
	Name = "Hawk",
	Meshes = SET,
	Most = 2,
	Apart = 340,
	Where = "Air",
	Night = false,
	Build = function(): Model
		return creature("Hawk", "Hawk", HAWK)
	end,
	Move = function(state: LifeConfig.State, _dt: number, _golem: Vector3): CFrame
		local turn = state.Clock * DRIFT + state.Seed * 6.3
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local high = 26 + math.sin(state.Clock * 0.2 + state.Seed * 4) * 6
		local at = state.Home + out * RING + Vector3.new(0, high, 0)
		return CFrame.lookAt(at, at + Vector3.new(-out.Z, 0, out.X)) * CFrame.Angles(0, 0, -0.35)
	end,
}

local RedSteps: LifeConfig.Region = {
	Kinds = { goat("Goat", "Goat", 5, 58), goat("GoatBrowsing", "GoatGrazing", 7, 46), Hawk },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.7, Speed = 0.85 }, -- dry wind over the steps
		{ Key = "LifeHum", Volume = 0.6, Speed = 0.8 }, -- his fire
		{ Key = "LifeCrackle", Volume = 0.8, Speed = 0.8, Every = { 6, 16 } }, -- embers, kilns
		{ Key = "LifeKnock", Volume = 0.4, Speed = 1.2, Night = false, Every = { 14, 34 } }, -- hooves on rock
		{ Key = "LifeGust", Volume = 0.6, Speed = 0.8, Every = { 20, 45 } },
		{ Key = "LifeRumble", Volume = 0.35, Speed = 0.7, Every = { 40, 90 } }, -- he turns in his sleep
		{ Key = "LifeCricket", Volume = 0.7, Speed = 0.8, Night = true, Every = { 4, 11 } },
	},
}

return RedSteps
