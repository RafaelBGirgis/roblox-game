--!strict
-- The mind of a golem that no player leads, and of the squads that follow it (WAR.md). Pure: it reads the war, orders its own side
-- about and says where its golem wants to go and what it strikes. It knows no more than a player sees on the map, and thinks slower.
local WarConfig = require(script.Parent.Parent.Parent.Config.WarConfig)
local WarSim = require(script.Parent.Parent.WarSim)

export type Numbers = {
	ThinkEvery: number, -- seconds between two plans
	Dare: number, -- goes for a place when it is so many times as strong as who stands there
	Speed: number, -- studs a second of its golem
	Rest: number, -- share of its courage at which it walks home
	Aim: number, -- studs a thrown rock may miss by
	Pause: number, -- seconds between two blows, whatever is ready
}
export type Lord = {
	Side: number,
	Body: number,
	HomeX: number,
	HomeZ: number,
	Numbers: Numbers,
	ThinkAt: number,
	BlowAt: number,
	Target: string?, -- the place its army is after
	Resting: boolean,
	GoX: number, -- where its golem goes
	GoZ: number,
}
export type Blow = { Move: "Stomp" | "Throw", X: number, Z: number }

local GUARD = 110 -- studs round a place that count as being there
local NEAR = 60 -- how near the golem goes to what its army is after
local MOVES = WarConfig.Golem.Moves

local Warlord = {}

function Warlord.New(side: number, body: number, homeX: number, homeZ: number, numbers: Numbers): Lord
	return {
		Side = side,
		Body = body,
		HomeX = homeX,
		HomeZ = homeZ,
		Numbers = numbers,
		ThinkAt = 0,
		BlowAt = 0,
		Target = nil,
		Resting = false,
		GoX = homeX,
		GoZ = homeZ,
	}
end

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- What a squad is worth in a fight
function Warlord.Worth(war: WarSim.War, squad: WarSim.Squad): number
	local kind = war.Kinds[squad.Kind]
	return math.sqrt(squad.Health * squad.Health / squad.PerMan * kind.Damage)
end

local function enemiesAt(war: WarSim.War, side: number, x: number, z: number, radius: number): number
	local sum = 0
	for _, squad in war.Squads do
		if WarSim.Enemies(war, side, squad.Side) and apart(squad.X, squad.Z, x, z) <= radius then
			sum += Warlord.Worth(war, squad)
		end
	end
	for _, body in war.Bodies do
		if
			not body.Down
			and not body.Safe
			and WarSim.Enemies(war, side, body.Side)
			and apart(body.X, body.Z, x, z) <= radius
		then
			sum += 60 * body.Health / body.Most
		end
	end
	return sum
end

-- Calls whoever is good against what the enemies have most of
local function recruit(war: WarSim.War, lord: Lord)
	local many: { [string]: number } = {}
	for _, squad in war.Squads do
		local class = war.Kinds[squad.Kind].Class
		if class and squad.Side ~= 0 and WarSim.Enemies(war, lord.Side, squad.Side) then
			many[class] = (many[class] or 0) + 1
		end
	end
	local best: string?, most = nil, -math.huge
	for id, kind in war.Kinds do
		-- What it can't pay yet it doesn't wait for
		if WarSim.CanRecruit(war, lord.Side, id) then
			local good = if kind.Class then many[WarConfig.Beats[kind.Class]] or 0 else 0
			local score = good + war.Random() * 2 + (if kind.Realm then 0.7 else 0)
			if score > most then
				best, most = id, score
			end
		end
	end
	if best then
		WarSim.Recruit(war, lord.Side, best)
	end
end

local function nearestFirst(list: { WarSim.Squad }, x: number, z: number)
	table.sort(list, function(a: WarSim.Squad, b: WarSim.Squad): boolean
		local one, two = apart(a.X, a.Z, x, z), apart(b.X, b.Z, x, z)
		return if one == two then a.Id < b.Id else one < two
	end)
end

