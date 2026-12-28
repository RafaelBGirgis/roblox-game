--!strict
-- The war itself (WAR.md): sides, squads that take orders, bodies, places that are held, blows. Pure: the server steps it, and what
-- a mode adds to it goes through the functions here.
local Shared = script.Parent.Parent
local Land = require(Shared.World.Land)
local WarConfig = require(Shared.Config.WarConfig)
local WarRoute = require(Shared.World.WarRoute)

export type Order = {
	Do: "Move" | "Attack" | "Defend" | "Capture",
	X: number?,
	Z: number?,
	Squad: number?,
	Body: number?,
	Place: string?,
}
export type Side = {
	Id: number,
	Name: string,
	Team: number,
	Color: string, -- of WarConfig.Look.Colors
	Supplies: number?, -- nil: this side calls nobody
	PerMinute: number, -- what it gets right now
}
export type Squad = {
	Id: number,
	Side: number,
	Kind: string,
	Health: number,
	Most: number,
	PerMan: number, -- of Health
	X: number,
	Z: number,
	Turn: number, -- the way it looks: math.atan2(-dx, -dz)
	Order: Order,
	Seat: number, -- its place among those who stand together
	Way: { WarRoute.Point }?,
	WayAt: number,
	WayTo: WarRoute.Point?,
	FoeSquad: number?, -- whom it strikes or goes for right now
	FoeBody: number?,
	Fighting: boolean,
	Moving: boolean,
	HurtAt: number,
}
export type Body = {
	Id: number,
	Side: number,
	Kind: string, -- "Golem" is moved by the core; anything else is the mode's
	Name: string,
	X: number,
	Z: number,
	Radius: number,
	Health: number,
	Most: number,
	Down: boolean,
	Safe: boolean, -- blows on the ground pass it by, and squads leave it alone
	Damage: number?, -- strikes the nearest enemy by itself
	Reach: number?,
	Every: number?,
	NextBlow: number,
	HurtAt: number,
	Tag: any,
}
export type Place = {
	Id: string,
	Name: string,
	X: number,
	Z: number,
	Radius: number,
	Owner: number,
	Seconds: number,
	Income: number, -- supplies a minute
	Unit: string?,
	For: number?, -- only this team may take it
	Taker: number?, -- side that is taking it
	Share: number, -- 0..1 of that
	ToldAt: number,
}
export type Event = {
	Kind: string,
	Side: number?,
	By: number?,
	Squad: number?,
	Body: number?,
	Place: string?,
	X: number?,
	Z: number?,
	Amount: number?,
}
export type War = {
	Clock: number,
	Sides: { [number]: Side },
	Squads: { [number]: Squad },
	Bodies: { [number]: Body },
	Places: { [string]: Place },
	Events: { Event },
	NextId: number,
	NextWild: number,
	Kinds: { [string]: WarConfig.Kind }, -- those of WarConfig, and the mode's own
	Random: () -> number,
}
export type NewSide = { Name: string, Team: number, Color: string, Supplies: number? }
export type NewBody = {
	Side: number,
	Kind: string,
	Name: string,
	X: number,
	Z: number,
	Radius: number,
	Health: number,
	Damage: number?,
	Reach: number?,
	Every: number?,
	Tag: any,
}
export type NewPlace = {
	Id: string,
	Name: string,
	X: number,
	Z: number,
	Radius: number,
	Owner: number?,
	Seconds: number?,
	Income: number?,
	Unit: string?,
	For: number?,
}

local FREE = 0 -- the free people of the land
local FIRST_WILD = -1000
local MOST = WarConfig.Most

local WarSim = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function count(list: { [any]: any }): number
	local many = 0
	for _ in list do
		many += 1
	end
	return many
end

local function tell(war: War, event: Event)
	table.insert(war.Events, event)
end

local function newId(war: War): number
	war.NextId += 1
	return war.NextId
end

