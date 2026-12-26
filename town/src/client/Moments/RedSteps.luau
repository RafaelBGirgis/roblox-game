--!strict
-- The Ember's Sigh: the fire in his chest flares with every slow breath, smoke rolls from his shoulders and sparks rise over
-- the land. People of Emberfoot come up with a small fire of their own and sit at his feet until he sleeps quietly again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Ember = require(ReplicatedStorage.Shared.Config.Areas.RedEmber)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, FOLK, SHARED = "WorldRedSteps", "WorldRedStepsFolk", "WorldHomeFolk"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
local BREATH = 8 -- seconds
local MANY, FIRES = 9, 3 -- people, fires between them
local CIRCLE, ROUND = 88, 15 -- studs from his soles to the middle of their half circle, and how wide it is

local rgb = Color3.fromRGB
local HOT, FIRE = rgb(255, 208, 120), rgb(255, 104, 36)
local CLOTHES = { rgb(172, 92, 66), rgb(198, 154, 82), rgb(98, 122, 136), rgb(206, 182, 146) }
local CLOTHS = { rgb(236, 217, 180), rgb(140, 72, 56), rgb(112, 124, 122) }

type Flame = { Part: BasePart, Size: Vector3, Foot: CFrame }
type Show = {
	Heart: BasePart,
	Light: PointLight,
	Sparks: { ParticleEmitter },
	Smoke: { ParticleEmitter },
	Flames: { Flame },
	Breaths: number,
	Play: (key: string, at: Vector3) -> (),
}
local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function on(x: number, y: number, z: number): Vector3
	return (Ember.Frame * CFrame.new(Vector3.new(x, y, z) * Ember.Size)).Position
end

local function unseen(folder: Folder, at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "Air"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Parent = folder
	return part
end

local function sparks(folder: Folder, at: Vector3, size: Vector3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(5, 9)
	emitter.Speed = NumberRange.new(9, 20)
	emitter.SpreadAngle = Vector2.new(24, 24)
	emitter.Acceleration = Vector3.new(1.6, 0.6, 1)
	emitter.Drag = 0.25
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(HOT, FIRE)
	emitter.Size = NumberSequence.new(1.3, 0.2)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Parent = unseen(folder, at, size)
	return emitter
end

local function smoke(folder: Folder, at: Vector3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(9, 13)
	emitter.Speed = NumberRange.new(9, 13)
	emitter.SpreadAngle = Vector2.new(9, 9)
	emitter.Acceleration = Vector3.new(0.9, 0, -0.4)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-10, 10)
	emitter.Color = ColorSequence.new(rgb(226, 160, 128), rgb(228, 214, 204))
	emitter.Size = NumberSequence.new(9, 40)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = unseen(folder, at, Vector3.new(8, 1, 8))
	return emitter
end

local function ground(at: Vector3): Vector3
	return Vector3.new(at.X, Land.StandAt(at.X, at.Z), at.Z)
end

-- They sit in a half circle that is open towards him
local function gathering(folder: Folder): { Flame }
	local middle = Ember.Place + Ember.Looks * CIRCLE
	local side = Vector3.new(-Ember.Looks.Z, 0, Ember.Looks.X)
	local scale = 2.5 / 1.6
	for index = 1, MANY do
		local turn = math.rad(12 + (index - 1) / (MANY - 1) * 156)
		local out = ROUND + (index % 3) * 1.8
		local foot = ground(middle + side * math.cos(turn) * out + Ember.Looks * math.sin(turn) * out)
		local frame = CFrame.lookAt(foot, Vector3.new(Ember.Place.X, foot.Y, Ember.Place.Z))
		local who = HamletKit.Folk(folder, frame, CLOTHES[1 + index % #CLOTHES], { Height = 2.5 })
		Models.Place(who, FOLK, "HeadScarf", frame * CFrame.new(0, 1.25 * scale, 0), scale, {
			Tint = CLOTHS[1 + index % #CLOTHS],
			Name = "Scarf",
		})
	end
	local flames: { Flame } = {}
	for index = 1, FIRES do
		local foot = CFrame.new(ground(middle + side * (index - 2) * 8 + Ember.Looks * (if index == 2 then 5 else 1)))
		Models.Place(folder, SHARED, "LogPile", foot, 0.4, { Name = "Wood" })
		local flame = Models.Place(folder, SET, "Flame_glow", foot * CFrame.new(0, 0.7, 0), 0.5, { Name = "Fire" })
		flames[index] = { Part = flame, Size = flame.Size, Foot = foot * CFrame.new(0, 0.7, 0) }
	end
	return flames
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	folder:ClearAllChildren()
	-- A hair larger than the fire that is always there, so that it lies on top
	local heart = Models.Place(folder, SET, "EmberHeart_glow", Ember.Frame, Ember.Size * 1.004, {
		Name = "Heart",
		Transparency = 1,
	})
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = unseen(folder, on(0, 90, -62), Vector3.one)
	shows[folder] = {
		Heart = heart,
		Light = light,
		Sparks = {
			sparks(folder, on(0, 100, -40), Vector3.new(44, 24, 10)),
			sparks(folder, on(0, 150, 10), Vector3.new(80, 2, 24)),
		},
		Smoke = { smoke(folder, on(-40, 134, 6)), smoke(folder, on(36, 134, 10)) },
		Flames = gathering(folder),
		Breaths = -1,
		Play = play,
	}
	play("LifeRumble", on(0, 90, -40))
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3)
	local show = shows[folder]
	if show == nil then
		return
	end
	local whole = smooth(share / 0.05) * (1 - smooth((share - 0.92) / 0.08))
	-- Fast in, slowly out
	local phase = clock / BREATH % 1
	local breath = if phase < 0.3 then smooth(phase / 0.3) else 1 - smooth((phase - 0.3) / 0.7)
	show.Heart.Transparency = 1 - whole * breath
	show.Light.Brightness = whole * 3 * breath
	for _, emitter in show.Sparks do
		emitter.Rate = whole * (3 + 26 * breath)
	end
	for _, emitter in show.Smoke do
		emitter.Rate = whole * (1 + 3 * breath)
	end
	for index, flame in show.Flames do
		local flicker = 1 + 0.12 * math.sin(clock * 9 + index * 2) + 0.08 * math.sin(clock * 23 + index)
		local high = math.max(0.05, whole * flicker)
		flame.Part.Size = flame.Size * Vector3.new(high ^ 0.5, high, high ^ 0.5)
		flame.Part.CFrame = flame.Foot * CFrame.new(0, flame.Part.Size.Y / 2, 0)
	end
	local count = math.floor(clock / BREATH)
	if count ~= show.Breaths and whole > 0.2 then
		show.Breaths = count
		show.Play("LifeRumble", on(0, 90, -40))
		show.Play("LifeCrackle", on(0, 90, -40))
	end
end

local function stop(folder: Folder)
	shows[folder] = nil
	folder:ClearAllChildren()
end

return { Start = start, Step = step, Stop = stop }
