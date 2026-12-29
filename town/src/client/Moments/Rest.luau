--!strict
-- The Hum of Giants' Rest: the four sleepers hum, one after the other across the valley. With each breath the runes on
-- brow and arm light up, the ring of the singing circle answers, and mist rises slowly along the side of the Eldest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local Sleepers = require(ReplicatedStorage.Shared.Config.Areas.RestSleepers)

local v3 = Vector3.new
local SET = "WorldRest"
local BREATH = 9 -- seconds from one hum of a sleeper to his next
local LATER = 1.6 -- seconds by which each hums after the one before
local MOTES = Color3.fromRGB(176, 240, 246)

type Sleeper = { Runes: BasePart, At: Vector3, Hum: number }
type Show = {
	Sleepers: { Sleeper },
	Ring: BasePart,
	Light: PointLight,
	Mist: { ParticleEmitter },
	Motes: ParticleEmitter,
	Play: (key: string, at: Vector3) -> (),
}
local shows: { [Folder]: Show } = {}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function unseen(folder: Folder, frame: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "Air"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
	return part
end

local function air(
	parent: Part,
	size: number,
	clear: number,
	life: number,
	speed: number,
	color: Color3
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(life * 0.7, life)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(16, 16)
	emitter.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(1, size) })
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(color, color)
	emitter.Parent = parent
	return emitter
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local list: { Sleeper } = {}
	for _, one in Sleepers.List do
		local frame = Sleepers.Frame(one)
		-- A hair larger than the runes that are always there, so that these lie on top
		local runes = Models.Place(folder, SET, "SleeperRunes_glow", frame, one.Scale * 1.001, {
			Name = "Runes",
			Tint = Sleepers.Runes,
			Transparency = 1,
		})
		table.insert(list, { Runes = runes, At = (frame * CFrame.new(v3(60, 60, 0) * one.Scale)).Position, Hum = -1 })
	end
	local circle = Sleepers.Circle
	local middle = v3(circle.X, Land.StandAt(circle.X, circle.Z), circle.Z)
	local ring =
		Models.Place(folder, SET, "RingFloor_glow", CFrame.new(middle + v3(0, 0.08, 0)) * CFrame.Angles(0, 0.2, 0), 1, {
			Name = "Ring",
			Tint = Sleepers.Runes,
			Transparency = 1,
		})
	local heart = unseen(folder, CFrame.new(middle + v3(0, 3, 0)), v3(40, 1, 40))
	local light = Instance.new("PointLight")
	light.Color = Sleepers.Runes
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = heart
	local motes = air(heart, 1, 0.2, 9, 5, MOTES)
	motes.LightEmission = 0.8
	-- Two banks of mist along his side
	local eldest = Sleepers.Frame(Sleepers.List[1])
	local mist = {}
	for _, along in { 110, 235 } do
		local at = eldest * v3(along, 0, -78)
		local bank = unseen(folder, CFrame.new(at.X, Land.StandAt(at.X, at.Z) + 3, at.Z), v3(120, 1, 40))
		table.insert(mist, air(bank, 34, 0.82, 16, 1.6, Color3.fromRGB(240, 232, 226)))
	end
	shows[folder] = { Sleepers = list, Ring = ring, Light = light, Mist = mist, Motes = motes, Play = play }
	play("LifeHum", middle)
end

local function step(folder: Folder, share: number, clock: number, _golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local whole = smooth(share / 0.06) * (1 - smooth((share - 0.9) / 0.1))
	local answer = 0
	for index, one in show.Sleepers do
		local own = clock - (index - 1) * LATER
		-- Swells slowly and dies away slowly
		local breath = if own > 0 then 0.5 - 0.5 * math.cos(own / BREATH * math.pi * 2) else 0
		one.Runes.Transparency = 1 - whole * breath
		answer = math.max(answer, breath * (if index == 1 then 1 else 0.6))
		local hum = math.floor(own / BREATH)
		if own > 0 and hum ~= one.Hum and whole > 0.3 then
			one.Hum = hum
			show.Play("LifeRumble", one.At)
		end
	end
	show.Ring.Transparency = 1 - whole * (0.25 + 0.75 * answer)
	show.Light.Brightness = whole * (0.4 + answer)
	show.Motes.Rate = whole * (3 + 6 * answer)
	for _, bank in show.Mist do
		bank.Rate = whole * 2.4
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
