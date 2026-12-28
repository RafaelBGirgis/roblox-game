--!strict
-- Who is on a golem in the mode Hordes: creatures that climb up its side and walk its streets, and the guards against them.
-- The server says five times a second where they are (HordesTown.Pack); in between they are moved smoothly.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Beasts = require(script.Parent.Beasts)
local BoardingFxConfig = require(Shared.Config.BoardingFxConfig)
local BoardingPlaces = require(Client.Boarding.BoardingPlaces)
local Body = require(Shared.Body)
local GridConfig = require(Shared.Config.GridConfig)
local Hordes = require(Shared.Config.Modes.Hordes)
local HordesTown = require(Shared.Sim.War.HordesTown)
local Pool = require(script.Parent.Pool)
local SoldierParts = require(Client.Boarding.SoldierParts)
local TownStore = require(Client.Controllers.TownStore)

type Way = BoardingPlaces.Way
type Actor = {
	Seen: HordesTown.Seen,
	Side: number,
	From: Way,
	Goal: Way,
	Climb: number, -- 1 at the foot, 0 on top
	Since: number,
	Beast: Beasts.Beast?,
	Guard: { Beasts.Drawn }?,
	Scale: number, -- its parts were made for
	At: Vector3,
	Yaw: number,
	Fresh: boolean, -- of the last message
}

local STEP = BoardingFxConfig.StepSeconds
local FEET = Hordes.Grab

local Aboard = {}

local actors: { [string]: Actor } = {}
local clock = 0

local function drop(actor: Actor)
	if actor.Beast then
		Beasts.Drop(actor.Beast)
		actor.Beast = nil
	end
	if actor.Guard then
		for _, one in actor.Guard do
			Pool.Give(one.Part)
		end
		actor.Guard = nil
	end
end

local function key(side: number, id: number): string
	return `{side}/{id}`
end

function Aboard.Read(side: number, data: buffer)
	for _, actor in actors do
		if actor.Side == side then
			actor.Fresh = false
		end
	end
	for _, seen in HordesTown.Read(data) do
		local id = key(side, seen.Id)
		local goal: Way = { Node = seen.Node, To = seen.To, Share = seen.Share }
		local actor = actors[id]
		if actor then
			actor.From, actor.Goal = actor.Goal, goal
			actor.Seen, actor.Since, actor.Fresh = seen, clock, true
		else
			actors[id] = {
				Seen = seen,
				Side = side,
				From = goal,
				Goal = goal,
				Climb = seen.Climbing,
				Since = clock,
				Beast = nil,
				Guard = nil,
				Scale = 0,
				At = Vector3.zero,
				Yaw = 0,
				Fresh = true,
			}
		end
	end
	for id, actor in actors do
		if actor.Side == side and not actor.Fresh then
			drop(actor)
			actors[id] = nil
		end
	end
end

function Aboard.At(side: number, id: number): Vector3?
	local actor = actors[key(side, id)]
	return if actor and actor.Scale > 0 then actor.At else nil
end

-- How many creatures are on somebody's golem
function Aboard.Count(side: number): number
	local count = 0
	for _, actor in actors do
		if actor.Side == side and not actor.Seen.Guard then
			count += 1
		end
	end
	return count
end

local function worldOf(host: Model, way: Way, scale: number): CFrame?
	if way.To then
		return BoardingPlaces.Between(host, way.Node, way.To, way.Share, scale)
	end
	return BoardingPlaces.Frame(host, way.Node, scale)
end

local function dress(actor: Actor, scale: number)
	drop(actor)
	actor.Scale = scale
	local seen = actor.Seen
	if not seen.Guard then
		local beast = Beasts.Make(seen.Kind, Hordes.Kinds[seen.Kind].Units * scale)
		for _, one in beast.Parts do
			Pool.Light(one.Part, true)
		end
		actor.Beast = beast
		return
	end
	local list: { Beasts.Drawn } = {}
	local height = BoardingFxConfig.SoldierUnits * scale
	for _, piece in SoldierParts.List(seen.Kind, Hordes.Look.Guard, seen.Id, false) do
		-- The coat is a cylinder on its end, so each keeps a turn of its own
		local part = Pool.Take(piece.Shape, piece.Size * height, piece.Color, false)
		if part then
			table.insert(list, { Part = part, At = piece.At.Position * height, Head = piece.Shape == "Cylinder" })
		end
	end
	actor.Guard = list
end

