--!strict
-- Kite Morning in the Waking Meadow: seven kites as big as houses rise on their strings all over the meadow, and a
-- long paper dragon swims in a ring above them. A kite whose string a golem comes near flies down to circle its head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)

local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 250)
local GOLD = rgb(255, 204, 80)
local RED = rgb(238, 92, 92)
local WIND = Vector3.new(0.94, 0, 0.34) -- where the tails point

-- { x, z of the peg, height, breadth, colour, colour of the inner diamond }. The first is held by the hamlet.
local KITES: { { any } } = {
	{ 24, 196, 120, 30, RED, WHITE },
	{ 150, 120, 150, 26, rgb(90, 150, 232), GOLD },
	{ -210, 60, 135, 28, GOLD, RED },
	{ 250, -120, 160, 30, rgb(190, 130, 226), WHITE },
	{ -150, -250, 140, 26, rgb(120, 196, 130), GOLD },
	{ 60, -330, 170, 32, rgb(255, 150, 170), WHITE },
	{ -320, -90, 150, 28, rgb(255, 140, 70), rgb(90, 150, 232) },
}
local TAILS = 3
local DRAGON = 13 -- balls of the dragon, head first
local RING, HIGH = 250, 190 -- of the dragon's way round the meadow
local NEAR = 150 -- a golem this near a peg calls the kite down

type Kite = {
	Peg: Vector3,
	At: Vector3,
	Sail: Part,
	Inner: Part,
	String: Part,
	Tails: { Part },
	High: number,
	Wide: number,
	Seed: number,
}
type Show = {
	Kites: { Kite },
	Dragon: { Part },
	Eyes: { Part },
	Play: (key: string, at: Vector3) -> (),
	Clock: number,
	NextSound: number,
}

local shows: { [Folder]: Show } = {}

local function piece(folder: Folder, name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = color
	part.CFrame = CFrame.new(0, -500, 0)
	part.Parent = folder
	return part
end

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ()): ()
	folder:ClearAllChildren()
	local show: Show = { Kites = {}, Dragon = {}, Eyes = {}, Play = play, Clock = 0, NextSound = 0 }
	for index, row in KITES do
		local x, z, wide = row[1] :: number, row[2] :: number, row[4] :: number
		local peg = Vector3.new(x, Land.HeightAt(x, z), z)
		local kite: Kite = {
			Peg = peg,
			At = peg,
			Sail = piece(folder, "Sail", Vector3.new(wide, wide, 0.8), row[5] :: Color3),
			Inner = piece(folder, "Sail", Vector3.new(wide * 0.5, wide * 0.5, 1.2), row[6] :: Color3),
			String = piece(folder, "String", Vector3.new(0.8, 0.8, 1), WHITE),
			Tails = {},
			High = row[3] :: number,
			Wide = wide,
			Seed = index * 1.7,
		}
		for tail = 1, TAILS do
			local color = if tail % 2 == 1 then row[6] :: Color3 else row[5] :: Color3
			table.insert(kite.Tails, piece(folder, "Tail", Vector3.new(wide * 0.3, wide * 0.13, 0.6), color))
		end
		table.insert(show.Kites, kite)
	end
	for index = 1, DRAGON do
		local wide = if index == 1 then 22 else 17 - index * 0.8
		local color = if index == 1 then RED else if index % 2 == 0 then GOLD else RED
		table.insert(show.Dragon, piece(folder, "Dragon", Vector3.one * wide, color, Enum.PartType.Ball))
	end
	for _ = 1, 2 do
		table.insert(show.Eyes, piece(folder, "Eye", Vector3.one * 5, WHITE, Enum.PartType.Ball))
	end
	-- Paper snippets fall from the dragon's tail
	local confetti = Instance.new("ParticleEmitter")
	confetti.Rate = 14
	confetti.Lifetime = NumberRange.new(5, 8)
	confetti.Speed = NumberRange.new(2, 6)
	confetti.SpreadAngle = Vector2.new(180, 180)
	confetti.Acceleration = Vector3.new(3, -5, 1)
	confetti.RotSpeed = NumberRange.new(-180, 180)
	confetti.Size = NumberSequence.new(2.2)
	confetti.Color = ColorSequence.new(GOLD, RED)
	confetti.LightEmission = 0.3
	confetti.Parent = show.Dragon[DRAGON]
	shows[folder] = show
	play("LifeGust", show.Kites[1].Peg)
	play("LifeFlutter", show.Kites[1].Peg)
