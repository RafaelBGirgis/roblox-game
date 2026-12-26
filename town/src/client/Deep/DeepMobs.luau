--!strict
-- The creatures of the Deep on this screen: where the server says they are, a moment late so that they glide, with
-- walking, winding up, striking and falling apart played on their pieces. Decides nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local Feel = require(Shared.Config.Deep.Feel)

local AreaTypes = require(script.Parent.Areas.AreaTypes)
local DeepAreas = require(script.Parent.DeepAreas)
local DeepModels = require(script.Parent.DeepModels)
local DeepSight = require(script.Parent.DeepSight)

local LATE = 0.12
local FLASH = 0.09
local BAR_SECONDS = 4
local FALL_SECONDS = 0.75
local PARK = CFrame.new(0, 9000, 0)
local WHITE = Color3.new(1, 1, 1)
local HOT = Color3.fromRGB(255, 96, 40) -- it glows up before it strikes
local HEATS = 4 -- so many steps of that
local MOST_SPARE = 4 -- of each kind, kept for the next one

type Body = {
	Parts: { BasePart },
	Offsets: { CFrame },
	Colors: { Color3 },
	Roles: { string },
	Pivots: { [string]: Vector3 },
	Clear: number, -- how see-through, while it stands before the hero
}
type Bar = { Gui: BillboardGui, Fill: Frame }
type Shown = {
	Id: number,
	Kind: string,
	Look: string, -- the kind, or "Hidden"
	Body: Body,
	Bar: Bar?,
	BarUntil: number,
	-- the last two places
	FromX: number,
	FromZ: number,
	FromAngle: number,
	FromAt: number,
	ToX: number,
	ToZ: number,
	ToAngle: number,
	ToAt: number,
	X: number,
	Z: number,
	Angle: number,
	State: string,
	Health: number,
	Stride: number,
	Speed: number,
	Born: number, -- when it began to come out of the ground
	BornFor: number,
	Attack: string?,
	AttackAt: number, -- when it was announced
	AttackFor: number,
	HitAt: number,
	HitWay: Vector3, -- the last blow of a hero, flat
	HitBig: boolean,
	StopUntil: number,
	Tint: number, -- how it is painted now: -1 is white, else steps of heat
	Furious: boolean,
	Blink: number,
	Phase: number,
	Faded: number, -- 0..1
}
type Falling = {
	Look: string,
	Body: Body,
	Frames: { CFrame },
	Speeds: { Vector3 },
	Spins: { Vector3 },
	Began: number,
	Ground: number,
}

local TALL = 3 -- times its radius

local DeepMobs = {}

local folder: Folder? = nil
local level = 0
local shown: { [number]: Shown } = {}
local falling: { Falling } = {}
local spare: { [string]: { Body } } = {}
local random = Random.new()
local moving: { BasePart } = {}
local frames: { CFrame } = {}

local function rockOf(): Color3
	return if level > 0 then DeepConfig.Levels[level].Rock else DeepConfig.Camp.Rock
end

-- Bodies --------------------------------------------------------------------------------------------------------------

local function takeBody(look: string): Body
	local list = spare[look]
	local old = if list then table.remove(list) else nil
	if old then
		return old
	end
	local home = folder
	if home == nil then
		local fresh = Instance.new("Folder")
		fresh.Name = "DeepMobs"
		fresh.Parent = workspace
		home, folder = fresh, fresh
	end
	local model = DeepAreas.Mob(level, look, rockOf())
	local body: Body = { Parts = {}, Offsets = {}, Colors = {}, Roles = {}, Pivots = model.Pivots, Clear = 0 }
	for index, piece in model.Pieces do
		body.Parts[index] = DeepModels.Make(piece, PARK, home)
		body.Offsets[index] = piece.At
		body.Colors[index] = piece.Color
		body.Roles[index] = piece.Role or "Body"
	end
	return body
end

-- `tint`: -1 white, 0 its own colours, up to HEATS as hot as just before a blow
local function paint(body: Body, tint: number)
	for index, part in body.Parts do
		local own = body.Colors[index]
		part.Color = if tint < 0
			then own:Lerp(WHITE, 0.8)
			elseif tint > 0 then own:Lerp(HOT, tint / HEATS * 0.62)
			else own
	end