-- `kinds`: squads that only this mode has, with the fields of WarConfig.Kinds (Class nil: outside the circle of what beats what)
function WarSim.New(random: () -> number, kinds: { [string]: WarConfig.Kind }?): War
	local all = table.clone(WarConfig.Kinds) :: { [string]: WarConfig.Kind }
	for id, kind in (kinds or {}) :: { [string]: WarConfig.Kind } do
		assert(all[id] == nil, `there is a kind {id} already`)
		all[id] = kind
	end
	local war: War = {
		Clock = 0,
		Sides = {},
		Squads = {},
		Bodies = {},
		Places = {},
		Events = {},
		NextId = 0,
		NextWild = FIRST_WILD,
		Kinds = all,
		Random = random,
	}
	WarSim.AddSide(war, FREE, { Name = "Free people", Team = FREE, Color = "Grey" })
	return war
end

-- Sides ------------------------------------------------------------------------------------------------------------------

function WarSim.WildId(war: War): number
	war.NextWild -= 1
	return war.NextWild
end

function WarSim.AddSide(war: War, id: number, new: NewSide): Side
	assert((WarConfig.Look.Colors :: any)[new.Color] ~= nil, `no such colour: {new.Color}`)
	local side: Side = {
		Id = id,
		Name = new.Name,
		Team = new.Team,
		Color = new.Color,
		Supplies = new.Supplies,
		PerMinute = 0,
	}
	war.Sides[id] = side
	return side
end

function WarSim.RemoveSide(war: War, id: number)
	war.Sides[id] = nil
	for squadId, squad in war.Squads do
		if squad.Side == id then
			war.Squads[squadId] = nil
		end
	end
	for bodyId, body in war.Bodies do
		if body.Side == id then
			war.Bodies[bodyId] = nil
		end
	end
	for _, place in war.Places do
		if place.Owner == id then
			place.Owner = FREE
			tell(war, { Kind = "PlaceTaken", Place = place.Id, Side = FREE, By = id })
		end
		if place.Taker == id then
			place.Taker, place.Share = nil, 0
		end
	end
end

-- All that one side has goes to another: squads (as many as it may lead), places and supplies. Its bodies stay behind.
function WarSim.HandOver(war: War, from: number, to: number)
	local old, new = war.Sides[from], war.Sides[to]
	if old == nil or new == nil then
		return
	end
	for _, squad in war.Squads do
		if squad.Side == from and WarSim.CountSquads(war, to) < WarConfig.Most.SideSquads then
			squad.Side = to
			squad.Order = { Do = "Defend", X = squad.X, Z = squad.Z }
			squad.Way = nil
		end
	end
	for _, place in war.Places do
		if place.Owner == from then
			place.Owner, place.Taker, place.Share = to, nil, 0
		end
	end
	if old.Supplies and new.Supplies then
		new.Supplies = math.max(old.Supplies, new.Supplies)
	end
end

-- More for calling squads; also less
function WarSim.Give(war: War, id: number, supplies: number)
	local side = war.Sides[id]
	if side and side.Supplies and supplies == supplies then
		side.Supplies = math.clamp(side.Supplies + supplies, 0, WarConfig.Supplies.Most)
	end
end

function WarSim.Enemies(war: War, a: number, b: number): boolean
	local one, two = war.Sides[a], war.Sides[b]
	return one ~= nil and two ~= nil and one.Team ~= two.Team
end

-- Squads -----------------------------------------------------------------------------------------------------------------

function WarSim.CountSquads(war: War, side: number): number
	local many = 0
	for _, squad in war.Squads do
		if squad.Side == side then
			many += 1
		end
	end
	return many
end

function WarSim.Men(squad: Squad): number
	return math.ceil(squad.Health / squad.PerMan - 1e-6)
end

