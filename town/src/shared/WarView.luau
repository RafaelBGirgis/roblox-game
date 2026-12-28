--!strict
-- What clients know of a war (WAR.md): the server packs it here, and a client reads it into tables by id. Where everybody is
-- comes five times a second in a buffer, the rest at most twice a second.
local WarSim = require(script.Parent.Sim.WarSim)

export type Side = {
	Id: number,
	Name: string,
	Team: number,
	Color: string,
	Supplies: number?,
	PerMinute: number,
	Troops: { [string]: number }?, -- men by kind who wait inside its golem
}
export type Squad = {
	Id: number,
	Side: number,
	Kind: string,
	Men: number,
	Most: number, -- men in a full squad
	X: number,
	Z: number,
	Turn: number,
	Do: string, -- its order
	ToX: number?, -- where that is
	ToZ: number?,
	Fighting: boolean,
	Moving: boolean,
	Form: string, -- of WarConfig.Forms
	Heart: number, -- 0..1
}
export type Body = {
	Id: number,
	Side: number,
	Kind: string,
	Name: string,
	Radius: number,
	Health: number,
	Most: number,
	X: number,
	Z: number,
	Down: boolean,
	Safe: boolean,
	Tag: any,
}
export type Place = {
	Id: string,
	Name: string,
	X: number,
	Z: number,
	Radius: number,
	Owner: number,
	Income: number,
	Unit: string?,
	For: number?,
	Taker: number?,
	Share: number,
}
export type View = {
	Clock: number,
	Sides: { [number]: Side },
	Squads: { [number]: Squad },
	Bodies: { [number]: Body },
	Places: { [string]: Place },
}
-- Lists, because a remote turns tables with holes into something else
export type Packed = { Clock: number, Sides: { Side }, Squads: { Squad }, Bodies: { Body }, Places: { Place } }

local STEP = 4 -- positions are sent in quarters of a stud
local BYTES = 10
local FIGHTING, MOVING, DOWN, BODY = 1, 2, 4, 8

local WarView = {}

function WarView.New(): View
	return { Clock = 0, Sides = {}, Squads = {}, Bodies = {}, Places = {} }
end

local function goalOf(war: WarSim.War, squad: WarSim.Squad): (number?, number?)
	local order = squad.Order
	local place = if order.Place then war.Places[order.Place] else nil
	local body = if order.Body then war.Bodies[order.Body] else nil
	local foe = if order.Squad then war.Squads[order.Squad] else nil
	if place then
		return place.X, place.Z
	elseif body then
		return body.X, body.Z
	elseif foe then
		return foe.X, foe.Z
	end
	return order.X, order.Z
end

function WarView.Pack(war: WarSim.War): Packed
	local packed: Packed = { Clock = war.Clock, Sides = {}, Squads = {}, Bodies = {}, Places = {} }
	for _, side in war.Sides do
		table.insert(packed.Sides, {
			Id = side.Id,
			Name = side.Name,
			Team = side.Team,
			Color = side.Color,
			Supplies = if side.Supplies then math.floor(side.Supplies) else nil,
			PerMinute = math.floor(side.PerMinute),
			Troops = side.Troops,
		})
	end
	for _, squad in war.Squads do
		local x, z = goalOf(war, squad)
		table.insert(packed.Squads, {
			Id = squad.Id,
			Side = squad.Side,
			Kind = squad.Kind,
			Men = WarSim.Men(squad),
			Most = math.floor(squad.Most / squad.PerMan + 0.5),
			X = squad.X,
			Z = squad.Z,
			Turn = squad.Turn,
			Do = squad.Order.Do :: string,
			ToX = x,
			ToZ = z,
			Fighting = squad.Fighting,
			Moving = squad.Moving,
			Form = squad.Form :: string,
			Heart = math.floor(squad.Heart * 100) / 100,
		})
	end
	for _, body in war.Bodies do
		table.insert(packed.Bodies, {
			Id = body.Id,
			Side = body.Side,
			Kind = body.Kind,
			Name = body.Name,
			Radius = body.Radius,
			Health = body.Health,
			Most = body.Most,
			X = body.X,
			Z = body.Z,
			Down = body.Down,
			Safe = body.Safe,
			Tag = body.Tag,
		})
	end
	for _, place in war.Places do
		table.insert(packed.Places, {
			Id = place.Id,
			Name = place.Name,
			X = place.X,
			Z = place.Z,
			Radius = place.Radius,
			Owner = place.Owner,
			Income = place.Income,
			Unit = place.Unit,
			For = place.For,
			Taker = place.Taker,
			Share = place.Share,
		})
	end
	return packed