local function plan(war: WarSim.War, lord: Lord, body: WarSim.Body)
	local side = lord.Side
	local team = war.Sides[side].Team
	local numbers = lord.Numbers
	recruit(war, lord)

	local free: { WarSim.Squad } = {}
	for _, squad in war.Squads do
		if squad.Side == side then
			table.insert(free, squad)
		end
	end
	-- `need` in worth; nil: everybody. Gives back what it sent
	local function send(x: number, z: number, need: number?, order: WarSim.Order): number
		nearestFirst(free, x, z)
		local ids: { number }, sent = {}, 0
		while #free > 0 and (need == nil or sent < need) do
			local squad = table.remove(free, 1) :: WarSim.Squad
			sent += Warlord.Worth(war, squad)
			-- The same order again would only make it look for its way anew
			local old = squad.Order
			if old.Do ~= order.Do or old.Place ~= order.Place or old.Body ~= order.Body then
				table.insert(ids, squad.Id)
			end
		end
		if #ids > 0 then
			WarSim.Order(war, side, ids, order)
		end
		return sent
	end

	-- A gemstone lies open: nothing else matters, neither for taking nor for keeping it
	for id, place in war.Places do
		if place.For == team then
			send(place.X, place.Z, nil, { Do = "Capture", Place = id })
			lord.GoX, lord.GoZ = place.X, place.Z
			return
		elseif place.For ~= nil then
			send(place.X, place.Z, nil, { Do = "Defend", Place = id })
			return
		end
	end

	-- Whoever threatens what we hold is met by as many as it takes
	for id, place in war.Places do
		if place.Owner == side then
			local danger = enemiesAt(war, side, place.X, place.Z, GUARD)
			if danger > 0 then
				local all = 0
				for _, squad in free do
					all += Warlord.Worth(war, squad)
				end
				if all >= danger * 0.7 then
					send(place.X, place.Z, danger * 1.3, { Do = "Defend", Place = id })
				end
			end
		end
	end

	-- The rest is the army: it goes where the most is to be had for the least
	local army, middleX, middleZ = 0, 0, 0
	for _, squad in free do
		army += Warlord.Worth(war, squad)
		middleX += squad.X
		middleZ += squad.Z
	end
	if #free > 0 then
		middleX, middleZ = middleX / #free, middleZ / #free
	else
		middleX, middleZ = body.X, body.Z
	end
	local best: WarSim.Place?, most = nil, 0
	for id, place in war.Places do
		if place.For == nil and WarSim.Enemies(war, side, place.Owner) then
			local guards = enemiesAt(war, side, place.X, place.Z, GUARD)
			if army >= guards * numbers.Dare and army > 0 then
				local far = apart(middleX, middleZ, place.X, place.Z)
				local score = (place.Income + 25) / (far + 350) / (1 + guards / math.max(army, 1))
				score *= if place.Owner ~= 0 then 1.25 else 1 -- it hurts somebody as well
				score *= if lord.Target == id then 1.5 else 1 -- it doesn't change its mind lightly
				if score > most then
					best, most = place, score
				end
			end
		end
	end
	local tired = body.Health / body.Most
	if lord.Resting then
		lord.Resting = tired < 0.85
	else
		lord.Resting = tired < numbers.Rest
	end
	if best then
		lord.Target = best.Id
		send(best.X, best.Z, nil, { Do = "Capture", Place = best.Id })
	else
		lord.Target = nil
		send(body.X, body.Z, nil, { Do = "Defend", Body = lord.Body })
	end
	if lord.Resting or best == nil then
		lord.GoX, lord.GoZ = lord.HomeX, lord.HomeZ
	else
		-- Beside its soldiers: not ahead of them, and at the edge of the ring
		local far = apart(middleX, middleZ, best.X, best.Z)
		if far > 260 then
			lord.GoX, lord.GoZ = middleX, middleZ
		else
			local dx, dz = body.X - best.X, body.Z - best.Z
			local out = math.max(1, math.sqrt(dx * dx + dz * dz))
			lord.GoX, lord.GoZ = best.X + dx / out * NEAR, best.Z + dz / out * NEAR
		end
	end
end

-- The blow it strikes now, if any. `ready`: when its moves can be made again (ModeService.Strike keeps it).
function Warlord.Blow(
	war: WarSim.War,
	lord: { Side: number, BlowAt: number, Numbers: { Aim: number, Pause: number, Golems: number? } },
	body: WarSim.Body,
	ready: { [string]: number }
): Blow?
	if war.Clock < lord.BlowAt then
		return nil
	end
	local close, x: number?, z: number?, least = 0, nil, nil, MOVES.Throw.Range :: number
	local function look(at: number, atZ: number, side: number, weight: number)
		if side == 0 or not WarSim.Enemies(war, lord.Side, side) then
			return
		end
		local far = apart(at, atZ, body.X, body.Z)
		if far <= MOVES.Stomp.Radius then
			close += 1
		end
		if far * weight < least and far < MOVES.Throw.Range then
			x, z, least = at, atZ, far * weight
		end
	end
	for _, squad in war.Squads do
		look(squad.X, squad.Z, squad.Side, 1)
	end
	for _, other in war.Bodies do
		if not other.Down and not other.Safe then
			look(other.X, other.Z, other.Side, lord.Numbers.Golems or 0.8)
		end
	end
	local wanted: Blow? = nil
	if close > 0 and war.Clock >= (ready.Stomp or 0) then
		wanted = { Move = "Stomp", X = body.X, Z = body.Z }
	elseif x and z and war.Clock >= (ready.Throw or 0) then
		local aim = lord.Numbers.Aim
		wanted = { Move = "Throw", X = x + (war.Random() * 2 - 1) * aim, Z = z + (war.Random() * 2 - 1) * aim }
	end
	if wanted then
		lord.BlowAt = war.Clock + lord.Numbers.Pause * (0.8 + war.Random() * 0.4)
	end
	return wanted
end

function Warlord.Step(war: WarSim.War, lord: Lord, ready: { [string]: number }): Blow?
	local body = war.Bodies[lord.Body]
	if body == nil or war.Sides[lord.Side] == nil then
		return nil
	end
	if war.Clock >= lord.ThinkAt then
		lord.ThinkAt = war.Clock + lord.Numbers.ThinkEvery
		plan(war, lord, body)
	end
	return if body.Down then nil else Warlord.Blow(war, lord :: any, body, ready)
end

return table.freeze(Warlord)
