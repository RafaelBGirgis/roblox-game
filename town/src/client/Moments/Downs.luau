--!strict
-- The Long Breath of the Windy Downs: the Breathing One draws breath, slowly and deeply, and lets it go. Then a wind
-- comes from his mouth, down over the village and out over the wheat: pale streaks low over the land, chaff and seeds
-- that fly before it, and the light of his sign spreads in a ring over the ground. Again and again, until he is calm.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, SIGNS = "WorldDownsFolk", "WorldHomeFolk"
local AWAY = CFrame.new(0, -500, 0)
local UP = Vector3.yAxis
local MOUTH = Vector3.new(-1306, 102, 1328)
local WAY = Vector3.new(-0.27, 0, 0.963).Unit
local SIDE = Vector3.new(-WAY.Z, 0, WAY.X)

local BREATH = 15 -- seconds from one breath to the next
local DRAWN = 0.32 -- share of it in which he draws in
local REACH = 520 -- studs that a breath goes
local SPREAD = 0.62 -- how much broader it gets with each stud
local STREAKS = 26
local SIGN_COUNT = 7
local SIGN_NAMES = { "RuneSong_glow", "RuneHill_glow", "RuneSleep_glow" }
local PALE = Color3.fromRGB(255, 250, 232)
local CHAFF = Color3.fromRGB(240, 206, 130)

type Streak = { Part: BasePart, Across: number, Late: number, High: number }
type Show = {
	Streaks: { Streak },
	Signs: { BasePart },
	Chaff: { ParticleEmitter },
	Light: PointLight,
	Play: (key: string, at: Vector3) -> (),
	Drawn: number, -- the breath whose beginning was heard last
	Blown: number,
}

local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function unseen(folder: Folder, name: string, frame: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
	return part
end

-- Chaff and seeds that fly along WAY
local function chaff(folder: Folder, at: Vector3, wide: number): ParticleEmitter
	local part = unseen(folder, "Chaff", CFrame.lookAt(at, at + WAY), Vector3.new(wide, 10, 2))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(3, 5)
	emitter.Speed = NumberRange.new(34, 52)
	emitter.SpreadAngle = Vector2.new(9, 16)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Acceleration = Vector3.new(0, -1.6, 0)
	emitter.RotSpeed = NumberRange.new(-160, 160)
	emitter.Size = NumberSequence.new(0.55, 0.3)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(CHAFF, PALE)
	emitter.LightInfluence = 0.7
	emitter.Parent = part
	return emitter
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local lamp = unseen(folder, "Mouth", CFrame.new(MOUTH + WAY * 8), Vector3.one)
	local light = Instance.new("PointLight")
	light.Color = PALE
	light.Range = 50
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lamp
	local show: Show = {
		Streaks = {},
		Signs = {},
		Chaff = {},
		Light = light,
		Play = play,
		Drawn = -1,
		Blown = -1,
	}
	for index = 1, STREAKS do
		table.insert(show.Streaks, {
			Part = Models.Place(folder, SET, "BreathStreak", AWAY, 1.5 + index % 4 * 0.35, {
				Name = "Streak",
				Tint = PALE,
				Transparency = 1,
			}),
			Across = ((index * 0.618) % 1 - 0.5) * 2,
			Late = (index * 0.382) % 1 * 0.3,
			High = 3 + index % 5 * 3.5,
		})
	end
	-- His signs in the grass before his face, in a bow
	for index = 1, SIGN_COUNT do
		local angle = ((index - 1) / (SIGN_COUNT - 1) - 0.5) * 1.9
		local out = WAY * math.cos(angle) * 52 + SIDE * math.sin(angle) * 52
		local x, z = MOUTH.X + out.X, MOUTH.Z + out.Z
		local at = Vector3.new(x, Land.StandAt(x, z) + 0.4, z)
		local ahead = Vector3.new(out.X, Land.StandAt(x + out.X * 0.08, z + out.Z * 0.08) + 0.4 - at.Y, out.Z)
		local frame = CFrame.lookAt(at, at - Vector3.new(out.X * 0.08, ahead.Y, out.Z * 0.08))
		local name = SIGN_NAMES[1 + index % #SIGN_NAMES]
		table.insert(show.Signs, Models.Place(folder, SIGNS, name, frame, 1.1, { Name = "Sign", Transparency = 1 }))
	end
	for index, far in { 14, 120, 250 } do
		local at = MOUTH + WAY * far
		local ground = Land.StandAt(at.X, at.Z)
		local y = if index == 1 then MOUTH.Y else ground + 7
		table.insert(show.Chaff, chaff(folder, Vector3.new(at.X, y, at.Z), if index == 1 then 10 else 40 + far * 0.3))
	end
	shows[folder] = show
	play("LifeHum", MOUTH)
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local whole = smooth(share / 0.05) * (1 - smooth((share - 0.9) / 0.1))
	local count = math.floor(clock / BREATH)
	local now = clock / BREATH - count
	local out = math.clamp((now - DRAWN) / (1 - DRAWN), 0, 1) -- 0..1 of breathing out
	if whole > 0.2 then
		if now < DRAWN and show.Drawn ~= count then
			show.Drawn = count
			show.Play("LifeRumble", MOUTH)
		elseif now >= DRAWN and show.Blown ~= count then
			show.Blown = count
			show.Play("LifeGust", MOUTH + WAY * 60)
		end
	end

	for _, streak in show.Streaks do
		local own = (out - streak.Late) / (1 - 0.3)
		if own <= 0 or own >= 1 or whole <= 0 then
			streak.Part.Transparency = 1
			continue
		end
		-- Quick at his lips, slower and broader the further it comes
		local far = REACH * (1 - (1 - own) ^ 1.7)
		local across = streak.Across * (5 + far * SPREAD * 0.5)
		local flat = MOUTH + WAY * far + SIDE * across
		local ground = Land.StandAt(flat.X, flat.Z) + streak.High + math.sin(clock * 1.7 + streak.High) * 1.4
		local sink = smooth(far / 90)
		local at = Vector3.new(flat.X, MOUTH.Y + (ground - MOUTH.Y) * sink, flat.Z)
		local ahead = WAY + SIDE * streak.Across * SPREAD * 0.5 - UP * 0.5 * (1 - sink) * math.min(1, far / 30)
		Models.Move(streak.Part, CFrame.lookAt(at, at + ahead))
		streak.Part.Transparency = 1 - 0.5 * whole * math.sin(math.pi * own) ^ 0.7
	end

	-- The signs wake while he draws breath and fade as he lets it go
	local lit = if now < DRAWN then smooth(now / DRAWN) else 1 - smooth(out / 0.8)
	for index, sign in show.Signs do
		local late = math.abs(index - (SIGN_COUNT + 1) / 2) * 0.08
		sign.Transparency = 1 - whole * math.clamp(lit * 1.3 - late, 0, 0.95)
	end
	show.Light.Brightness = whole * lit * 1.4
	local blow = whole * math.sin(math.pi * out) ^ 0.6
	for index, emitter in show.Chaff do
		emitter.Rate = blow * (if index == 1 then 8 else 26)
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