function WarSim.AddSquad(war: War, side: number, kind: string, x: number, z: number, men: number?): Squad?
	local what = war.Kinds[kind]
	assert(what, `no such kind: {kind}`)
	if war.Sides[side] == nil or count(war.Squads) >= MOST.Squads then
		return nil
	end
	local taken: { [number]: boolean } = {}
	for _, other in war.Squads do
		if other.Side == side then
			taken[other.Seat] = true
		end
	end
	local seat = 0
	while taken[seat] do
		seat += 1
	end
	local most = what.Men * what.Health
	local squad: Squad = {
		Id = newId(war),
		Side = side,
		Kind = kind,
		Health = if men then math.clamp(men, 1, what.Men) * what.Health else most,
		Most = most,
		PerMan = what.Health,
		X = x,
		Z = z,
		Turn = 0,
		Order = { Do = "Defend", X = x, Z = z },
		Seat = seat,
		Way = nil,
		WayAt = 1,
		WayTo = nil,
		FoeSquad = nil,
		FoeBody = nil,
		Fighting = false,
		Moving = false,
		HurtAt = -math.huge,
	}
	war.Squads[squad.Id] = squad
	tell(war, { Kind = "SquadBorn", Squad = squad.Id, Side = side, X = x, Z = z })
	return squad
end

function WarSim.RemoveSquad(war: War, id: number)
	war.Squads[id] = nil
end

-- Up to `many` men leave a squad and are the mode's from now on: no loss, nobody runs home. How many it were.
function WarSim.TakeMen(war: War, id: number, many: number): number
	local squad = war.Squads[id]
	if squad == nil then
		return 0
	end
	local men = WarSim.Men(squad)
	local taken = math.clamp(math.floor(many), 0, men)
	if taken >= men then
		war.Squads[id] = nil
	else
		squad.Health = math.min(squad.Health, (men - taken) * squad.PerMan)
	end
	return taken
end

function WarSim.HurtSquad(war: War, id: number, damage: number, by: number?)
	local squad = war.Squads[id]
	if squad == nil or damage <= 0 then
		return
	end
	squad.Health -= damage
	squad.HurtAt = war.Clock
	if squad.Health <= 0 then
		war.Squads[id] = nil
		tell(war, { Kind = "SquadLost", Squad = id, Side = squad.Side, By = by, X = squad.X, Z = squad.Z })
	end
end

-- Bodies -----------------------------------------------------------------------------------------------------------------

function WarSim.AddBody(war: War, new: NewBody): Body?
	if war.Sides[new.Side] == nil or count(war.Bodies) >= MOST.Bodies then
		return nil
	end
	local body: Body = {
		Id = newId(war),
		Side = new.Side,
		Kind = new.Kind,
		Name = new.Name,
		X = new.X,
		Z = new.Z,
		Radius = new.Radius,
		Health = new.Health,
		Most = new.Health,
		Down = false,
		Safe = false,
		Damage = new.Damage,
		Reach = new.Reach,
		Every = new.Every,
		NextBlow = war.Clock + (new.Every or 0),
		HurtAt = -math.huge,
		Tag = new.Tag,
	}
	war.Bodies[body.Id] = body
	return body
end

function WarSim.MoveBody(war: War, id: number, x: number, z: number)
	local body = war.Bodies[id]
	if body and x == x and z == z then
		body.X, body.Z = x, z
	end
end

function WarSim.RaiseBody(war: War, id: number, health: number)
	local body = war.Bodies[id]
	if body then
		local wasDown = body.Down
		body.Health = math.clamp(health, 1, body.Most)
		body.Down = false
		if wasDown then
			tell(war, { Kind = "BodyUp", Body = id, Side = body.Side, X = body.X, Z = body.Z })
		end
	end
end

function WarSim.RemoveBody(war: War, id: number)
	war.Bodies[id] = nil
end

function WarSim.HurtBody(war: War, id: number, damage: number, by: number?)
	local body = war.Bodies[id]
	if body == nil or body.Down or damage <= 0 then
		return
	end
	body.Health = math.max(0, body.Health - damage)
	body.HurtAt = war.Clock
	if body.Health <= 0 then
		body.Down = true
		tell(war, { Kind = "BodyDown", Body = id, Side = body.Side, By = by, X = body.X, Z = body.Z })
	end
end

-- Places -----------------------------------------------------------------------------------------------------------------