end

local function setClear(body: Body, clear: number)
	if body.Clear ~= clear then
		body.Clear = clear
		for _, part in body.Parts do
			part.LocalTransparencyModifier = clear
		end
	end
end

local function giveBody(look: string, body: Body)
	setClear(body, 0)
	local list = spare[look]
	if list == nil then
		list = {}
		spare[look] = list
	end
	if #list >= MOST_SPARE then
		for _, part in body.Parts do
			part:Destroy()
		end
		return
	end
	paint(body, 0)
	for _, part in body.Parts do
		part.CFrame = PARK
	end
	table.insert(list, body)
end

local function dropBar(mob: Shown)
	if mob.Bar then
		mob.Bar.Gui:Destroy()
		mob.Bar = nil
	end
end

local function showBar(mob: Shown, share: number, now: number)
	local config = DeepConfig.Mobs[mob.Kind]
	if config.Boss then
		return -- its bar is on the screen
	end
	mob.BarUntil = now + BAR_SECONDS
	local bar = mob.Bar
	if bar == nil then
		local gui = Instance.new("BillboardGui")
		gui.Name = "Health"
		gui.Size = UDim2.fromScale(math.max(9, config.Radius * 1.7), 1.7)
		gui.StudsOffsetWorldSpace = Vector3.new(0, config.Height * 0.65 + 4, 0)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(44, 30, 26)
		back.BorderSizePixel = 0
		back.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = back
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.AnchorPoint = Vector2.new(0, 0.5)
		fill.Position = UDim2.fromScale(0.02, 0.5)
		fill.BackgroundColor3 = Color3.fromRGB(240, 92, 74)
		fill.BorderSizePixel = 0
		fill.Parent = back
		round:Clone().Parent = fill
		gui.Adornee = mob.Body.Parts[1]
		gui.Parent = mob.Body.Parts[1]
		bar = { Gui = gui, Fill = fill }
		mob.Bar = bar
	end
	(bar :: Bar).Fill.Size = UDim2.fromScale(math.clamp(share, 0, 1) * 0.96, 0.7)
end

local function wear(mob: Shown, look: string)
	if mob.Look ~= look then
		dropBar(mob)
		giveBody(mob.Look, mob.Body)
		mob.Look = look
		mob.Body = takeBody(look)
		mob.Tint = 0
	end
end

local function add(id: number, kind: string, x: number, z: number, angle: number, state: string, now: number): Shown
	local look = if state == "Hide" then "Hidden" else kind
	local mob: Shown = {
		Id = id,
		Kind = kind,
		Look = look,
		Body = takeBody(look),
		Bar = nil,
		BarUntil = 0,
		FromX = x,
		FromZ = z,
		FromAngle = angle,
		FromAt = now,
		ToX = x,
		ToZ = z,
		ToAngle = angle,
		ToAt = now,
		X = x,
		Z = z,
		Angle = angle,
		State = state,
		Health = 1,
		Stride = random:NextNumber(0, 6),
		Speed = 0,
		Born = if state == "Rise" then now else -math.huge,
		BornFor = DeepConfig.Rules.RiseSeconds,
		Attack = nil,
		AttackAt = 0,
		AttackFor = 1,
		HitAt = -math.huge,
		HitWay = Vector3.zero,
		HitBig = false,
		StopUntil = 0,
		Tint = 0,
		Furious = false,
		Blink = now + random:NextNumber(1, 5),
		Phase = random:NextNumber(0, 6),
		Faded = 0,
	}
	shown[id] = mob
	return mob
end

local function remove(mob: Shown)
	shown[mob.Id] = nil
	dropBar(mob)
	giveBody(mob.Look, mob.Body)
end

local function use(number: number)
	if number ~= level then
		DeepMobs.Clear()
		level = number
	end
end

