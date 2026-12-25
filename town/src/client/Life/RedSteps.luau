--!strict
-- Small life of the Red Steps: lizards that sun themselves and dart off, coal beetles that tuck in, sunkites that
-- circle over a walking golem, dust whirls that tag along behind it, and emberflies that come to it at night.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldRedStepsFolk"

local LIZARD_SEES, LIZARD_CALM, LIZARD_RUN, LIZARD_CRAWL, LIZARD_REACH = 48, 95, 60, 7, 70
local BEETLE_SEES, BEETLE_RING, BEETLE_DEEP = 38, 7, 1.7
local KITE_SEES, KITE_RING, KITE_DRIFT, KITE_LIFT = 170, 34, 90, 46
local WHIRL_SEES, WHIRL_KEEPS, WHIRL_REACH, WHIRL_SPEED = 130, 26, 80, 20
local EMBER_SEES, EMBER_REACH = 120, 70

-- One model of art/world/redstepsfolk.py as the whole creature; its middle is where the creature is
local function creature(as: string, name: string, scale: number, clear: number?): Model
	local model = Instance.new("Model")
	model.Name = as
	local foot = CFrame.new(-Models.Data(SET, name).At * scale)
	model.PrimaryPart = Models.Place(model, SET, name, foot, scale, { Name = "Body", Transparency = clear })
	return model
end

-- How high the middle of a model lies above its foot
local function middle(name: string, scale: number): number
	return Models.Data(SET, name).At.Y * scale
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function unit(vector: Vector3, otherwise: Vector3): Vector3
	return if vector.Magnitude > 0.001 then vector.Unit else otherwise
end

-- A frame at `at` on the ground that looks along `way`
local function onGround(at: Vector3, way: Vector3, lift: number): CFrame
	local foot = Vector3.new(at.X, Land.HeightAt(at.X, at.Z) + lift, at.Z)
	return CFrame.lookAt(foot, foot + unit(flat(way), Vector3.zAxis))
end

local function approach(from: Vector3, to: Vector3, step: number): Vector3
	local gap = to - from
	return if gap.Magnitude <= step then to else from + gap.Unit * step
end

local Lizard: LifeConfig.Kind = {
	Name = "SunLizard",
	Meshes = SET,
	Most = 14,
	Apart = 70,
	Where = "Ground",
	Night = false,
	Build = function(): Model
		return creature("SunLizard", "SunLizard", 0.8)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local at: Vector3 = memory.At or state.Home
		local way: Vector3 = memory.Way or Vector3.new(math.cos(state.Seed * 6.3), 0, math.sin(state.Seed * 6.3))
		local gap = flat(at - golem)
		local goal: Vector3, speed = memory.Goal or state.Home, LIZARD_CRAWL
		if gap.Magnitude < LIZARD_SEES then
			-- Off, sideways a little, but never far from the warm stone it lives on
			local away = unit(gap, way) + Vector3.new(way.Z, 0, -way.X) * (state.Seed - 0.5)
			local out = flat(at + unit(away, way) * 40 - state.Home)
			goal = state.Home + (if out.Magnitude > LIZARD_REACH then out.Unit * LIZARD_REACH else out)
			memory.Fled = true
		elseif memory.Fled and flat(state.Home - golem).Magnitude > LIZARD_CALM then
			goal, memory.Fled = state.Home, false
		end
		if memory.Fled then
			speed = LIZARD_RUN
		end
		memory.Goal = goal
		local nextAt = approach(at, Vector3.new(goal.X, at.Y, goal.Z), speed * dt)
		local moved = flat(nextAt - at)
		local wiggle = 0
		if moved.Magnitude > 0.001 then
			way = moved.Unit
			wiggle = math.sin(state.Clock * (if memory.Fled then 30 else 9)) * 0.22
		end
		memory.At, memory.Way = nextAt, way
		-- Sunning: the head comes up now and then
		local bask = if moved.Magnitude > 0.001
			then 0
			else math.max(0, math.sin(state.Clock * 0.9 + state.Seed * 9)) * 0.22
		return onGround(nextAt, way, middle("SunLizard", 0.8)) * CFrame.Angles(bask, wiggle, 0)
	end,
}

local Beetle: LifeConfig.Kind = {
	Name = "CoalBeetle",
	Meshes = SET,
	Most = 8,
	Apart = 110,
	Where = "Ground",
	Build = function(): Model
		return creature("CoalBeetle", "CoalBeetle", 0.9)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local turn: number = memory.Turn or state.Seed * 6.3
		local deep: number = memory.Deep or 0
		local scared = flat(state.At.Position - golem).Magnitude < BEETLE_SEES
		-- Tucks itself half into the ground and waits; pushes on when the giant has gone
		deep = math.clamp(deep + (if scared then 4 else -1.5) * dt, 0, 1)
		if deep <= 0 then
			turn += dt * 0.3
		end
		memory.Turn, memory.Deep = turn, deep
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local frame = onGround(
			state.Home + out * BEETLE_RING,
			Vector3.new(-out.Z, 0, out.X),
			middle("CoalBeetle", 0.9) - deep * BEETLE_DEEP
		)
		return frame * CFrame.Angles(0, 0, if deep > 0 then 0 else math.sin(state.Clock * 7) * 0.08)
	end,
}