function WarSim.AddPlace(war: War, new: NewPlace): Place
	assert(war.Places[new.Id] ~= nil or count(war.Places) < MOST.Places, "too many places")
	local place: Place = {
		Id = new.Id,
		Name = new.Name,
		X = new.X,
		Z = new.Z,
		Radius = new.Radius,
		Owner = new.Owner or FREE,
		Seconds = new.Seconds or WarConfig.Hold.Seconds,
		Income = new.Income or 0,
		Unit = new.Unit,
		For = new.For,
		Taker = nil,
		Share = 0,
		ToldAt = -math.huge,
	}
	war.Places[place.Id] = place
	return place
end

function WarSim.RemovePlace(war: War, id: string)
	war.Places[id] = nil
end

function WarSim.CountPlaces(war: War, side: number): number
	local many = 0
	for _, place in war.Places do
		if place.Owner == side then
			many += 1
		end
	end
	return many
end

-- Orders -----------------------------------------------------------------------------------------------------------------

local function mayTake(war: War, side: number, place: Place): boolean
	local team = war.Sides[side].Team
	return place.For == nil or place.For == team
end

-- Why an order cannot be given; nil when it can
local function wrong(war: War, side: number, order: Order): string?
	local place = if order.Place then war.Places[order.Place] else nil
	local body = if order.Body then war.Bodies[order.Body] else nil
	if order.Do == "Move" then
		if order.X == nil or order.Z == nil then
			return "Where to?"
		end
	elseif order.Do == "Attack" then
		local squad = if order.Squad then war.Squads[order.Squad] else nil
		if body == nil and squad == nil then
			return "They are gone."
		end
		local foe = if body then body.Side else (squad :: Squad).Side
		if not WarSim.Enemies(war, side, foe) then
			return "They are on our side."
		elseif body and body.Safe then
			return "Nobody can get at it now."
		end
	elseif order.Do == "Capture" then
		if place == nil then
			return "There is nothing to take."
		elseif not mayTake(war, side, place) then
			return "That is not for us to take."
		end
	elseif order.Do == "Defend" then
		if (order.Place and place == nil) or (order.Body and body == nil) then
			return "It is gone."
		elseif body and WarSim.Enemies(war, side, body.Side) then
			return "That one is not on our side."
		elseif not (place or body) and (order.X == nil or order.Z == nil) then
			return "Where?"
		end
	else
		return "Nobody understands that."
	end
	return nil
end

function WarSim.Order(war: War, side: number, squads: { number }, order: Order): (number, string?)
	if war.Sides[side] == nil then
		return 0, "You are not in this war."
	end
	local reason = wrong(war, side, order)
	if reason then
		return 0, reason
	end
	local many = 0
	for _, id in squads do
		local squad = war.Squads[id]
		if squad and squad.Side == side then
			squad.Order = table.clone(order)
			squad.FoeSquad, squad.FoeBody = nil, nil
			squad.Way, squad.WayTo = nil, nil
			many += 1
		end
	end
	return many, if many == 0 then "Choose a squad first." else nil
end

-- Blows ------------------------------------------------------------------------------------------------------------------

function WarSim.Near(war: War, x: number, z: number, radius: number, notTeam: number?): ({ Squad }, { Body })
	local squads: { Squad }, bodies: { Body } = {}, {}
	for _, squad in war.Squads do
		if war.Sides[squad.Side].Team ~= notTeam and apart(squad.X, squad.Z, x, z) <= radius then
			table.insert(squads, squad)
		end
	end
	for _, body in war.Bodies do
		if war.Sides[body.Side].Team ~= notTeam and apart(body.X, body.Z, x, z) <= radius + body.Radius then
			table.insert(bodies, body)
		end
	end
	return squads, bodies
end

function WarSim.Strike(
	war: War,
	side: number,
	x: number,
	z: number,
	radius: number,
	damage: number,
	only: string?
): number
	local from = war.Sides[side]
	if from == nil then
		return 0
	end
	local squads, bodies = WarSim.Near(war, x, z, radius, from.Team)
	local hits = 0
	if only ~= "Bodies" then
		for _, squad in squads do
			-- Less at the edge of the blow
			local out = apart(squad.X, squad.Z, x, z) / math.max(1, radius)
			WarSim.HurtSquad(war, squad.Id, damage * (1 - 0.4 * out), side)
			hits += 1
		end
	end
	if only ~= "Squads" then
		for _, body in bodies do
			if not body.Down and not body.Safe then
				WarSim.HurtBody(war, body.Id, damage, side)
				hits += 1
			end
		end
	end
	tell(war, { Kind = "Struck", Side = side, X = x, Z = z, Amount = radius })
	return hits
