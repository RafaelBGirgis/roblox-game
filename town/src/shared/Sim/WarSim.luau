--!strict
-- The war itself (WAR.md): sides, squads that take orders, bodies, places that are held, blows. Pure: the server steps it, and what
-- a mode adds to it goes through the functions here.
local Shared = script.Parent.Parent
local Battlefield = require(Shared.World.Battlefield)
local Land = require(Shared.World.Land)
local WarConfig = require(Shared.Config.WarConfig)
local WarRoute = require(Shared.World.WarRoute)

export type Order = {
	Do: "Move" | "Attack" | "Defend" | "Capture" | "Charge",
	X: number?,
	Z: number?,
	Squad: number?,
	Body: number?,
	Place: string?,
	Face: number?, -- a battlefield: the way they look once they are there
	Unasked: boolean?, -- nobody has told them anything since they came out
}
export type Form = "Line" | "Wall" | "Loose"
export type Side = {
	Id: number,
	Name: string,
	Team: number,
	Color: string, -- of WarConfig.Look.Colors
	Supplies: number?, -- nil: this side calls nobody
	PerMinute: number, -- what it gets right now
	Troops: { [string]: number }?, -- men by kind who wait inside its golem; nil: it calls for supplies
	NextOut: number, -- when the next of them can come out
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
	Form: Form,
	Heart: number, -- 0..1; at 0 they run home. Only on a battlefield
	Toward: string?, -- the place it goes for, when it charges and there is no enemy
	RestAt: { X: number, Z: number }?, -- a mode's: where it waits when it charges and there is nothing to do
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
	Field: Battlefield.Field?, -- the battlefield it is fought on; nil: the overworld
	Gate: number?, -- the body that shuts the castle's gate, as long as it stands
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
local HEART, FORMS, LINE = WarConfig.Heart, WarConfig.Forms, WarConfig.Line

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
-- `field`: the battlefield it is fought on. There squads have heart and forms, stand in lines and mind the walls of a castle
function WarSim.New(random: () -> number, kinds: { [string]: WarConfig.Kind }?, field: Battlefield.Field?): War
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
		Field = field,
		Gate = nil,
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
		Troops = nil,
		NextOut = 0,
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
		Form = "Line",
		Heart = 1,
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
	local men = WarSim.Men(squad)
	squad.Health -= damage
	squad.HurtAt = war.Clock
	if war.Field then
		local fallen = men - math.max(0, WarSim.Men(squad))
		if fallen > 0 then
			tell(
				war,
				{ Kind = "ManLost", Squad = id, Side = squad.Side, By = by, X = squad.X, Z = squad.Z, Amount = fallen }
			)
		end
	end
	if squad.Health <= 0 then
		war.Squads[id] = nil
		tell(war, { Kind = "SquadLost", Squad = id, Side = squad.Side, By = by, X = squad.X, Z = squad.Z })
	elseif war.Field and war.Kinds[squad.Kind].Heart ~= false then
		local gate = if war.Gate then war.Bodies[war.Gate] else nil
		local storms = gate ~= nil and not gate.Down and WarSim.Enemies(war, squad.Side, gate.Side)
		local share = if storms then HEART.Storm else 1
		squad.Heart = math.max(0, squad.Heart - damage / squad.Most * HEART.PerLoss * share)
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
		if war.Field and body.Kind == "Golem" then
			-- Their home has fallen
			for _, squad in war.Squads do
				if squad.Side == body.Side and war.Kinds[squad.Kind].Heart ~= false then
					squad.Heart = math.max(0.05, squad.Heart - HEART.GolemDown)
				end
			end
		end
		if id == war.Gate then
			-- Who stormed it takes heart, archers too: now they go in
			for _, squad in war.Squads do
				if squad.Heart > 0 and WarSim.Enemies(war, squad.Side, body.Side) then
					squad.Heart = math.min(1, squad.Heart + HEART.GateOpen)
				end
			end
			-- And whoever was only waiting beside a golem behind it stands in the way
			local castle = if war.Field then war.Field.Castle else nil
			for side, own in war.Sides do
				local list: { number } = {}
				for squadId, squad in war.Squads do
					if squad.Side == side and squad.Order.Unasked and not WarSim.Enemies(war, side, body.Side) then
						table.insert(list, squadId)
					end
				end
				if castle and own.Troops and #list > 0 then
					local x, z = castle.GateX + LINE.GateBack, castle.GateZ
					WarSim.Order(war, side, list, { Do = "Defend", X = x, Z = z, Face = math.pi / 2 })
				end
			end
		end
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
	elseif order.Do ~= "Charge" then
		return "Nobody understands that."
	end
	return nil
end

-- Squads that are sent to one spot of a battlefield make a line there, right across the way they came: archers behind the others.
-- Each gets its own place, in the order in which they stand already, so that nobody has to cross
local function lineUp(squads: { Squad }, war: War, order: Order): { [Squad]: Order }
	local x, z = order.X :: number, order.Z :: number
	local mx, mz = 0, 0
	for _, squad in squads do
		mx += squad.X / #squads
		mz += squad.Z / #squads
	end
	local dx, dz = x - mx, z - mz
	local far = math.sqrt(dx * dx + dz * dz)
	local face = order.Face or (if far > 12 then math.atan2(-dx, -dz) else squads[1].Turn)
	local ax, az = -math.sin(face), -math.cos(face) -- ahead
	local rows: { { Squad } } = { {}, {} }
	for _, squad in squads do
		table.insert(rows[if war.Kinds[squad.Kind].Reach > LINE.Reach then 2 else 1], squad)
	end
	if #rows[1] == 0 then
		rows = { rows[2] }
	end
	local given: { [Squad]: Order } = {}
	local field = war.Field
	local yard = field ~= nil and field.InYard(x, z)
	for index, row in rows do
		table.sort(row, function(a: Squad, b: Squad): boolean
			local one, two = -a.X * az + a.Z * ax, -b.X * az + b.Z * ax
			return if one == two then a.Id < b.Id else one < two
		end)
		local back = (index - 1) * LINE.Deep
		local function placeOf(column: number, slide: number): (number, number)
			local side = (column - (#row + 1) / 2) * LINE.Wide + slide
			return x - az * side - ax * back, z + ax * side - az * back
		end
		local slide = 0
		if field then
			-- The whole line slides along until as many as can stand on the same side of the castle's wall as the spot itself, or
			-- some would wait behind the wall
			local best = -1
			for step = 0, 2 * #row do
				local try = (if step % 2 == 0 then 1 else -1) * math.ceil(step / 2) * LINE.Wide / 2
				local many = 0
				for column in row do
					many += if field.InYard(placeOf(column, try)) == yard then 1 else 0
				end
				if many > best then
					best, slide = many, try
				end
			end
		end
		for column, squad in row do
			local px, pz = placeOf(column, slide)
			-- Too long a line: its ends come in
			for _ = 1, 8 do
				if field == nil or field.InYard(px, pz) == yard then
					break
				end
				px, pz = x + (px - x) * 0.75, z + (pz - z) * 0.75
			end
			given[squad] = { Do = order.Do, X = px, Z = pz, Face = face }
		end
	end
	return given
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
	local lines: { [Squad]: Order } = {}
	if war.Field and #squads > 0 and order.X and order.Z and (order.Do == "Move" or order.Do == "Defend") then
		local own: { Squad } = {}
		for _, id in squads do
			local squad = war.Squads[id]
			if squad and squad.Side == side and not table.find(own, squad) then
				table.insert(own, squad)
			end
		end
		if #own > 0 then
			lines = lineUp(own, war, order)
		end
	end
	for _, id in squads do
		local squad = war.Squads[id]
		if squad and squad.Side == side then
			squad.Order = lines[squad] or table.clone(order)
			squad.FoeSquad, squad.FoeBody = nil, nil
			squad.Way, squad.WayTo = nil, nil
			many += 1
		end
	end
	return many, if many == 0 then "Choose a squad first." else nil
end

-- How they stand and fight: WarConfig.Forms. How many did it.
function WarSim.Form(war: War, side: number, squads: { number }, form: Form): number
	local many = 0
	for _, id in squads do
		local squad = war.Squads[id]
		if squad and squad.Side == side and FORMS[form] then
			squad.Form = form
			many += 1
		end
	end
	return many
end

-- Troops -----------------------------------------------------------------------------------------------------------------

-- So many squads of each kind wait inside the side's golem and march out of it when they are called
function WarSim.SetTroops(war: War, side: number, squads: { [string]: number })
	local own = war.Sides[side]
	if own then
		local troops: { [string]: number } = {}
		for kind, many in squads do
			troops[kind] = math.floor(many * war.Kinds[kind].Men + 0.5)
		end
		own.Troops = troops
	end
end

-- The same in men, which is what a mode keeps between two fights
function WarSim.SetMen(war: War, side: number, men: { [string]: number })
	local own = war.Sides[side]
	if own then
		own.Troops = table.clone(men)
	end
end

-- Squads that could still come out, and the men in them
function WarSim.CountTroops(war: War, side: number): (number, number)
	local own = war.Sides[side]
	local squads, men = 0, 0
	for kind, many in (if own then own.Troops or {} else {}) :: { [string]: number } do
		squads += math.ceil(many / war.Kinds[kind].Men)
		men += many
	end
	return squads, men
end

-- Everybody a side still has, by kind: on the field and in the golem
function WarSim.MenOf(war: War, side: number): { [string]: number }
	local own = war.Sides[side]
	local men = table.clone(if own and own.Troops then own.Troops else {})
	for _, squad in war.Squads do
		if squad.Side == side then
			men[squad.Kind] = (men[squad.Kind] or 0) + WarSim.Men(squad)
		end
	end
	return men
end

-- Men who can still fight, where a golem that falls has fallen: nobody comes out of it any more
function WarSim.CanFight(war: War, side: number): number
	local sum = 0
	for _, men in WarSim.MenOf(war, side) do
		sum += men
	end
	for _, body in war.Bodies do
		if body.Side == side and body.Kind == "Golem" and body.Down then
			local _, inside = WarSim.CountTroops(war, side)
			return sum - inside
		end
	end
	return sum
end

-- They run home into the golem, and are troops again
local function flee(war: War, squad: Squad)
	local own = war.Sides[squad.Side]
	local men = WarSim.Men(squad)
	if own.Troops then
		own.Troops[squad.Kind] = (own.Troops[squad.Kind] or 0) + men
	end
	war.Squads[squad.Id] = nil
	tell(war, { Kind = "SquadFled", Squad = squad.Id, Side = squad.Side, X = squad.X, Z = squad.Z, Amount = men })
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
			local form = if war.Field then FORMS[squad.Form].Blows else 1
			WarSim.HurtSquad(war, squad.Id, damage * (1 - 0.4 * out) * form, side)
			hits += 1
		end
	end
	if only ~= "Squads" then
		for _, body in bodies do
			if not body.Down and not body.Safe then
				local share = if war.Field and body.Kind == "Golem" then LINE.Duel else 1
				WarSim.HurtBody(war, body.Id, damage * share, side)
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
	if what == nil or own == nil or (own.Supplies == nil and own.Troops == nil) then
		return false, "Nobody answers that call."
	end
	if own.Troops then
		if (own.Troops[kind] or 0) <= 0 then
			return false, `No more {what.Name} wait inside your golem.`
		elseif war.Clock < own.NextOut then
			return false, "They are still coming down."
		elseif WarSim.CountSquads(war, side) >= MOST.SideSquads then
			return false, `You lead {MOST.SideSquads} squads. That is all you can.`
		elseif count(war.Squads) >= MOST.Squads then
			return false, "There is no room for more squads."
		end
		return true, nil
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

-- The way from a golem to its enemies: the nearest golem, else the nearest squad, else the middle of the field
local function ahead(war: War, side: number, x: number, z: number): (number, number)
	local field = war.Field
	local gx, gz = if field then field.X else x, if field then field.Z else z - 1
	local least = math.huge
	for _, squad in war.Squads do
		local far = apart(squad.X, squad.Z, x, z)
		if WarSim.Enemies(war, side, squad.Side) and far < least then
			gx, gz, least = squad.X, squad.Z, far
		end
	end
	for _, body in war.Bodies do
		if WarSim.Enemies(war, side, body.Side) and body.Kind == "Golem" and not body.Down then
			gx, gz = body.X, body.Z
		end
	end
	local far = apart(gx, gz, x, z)
	if far < 1 then
		return 0, -1
	end
	return (gx - x) / far, (gz - z) / far
end

-- The soldiers' place beside their golem: rows of four before it, looking at the enemy
local function escort(war: War, squad: Squad, body: Body): (number, number, number)
	local dx, dz = ahead(war, squad.Side, body.X, body.Z)
	local side = (squad.Seat % LINE.Escort - (LINE.Escort - 1) / 2) * LINE.Wide
	local out = body.Radius + LINE.Before + math.floor(squad.Seat / LINE.Escort) * LINE.Deep
	return body.X + dx * out - dz * side, body.Z + dz * out + dx * side, math.atan2(-dx, -dz)
end

-- Out of the golem, between its feet, to their place before it
local function marchOut(war: War, own: Side, kind: string): (Squad?, string?)
	local troops = own.Troops :: { [string]: number }
	for _, body in war.Bodies do
		if body.Side == own.Id and body.Kind == "Golem" and not body.Down and not body.Safe then
			local men = math.min(war.Kinds[kind].Men, troops[kind])
			local dx, dz = ahead(war, own.Id, body.X, body.Z)
			local x, z = body.X + dx * 6, body.Z + dz * 6
			local castle = if war.Field then war.Field.Castle else nil
			local gate = if war.Gate then war.Bodies[war.Gate] else nil
			if castle and gate and not gate.Down and WarSim.Enemies(war, own.Id, gate.Side) then
				-- A golem that stands at the shut gate reaches over it; its soldiers have to break it first
				x = math.min(x, castle.GateX - gate.Radius)
			end
			local squad = WarSim.AddSquad(war, own.Id, kind, x, z, men)
			if squad then
				troops[kind] -= men
				own.NextOut = war.Clock + LINE.OutEvery
				squad.Turn = math.atan2(-dx, -dz)
				squad.Order = { Do = "Defend", Body = body.Id, Unasked = true }
			end
			return squad, if squad then nil else "There is no room for more squads."
		end
	end
	return nil, "Your golem is down. Nobody can come out."
end

function WarSim.Recruit(war: War, side: number, kind: string): (Squad?, string?)
	local can, reason = WarSim.CanRecruit(war, side, kind)
	if not can then
		return nil, reason
	end
	local own = war.Sides[side]
	if own.Troops then
		return marchOut(war, own, kind)
	end
	local x, z = musterAt(war, side, kind)
	if x == nil or z == nil then
		return nil, "Your golem has to get up first."
	end
	local turn = war.Random() * math.pi * 2
	local squad = WarSim.AddSquad(war, side, kind, x + math.cos(turn) * 24, z + math.sin(turn) * 24)
	if squad then
		own.Supplies = (own.Supplies or 0) - war.Kinds[kind].Cost
	end
	return squad, nil
end

-- A step -----------------------------------------------------------------------------------------------------------------

-- Where a squad stands among others at the same goal: a sunflower of seats
local function seatAt(war: War, squad: Squad, x: number, z: number): (number, number)
	if squad.Seat == 0 or squad.Order.Face then
		return x, z
	end
	local out = WarConfig.Apart * math.sqrt(squad.Seat)
	local turn = squad.Seat * 2.4
	return x + math.cos(turn) * out, z + math.sin(turn) * out
end

local function march(war: War, squad: Squad, x: number, z: number, near: number, dt: number): boolean
	local far = apart(squad.X, squad.Z, x, z)
	-- A step ends right at `near`; without the little more, rounding would let it walk on the spot for ever
	if far <= near + 0.05 then
		squad.Way, squad.WayTo = nil, nil
		return true
	end
	local to = squad.WayTo
	if squad.Way == nil or to == nil or apart(to[1], to[2], x, z) > math.max(20, far * 0.15) then
		local field = war.Field
		squad.Way = if field then field.Find(squad.X, squad.Z, x, z) else WarRoute.Find(squad.X, squad.Z, x, z)
		squad.WayAt, squad.WayTo = 1, { x, z }
	end
	local way = squad.Way :: { WarRoute.Point }
	-- The goal itself may move a little on the way there
	local kind = war.Kinds[squad.Kind]
	local pace = 1
	if war.Field then
		pace = FORMS[squad.Form].Speed
	else
		local _, afloat = Land.TravelAt(squad.X, squad.Z)
		local edge = Land.RoadAt(squad.X, squad.Z)
		pace = if afloat then WarConfig.WetSpeed elseif edge and edge <= 0 then WarConfig.RoadSpeed else 1
	end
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

-- The shut gate that stands between a squad and where it wants to go; nil when nothing does
local function shutGate(war: War, squad: Squad, x: number, z: number): Body?
	local field = war.Field
	local gate = if war.Gate then war.Bodies[war.Gate] else nil
	if
		field == nil
		or gate == nil
		or gate.Down
		or not WarSim.Enemies(war, squad.Side, gate.Side)
		or field.InYard(squad.X, squad.Z) == field.InYard(x, z)
	then
		return nil
	end
	return gate
end

type Blow = { Squad: number?, Body: number?, Damage: number, By: number }

-- Goes for its foe, and strikes when it is near enough
local function fight(war: War, squad: Squad, dt: number, blows: { Blow }, onMarch: boolean): boolean
	local kind = war.Kinds[squad.Kind]
	local foe = if squad.FoeSquad then war.Squads[squad.FoeSquad] else nil
	local big = if squad.FoeBody then war.Bodies[squad.FoeBody] else nil
	local x, z, room: number, harm: number
	if foe or big then
		-- Arrows fly over a wall; whoever has to go there first needs the gate
		local at: { X: number, Z: number } = foe or big :: any
		local reach = kind.Reach + (if foe then 4 else (big :: Body).Radius)
		local gate = if apart(squad.X, squad.Z, at.X, at.Z) > reach or kind.Reach <= LINE.Reach
			then shutGate(war, squad, at.X, at.Z)
			else nil
		if gate then
			foe, big = nil, gate
			squad.FoeSquad, squad.FoeBody = nil, gate.Id
		end
	end
	if foe then
		x, z, room = foe.X, foe.Z, 4
		harm = factor(kind.Class, war.Kinds[foe.Kind].Class)
		if war.Field then
			local form = FORMS[foe.Form]
			harm *= LINE.Harm * FORMS[squad.Form].Hand * (if kind.Reach > LINE.Reach then form.Arrows else form.Hands)
		end
	elseif big and not big.Down and not big.Safe then
		x, z, room = big.X, big.Z, big.Radius
		harm = kind.Siege * (if war.Field and big.Kind == "Golem" then LINE.ToGolem else 1)
	else
		return false
	end
	local field, gate = war.Field, if war.Gate then war.Bodies[war.Gate] else nil
	local walled = field ~= nil and gate ~= nil and field.InYard(squad.X, squad.Z) ~= field.InYard(x, z)
	-- Once the gate is broken, those who storm go in: from outside archers would only see the wall
	local into = walled
		and gate ~= nil
		and gate.Down
		and squad.Order.Do ~= "Defend"
		and WarSim.Enemies(war, squad.Side, gate.Side)
	if into or apart(squad.X, squad.Z, x, z) > kind.Reach + room then
		if not onMarch then
			-- Right up to them, so that nobody counts as arrived while still outside the gate
			march(war, squad, x, z, if into then 1 else (kind.Reach + room) * 0.85, dt)
		end
		return not onMarch
	end
	squad.Fighting = true
	squad.Turn = math.atan2(-(x - squad.X), -(z - squad.Z))
	local damage = WarSim.Men(squad) * kind.Damage * harm * dt * (0.8 + 0.4 * war.Random())
	if onMarch then
		damage *= WarConfig.MarchDamage
	end
	if walled and foe and gate and not gate.Down then
		damage *= LINE.Wall -- they shoot over it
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
	squad.Order = { Do = "Defend", X = x, Z = z, Face = squad.Order.Face }
end

-- A charge with no enemy on the field goes for the nearest place to take: the ropes of a siege. Not all for the same one,
-- and no more than are of use there
local function chargePlace(war: War, squad: Squad): Place?
	local best: Place?, least = nil, math.huge
	for id, place in war.Places do
		local owner = war.Sides[place.Owner]
		if mayTake(war, squad.Side, place) and not (owner and owner.Team == war.Sides[squad.Side].Team) then
			local cost, friends = apart(squad.X, squad.Z, place.X, place.Z), 0
			for _, other in war.Squads do
				local isFriend = other ~= squad and other.Side == squad.Side
				if isFriend and other.Order.Do == "Charge" and other.Toward == id then
					cost += WarConfig.ChargeApart
					friends += 1
				end
			end
			if friends >= WarConfig.ChargeMost then
				continue
			end
			if cost < least or (cost == least and best and id < best.Id) then
				best, least = place, cost
			end
		end
	end
	return best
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
	elseif order.Do == "Charge" then
		squad.FoeSquad, squad.FoeBody = findFoe(war, squad, squad.X, squad.Z, math.huge)
		local place = if fight(war, squad, dt, blows, false) then nil else chargePlace(war, squad)
		squad.Toward = if place then place.Id else nil
		if place then
			march(war, squad, place.X, place.Z, place.Radius * 0.6, dt)
		elseif not squad.Moving and not squad.Fighting and squad.RestAt then
			march(war, squad, squad.RestAt.X, squad.RestAt.Z, WarConfig.Arrived, dt)
		end
		return
	elseif order.Do == "Move" then
		local x, z = seatAt(war, squad, order.X :: number, order.Z :: number)
		squad.FoeSquad, squad.FoeBody = findFoe(war, squad, squad.X, squad.Z, war.Kinds[squad.Kind].Reach + 4)
		if war.Field then
			local gate = shutGate(war, squad, x, z)
			if gate then
				squad.FoeSquad, squad.FoeBody = nil, gate.Id
				fight(war, squad, dt, blows, false)
				return
			end
		end
		fight(war, squad, dt, blows, true)
		if march(war, squad, x, z, WarConfig.Arrived, dt) then
			settle(squad, x, z)
			squad.Turn = order.Face or squad.Turn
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
		sx, sz = seatAt(war, squad, x, z)
		if body and war.Field and body.Kind == "Golem" then
			local face
			sx, sz, face = escort(war, squad, body)
			if apart(squad.X, squad.Z, sx, sz) <= WarConfig.Arrived + 1 then
				squad.Turn = face
			end
		elseif body then
			-- Around the body, not under its feet
			local out = body.Radius + 14
			local turn = squad.Seat * 2.4
			sx, sz = x + math.cos(turn) * out, z + math.sin(turn) * out
		elseif place and apart(sx, sz, x, z) > place.Radius - 6 then
			local turn = squad.Seat * 2.4
			sx, sz = x + math.cos(turn) * (place.Radius - 6), z + math.sin(turn) * (place.Radius - 6)
		end
	end
	if war.Field then
		local gate = shutGate(war, squad, sx, sz)
		if gate then
			squad.FoeSquad, squad.FoeBody = nil, gate.Id
			fight(war, squad, dt, blows, false)
			return
		end
	end
	if march(war, squad, sx, sz, WarConfig.Arrived, dt) and order.Face then
		squad.Turn = order.Face
	end
end

-- Heart comes back when they are left alone, faster beside their golem. Without any they run
local function stepHeart(war: War, squad: Squad, dt: number)
	if war.Kinds[squad.Kind].Heart == false then
		return
	elseif squad.Heart <= 0 then
		flee(war, squad)
		return
	elseif squad.Heart >= 1 or war.Clock - squad.HurtAt < HEART.After then
		return
	end
	local home: Body? = nil
	for _, body in war.Bodies do
		if body.Side == squad.Side and body.Kind == "Golem" and not body.Down then
			home = body
		end
	end
	if home then
		local near = apart(home.X, home.Z, squad.X, squad.Z) <= WarConfig.Rest.Within
		squad.Heart = math.min(1, squad.Heart + dt * (if near then HEART.Near else HEART.PerSecond))
	end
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
	if war.Field then
		stepHeart(war, squad, dt)
		return -- whoever fell stays away until the fight is over
	end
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

-- Men step over into a squad of their kind, which takes as much heart as they bring
local function fill(squad: Squad, many: number, heart: number)
	local men = WarSim.Men(squad)
	squad.Heart = (squad.Heart * men + heart * many) / (men + many)
	squad.Health = math.min(squad.Most, squad.Health + many * squad.PerMan)
end

-- Worn squads that stand in peace beside their golem become whole ones: of one kind they join up, and then men of that kind come down
-- to the one that is still short. That makes places free for the squads that wait inside
local function joinUp(war: War)
	for _, body in war.Bodies do
		local own = war.Sides[body.Side]
		local troops = if own then own.Troops else nil
		if body.Kind ~= "Golem" or body.Down or body.Safe or troops == nil then
			continue
		end
		local short: { Squad } = {}
		for _, squad in war.Squads do
			if
				squad.Side == body.Side
				and WarSim.Men(squad) * squad.PerMan < squad.Most
				and not squad.Fighting
				and squad.Order.Do == "Defend"
				and war.Clock - squad.HurtAt >= LINE.JoinAfter
				and apart(squad.X, squad.Z, body.X, body.Z) <= WarConfig.Rest.Within
			then
				table.insert(short, squad)
			end
		end
		-- The largest first
		table.sort(short, function(a: Squad, b: Squad): boolean
			local ours, theirs = WarSim.Men(a), WarSim.Men(b)
			return if ours == theirs then a.Id < b.Id else ours > theirs
		end)
		local first: { [string]: Squad? } = {}
		for _, squad in short do
			local into = first[squad.Kind]
			if into == nil then
				first[squad.Kind] = squad
				continue
			end
			local room = math.floor(into.Most / into.PerMan + 0.5) - WarSim.Men(into)
			local heart = squad.Heart
			local many = WarSim.TakeMen(war, squad.Id, room)
			fill(into, many, heart)
			if many == room then
				first[squad.Kind] = if war.Squads[squad.Id] then squad else nil
			end
		end
		for kind, squad in first do
			local many = math.min(LINE.JoinMen, troops[kind] or 0)
			if squad and many > 0 then
				troops[kind] -= many
				fill(squad, many, 1)
			end
		end
	end
end

-- Friends who stand on each other's feet move apart
-- Nobody is pushed through a wall
local function nudge(war: War, squad: Squad, dx: number, dz: number)
	local x, z = squad.X + dx, squad.Z + dz
	local field = war.Field
	if field and field.InYard(x, z) ~= field.InYard(squad.X, squad.Z) then
		return
	end
	squad.X, squad.Z = x, z
end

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
			local want = if war.Field then LINE.Wide * 0.62 else WarConfig.Apart * 0.7
			if far < want and not (one.Moving and two.Moving) and not WarSim.Enemies(war, one.Side, two.Side) then
				if far < 0.1 then
					local turn = one.Id * 2.4
					dx, dz, far = math.cos(turn), math.sin(turn), 1
				end
				local push = math.min(want - far, (if war.Field then 18 else 10) * dt) / 2 / far
				nudge(war, one, -dx * push, -dz * push)
				nudge(war, two, dx * push, dz * push)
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
	if war.Field then
		joinUp(war)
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
