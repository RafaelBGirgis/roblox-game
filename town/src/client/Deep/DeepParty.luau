--!strict
-- The people who follow the heroes through the mine, on this screen: the town's own figures (Config/CityMeshes/People) where the
-- server says they are, a moment late so that they glide, walking, striking and falling. Decides nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local Meshes = require(Shared.Meshes)
local PartyConfig = require(Shared.Config.PartyConfig)
local Types = require(Shared.Config.CityMeshes.Types)
local People: Types.Manifest = require(Shared.Config.CityMeshes.People) :: any

local DeepModels = require(script.Parent.DeepModels)
local DeepSight = require(script.Parent.DeepSight)
local SoldierParts = require(script.Parent.Parent:WaitForChild("Boarding").SoldierParts)

local SET = "CityPeople"
local LATE = 0.12
local SWING_SECONDS = 0.34
local FALL_SECONDS = 1.6
local PARK = CFrame.new(0, 9000, 0)
local WIDE, TALL = 4, 15 -- half of a figure, and all of it, in studs
local COAT = Color3.fromRGB(92, 118, 140) -- of who stands in for a figure whose meshes are not there
local MOST_SPARE = 4 -- of each figure, kept for the next one
-- Round the cook's fire in the camp: from there, in studs
local FIRE = { X = -16, Z = -2, Radius = 22, First = 0.35, Step = 0.47 }

type Piece = { Part: BasePart, At: CFrame, Pivot: Vector3?, Side: number, Arm: boolean }
type Body = { Look: string, Pieces: { Piece }, Clear: number }
type Shown = {
	Body: Body,
	FromX: number,
	FromZ: number,
	FromAt: number,
	ToX: number,
	ToZ: number,
	ToAt: number,
	X: number,
	Z: number,
	Angle: number,
	ToAngle: number,
	State: string,
	Swing: number,
	SwingAt: number,
	HurtAt: number,
	Stride: number,
	Speed: number,
	Phase: number,
	SeenAt: number,
	Faded: number, -- 0..1, while they stand before the hero
}
type Fallen = { Body: Body, Foot: Vector3, Angle: number, Began: number }

local DeepParty = {}

local folder: Folder? = nil
local level = 0
local shown: { [number]: Shown } = {} -- by party * 256 + number
local fallen: { Fallen } = {}
local spare: { [string]: { Body } } = {}
local moving: { BasePart } = {}
local frames: { CFrame } = {}

-- Bodies ---------------------------------------------------------------------------------------------------------------

local function newPart(template: BasePart?, shape: string, size: Vector3, color: Color3, home: Instance): BasePart
	local part: BasePart
	if template then
		part = template:Clone()
	else
		local plain = Instance.new("Part")
		plain.Shape = if shape == "Cylinder"
			then Enum.PartType.Cylinder
			elseif shape == "Ball" then Enum.PartType.Ball
			else Enum.PartType.Block
		plain.Material = Enum.Material.SmoothPlastic
		part = plain
	end
	part.Name = "Mate"
	part.Size = size
	part.Color = color
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.CFrame = PARK
	part.Parent = home
	return part
end

local function homeOf(): Folder
	if folder then
		return folder
	end
	local fresh = Instance.new("Folder")
	fresh.Name = "DeepParty"
	fresh.Parent = workspace
	folder = fresh
	return fresh
end