function DeepMobs.Clear()
	for _, mob in shown do
		dropBar(mob)
	end
	table.clear(shown)
	table.clear(falling)
	table.clear(spare) -- the next level's rock has another colour
	if folder then
		folder:Destroy()
		folder = nil
	end
end

-- News ----------------------------------------------------------------------------------------------------------------

local function turnBetween(from: number, to: number): number
	return (to - from + math.pi) % (math.pi * 2) - math.pi
end

-- Everybody on this level, now. `at` is os.clock() when it arrived.
function DeepMobs.Moves(number: number, moves: { DeepPlace.Move }, at: number)
	use(number)
	local here: { [number]: boolean } = {}
	for _, move in moves do
		here[move.Id] = true
		local mob = shown[move.Id] or add(move.Id, move.Kind, move.X, move.Z, move.Angle, move.State, at)
		-- From where it is drawn, so that a late packet never makes it jump
		mob.FromX, mob.FromZ, mob.FromAngle, mob.FromAt = mob.ToX, mob.ToZ, mob.ToAngle, mob.ToAt
		mob.ToX, mob.ToZ, mob.ToAngle, mob.ToAt = move.X, move.Z, move.Angle, at
		mob.Health = move.Health
		if move.State ~= mob.State then
			mob.State = move.State
			if move.State == "Hunt" or move.State == "Stun" or move.State == "Sleep" then
				mob.Attack = nil
			end
		end
		wear(mob, if move.State == "Hide" then "Hidden" else mob.Kind)
	end
	for id, mob in shown do
		if not here[id] and at - mob.Born > 0.5 then
			remove(mob)
		end
	end
end

local function fallApart(mob: Shown, now: number)
	local body = mob.Body
	local push = Feel.Fall.Push
	local start: { CFrame }, speeds: { Vector3 }, spins: { Vector3 } = {}, {}, {}
	local middle = DeepPlace.ToWorld(level, mob.X, mob.Z) + Vector3.new(0, DeepConfig.Mobs[mob.Kind].Height * 0.3, 0)
	for index, part in body.Parts do
		start[index] = part.CFrame
		local out = start[index].Position - middle
		local way = Vector3.new(out.X, 0, out.Z) + random:NextUnitVector() * 2
		speeds[index] = way.Unit * random:NextNumber(10, 28)
			+ Vector3.new(0, random:NextNumber(22, 46), 0)
			-- The way of the blow that finished it
			+ mob.HitWay * random:NextNumber(push[1], push[2]) * (if mob.HitBig then 1.35 else 0.8)
		spins[index] = random:NextUnitVector() * random:NextNumber(4, 11)
	end
	shown[mob.Id] = nil
	dropBar(mob)
	paint(body, 0)
	table.insert(falling, {
		Look = mob.Look,
		Body = body,
		Frames = start,
		Speeds = speeds,
		Spins = spins,
		Began = now,
		Ground = middle.Y - DeepConfig.Mobs[mob.Kind].Height * 0.3,
	})
end

-- Tell it every event of the level; it picks what it knows.
function DeepMobs.Event(number: number, event: DeepSim.Event)
	if event.Mob == nil then
		return
	end
	use(number)
	local now = os.clock()
	local id = event.Mob % 65536 -- as the moves have it
	local mob = shown[id]
	if event.Kind == "Rise" and mob == nil and event.Name and event.X and event.Z then
		mob = add(id, event.Name, event.X, event.Z, random:NextNumber(-3, 3), "Rise", now)
		mob.BornFor = event.Seconds or 1
		return
	end
	if mob == nil then
		return
	end
	if event.Kind == "Woke" then
		wear(mob, mob.Kind)
		mob.State = "Rise"
		mob.HitAt = now
		if not DeepConfig.Mobs[mob.Kind].Boss then
			mob.Born = now
			mob.BornFor = event.Seconds or 0.5
		end
	elseif event.Kind == "Fury" then
		mob.State = "Rise"
		mob.Attack = nil
		mob.Furious = true
	elseif event.Kind == "Slept" then
		mob.State = "Sleep"
		mob.Furious = false
		mob.Attack = nil
	elseif event.Kind == "Mark" then
		if DeepAreas.Like(event.Name or "") ~= "Rocks" then
			mob.Attack, mob.AttackAt, mob.AttackFor = event.Name, now, event.Seconds or 1
		end
	elseif event.Kind == "Roar" then
		mob.Attack, mob.AttackAt, mob.AttackFor = "Rocks", now, event.Seconds or 1
	elseif event.Kind == "Cancel" then
		mob.Attack = nil
	elseif event.Kind == "MobHit" then
		mob.HitAt = now
		mob.Health = event.Left or mob.Health
		if (event.Left or 0) > 0 then
			showBar(mob, event.Left or 0, now)
		end
	elseif event.Kind == "MobDown" then
		fallApart(mob, now)
	elseif event.Kind == "Gone" then
		remove(mob)
	end