end

-- New squads -------------------------------------------------------------------------------------------------------------

function WarSim.CanRecruit(war: War, side: number, kind: string): (boolean, string?)
	local what, own = war.Kinds[kind], war.Sides[side]
	if what == nil or own == nil or own.Supplies == nil then
		return false, "Nobody answers that call."
	end
	if not table.find(WarConfig.Trained, kind) then
		local held = false
		for _, place in war.Places do
			held = held or (place.Unit == kind and place.Owner == side)
		end
		if not held then
			return false, `{what.Name} only come while you hold {what.Realm or "their home"}.`
		end
	end
	if WarSim.CountSquads(war, side) >= MOST.SideSquads then
		return false, `You lead {MOST.SideSquads} squads. That is all you can.`
	elseif count(war.Squads) >= MOST.Squads then
		return false, "There is no room for more squads."
	elseif (own.Supplies :: number) < what.Cost then
		return false, `{what.Name} need {what.Cost} supplies.`
	end
	return true, nil
end

local function musterAt(war: War, side: number, kind: string): (number?, number?)
	for _, place in war.Places do
		if place.Unit == kind and place.Owner == side then
			return place.X, place.Z
		end
	end
	for _, body in war.Bodies do
		if body.Side == side and body.Kind == "Golem" and not body.Down and not body.Safe then
			return body.X, body.Z
		end
	end
	for _, place in war.Places do
		if place.Owner == side then
			return place.X, place.Z
		end
	end
	return nil, nil
end

function WarSim.Recruit(war: War, side: number, kind: string): (Squad?, string?)
	local can, reason = WarSim.CanRecruit(war, side, kind)
	if not can then
		return nil, reason
	end
	local x, z = musterAt(war, side, kind)
	if x == nil or z == nil then
		return nil, "Your golem has to get up first."
	end
	local turn = war.Random() * math.pi * 2
	local squad = WarSim.AddSquad(war, side, kind, x + math.cos(turn) * 24, z + math.sin(turn) * 24)
	if squad then
		local own = war.Sides[side]
		own.Supplies = (own.Supplies or 0) - war.Kinds[kind].Cost
	end
	return squad, nil
end

-- A step -----------------------------------------------------------------------------------------------------------------

-- Where a squad stands among others at the same goal: a sunflower of seats
local function seatAt(squad: Squad, x: number, z: number): (number, number)
	if squad.Seat == 0 then
		return x, z
	end
	local out = WarConfig.Apart * math.sqrt(squad.Seat)
	local turn = squad.Seat * 2.4
	return x + math.cos(turn) * out, z + math.sin(turn) * out
end

local function march(war: War, squad: Squad, x: number, z: number, near: number, dt: number): boolean
	local far = apart(squad.X, squad.Z, x, z)
	if far <= near then
		squad.Way, squad.WayTo = nil, nil
		return true
	end
	local to = squad.WayTo
	if squad.Way == nil or to == nil or apart(to[1], to[2], x, z) > math.max(20, far * 0.15) then
		squad.Way = WarRoute.Find(squad.X, squad.Z, x, z)
		squad.WayAt, squad.WayTo = 1, { x, z }
	end
	local way = squad.Way :: { WarRoute.Point }
	-- The goal itself may move a little on the way there
	local kind = war.Kinds[squad.Kind]
	local _, afloat = Land.TravelAt(squad.X, squad.Z)
	local edge = Land.RoadAt(squad.X, squad.Z)
	local pace = if afloat then WarConfig.WetSpeed elseif edge and edge <= 0 then WarConfig.RoadSpeed else 1
	local left = math.min(kind.Speed * pace * dt, far - near)
	squad.Moving = true
	while left > 0 do
		local last = squad.WayAt >= #way
		local gx = if last then x else way[squad.WayAt][1]
		local gz = if last then z else way[squad.WayAt][2]
		local long = apart(squad.X, squad.Z, gx, gz)
		if long > 0.01 then
			squad.Turn = math.atan2(-(gx - squad.X), -(gz - squad.Z))
		end
		if long > left then
			squad.X += (gx - squad.X) / long * left
			squad.Z += (gz - squad.Z) / long * left
			break
		end
		squad.X, squad.Z = gx, gz
		left -= long
		if last then
			break
		end
		squad.WayAt += 1
	end
	return false
