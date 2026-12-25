--!strict
-- The Frog Choir of the Weeping Fen: ten big frogs come up out of Fen Water on their lily pads, one old bass in
-- the middle, and sing a round that a tiny conductor on a reed beats the time to. Every few bars all sing at once and
-- hop. They look at the golem; the ones it comes too near duck under and peek. 46 parts, 4 emitters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local rgb = Color3.fromRGB
local CREAM = rgb(250, 236, 200)
local SKINS = { rgb(120, 200, 96), rgb(84, 190, 150), rgb(170, 206, 84), rgb(110, 206, 126), rgb(140, 214, 130) }
local NOTES = { rgb(255, 128, 148), rgb(255, 214, 84), rgb(178, 136, 240), rgb(120, 200, 240) }
local GOLD = rgb(255, 214, 84)
local STEM = rgb(110, 196, 110)
local SET = "WorldFenFolk" -- art/world/fenfolk.py; its frog is 5 in radius
local KIT = "WorldHomeFolk"
local TINY = 2.3 -- how big the conductor is

local MIDDLE = Vector3.new(-1085, 0, 392) -- the broad water south-east of the waystone
local ALONG = Vector3.new(0.77, 0, -0.64) -- the way the water runs there
local FRONT = Vector3.new(-0.64, 0, -0.77) -- where the choir looks: to the waystone and Puddleby
local BEAT = 0.45 -- seconds for one step of the song
local BAR = 16 -- steps; on the last two all sing at once
local SHY = 34 -- studs from a golem at which a frog ducks under

-- { along, back, radius } from the middle: the old bass at the back, one small soloist in front
local SEATS = {
	{ 0, 14, 13.75 },
	{ -24, 6, 9.375 },
	{ 24, 6, 9.375 },
	{ -44, -6, 7.5 },
	{ 44, -6, 7.5 },
	{ -13, -12, 6.25 },
	{ 13, -12, 6.25 },
	{ -30, -22, 5 },
	{ 30, -22, 5 },
	{ 0, -31, 3.75 },
}

type Frog = {
	Foot: Vector3, -- on the water, or on the ground where there is none
	Radius: number,
	Voice: number, -- which steps of the bar are its own
	Pad: BasePart,
	Body: BasePart,
	Face: BasePart,
	Throat: BasePart,
	Notes: ParticleEmitter?,
	Sang: boolean,
	Down: number, -- 0..1: how far it has ducked under
}
type Choir = {
	Frogs: { Frog },
	Perch: Vector3,
	Conductor: { BasePart }, -- body, head and hat
	Stand: { BasePart }, -- the reed and the leaf it stands on
	Baton: BasePart,
	Play: (key: string, at: Vector3) -> (),
	Step: number,
	Clock: number,
}

local choirs: { [Folder]: Choir } = setmetatable({}, { __mode = "k" }) :: any

local AWAY = CFrame.new(MIDDLE - Vector3.new(0, 200, 0))

local function piece(folder: Folder, set: string, name: string, scale: number | Vector3, tint: Color3?): BasePart
	return Models.Place(folder, set, name, AWAY, scale, { Tint = tint })
end

local function footAt(along: number, back: number): Vector3
	local at = MIDDLE + ALONG * along - FRONT * back
	local x, z = at.X, at.Z
	local water = Land.WaterAt(x, z)
	return Vector3.new(x, if water then water else Land.HeightAt(x, z), z)
end