end

-- The nearest one whose body is within `reach`, and how far its middle is.
function DeepMobs.Nearest(from: Vector3, reach: number): (number?, number)
	local best: number?, nearest = nil, math.huge
	local x, z = DeepPlace.ToLocal(level, from)
	for id, mob in shown do
		local far = math.sqrt((mob.X - x) ^ 2 + (mob.Z - z) ^ 2)
		if
			mob.State ~= "Rise"
			and mob.State ~= "Under"
			and far < nearest
			and far <= reach + DeepConfig.Mobs[mob.Kind].Radius
		then
			best, nearest = id, far
		end
	end
	return best, nearest
end

-- A hero's own blow met it, coming `way` (flat, of length 1). Before the event is over, so that it falls that way too.
function DeepMobs.Struck(id: number, way: Vector3, big: boolean)
	local mob = shown[id % 65536]
	if mob then
		mob.HitWay, mob.HitBig = way, big
		mob.StopUntil = os.clock() + (if big then Feel.Stop.Big else Feel.Stop.Small)
	end
end

-- Where those stand that are this near.
function DeepMobs.Near(at: Vector3, within: number): { Vector3 }
	local places: { Vector3 } = {}
	for _, mob in shown do
		local foot = DeepPlace.ToWorld(level, mob.X, mob.Z)
		if mob.State ~= "Hide" and mob.State ~= "Sleep" and (foot - at).Magnitude <= within then
			table.insert(places, foot)
		end
	end
	return places
end

function DeepMobs.PlaceOf(id: number): Vector3?
	local mob = shown[id % 65536]
	if mob == nil then
		return nil
	end
	return DeepPlace.ToWorld(level, mob.X, mob.Z) + Vector3.new(0, DeepConfig.Mobs[mob.Kind].Height * 0.5, 0)
end

-- Which way the creatures are that are awake near a place: from there to the middle of them all. nil when there are none.
function DeepMobs.Crowd(from: Vector3, within: number): Vector3?
	local sum, count = Vector3.zero, 0
	for _, mob in shown do
		if mob.State ~= "Hide" and mob.State ~= "Sleep" and mob.State ~= "Under" then
			local off = DeepPlace.ToWorld(level, mob.X, mob.Z) - from
			if off.Magnitude < within then
				sum += off
				count += 1
			end
		end
	end
	return if count > 0 then sum / count else nil
end

-- Where the nearest guardian is that is awake, and the heads of all of them that are within `reach`.
function DeepMobs.Guardian(from: Vector3, reach: number): (Vector3?, { Vector3 })
	local best: Vector3?, nearest = nil, math.huge
	local heads = {}
	for _, mob in shown do
		local config = DeepConfig.Mobs[mob.Kind]
		if config.Boss and mob.State ~= "Sleep" then
			local at = DeepPlace.ToWorld(level, mob.X, mob.Z)
			local far = (at - from).Magnitude
			if far < nearest then
				best, nearest = at, far
			end
			if far < reach then
				table.insert(heads, at + Vector3.new(0, config.Height * Feel.Camera.Fit.Rears, 0))
			end
		end
	end
	return best, heads
end