end

-- The enemy nearest to a squad, among those within `radius` of a spot. Squads come before bodies that are as near.
local function findFoe(war: War, squad: Squad, x: number, z: number, radius: number): (number?, number?)
	local team = war.Sides[squad.Side].Team
	local foe: number?, big: number?, least = nil, nil, math.huge
	for id, other in war.Squads do
		if war.Sides[other.Side].Team ~= team and apart(other.X, other.Z, x, z) <= radius then
			local far = apart(other.X, other.Z, squad.X, squad.Z)
			if id == squad.FoeSquad then
				far *= 0.7 -- not a new one all the time
			end
			if far < least or (far == least and foe ~= nil and id < foe) then
				foe, least = id, far
			end
		end
	end
	for id, other in war.Bodies do
		if war.Sides[other.Side].Team ~= team and not other.Down and not other.Safe then
			if apart(other.X, other.Z, x, z) <= radius + other.Radius then
				local far = apart(other.X, other.Z, squad.X, squad.Z) - other.Radius + 25
				if far < least then
					foe, big, least = nil, id, far
				end
			end
		end
	end
	return foe, big
end

local function factor(own: string?, other: string?): number
	if own == nil or other == nil then
		return 1
	elseif WarConfig.Beats[own] == other then
		return WarConfig.Good
	elseif WarConfig.Beats[other] == own then
		return WarConfig.Bad
	end
	return 1
end

type Blow = { Squad: number?, Body: number?, Damage: number, By: number }

-- Goes for its foe, and strikes when it is near enough
local function fight(war: War, squad: Squad, dt: number, blows: { Blow }, onMarch: boolean): boolean
	local kind = war.Kinds[squad.Kind]
	local foe = if squad.FoeSquad then war.Squads[squad.FoeSquad] else nil
	local big = if squad.FoeBody then war.Bodies[squad.FoeBody] else nil
	local x, z, room: number, harm: number
	if foe then
		x, z, room = foe.X, foe.Z, 4
		harm = factor(kind.Class, war.Kinds[foe.Kind].Class)
	elseif big and not big.Down and not big.Safe then
		x, z, room = big.X, big.Z, big.Radius
		harm = kind.Siege
	else
		return false
	end
	if apart(squad.X, squad.Z, x, z) > kind.Reach + room then
		if not onMarch then
			march(war, squad, x, z, (kind.Reach + room) * 0.85, dt)
		end
		return not onMarch
	end
	squad.Fighting = true
	squad.Turn = math.atan2(-(x - squad.X), -(z - squad.Z))
	local damage = WarSim.Men(squad) * kind.Damage * harm * dt * (0.8 + 0.4 * war.Random())
	if onMarch then
		damage *= WarConfig.MarchDamage
	end
	table.insert(blows, {
		Squad = if foe then foe.Id else nil,
		Body = if foe then nil elseif big then big.Id else nil,
		Damage = damage,
		By = squad.Side,
	})
	return true
end

local function settle(squad: Squad, x: number, z: number)
	squad.Order = { Do = "Defend", X = x, Z = z }
end