end

local function byId(list: { any }): { [any]: any }
	local found = {}
	for _, one in list do
		found[one.Id] = one
	end
	return found
end

-- Into the same view, so that whoever holds it sees the new state
function WarView.Read(view: View, packed: Packed)
	view.Clock = packed.Clock
	view.Sides, view.Squads = byId(packed.Sides), byId(packed.Squads)
	view.Bodies, view.Places = byId(packed.Bodies), byId(packed.Places)
end

local function short(value: number): number
	return math.clamp(math.round(value * STEP), -32768, 32767)
end

function WarView.PackMoves(war: WarSim.War): buffer
	local many = 0
	for _ in war.Squads do
		many += 1
	end
	for _ in war.Bodies do
		many += 1
	end
	local made = buffer.create(many * BYTES)
	local at = 0
	for id, squad in war.Squads do
		buffer.writeu16(made, at, id % 65536)
		buffer.writei16(made, at + 2, short(squad.X))
		buffer.writei16(made, at + 4, short(squad.Z))
		buffer.writeu8(made, at + 6, math.floor(squad.Turn / (math.pi * 2) * 256 + 0.5) % 256)
		buffer.writeu8(made, at + 7, (if squad.Fighting then FIGHTING else 0) + (if squad.Moving then MOVING else 0))
		buffer.writeu16(made, at + 8, WarSim.Men(squad))
		at += BYTES
	end
	for id, body in war.Bodies do
		buffer.writeu16(made, at, id % 65536)
		buffer.writei16(made, at + 2, short(body.X))
		buffer.writei16(made, at + 4, short(body.Z))
		buffer.writeu8(made, at + 6, 0)
		buffer.writeu8(made, at + 7, BODY + (if body.Down then DOWN else 0))
		buffer.writeu16(made, at + 8, math.ceil(body.Health / body.Most * 65535))
		at += BYTES
	end
	return made
end

function WarView.ReadMoves(view: View, moves: buffer)
	for at = 0, buffer.len(moves) - BYTES, BYTES do
		local id = buffer.readu16(moves, at)
		local x, z = buffer.readi16(moves, at + 2) / STEP, buffer.readi16(moves, at + 4) / STEP
		local flags = buffer.readu8(moves, at + 7)
		local last = buffer.readu16(moves, at + 8)
		if bit32.btest(flags, BODY) then
			local body = view.Bodies[id]
			if body then
				body.X, body.Z = x, z
				body.Down = bit32.btest(flags, DOWN)
				body.Health = last / 65535 * body.Most
			end
		else
			local squad = view.Squads[id]
			if squad then
				squad.X, squad.Z = x, z
				squad.Turn = buffer.readu8(moves, at + 6) / 256 * math.pi * 2
				squad.Fighting, squad.Moving = bit32.btest(flags, FIGHTING), bit32.btest(flags, MOVING)
				squad.Men = last
			end
		end
	end
end

function WarView.Enemies(view: View, a: number, b: number): boolean
	local one, two = view.Sides[a], view.Sides[b]
	return one ~= nil and two ~= nil and one.Team ~= two.Team
end

return table.freeze(WarView)