local function step(actor: Actor, host: Model, scale: number, dt: number)
	local seen = actor.Seen
	local blend = math.clamp((clock - actor.Since) / STEP, 0, 1.2)
	local before, after = worldOf(host, actor.From, scale), worldOf(host, actor.Goal, scale)
	if before == nil or after == nil then
		return
	end
	local base = before:Lerp(after, math.min(1, blend))
	-- Everybody a little beside the middle of the cell
	local cell = GridConfig.Cell * scale
	local turn, far = seen.Id * 2.4, math.sqrt((seen.Id * 0.618) % 1)
	local spot = BoardingPlaces.Spot(actor.Goal.Node, host)
	if spot.Front == 0 then
		local wide = BoardingFxConfig.Scatter.Deck * cell
		base *= CFrame.new(math.sin(turn) * far * wide, 0, math.cos(turn) * far * wide)
		if BoardingPlaces.Together(actor.From, actor.Goal) then
			base = BoardingPlaces.Settle(host, actor.Goal.Node, base, scale)
		end
	else
		base *= CFrame.new(math.sin(turn) * BoardingFxConfig.Scatter.Side * cell, 0, 0)
	end
	local way = after.Position - before.Position
	local beat = clock * 11 + seen.Id
	local bite = if seen.Fighting then math.max(0, math.sin(beat * 0.8)) else 0
	local lift = 0
	actor.Climb = math.max(0, math.min(actor.Climb, seen.Climbing) - dt / Hordes.ClimbSeconds)
	if seen.Climbing > 0 and actor.Climb > 0 then
		-- Up the side: from the ground beside the golem to where it will stand
		local root = BoardingPlaces.Part(host, "HumanoidRootPart")
		local middle = if root then root.Position else base.Position
		local out = (base.Position - middle) * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
		local foot = Vector3.new(middle.X, middle.Y - 2.6 * scale, middle.Z) + out * FEET * scale
		local up = 1 - actor.Climb
		local at = foot:Lerp(base.Position, up) + out * math.sin(up * math.pi) * 0.35 * scale
		-- Its belly to the stone
		base = CFrame.lookAlong(at, -out) * CFrame.Angles(math.rad(65) * math.min(1, actor.Climb * 5), 0, 0)
		lift = math.abs(math.sin(beat)) * 0.02
	else
		if way.Magnitude > 0.01 * scale and not seen.Fighting then
			local flat = base:VectorToObjectSpace(way)
			local goal = math.atan2(-flat.X, -flat.Z)
			local by = (goal - actor.Yaw + math.pi) % (2 * math.pi) - math.pi
			actor.Yaw += by * math.min(1, dt * 10)
			lift = math.abs(math.sin(beat)) * 0.025
		end
		base *= CFrame.Angles(0, actor.Yaw, if seen.Dazed then math.sin(beat) * 0.3 else 0)
	end
	base *= CFrame.new(0, lift * scale, 0)
	actor.At = base.Position
	if actor.Beast then
		Beasts.Move(actor.Beast, base, bite)
	end
	if actor.Guard then
		for _, one in actor.Guard do
			local forward = Vector3.new(0, 0, -0.02 * scale * bite)
			local frame = base * CFrame.new(one.At + forward)
			Pool.Move(one.Part, if one.Head then frame * CFrame.Angles(0, 0, math.rad(90)) else frame)
		end
	end
end

-- Draws as many as `limit` parts allow: creatures before guards, and those longest up first. How many parts it took.
function Aboard.Step(dt: number, limit: number): number
	clock += dt
	local list: { Actor } = {}
	for _, actor in actors do
		table.insert(list, actor)
	end
	table.sort(list, function(a: Actor, b: Actor)
		if a.Seen.Guard ~= b.Seen.Guard then
			return not a.Seen.Guard
		end
		return if a.Seen.Id == b.Seen.Id then a.Side < b.Side else a.Seen.Id < b.Seen.Id
	end)
	local used = 0
	local shown: { Actor } = {}
	-- First give back, then take
	for _, actor in list do
		local host = TownStore.HostOf(actor.Side)
		local cost = if actor.Seen.Guard then 2 else Beasts.Cost(actor.Seen.Kind)
		if host and used + cost <= limit then
			used += cost
			table.insert(shown, actor)
		else
			drop(actor)
			actor.Scale = 0
		end
	end
	for _, actor in shown do
		local host = TownStore.HostOf(actor.Side) :: Model
		local scale = Body.Scale(host)
		if actor.Scale ~= scale then
			dress(actor, scale)
		end
		step(actor, host, scale, dt)
	end
	return used
end

function Aboard.Stop()
	for _, actor in actors do
		drop(actor)
	end
	table.clear(actors)
end

return Aboard