local function stepSquad(war: War, squad: Squad, dt: number, blows: { Blow })
	squad.Fighting, squad.Moving = false, false
	local order = squad.Order
	if order.Do == "Attack" then
		squad.FoeSquad, squad.FoeBody = order.Squad, order.Body
		if not fight(war, squad, dt, blows, false) then
			settle(squad, squad.X, squad.Z)
		end
		return
	elseif order.Do == "Move" then
		local x, z = seatAt(squad, order.X :: number, order.Z :: number)
		squad.FoeSquad, squad.FoeBody = findFoe(war, squad, squad.X, squad.Z, war.Kinds[squad.Kind].Reach + 4)
		fight(war, squad, dt, blows, true)
		if march(war, squad, x, z, WarConfig.Arrived, dt) then
			settle(squad, x, z)
		end
		return
	end

	-- Defend and Capture: something to stay with
	local x, z = squad.X, squad.Z
	local reach = WarConfig.Guard
	local place = if order.Place then war.Places[order.Place] else nil
	local body = if order.Body then war.Bodies[order.Body] else nil
	if place then
		x, z = place.X, place.Z
		reach = math.max(reach, place.Radius + 10)
	elseif body then
		x, z = body.X, body.Z
		reach += body.Radius
	elseif order.X and order.Z then
		x, z = order.X, order.Z
	else
		settle(squad, squad.X, squad.Z)
		return
	end
	local far = apart(squad.X, squad.Z, x, z)
	if far < reach + WarConfig.Leash then
		squad.FoeSquad, squad.FoeBody = findFoe(war, squad, x, z, reach)
	else
		-- Still on the way: only whoever stands in it
		squad.FoeSquad, squad.FoeBody = findFoe(war, squad, squad.X, squad.Z, WarConfig.Notice)
	end
	if fight(war, squad, dt, blows, false) then
		return
	end
	local sx, sz = x, z
	if order.Place or order.Body then
		sx, sz = seatAt(squad, x, z)
		if body then
			-- Around the body, not under its feet
			local out = body.Radius + 14
			local turn = squad.Seat * 2.4
			sx, sz = x + math.cos(turn) * out, z + math.sin(turn) * out
		elseif place and apart(sx, sz, x, z) > place.Radius - 6 then
			local turn = squad.Seat * 2.4
			sx, sz = x + math.cos(turn) * (place.Radius - 6), z + math.sin(turn) * (place.Radius - 6)
		end
	end
	march(war, squad, sx, sz, WarConfig.Arrived, dt)
end

local function stepPlace(war: War, place: Place, dt: number)
	-- Who stands in the ring
	local many: { [number]: number } = {} -- by side
	local owner = war.Sides[place.Owner]
	local defended = false
	local best: number?, most = nil, 0
	for _, squad in war.Squads do
		if apart(squad.X, squad.Z, place.X, place.Z) <= place.Radius then
			if owner and war.Sides[squad.Side].Team == owner.Team then
				defended = true
			elseif mayTake(war, squad.Side, place) then
				many[squad.Side] = (many[squad.Side] or 0) + 1
				if many[squad.Side] > most or (many[squad.Side] == most and best and squad.Side < best) then
					best, most = squad.Side, many[squad.Side]
				end
			end
		end
	end
	local rivals = false -- of two teams that both want it
	for side in many do
		if best and WarSim.Enemies(war, side, best) then
			rivals = true
		end
	end
	if best and not (owner and owner.Id == FREE) and war.Clock - place.ToldAt >= WarConfig.AttackedEvery then
		place.ToldAt = war.Clock
		tell(war, { Kind = "PlaceAttacked", Place = place.Id, Side = place.Owner, By = best, X = place.X, Z = place.Z })
	end
	if defended or rivals then
		return
	end
	local hold = WarConfig.Hold
	if best then
		if place.Taker ~= best and place.Taker and WarSim.Enemies(war, place.Taker, best) then
			place.Share = 0
		end
		place.Taker = best
		local pace = math.min(hold.Fastest, 1 + hold.PerSquad * (most - 1))
		place.Share += dt * pace / place.Seconds
		if place.Share >= 1 then
			local before = place.Owner
			place.Owner, place.Taker, place.Share = best, nil, 0
			tell(war, { Kind = "PlaceTaken", Place = place.Id, Side = best, By = before, X = place.X, Z = place.Z })
		end
	elseif place.Share > 0 then
		place.Share = math.max(0, place.Share - dt * hold.Fade / place.Seconds)
		if place.Share == 0 then
			place.Taker = nil
		end
	end