end

local function step(folder: Folder, share: number, clock: number, golem: Vector3): ()
	local show = shows[folder]
	if show == nil then
		return
	end
	local dt = math.clamp(clock - show.Clock, 0, 0.1)
	show.Clock = clock
	-- Up in the first tenth, one after the other; down again in the last
	local falling = 1 - smooth((share - 0.9) / 0.1)
	local nearest: Kite? = nil
	local nearestGap = math.huge
	for index, kite in show.Kites do
		local lift = smooth((share - (index - 1) * 0.012) / 0.07) * falling
		local sway = Vector3.new(
			math.sin(clock * 0.5 + kite.Seed) * 16,
			math.sin(clock * 0.8 + kite.Seed * 2) * 9,
			math.cos(clock * 0.37 + kite.Seed) * 16
		)
		local target = kite.Peg
			+ Vector3.new(0, 8, 0)
			+ (WIND * kite.High * 0.45 + Vector3.new(0, kite.High, 0) + sway) * lift
		local gap = (Vector3.new(golem.X, kite.Peg.Y, golem.Z) - kite.Peg).Magnitude
		if gap < NEAR and lift > 0.5 then
			-- Comes down to look at the golem and flies rings round its head
			local close = smooth((NEAR - gap) / 60)
			local turn = clock * 0.9 + kite.Seed
			local round = golem + Vector3.new(math.cos(turn) * 34, 46 + math.sin(turn * 2) * 5, math.sin(turn) * 34)
			target = target:Lerp(round, close)
		end
		if gap < nearestGap then
			nearest, nearestGap = kite, gap
		end
		kite.At = kite.At:Lerp(target, 1 - math.exp(-2.2 * dt))
		local at = kite.At
		-- Leans back on the wind and rocks; shown as a diamond
		local roll = math.sin(clock * 1.3 + kite.Seed) * 0.18
		local yaw = math.sin(clock * 0.45 + kite.Seed * 3) * 0.7
		local frame = CFrame.lookAt(at, at + WIND)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(-0.7 * lift, 0, roll + math.pi / 4)
		kite.Sail.CFrame = frame
		kite.Inner.CFrame = frame
		local corner = frame * Vector3.new(-kite.Wide / 2, -kite.Wide / 2, 0)
		for tail, part in kite.Tails do
			local wave = math.sin(clock * 3 - tail * 1.1 + kite.Seed) * kite.Wide * 0.12
			local below = corner
				+ Vector3.new(0, -kite.Wide * 0.3 * tail, 0)
				+ WIND * kite.Wide * 0.16 * tail * lift
				+ Vector3.new(-WIND.Z, 0, WIND.X) * wave
			part.CFrame = CFrame.lookAt(below, below + WIND) * CFrame.Angles(0, 0, wave * 0.1 + tail)
		end
		local long = (at - kite.Peg).Magnitude
		if long > 1 then
			kite.String.Size = Vector3.new(0.8, 0.8, long)
			kite.String.CFrame = CFrame.lookAt(kite.Peg:Lerp(at, 0.5), at, Vector3.xAxis)
		end
	end
	-- The dragon: each ball a little behind the one before it, on a wavy ring
	local rise = smooth(share / 0.12) * falling
	local head: CFrame? = nil
	for index, ball in show.Dragon do
		local turn = clock * 0.16 - (index - 1) * 0.055
		local high = (HIGH + math.sin(turn * 7) * 26) * rise - 40 * (1 - rise)
		local out = RING + math.sin(turn * 3) * 40
		local at = Vector3.new(math.cos(turn) * out, high, math.sin(turn) * out)
		if index == 1 then
			local ahead = clock * 0.16 + 0.03
			local outAhead = RING + math.sin(ahead * 3) * 40
			local to = Vector3.new(math.cos(ahead) * outAhead, high, math.sin(ahead) * outAhead)
			head = CFrame.lookAt(at, to)
		end
		ball.CFrame = CFrame.new(at)
	end
	if head then
		for index, eye in show.Eyes do
			eye.CFrame = head * CFrame.new(if index == 1 then -6 else 6, 6, -6)
		end
	end
	if clock >= show.NextSound and nearest and rise > 0.5 then
		show.NextSound = clock + 7
		show.Play(if nearestGap < NEAR then "LifeChime" else "LifeFlutter", nearest.At)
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
