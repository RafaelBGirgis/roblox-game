--!strict
-- Morning Song in the Waking Meadow: Old Moss hums in his sleep. With each breath runes glow in the grass round his
-- feet, golden motes climb about him, and larks rise from the meadow and circle over his head until he is quiet again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET = "WorldHomeFolk"
local AWAY = CFrame.new(0, -500, 0)
local MOSS = WorldConfig.OldMoss.Position
local GOLD = Color3.fromRGB(255, 220, 140)

local BREATH = 9 -- seconds from one hum to the next
local HEAD = 58 -- studs from the ground to the middle of his face and the garden on it
local LARKS = 14
local START, OVER = 47, 90 -- where they rise: so far from him; where they circle: so high
local RUNES = { "RuneSleep_glow", "RuneSong_glow", "RuneHill_glow" }
local RUNE_COUNT = 11
local RUNE_FAR = 45
local RUNE_SPREAD = 4.1 -- radians of the ring that the runes take up, open behind him

type Lark = { Body: BasePart, Turn: number, Wide: number, High: number }
type Show = {
	Larks: { Lark },
	Runes: { BasePart },
	Motes: { ParticleEmitter },
	Light: PointLight,
	Play: (key: string, at: Vector3) -> (),
	Hum: number, -- the breath that was heard last
	NextSong: number,
}

local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function onGround(x: number, z: number, above: number): Vector3
	return Vector3.new(x, Land.StandAt(x, z) + above, z)
end

-- An unseen block out of which motes rise slowly
local function motes(folder: Folder, at: Vector3, size: Vector3, speed: number): (Part, ParticleEmitter)
	local cloud = Instance.new("Part")
	cloud.Name = "Motes"
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.CastShadow = false, false, false, false
	cloud.Transparency = 1
	cloud.Size = size
	cloud.CFrame = CFrame.new(at)
	cloud.Parent = folder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(8, 12)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(14, 14)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 1.3),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(GOLD, GOLD)
	emitter.LightEmission = 0.7
	emitter.LightInfluence = 0.2
	emitter.Parent = cloud
	return cloud, emitter
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local _, low = motes(folder, onGround(MOSS.X, MOSS.Z + 8, 2), Vector3.new(84, 1, 74), 7)
	local shoulders, high = motes(folder, onGround(MOSS.X, MOSS.Z, 44), Vector3.new(58, 1, 40), 5)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = shoulders
	local show: Show = {
		Larks = {},
		Runes = {},
		Motes = { low, high },
		Light = light,
		Play = play,
		Hum = -1,
		NextSong = 0,
	}
	for index = 1, LARKS do
		table.insert(show.Larks, {
			Body = Models.Place(folder, SET, "Lark", AWAY, 1.1, { Name = "Lark" }),
			Turn = index / LARKS * math.pi * 2,
			Wide = 30 + (index * 5 % 7) * 1.6,
			High = OVER + (index * 3 % 5) * 2.4,
		})
	end
	for index = 1, RUNE_COUNT do
		-- He looks to +Z; the foot of each rune points away from him, so that one reads it walking up to him
		local angle = ((index - 1) / (RUNE_COUNT - 1) - 0.5) * RUNE_SPREAD
		local at = onGround(MOSS.X + math.sin(angle) * RUNE_FAR, MOSS.Z + math.cos(angle) * RUNE_FAR, 0.25)
		local frame = CFrame.lookAt(at, Vector3.new(MOSS.X, at.Y, MOSS.Z))
		local name = RUNES[1 + index % #RUNES]
		table.insert(show.Runes, Models.Place(folder, SET, name, frame, 1, { Name = "Rune", Transparency = 1 }))
	end
	shows[folder] = show
	play("LifeHum", onGround(MOSS.X, MOSS.Z, HEAD))
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local ending = 1 - smooth((share - 0.88) / 0.12)
	local whole = smooth(share / 0.06) * ending
	-- Swells slowly and dies away slowly, never quite dark in between
	local breath = 0.5 - 0.5 * math.cos(clock / BREATH * math.pi * 2)

	-- The runes wake from the middle outward, and each breath runs through them the same way
	for index, rune in show.Runes do
		local out = math.abs(index - (RUNE_COUNT + 1) / 2)
		local awake = smooth((share - 0.02 - out * 0.012) / 0.05) * ending
		local swell = 0.5 - 0.5 * math.cos((clock / BREATH - out * 0.05) * math.pi * 2)
		rune.Transparency = 1 - awake * (0.3 + 0.65 * swell)
	end
	show.Motes[1].Rate = whole * (5 + 7 * breath)
	show.Motes[2].Rate = whole * (3 + 5 * breath)
	show.Light.Brightness = whole * (0.3 + 0.7 * breath)

	for index, lark in show.Larks do
		local lift = smooth((share - 0.04 - index * 0.007) / 0.12) * ending
		if lift <= 0 then
			Models.Move(lark.Body, AWAY)
			continue
		end
		-- A spiral from the grass up to the ring over his head, and the same way down
		local turn = lark.Turn + clock * 0.32
		local wide = START + (lark.Wide - START) * lift
		local x, z = MOSS.X + math.cos(turn) * wide, MOSS.Z + math.sin(turn) * wide
		local low = Land.StandAt(x, z) + 1
		local sway = math.sin(clock * 0.9 + index * 2.1) * 2.2 * lift
		local at = Vector3.new(x, low + (lark.High - low) * lift + sway, z)
		local way =
			Vector3.new(-math.sin(turn), if share < 0.5 then (1 - lift) * 0.7 else (lift - 1) * 0.3, math.cos(turn))
		-- Beats its wings, then glides a while
		local beat = if math.sin(clock * 1.1 + index * 1.7) > -0.3 then math.sin(clock * 15 + index) * 0.3 else 0
		Models.Move(lark.Body, CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, -0.22 + beat))
	end

	if whole > 0.3 then
		local hum = math.floor(clock / BREATH)
		if hum ~= show.Hum then
			show.Hum = hum
			show.Play("LifeRumble", onGround(MOSS.X, MOSS.Z, HEAD))
		end
		if clock >= show.NextSong then
			-- Not in step with the hum: they answer it
			show.NextSong = clock + 3.4 + (math.floor(clock) % 3) * 0.9
			show.Play("LifeTrill", show.Larks[1 + math.floor(clock) % LARKS].Body.CFrame.Position)
		end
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