end

-- Men come back to a squad that rests beside its golem or in a place of its side
local function rest(war: War, squad: Squad, dt: number)
	local rules = WarConfig.Rest
	if squad.Health >= squad.Most or squad.Fighting or war.Clock - squad.HurtAt < rules.After then
		return
	end
	local home = false
	for _, body in war.Bodies do
		home = home
			or (
				body.Side == squad.Side
				and body.Kind == "Golem"
				and not body.Down
				and apart(body.X, body.Z, squad.X, squad.Z) <= rules.Within
			)
	end
	for _, place in war.Places do
		home = home or (place.Owner == squad.Side and apart(place.X, place.Z, squad.X, squad.Z) <= rules.Within)
	end
	if home then
		squad.Health = math.min(squad.Most, squad.Health + squad.Most * rules.PerSecond * dt)
	end
end

-- Friends who stand on each other's feet move apart
local function spread(war: War, dt: number)
	local list: { Squad } = {}
	for _, squad in war.Squads do
		table.insert(list, squad)
	end
	for index, one in list do
		for other = index + 1, #list do
			local two = list[other]
			local dx, dz = two.X - one.X, two.Z - one.Z
			local far = math.sqrt(dx * dx + dz * dz)
			local want = WarConfig.Apart * 0.7
			if far < want and not (one.Moving and two.Moving) and not WarSim.Enemies(war, one.Side, two.Side) then
				if far < 0.1 then
					local turn = one.Id * 2.4
					dx, dz, far = math.cos(turn), math.sin(turn), 1
				end
				local push = math.min(want - far, 10 * dt) / 2 / far
				one.X -= dx * push
				one.Z -= dz * push
				two.X += dx * push
				two.Z += dz * push
			end
		end
	end
end

local function stepBody(war: War, body: Body)
	local damage, reach, every = body.Damage, body.Reach, body.Every
	if body.Down or damage == nil or reach == nil or every == nil or war.Clock < body.NextBlow then
		return
	end
	local squads, bodies = WarSim.Near(war, body.X, body.Z, reach, war.Sides[body.Side].Team)
	local best: { X: number, Z: number }?, least = nil, math.huge
	for _, squad in squads do
		local far = apart(squad.X, squad.Z, body.X, body.Z)
		if far < least then
			best, least = squad :: any, far
		end
	end
	for _, other in bodies do
		local far = apart(other.X, other.Z, body.X, body.Z)
		if not other.Down and not other.Safe and far < least then
			best, least = other :: any, far
		end
	end
	if best then
		body.NextBlow = war.Clock + every
		WarSim.Strike(war, body.Side, best.X, best.Z, 14, damage)
	end
end

function WarSim.Step(war: War, dt: number): { Event }
	war.Clock += dt
	for _, side in war.Sides do
		local had = side.Supplies
		if had then
			local income = WarConfig.Supplies.PerMinute
			for _, place in war.Places do
				if place.Owner == side.Id then
					income += place.Income
				end
			end
			side.PerMinute = income
			side.Supplies = math.min(math.max(WarConfig.Supplies.Most, had), had + income / 60 * dt)
		end
	end
	local blows: { Blow } = {}
	for _, squad in war.Squads do
		stepSquad(war, squad, dt, blows)
	end
	-- All at once, so that nobody is first
	for _, blow in blows do
		if blow.Squad then
			WarSim.HurtSquad(war, blow.Squad, blow.Damage, blow.By)
		elseif blow.Body then
			WarSim.HurtBody(war, blow.Body, blow.Damage, blow.By)
		end
	end
	for _, body in war.Bodies do
		stepBody(war, body)
	end
	for _, squad in war.Squads do
		rest(war, squad, dt)
	end
	spread(war, dt)
	for _, place in war.Places do
		stepPlace(war, place, dt)
	end
	local events = war.Events
	war.Events = {}
	return events
end

return table.freeze(WarSim)
