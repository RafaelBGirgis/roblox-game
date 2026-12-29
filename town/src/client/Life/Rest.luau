--!strict
-- Small life of Giants' Rest: red deer that graze in the valley and walk off when a golem comes, rooks that circle over the
-- sleepers, and low mist that lies on the grass and is thickest at dawn. It is quiet here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local LifeConfig = require(ReplicatedStorage.Shared.Config.LifeConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldRestFolk"
local v3 = Vector3.new
local DEER_SCALE = 1.1 -- 3.7 studs at the back; a villager has 2.5
local built = 0

local function creature(name: string, mesh: string, scale: number, tint: Color3?): Model
	local model = Instance.new("Model")
	model.Name = name
	model.PrimaryPart = Models.Place(model, SET, mesh, CFrame.identity, scale, { Name = "Body", Tint = tint })
	return model
end

-- A creature is moved by the middle of its body; this puts its feet at `frame` instead
local function standing(frame: CFrame, mesh: string, scale: number): CFrame
	return frame * CFrame.new(Models.Data(SET, mesh).At * scale)
end

local function flat(from: Vector3, to: Vector3): (Vector3, number)
	local line = v3(to.X - from.X, 0, to.Z - from.Z)
	local far = line.Magnitude
	return if far > 0.01 then line / far else Vector3.xAxis, far
end

-- Deer keep at a distance: they stand and graze until a golem is near, trot off, and come back when it has gone
local function deer(mesh: string, name: string, most: number, apart: number): LifeConfig.Kind
	return {
		Name = name,
		Meshes = SET,
		Most = most,
		Apart = apart,
		Where = "Ground",
		Build = function(): Model
			built += 1
			local tint = if built % 3 == 0 then Color3.fromRGB(236, 224, 214) else nil
			return creature(name, mesh, DEER_SCALE, tint)
		end,
		Move = function(state: LifeConfig.State, dt: number, golem: Vector3): CFrame
			local memory = state.Memory
			local at: Vector3 = memory.At or state.Home
			local away, far = flat(golem, at)
			local goal = state.Home
			if far < 62 then
				goal = at + away * 20
				if (goal - state.Home).Magnitude > 70 then
					goal = at -- far enough from home: it stands and looks
				end
			elseif far < 95 then
				goal = at
			end
			local way, left = flat(at, goal)
			local moving = left > 0.8
			if moving then
				local step = at + way * math.min(left, (if far < 62 then 24 else 7) * dt)
				-- Never into the water or up a rock face
				if Land.WaterAt(step.X, step.Z) == nil and Land.SlopeAt(step.X, step.Z) < 0.7 then
					at = step
				else
					moving = false
				end
			end
			memory.At = at
			local heading: Vector3 = memory.Way or v3(math.cos(state.Seed * 6.28), 0, math.sin(state.Seed * 6.28))
			local want = if moving then way elseif far < 95 then flat(at, golem) else heading
			local turned = heading:Lerp(want, math.min(1, dt * 4))
			heading = if turned.Magnitude > 0.05 then turned.Unit else want
			memory.Way = heading
			local ground = v3(at.X, Land.StandAt(at.X, at.Z), at.Z)
			local bound = if moving and far < 62 then math.abs(math.sin(state.Clock * 7)) * 0.8 else 0
			local frame = CFrame.lookAt(ground + v3(0, bound, 0), ground + v3(heading.X, bound, heading.Z))
			local sway = if moving
				then math.sin(state.Clock * 7) * 0.05
				else math.sin(state.Clock * 0.8 + state.Seed * 9) * 0.015
			return standing(frame * CFrame.Angles(sway, 0, 0), mesh, DEER_SCALE)
		end,
	}
end

local Rook: LifeConfig.Kind = {
	Name = "Rook",
	Meshes = SET,
	Most = 8,
	Apart = 110,
	Where = "Air",
	Night = false,
	Build = function(): Model
		return creature("Rook", "Rook", 1.1)
	end,
	Move = function(state: LifeConfig.State, _dt: number, _golem: Vector3): CFrame
		-- Wide slow rounds; a few strokes of the wings, then it glides
		local side = if state.Seed > 0.5 then 1 else -1
		local turn = state.Seed * 6.28 + state.Clock * 0.32 * side
		local wide = 22 + state.Seed * 18
		local at = state.Home
			+ v3(math.cos(turn) * wide, 26 + math.sin(state.Clock * 0.5 + state.Seed * 7) * 4, math.sin(turn) * wide)
		local way = v3(-math.sin(turn), 0, math.cos(turn)) * side
		local beat = if math.sin(state.Clock * 0.9 + state.Seed * 5) > 0 then math.sin(state.Clock * 13) * 0.22 else 0
		return CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, side * 0.25 + beat)
	end,
}

-- Mist: one unseen block low over the grass that lets go of wide pale puffs
local Mist: LifeConfig.Kind = {
	Name = "Mist",
	Most = 6,
	Apart = 125,
	Where = "Ground",
	Build = function(): Model
		local model = Instance.new("Model")
		model.Name = "Mist"
		local bank = Instance.new("Part")
		bank.Name = "Bank"
		bank.Size = v3(90, 1, 90)
		bank.Transparency = 1
		bank.CastShadow = false
		bank.Parent = model
		model.PrimaryPart = bank
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0.9
		emitter.Lifetime = NumberRange.new(14, 20)
		emitter.Speed = NumberRange.new(0.2, 0.7)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.RotSpeed = NumberRange.new(-3, 3)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 24), NumberSequenceKeypoint.new(1, 38) })
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.86),
			NumberSequenceKeypoint.new(0.7, 0.88),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Color = ColorSequence.new(Color3.fromRGB(240, 230, 222), Color3.fromRGB(240, 230, 222))
		emitter.LightInfluence = 1
		emitter.Parent = bank
		return model
	end,
	Move = function(state: LifeConfig.State, _dt: number, _golem: Vector3): CFrame
		local drift = v3(math.sin(state.Clock * 0.05 + state.Seed * 6) * 12, 3, math.cos(state.Clock * 0.04) * 12)
		return CFrame.new(state.Home + drift)
	end,
}

local Region: LifeConfig.Region = {
	Kinds = { deer("Hind", "Hind", 7, 74), deer("Stag", "Stag", 3, 160), Rook, Mist },
	Sounds = {
		{ Key = "LifeWind", Volume = 0.7, Speed = 0.9 },
		{ Key = "LifeHum", Volume = 0.8, Speed = 1 },
		{ Key = "LifeChirp", Volume = 0.6, Speed = 0.7, Night = false, Every = { 12, 26 } },
		{ Key = "LifeRumble", Volume = 0.4, Speed = 0.8, Every = { 50, 110 } }, -- somebody very big, breathing out
		{ Key = "LifeOwl", Volume = 0.7, Speed = 1, Night = true, Every = { 18, 40 } },
		{ Key = "LifeCricket", Volume = 0.6, Speed = 0.9, Night = true, Every = { 5, 12 } },
	},
}

return table.freeze(Region)