local Sunkite: LifeConfig.Kind = {
	Name = "Sunkite",
	Meshes = SET,
	Most = 5,
	Apart = 260,
	Where = "Air",
	Night = false,
	Build = function(): Model
		return creature("Sunkite", "Sunkite", 1)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local centre: Vector3 = memory.Middle or state.Home
		-- Curious: its circle drifts over a golem that walks by, and back home afterwards
		local gap = flat(golem - state.Home)
		local goal = state.Home
		if gap.Magnitude < KITE_SEES then
			goal = state.Home + (if gap.Magnitude > KITE_DRIFT then gap.Unit * KITE_DRIFT else gap)
			goal = Vector3.new(goal.X, math.max(state.Home.Y, golem.Y + KITE_LIFT), goal.Z)
		end
		centre = approach(centre, goal, 14 * dt)
		memory.Middle = centre
		local turn = state.Clock * 0.42 + state.Seed * 6.3
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local at = centre + out * KITE_RING + Vector3.new(0, math.sin(state.Clock * 0.6 + state.Seed * 4) * 3, 0)
		return CFrame.lookAt(at, at + Vector3.new(-out.Z, 0, out.X)) * CFrame.Angles(0, 0, 0.32)
	end,
}

local Whirl: LifeConfig.Kind = {
	Name = "DustWhirl",
	Meshes = SET,
	Most = 5,
	Apart = 220,
	Where = "Ground",
	Night = false,
	Build = function(): Model
		return creature("DustWhirl", "DustWhirl", 1, 0.35)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local at: Vector3 = memory.At or state.Home
		local wander = state.Clock * 0.25 + state.Seed * 6.3
		local goal = state.Home + Vector3.new(math.cos(wander), 0, math.sin(wander * 1.3)) * 18
		local gap = flat(golem - state.Home)
		if gap.Magnitude < WHIRL_SEES then
			-- Tags along a little behind the giant, as far as its own patch of dust goes
			local behind = flat(golem) + unit(flat(at - golem), Vector3.xAxis) * WHIRL_KEEPS
			local out = flat(behind - state.Home)
			goal = state.Home + (if out.Magnitude > WHIRL_REACH then out.Unit * WHIRL_REACH else out)
		end
		at = approach(at, Vector3.new(goal.X, at.Y, goal.Z), WHIRL_SPEED * dt)
		memory.At = at
		local foot = Vector3.new(at.X, Land.HeightAt(at.X, at.Z) + middle("DustWhirl", 1), at.Z)
		return CFrame.new(foot) * CFrame.Angles(0, state.Clock * 5, 0)
	end,
}

local Emberfly: LifeConfig.Kind = {
	Name = "Emberfly",
	Meshes = SET,
	Most = 8,
	Apart = 90,
	Where = "Air",
	Night = true,
	Build = function(): Model
		return creature("Emberfly", "Emberfly", 1)
	end,
	Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
		local memory = state.Memory
		local centre: Vector3 = memory.Middle or state.Home
		-- Comes to the giant like a moth to a lamp, and dances around its shoulders
		local gap = golem - state.Home
		local goal = state.Home
		if flat(gap).Magnitude < EMBER_SEES then
			local toward = gap + Vector3.new(0, 14, 0)
			goal = state.Home + (if toward.Magnitude > EMBER_REACH then toward.Unit * EMBER_REACH else toward)
		end
		centre = approach(centre, goal, 16 * dt)
		memory.Middle = centre
		local clock = state.Clock + state.Seed * 40
		local at = centre + Vector3.new(math.cos(clock * 1.1) * 9, math.sin(clock * 2.3) * 3, math.sin(clock * 0.8) * 9)
		return CFrame.new(at) * CFrame.Angles(0, clock * 1.4, math.sin(clock * 9) * 0.3)
	end,
}

local RedSteps: LifeConfig.Region = {
	Kinds = { Lizard, Beetle, Sunkite, Whirl, Emberfly },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.7, Speed = 0.85 }, -- dry wind over the steps
		{ Key = "LifeHum", Volume = 0.7, Speed = 1.3 }, -- the heat
		{ Key = "LifeCrackle", Volume = 0.8, Speed = 0.8, Every = { 6, 16 } }, -- stone ticking in the sun, kilns
		{ Key = "LifeTick", Volume = 0.7, Speed = 1.5, Night = false, Every = { 8, 22 } }, -- a lizard goes
		{ Key = "LifeGust", Volume = 0.6, Speed = 0.8, Every = { 20, 45 } },
		{ Key = "LifeRumble", Volume = 0.4, Speed = 0.8, Every = { 50, 110 } }, -- a stone lets go, far off
		{ Key = "LifeFlutter", Volume = 0.5, Speed = 0.7, Night = false, Every = { 25, 60 } }, -- a sunkite
		{ Key = "LifeCricket", Volume = 0.8, Speed = 0.8, Night = true, Every = { 4, 11 } },
	},
}

return RedSteps