local function ease(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Bubbles of sound that rise from the biggest singers.
local function notes(body: BasePart, color: Color3, radius: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = 5
	emitter.Color = ColorSequence.new(color, color)
	emitter.LightEmission = 0.7
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.12),
		NumberSequenceKeypoint.new(0.3, radius * 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(2.5, 4)
	emitter.Speed = NumberRange.new(radius * 0.9, radius * 1.5)
	emitter.SpreadAngle = Vector2.new(24, 24)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, 2, 0)
	emitter.Parent = body
	return emitter
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	folder:ClearAllChildren()
	local frogs: { Frog } = {}
	for index, seat in SEATS do
		local radius = seat[3]
		local skin = SKINS[1 + (index - 1) % #SKINS]
		local body = piece(folder, SET, "FrogSkin", radius / 5, skin)
		local frog: Frog = {
			Foot = footAt(seat[1], seat[2]),
			Radius = radius,
			Voice = (index * 3) % 7,
			Pad = piece(folder, SET, "Pad", radius * 0.344),
			Body = body,
			Face = piece(folder, SET, "FrogFace", radius / 5),
			Throat = piece(folder, "WorldFen", "Blob", radius * 0.35, CREAM),
			Notes = if index <= 4 then notes(body, NOTES[index], radius) else nil,
			Sang = false,
			Down = 1,
		}
		table.insert(frogs, frog)
	end
	-- the conductor: one of the tiny people on a tall reed in front of them all, with a baton
	local perch = footAt(0, -46) + Vector3.new(0, 13, 0)
	local conductor = {
		piece(folder, KIT, "FolkC", TINY, NOTES[3]),
		piece(folder, KIT, "Head", TINY, rgb(255, 222, 186)),
		piece(folder, SET, "RainHat", TINY, NOTES[1]),
	}
	choirs[folder] = {
		Frogs = frogs,
		Perch = perch,
		Conductor = conductor,
		Stand = {
			piece(folder, KIT, "Pole", Vector3.new(4, 2, 4), STEM),
			piece(folder, SET, "Pad", 0.5),
		},
		Baton = piece(folder, KIT, "Pole", Vector3.new(0.9, 0.42, 0.9), GOLD),
		Play = play,
		Step = -1,
		Clock = 0,
	}
	play("LifeSplash", frogs[1].Foot)
end

-- Is this step of the bar one that the frog sings on? The big ones sing seldom and long, the small ones often.
local function sings(frog: Frog, beat: number): boolean
	local inBar = beat % BAR
	if inBar >= BAR - 2 then
		return true
	elseif frog.Radius > 12 then
		return inBar % 8 < 2
	end
	return (inBar + frog.Voice) % (if frog.Radius > 6 then 6 else 4) == 0
end

local function step(folder: Folder, share: number, clock: number, golem: Vector3)
	local choir = choirs[folder]
	if choir == nil then
		return
	end
	local dt = math.clamp(clock - choir.Clock, 0, 0.1)
	choir.Clock = clock
	-- they come up one after the other when it begins, and go under together when it is over
	local leaving = ease((1 - share) * 12)
	local beat = math.floor(clock / BEAT)
	local within = clock / BEAT - beat -- 0..1 of this step
	local together = beat % BAR >= BAR - 2
	local fresh = beat ~= choir.Step
	choir.Step = beat
	local sounds = 0

	for index, frog in choir.Frogs do
		local up = math.min(ease(share * 40 - (index - 1) * 0.25), leaving)
		local away = Vector3.new(golem.X - frog.Foot.X, 0, golem.Z - frog.Foot.Z)
		local shy = up > 0.9 and away.Magnitude < SHY + frog.Radius
		frog.Down = math.clamp(frog.Down + (if shy or up < 0.05 then dt * 4 else -dt * 2.5), 0, 1)
		local out = math.min(up, 1 - ease(frog.Down) * 0.82) -- ducked, the eyes still look out
		local singing = out > 0.8 and sings(frog, beat)
		local radius = frog.Radius

		local swell = if singing then math.sin(math.min(within * 1.25, 1) * math.pi) else 0
		local hop = if singing and together then math.abs(math.sin(within * math.pi)) * radius * 0.7 else 0
		local facing = if away.Magnitude > 1 then math.atan2(-away.X, -away.Z) else 0
		local sway = math.sin(clock * 1.3 + index) * 0.06
		local seat = CFrame.new(frog.Foot + Vector3.new(0, (out - 1) * radius * 2.1 + hop, 0))
			* CFrame.Angles(0, facing, 0)
			* CFrame.Angles(swell * -0.16, 0, sway)

		Models.Move(
			frog.Pad,
			CFrame.new(frog.Foot + Vector3.new(0, 0.1 - (1 - up) * 3, 0)) * CFrame.Angles(0, index * 2.4, 0)
		)
		Models.Move(frog.Body, seat)
		Models.Move(frog.Face, seat)
		frog.Throat.Size = Models.Data("WorldFen", "Blob").Size * radius * (0.35 + swell * 0.36)
		Models.Move(frog.Throat, seat * CFrame.new(0, radius * 0.62, -radius * (0.5 + swell * 0.42)))
		if frog.Notes then
			frog.Notes.Enabled = singing
		end
		if fresh and singing and not frog.Sang and sounds < 2 then
			sounds += 1
			choir.Play(if radius > 6 then "LifeCroak" else "LifeTrill", frog.Foot)
		end
		if fresh then
			frog.Sang = singing
		end
	end
	if fresh and together and beat % BAR == BAR - 2 and leaving > 0.5 then
		choir.Play("LifeBell", choir.Frogs[1].Foot)
	end

	-- the conductor looks at his choir, beats the time, and bows to a golem that comes to listen
	local near = (Vector3.new(golem.X, choir.Perch.Y, golem.Z) - choir.Perch).Magnitude < 90
	local look = if near then Vector3.new(golem.X, choir.Perch.Y, golem.Z) else choir.Perch - FRONT * 40
	local stand = CFrame.lookAt(choir.Perch, look) * CFrame.Angles(if near then -0.25 else 0, 0, 0)
	local rise = (leaving - 1) * 30
	local lift = CFrame.new(0, rise, 0)
	Models.Move(choir.Stand[1], CFrame.new(choir.Perch + Vector3.new(0, rise - 16, 0)))
	Models.Move(choir.Stand[2], CFrame.new(choir.Perch + Vector3.new(0, rise - 0.2, 0)))
	Models.Move(choir.Conductor[1], stand * lift)
	Models.Move(choir.Conductor[2], stand * lift * CFrame.new(0, 1.25 * TINY, 0))
	Models.Move(choir.Conductor[3], stand * lift * CFrame.new(0, 1.4 * TINY, 0))
	local wave = math.sin(within * math.pi * 2) * (if together then 1.2 else 0.6)
	-- in the raised hand
	Models.Move(
		choir.Baton,
		stand * lift * CFrame.new(-0.36 * TINY, 1.3 * TINY, 0) * CFrame.Angles(-0.3, 0, 0.6 - wave)
	)
end

local function stop(folder: Folder)
	choirs[folder] = nil
	folder:ClearAllChildren()
end

return {
	Start = start,
	Step = step,
	Stop = stop,
}