-- Name and health of every guardian that is awake, always in the same order.
function DeepMobs.Bosses(): { { Name: string, Share: number } }
	local awake: { Shown } = {}
	for _, mob in shown do
		if DeepConfig.Mobs[mob.Kind].Boss and mob.State ~= "Sleep" then
			table.insert(awake, mob)
		end
	end
	table.sort(awake, function(a: Shown, b: Shown): boolean
		return a.Id < b.Id
	end)
	local list = {}
	for index, mob in awake do
		list[index] = { Name = DeepConfig.Mobs[mob.Kind].Name, Share = mob.Health }
	end
	return list
end

-- Poses ---------------------------------------------------------------------------------------------------------------

type Pose = DeepModels.Pose

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function tilt(degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

local function swing(degrees: number, out: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, math.rad(out))
end

-- Before the blow: `t` 0..1. After it: `after` seconds since it landed.
local function strike(pose: Pose, look: string, t: number, after: number)
	local ready, blow = ease(t * 1.6), if after >= 0 then math.max(0, 1 - after / 0.4) else 0
	local held = if after >= 0 then 0 else ready
	local turns = pose.Turns
	if look == "Lunge" then
		pose.Pitch += 16 * held - 14 * blow
		pose.Back += 3.4 * held
		pose.Tall -= 0.22 * held
		pose.Lift += math.sin(math.clamp(after / 0.3, 0, 1) * math.pi) * 6
		turns.Head = tilt(16 * held)
		turns.Jaw = tilt(-34 * held - 20 * blow)
	elseif look == "Spit" then
		pose.Tall += -0.2 * held + 0.3 * blow
		turns.Head = tilt(-20 * held + 14 * blow)
	elseif look == "Slam" then
		pose.Pitch += 15 * held - 12 * blow
		pose.Lift += 2.5 * held - 1 * blow
		pose.Tall += 0.08 * held - 0.1 * blow
		turns.ArmL, turns.ArmR = swing(-150 * held - 60 * blow, 10 * held), swing(-150 * held - 60 * blow, -10 * held)
		turns.Head = tilt(18 * held - 16 * blow)
	elseif look == "Charge" then
		pose.Pitch += 6 * held - 12 * blow
		pose.Back += 5 * held
		pose.Tall -= 0.08 * held
		turns.Head = tilt(-20 * held)
		turns.ArmL, turns.ArmR = swing(50 * held, 0), swing(50 * held, 0)
		-- It scrapes the ground
		turns.LegA = tilt(math.sin(t * 26) * 26 * held)
	elseif look == "Ring" then
		pose.Lift += 7 * held * held - 1.5 * blow
		pose.Tall += 0.06 * held - 0.14 * blow
		turns.ArmL, turns.ArmR = swing(-165 * held - 40 * blow, 26 * held), swing(-165 * held - 40 * blow, -26 * held)
		turns.Head = tilt(20 * held)
	elseif look == "Rocks" then
		pose.Roll += math.sin(t * 60) * 1.6 * held
		pose.Pitch += 8 * held
		turns.Head = tilt(34 * held)
		turns.ArmL, turns.ArmR = swing(-30 * held, -58 * held), swing(-30 * held, 58 * held)
	end
end

-- How much a blow still shows, 1..0. While it is stopped it stays at the full of it.
local function reeling(mob: Shown, now: number): number
	return math.clamp(1 - (now - math.max(mob.HitAt, mob.StopUntil)) / Feel.Reel.Seconds, 0, 1)
end

local function usualPose(mob: Shown, now: number): Pose
	local pose: Pose = { Lift = 0, Back = 0, Pitch = 0, Roll = 0, Tall = 1, Turns = {} }
	local config = DeepConfig.Mobs[mob.Kind]
	if mob.State == "Sleep" then
		-- Sunk down, head on its chest, breathing slowly
		pose.Lift = -8 + math.sin(now * 0.9) * 0.4
		pose.Pitch = -12
		pose.Turns.Head = tilt(-34)
		pose.Turns.ArmL, pose.Turns.ArmR = swing(16, 0), swing(16, 0)
		return pose
	end
	local pace = math.clamp(mob.Speed / config.Speed, 0, 1)
	local step = math.sin(mob.Stride)
	pose.Lift = math.abs(step) * config.Height * 0.05 * pace
	pose.Roll = step * 3.5 * pace
	pose.Tall = 1 + math.sin(now * 2.6 + mob.Phase) * 0.018
	local stride = step * 30 * pace
	pose.Turns.LegA, pose.Turns.LegB = tilt(stride), tilt(-stride)
	pose.Turns.ArmL, pose.Turns.ArmR = tilt(-stride * 0.6), tilt(stride * 0.6)
	if mob.Kind == "Spitcap" then
		-- No legs: it hops
		pose.Lift = math.abs(step) * 2.6 * pace
		pose.Tall += (math.abs(step) - 0.5) * 0.12 * pace
	end
	local attack = mob.Attack
	if attack then
		local age = now - mob.AttackAt
		if age > mob.AttackFor + 0.5 then
			mob.Attack = nil
		else
			strike(pose, DeepAreas.Like(attack), age / mob.AttackFor, age - mob.AttackFor)
		end
	elseif mob.State == "Stun" then
		pose.Roll += math.sin(now * 16) * 9
		pose.Turns.Head = tilt(-16)
	elseif mob.State == "Rest" and not config.Boss then
		-- Out of breath: now is the time to hit it
		pose.Pitch -= 5 + math.sin(now * 9) * 2
		pose.Turns.Head = tilt(-10)
	end
	if mob.State == "Under" then
		pose.Lift -= config.Height * 0.82 -- only its back shows
	end
	local hit = reeling(mob, now)
	if hit > 0 then
		pose.Tall -= Feel.Reel.Squeeze * hit * (if mob.HitBig then 1.3 else 0.8)
		pose.Roll += math.sin(now * 40) * 5 * hit
	end
	if mob.Furious and mob.State == "Rise" then
		-- It rears up and shakes
		pose.Tall += 0.14 + math.sin(now * 34) * 0.03
		pose.Roll += math.sin(now * 27) * 3
		pose.Turns.Head = tilt(26)
	end
	local out = (now - mob.Born) / mob.BornFor
	if out < 1 then
		-- Up out of the ground, shaking it off
		local left = 1 - ease(out)
		pose.Lift -= (config.Height + 2) * left
		pose.Roll += math.sin(now * 30) * 5 * left
	end
	return pose
end

local function poseOf(mob: Shown, now: number): Pose
	local pose = usualPose(mob, now)
	local own = DeepAreas.PoseOf(mob.Kind)
	if own then
		local age = now - mob.AttackAt
		local info: AreaTypes.PoseInfo = {
			State = mob.State,
			Now = now,
			Phase = mob.Phase,
			Pace = math.clamp(mob.Speed / DeepConfig.Mobs[mob.Kind].Speed, 0, 1),
			Stride = mob.Stride,
			Attack = mob.Attack,
			Ready = if mob.Attack then math.clamp(age / mob.AttackFor, 0, 1) else 0,
			After = if mob.Attack then age - mob.AttackFor else -1,
		}
		own(pose, info)
	end
	return pose
end

local function move(mob: Shown, now: number, dt: number)
	local span = mob.ToAt - mob.FromAt
	local share = if span > 0.001 then math.clamp((now - LATE - mob.FromAt) / span, 0, 1) else 1
	local x = mob.FromX + (mob.ToX - mob.FromX) * share
	local z = mob.FromZ + (mob.ToZ - mob.FromZ) * share
	local glide = math.min(1, dt * 18)
	local dx, dz = (x - mob.X) * glide, (z - mob.Z) * glide
	mob.X += dx
	mob.Z += dz
	local speed = math.sqrt(dx * dx + dz * dz) / math.max(dt, 0.001)
	mob.Speed += (speed - mob.Speed) * math.min(1, dt * 10)
	mob.Stride += dt * math.min(mob.Speed, 60) / DeepConfig.Mobs[mob.Kind].Radius * 1.3
	mob.Angle += turnBetween(mob.Angle, mob.ToAngle) * math.min(1, dt * 10)
end

local function draw(mob: Shown, now: number)
	local foot = DeepPlace.ToWorld(level, mob.X, mob.Z)
	if mob.HitWay ~= Vector3.zero then
		local give = reeling(mob, now) * (if mob.HitBig then Feel.Reel.Big else Feel.Reel.Small)
		foot += mob.HitWay * give * (if DeepConfig.Mobs[mob.Kind].Boss then 0.45 else 1)
	end
	local base = DeepModels.Facing(foot, math.cos(mob.Angle), math.sin(mob.Angle))
	local body = mob.Body
	if mob.Look == "Hidden" then
		if now > mob.Blink + 0.24 then
			mob.Blink = now + random:NextNumber(3, 6.5)
		end
		local open = now >= mob.Blink
		for index, part in body.Parts do
			if body.Roles[index] == "Eye" then
				part.Transparency = if open then 0 else 1
			end
			table.insert(moving, part)
			table.insert(frames, base * body.Offsets[index])
		end
		return
	end
	local tint = 0
	if now - mob.HitAt < FLASH or now < mob.StopUntil then
		tint = -1
	elseif mob.Attack and now < mob.AttackAt + mob.AttackFor then
		tint = math.floor((now - mob.AttackAt) / mob.AttackFor * HEATS + 0.5)
	elseif mob.Furious then
		tint = 1
	end
	if tint ~= mob.Tint then
		mob.Tint = tint
		paint(body, tint)
	end
	local pose = poseOf(mob, now)
	base = base * CFrame.new(0, pose.Lift, pose.Back) * CFrame.Angles(math.rad(pose.Pitch), 0, math.rad(pose.Roll))
	local joints: { [string]: CFrame } = {}
	for role, turn in pose.Turns do
		local pivot = body.Pivots[role]
		if pivot then
			joints[role] = CFrame.new(pivot) * turn * CFrame.new(-pivot)
		end
	end
	if body.Pivots.Jaw and not pose.Turns.Jaw and pose.Turns.Head then
		joints.Jaw = joints.Head
	end
	local tall = Vector3.new(1 / math.sqrt(pose.Tall), pose.Tall, 1 / math.sqrt(pose.Tall))
	for index, part in body.Parts do
		local at = body.Offsets[index]
		local joint = joints[body.Roles[index]]
		if joint then
			at = joint * at
		end
		table.insert(moving, part)
		table.insert(frames, base * (at.Rotation + at.Position * tall))
	end
end

local function tumble(now: number)
	for index = #falling, 1, -1 do
		local heap = falling[index]
		local age = now - heap.Began
		if age > FALL_SECONDS then
			table.remove(falling, index)
			giveBody(heap.Look, heap.Body)
			continue
		end
		local sink = math.max(0, age / FALL_SECONDS - 0.7) / 0.3
		for at, part in heap.Body.Parts do
			local start, spin = heap.Frames[at], heap.Spins[at] * age
			local place = start.Position + heap.Speeds[at] * age - Vector3.new(0, 75 * age * age, 0)
			local low = heap.Ground + part.Size.Y * 0.3 - sink * part.Size.Y
			table.insert(moving, part)
			table.insert(
				frames,
				CFrame.new(place.X, math.max(low, place.Y), place.Z)
					* CFrame.Angles(spin.X, spin.Y, spin.Z)
					* start.Rotation
			)
		end
	end
end

function DeepMobs.Step(dt: number)
	local now = os.clock()
	for _, mob in shown do
		move(mob, now, dt)
		draw(mob, now)
		local radius = DeepConfig.Mobs[mob.Kind].Radius
		local foot = DeepPlace.ToWorld(level, mob.X, mob.Z)
		mob.Faded = DeepSight.Ease(mob.Faded, DeepSight.Hides(foot, radius, radius * TALL), dt)
		setClear(mob.Body, DeepSight.Clear(mob.Faded))
		if mob.Bar and now > mob.BarUntil then
			dropBar(mob)
		end
	end
	tumble(now)
	if #moving > 0 then
		workspace:BulkMoveTo(moving, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(frames)
	end
end

return DeepMobs
