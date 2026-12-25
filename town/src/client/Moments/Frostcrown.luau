--!strict
-- The Long Breath of the Frostcrown: the Snowed-in One sighs in his sleep. Every few seconds warm fog rolls from his mouth
-- over his arm and down into the hollow where the village lies, snow trickles from his brow, and all the runes on him
-- swell with light and fade again as he breathes in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

-- Where he lies: server/World/Places/FrostSleeper
local MOUTH, BROW = Vector3.new(802, 68, 0), Vector3.new(790, 124, -5)
local AHEAD = Vector3.new(-0.8, -0.3, 0.52).Unit
local HOLLOW = Vector3.new(752, 0, 112)
local BREATH = 12 -- seconds
local RUNE = Color3.fromRGB(127, 230, 242)
local FOG = Color3.fromRGB(236, 243, 250)

type Show = {
	Mouth: ParticleEmitter,
	Low: ParticleEmitter,
	Snow: ParticleEmitter,
	Light: PointLight,
	Runes: { BasePart },
	Play: (key: string, at: Vector3) -> (),
	Sigh: number, -- the breath that was heard last
}
local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

-- An unseen block out of which something drifts
local function cloud(folder: Folder, name: string, frame: CFrame, size: Vector3): (Part, ParticleEmitter)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Color = ColorSequence.new(FOG, FOG)
	emitter.LightInfluence = 1
	emitter.Parent = part
	return part, emitter
end

local function sizes(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

local function fading(least: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, least),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- A second skin of light over each rune of his that is there; it swells while he breathes out
local function runes(folder: Folder): { BasePart }
	local list: { BasePart } = {}
	local models: { [string]: string } = { Rune1 = "RuneBrow", Rune2 = "RuneArm" }
	pcall(function()
		local island = workspace:FindFirstChild("Island")
		local him = island and island:FindFirstChild("SnowedInOne", true)
		for name, model in models do
			local cut = him and him:FindFirstChild(name)
			if cut and cut:IsA("BasePart") then
				local light = Models.Place(folder, "WorldFrostcrown", model, CFrame.new(), 1, {
					Name = "Rune",
					Tint = RUNE,
					Transparency = 1,
				})
				light.Material = Enum.Material.Neon
				light.Size = cut.Size * 1.02
				light.CFrame = cut.CFrame + AHEAD * 0.4
				table.insert(list, light)
			end
		end
	end)
	return list
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local lips, mouth = cloud(folder, "Breath", CFrame.lookAt(MOUTH, MOUTH + AHEAD), Vector3.new(22, 5, 2))
	mouth.Lifetime = NumberRange.new(6, 9)
	mouth.Speed = NumberRange.new(14, 22)
	mouth.Drag = 0.35
	mouth.Acceleration = Vector3.new(0, -1.6, 0)
	mouth.SpreadAngle = Vector2.new(16, 10)
	mouth.Size = sizes(5, 26)
	mouth.Transparency = fading(0.55)

	local ground = Vector3.new(HOLLOW.X, Land.StandAt(HOLLOW.X, HOLLOW.Z) + 3, HOLLOW.Z)
	local _, low =
		cloud(folder, "Fog", CFrame.lookAt(ground, ground + Vector3.new(-0.8, 0, 0.6)), Vector3.new(70, 2, 60))
	low.Lifetime = NumberRange.new(8, 11)
	low.Speed = NumberRange.new(2, 4)
	low.SpreadAngle = Vector2.new(30, 4)
	low.Size = sizes(10, 20)
	low.Transparency = fading(0.78)

	local _, snow = cloud(folder, "Trickle", CFrame.lookAt(BROW, BROW - Vector3.yAxis, AHEAD), Vector3.new(60, 6, 1))
	snow.Lifetime = NumberRange.new(4, 6)
	snow.Speed = NumberRange.new(4, 8)
	snow.Acceleration = Vector3.new(-1, -7, 0.6)
	snow.Size = sizes(0.9, 0.5)
	snow.Transparency = fading(0.1)

	local light = Instance.new("PointLight")
	light.Color = RUNE
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lips
	shows[folder] = {
		Mouth = mouth,
		Low = low,
		Snow = snow,
		Light = light,
		Runes = runes(folder),
		Play = play,
		Sigh = -1,
	}
	play("LifeHum", MOUTH)
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local whole = smooth(share / 0.05) * (1 - smooth((share - 0.92) / 0.08))
	local turn = clock / BREATH % 1
	-- Out in the first half of a breath, slowly dying away
	local out = if turn < 0.55 then math.sin(turn / 0.55 * math.pi) else 0
	show.Mouth.Rate = whole * out * 16
	show.Low.Rate = whole * (2 + 4 * out)
	show.Snow.Rate = whole * out * 18
	show.Light.Brightness = whole * (0.2 + 1.2 * out)
	for _, rune in show.Runes do
		rune.Transparency = 1 - whole * (0.25 + 0.7 * out)
	end
	local breath = math.floor(clock / BREATH)
	if breath ~= show.Sigh and whole > 0.3 then
		show.Sigh = breath
		show.Play("LifeRumble", MOUTH)
		show.Play("LifeGust", MOUTH)
	end
end

local function stop(folder: Folder): ()
	shows[folder] = nil
	folder:ClearAllChildren()
end

return {
	Start = start,
	Step = step,
	Stop = stop,
}