local function makeBody(look: string, kind: string, figure: string, meshed: boolean): Body
	local home = homeOf()
	local cell = PartyConfig.Cell
	local body: Body = { Look = look, Pieces = {}, Clear = 0 }
	if meshed then
		for _, piece in People[figure].Pieces do
			local template = Meshes.Get(SET, piece.Mesh)
			if template then
				local name = piece.Name
				table.insert(body.Pieces, {
					Part = newPart(template, "", piece.Size * cell, Color3.new(1, 1, 1), home),
					At = CFrame.new(piece.At * cell),
					Pivot = if piece.Pivot then piece.Pivot * cell else nil,
					Side = if name == "LegL" or name == "ArmR"
						then 1
						elseif name == "LegR" or name == "ArmL" then -1
						else 0,
					Arm = name == "ArmR",
				})
			end
		end
		return body
	end
	for _, piece in SoldierParts.List(kind, COAT, #kind, false) do
		table.insert(body.Pieces, {
			Part = newPart(nil, piece.Shape, piece.Size * cell, piece.Color, home),
			At = piece.At.Rotation + piece.At.Position * cell,
			Side = 0,
			Arm = false,
		})
	end
	return body
end

local function takeBody(kind: string, number: number): Body
	local figures = PartyConfig.Kinds[kind].Figures
	local figure = figures[(number - 1) % #figures + 1]
	local meshed = Meshes.Find(SET) ~= nil and People[figure] ~= nil
	local look = if meshed then figure else kind
	local list = spare[look]
	local old = if list then table.remove(list) else nil
	return old or makeBody(look, kind, figure, meshed)
end

local function setClear(body: Body, clear: number)
	if body.Clear ~= clear then
		body.Clear = clear
		for _, piece in body.Pieces do
			piece.Part.LocalTransparencyModifier = clear
		end
	end
end

local function giveBody(body: Body)
	setClear(body, 0)
	local list = spare[body.Look] or {}
	spare[body.Look] = list
	if #list >= MOST_SPARE then
		for _, piece in body.Pieces do
			piece.Part:Destroy()
		end
		return
	end
	for _, piece in body.Pieces do
		piece.Part.CFrame = PARK
	end
	table.insert(list, body)
end

function DeepParty.Clear()
	table.clear(shown)
	table.clear(fallen)
	table.clear(spare)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function DeepParty.Enter(number: number)
	DeepParty.Clear()
	level = number
end

-- News -------------------------------------------------------------------------------------------------------------------

local function add(id: number, kind: string, figure: number, x: number, z: number, angle: number, at: number): Shown
	local mate: Shown = {
		Body = takeBody(kind, figure),
		FromX = x,
		FromZ = z,
		FromAt = at,
		ToX = x,
		ToZ = z,
		ToAt = at,
		X = x,
		Z = z,
		Angle = angle,
		ToAngle = angle,
		State = "Follow",
		Swing = -1,
		SwingAt = -math.huge,
		HurtAt = -math.huge,
		Stride = id * 1.7,
		Speed = 0,
		Phase = id * 2.3,
		SeenAt = at,
		Faded = 0,
	}
	shown[id] = mate
	return mate
end

-- Everybody on this level, now. `at` is os.clock() when it arrived.
function DeepParty.Moves(steps: { DeepPlace.Step }, at: number)
	for _, step in steps do
		local id = step.Owner * 256 + step.Id
		local mate = shown[id] or add(id, step.Kind, step.Figure, step.X, step.Z, step.Angle, at)
		mate.FromX, mate.FromZ, mate.FromAt = mate.ToX, mate.ToZ, mate.ToAt
		mate.ToX, mate.ToZ, mate.ToAt = step.X, step.Z, at
		if (step.X - mate.X) ^ 2 + (step.Z - mate.Z) ^ 2 > 60 ^ 2 then
			mate.X, mate.Z, mate.FromX, mate.FromZ = step.X, step.Z, step.X, step.Z -- they caught up in one go
		end
		mate.ToAngle = step.Angle
		mate.State = step.State
		if step.Swing ~= mate.Swing then
			if mate.Swing >= 0 then
				mate.SwingAt = at
			end
			mate.Swing = step.Swing
		end
		mate.SeenAt = at
	end
	for id, mate in shown do
		if mate.SeenAt ~= at then
			shown[id] = nil
			giveBody(mate.Body)
		end
	end
end

-- In the camp nobody moves them: they sit down round the fire. `up`: how many of each kind.
function DeepParty.Rest(up: { [string]: number })
	local at = os.clock()
	local count = 0
	for _, kind in PartyConfig.Order do
		for number = 1, up[kind] or 0 do
			count += 1
			if shown[count] == nil then
				local turn = FIRE.First + count * FIRE.Step
				local x, z = math.cos(turn), math.sin(turn)
				local figures = #PartyConfig.Kinds[kind].Figures
				add(
					count,
					kind,
					(number - 1) % figures + 1,
					FIRE.X + x * FIRE.Radius,
					FIRE.Z + z * FIRE.Radius,
					math.atan2(-z, -x),
					at
				)
			end
		end
	end
end

local function nearest(id: number, x: number, z: number): number?
	local best: number?, least = nil, 40 ^ 2
	for key, mate in shown do
		local far = (mate.X - x) ^ 2 + (mate.Z - z) ^ 2
		if key % 256 == id and far < least then
			best, least = key, far
		end
	end
	return best
end

-- Where those of them stand who are this near.
function DeepParty.Near(at: Vector3, within: number): { Vector3 }
	local places: { Vector3 } = {}
	for _, mate in shown do
		local foot = DeepPlace.ToWorld(level, mate.X, mate.Z)
		if (foot - at).Magnitude <= within then
			table.insert(places, foot)
		end
	end
	return places
end

-- Tell it every event of the level; it picks what it knows.
function DeepParty.Event(event: DeepSim.Event)
	if (event.Kind ~= "MateHurt" and event.Kind ~= "MateDown") or event.Mate == nil then
		return
	end
	local key = nearest(-event.Mate, event.X or 0, event.Z or 0)
	local mate = if key then shown[key] else nil
	if key == nil or mate == nil then
		return
	end
	mate.HurtAt = os.clock()
	if event.Kind == "MateDown" then
		shown[key] = nil
		table.insert(fallen, {
			Body = mate.Body,
			Foot = DeepPlace.ToWorld(level, mate.X, mate.Z),
			Angle = mate.Angle,
			Began = os.clock(),
		})
	end
end

-- Every frame ------------------------------------------------------------------------------------------------------------

local function turnBetween(from: number, to: number): number
	return (to - from + math.pi) % (math.pi * 2) - math.pi
end

-- `stride`: degrees of the legs; `arm`: degrees of the striking arm, more than nothing when it strikes
local function place(body: Body, base: CFrame, stride: number, arm: number)
	for _, piece in body.Pieces do
		local at = piece.At
		local turn = if piece.Arm and arm ~= 0 then arm else stride * piece.Side
		local pivot = piece.Pivot
		if pivot and turn ~= 0 then
			at = CFrame.new(pivot) * CFrame.Angles(math.rad(turn), 0, 0) * CFrame.new(-pivot) * at
		end
		table.insert(moving, piece.Part)
		table.insert(frames, base * at)
	end
end

local function stepMate(mate: Shown, now: number, dt: number)
	local span = mate.ToAt - mate.FromAt
	local share = if span > 0.001 then math.clamp((now - LATE - mate.FromAt) / span, 0, 1) else 1
	local glide = math.min(1, dt * 18)
	local dx = (mate.FromX + (mate.ToX - mate.FromX) * share - mate.X) * glide
	local dz = (mate.FromZ + (mate.ToZ - mate.FromZ) * share - mate.Z) * glide
	mate.X += dx
	mate.Z += dz
	local speed = math.sqrt(dx * dx + dz * dz) / math.max(dt, 0.001)
	mate.Speed += (speed - mate.Speed) * math.min(1, dt * 10)
	mate.Stride += dt * math.min(mate.Speed, 60) * 0.34
	mate.Angle += turnBetween(mate.Angle, mate.ToAngle) * math.min(1, dt * 10)

	local pace = math.clamp(mate.Speed / 24, 0, 1)
	local swing = (now - mate.SwingAt) / SWING_SECONDS
	local arm, lean = 0, -7 * pace
	if swing < 1 then
		-- Up and back, then down in front
		local down = math.clamp((swing - 0.25) / 0.35, 0, 1)
		arm = if swing < 0.25 then 90 + 160 * swing else 130 - 110 * down
		lean -= math.sin(swing * math.pi) * 10
	end
	local hurt = math.max(0, 1 - (now - mate.HurtAt) / 0.25)
	local lift = math.abs(math.sin(mate.Stride)) * 0.9 * pace
	local breath = math.sin(now * 2.2 + mate.Phase) * 1.2 * (1 - pace)
	local foot = DeepPlace.ToWorld(level, mate.X, mate.Z) + Vector3.new(0, lift, 0)
	place(
		mate.Body,
		DeepModels.Facing(foot, math.cos(mate.Angle), math.sin(mate.Angle))
			* CFrame.Angles(math.rad(lean + 14 * hurt), 0, math.rad(breath)),
		math.sin(mate.Stride) * 32 * pace,
		arm
	)
	mate.Faded = DeepSight.Ease(mate.Faded, DeepSight.Hides(foot, WIDE, TALL), dt)
	setClear(mate.Body, DeepSight.Clear(mate.Faded))
end

function DeepParty.Step(dt: number)
	local now = os.clock()
	for _, mate in shown do
		stepMate(mate, now, dt)
	end
	for index = #fallen, 1, -1 do
		local one = fallen[index]
		local age = (now - one.Began) / FALL_SECONDS
		if age >= 1 then
			table.remove(fallen, index)
			giveBody(one.Body)
			continue
		end
		-- Down on their back, a breath there, and gone home
		local down = math.min(1, age / 0.3)
		local gone = math.max(0, age - 0.75) / 0.25
		local foot = one.Foot + Vector3.new(0, 2 * down - 9 * gone, 0)
		place(
			one.Body,
			DeepModels.Facing(foot, math.cos(one.Angle), math.sin(one.Angle))
				* CFrame.Angles(math.rad(88 * down * down), 0, 0),
			0,
			0
		)
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(frames)
	end
end

return DeepParty
