--!strict
-- Who leads an army on a battlefield when no player does (WAR.md, "Battlefields"): calls soldiers out of its golem, draws them up,
-- waits, attacks, falls back, storms or holds a castle, and says where its golem goes and what it strikes. Pure.
local WarConfig = require(script.Parent.Parent.Parent.Config.WarConfig)
local WarSim = require(script.Parent.Parent.WarSim)
local Warlord = require(script.Parent.Warlord)

export type Numbers = {
	ThinkEvery: number, -- seconds between two plans
	Out: number, -- squads it leads at once
	Wait: number, -- seconds it stands in line before it attacks
	Dare: number, -- falls back when it is less than so many times as strong as the enemies
	Speed: number, -- studs a second of its golem
	Aim: number, -- studs a thrown rock may miss by
	Pause: number, -- seconds between two blows
	Duel: number?, -- in its own yard: the smaller, the rather it throws at the golem there than at soldiers; 0.8 unless said
	Forms: boolean, -- knows walls and loose lines
}
export type Captain = {
	Side: number,
	Body: number,
	Numbers: Numbers,
	ThinkAt: number,
	BlowAt: number,
	Mood: "Form" | "Attack" | "Back" | "Hold",
	Since: number,
	GoX: number,
	GoZ: number,
	Golems: number?, -- Numbers.Duel, while there is one
	Round: number, -- 1 or -1: which way he goes round there
}

local LINE = WarConfig.Line
local NEAR_GOLEM = 80 -- studs: loose lines beside an enemy golem
local CLOSE = 130 -- enemies this near end the waiting
local GATE_BACK = 46 -- how far behind the gate the defenders stand
local MOST_OUT = 60 -- defenders don't follow further out of the gate
-- A golem against a golem in the yard: he goes round the other one, so far away, and comes close when he can stomp
local DUEL = table.freeze({ Round = 64, Near = 30, Turn = 0.95, Yard = 52, Early = 1.5 })

local Captain = {}

function Captain.New(war: WarSim.War, side: number, body: number, numbers: Numbers): Captain
	local own = war.Bodies[body]
	return {
		Side = side,
		Body = body,
		Numbers = numbers,
		ThinkAt = 0,
		BlowAt = 0,
		Mood = "Form",
		Since = war.Clock,
		GoX = own.X,
		GoZ = own.Z,
		Round = 1,
	}
end

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function call(war: WarSim.War, captain: Captain)
	if WarSim.CountSquads(war, captain.Side) >= captain.Numbers.Out then
		return
	end
	local foes: { [string]: number } = {}
	for _, squad in war.Squads do
		local class = war.Kinds[squad.Kind].Class
		if class and WarSim.Enemies(war, captain.Side, squad.Side) then
			foes[class] = (foes[class] or 0) + 1
		end
	end
	local troops: { [string]: number } = war.Sides[captain.Side].Troops or {}
	local best: string?, most = nil, -math.huge
	for id, men in troops do
		local kind = war.Kinds[id]
		if men > 0 then
			local good = if kind.Class then foes[WarConfig.Beats[kind.Class]] or 0 else 0
			local score = good * 0.5 + men / kind.Men * 0.4 + war.Random()
			if score > most then
				best, most = id, score
			end
		end
	end
	if best then
		WarSim.Recruit(war, captain.Side, best)
	end
end

local function same(a: WarSim.Order, b: WarSim.Order): boolean
	return a.Do == b.Do
		and a.Body == b.Body
		and a.Squad == b.Squad
		and (a.X == nil or b.X == nil or apart(a.X, a.Z or 0, b.X, b.Z or 0) < 30)
end

-- Where he goes when an enemy golem has come into his yard. Whoever stands still there is hit by every rock
local function duel(
	war: WarSim.War,
	captain: Captain,
	body: WarSim.Body,
	foe: WarSim.Body,
	castle: { X: number, Z: number },
	ready: { [string]: number }
)
	local soon = war.Clock + DUEL.Early
	local near = soon >= captain.BlowAt and soon >= (ready.Stomp or 0)
	local turn = math.atan2(body.Z - foe.Z, body.X - foe.X) + (if near then 0 else DUEL.Turn * captain.Round)
	local out = if near then DUEL.Near else DUEL.Round
	local x, z = foe.X + math.cos(turn) * out - castle.X, foe.Z + math.sin(turn) * out - castle.Z
	local far = math.sqrt(x * x + z * z)
	local share = if far > DUEL.Yard then DUEL.Yard / far else 1 -- not into the houses
	captain.GoX, captain.GoZ = castle.X + x * share, castle.Z + z * share
	if share < 1 and not near then
		captain.Round = -captain.Round -- the yard ends here: back the other way
	end
end

local function plan(war: WarSim.War, captain: Captain, body: WarSim.Body, ready: { [string]: number })
	local side, numbers = captain.Side, captain.Numbers
	local field = war.Field
	call(war, captain)

	local hands: { number }, bows: { number }, all: { number } = {}, {}, {}
	local ours, theirs, mx, mz, many = 0, 0, 0, 0, 0
	local nearest = math.huge
	local foe: WarSim.Body? = nil
	for _, other in war.Bodies do
		if other.Kind == "Golem" and WarSim.Enemies(war, side, other.Side) and not other.Down then
			foe = other
			nearest = math.min(nearest, apart(other.X, other.Z, body.X, body.Z))
		end
	end
	for id, squad in war.Squads do
		if squad.Side == side then
			table.insert(if war.Kinds[squad.Kind].Reach > LINE.Reach then bows else hands, id)
			table.insert(all, id)
			ours += Warlord.Worth(war, squad)
			mx, mz, many = mx + squad.X, mz + squad.Z, many + 1
		elseif WarSim.Enemies(war, side, squad.Side) then
			theirs += Warlord.Worth(war, squad)
			nearest = math.min(nearest, apart(squad.X, squad.Z, body.X, body.Z))
		end
	end
	mx, mz = if many > 0 then mx / many else body.X, if many > 0 then mz / many else body.Z
	table.sort(all)
	table.sort(hands)
	table.sort(bows)

	-- Only who doesn't do it already
	local function tell(list: { number }, order: WarSim.Order)
		local new: { number } = {}
		for _, id in list do
			local squad = war.Squads[id]
			if squad and not same(squad.Order, order) then
				table.insert(new, id)
			end
		end
		if #new > 0 then
			WarSim.Order(war, side, if order.X then list else new, order)
		end
	end
	local function mood(new: "Form" | "Attack" | "Back" | "Hold")
		if captain.Mood ~= new then
			captain.Mood, captain.Since = new, war.Clock
		end
	end

	local castle = if field then field.Castle else nil
	local gate = if war.Gate then war.Bodies[war.Gate] else nil
	local shut = gate ~= nil and not gate.Down
	if castle and field and gate and not WarSim.Enemies(war, side, gate.Side) then
		-- It holds the castle: spears behind the gate, bows behind the wall beside it
		mood("Hold")
		local inX, inZ = castle.GateX + GATE_BACK, castle.GateZ
		if shut then
			tell(hands, { Do = "Defend", X = inX + 14, Z = inZ, Face = math.pi / 2 })
			tell(bows, { Do = "Defend", X = inX - 14, Z = inZ, Face = math.pi / 2 })
		else
			-- The gate is broken: at whoever comes in, or stands right before it
			for _, id in all do
				local squad = war.Squads[id]
				local target: number?, least = nil, math.huge
				for otherId, other in war.Squads do
					if WarSim.Enemies(war, side, other.Side) then
						local far = apart(other.X, other.Z, squad.X, squad.Z)
						local near = field.InYard(other.X, other.Z)
							or apart(other.X, other.Z, castle.GateX, castle.GateZ) < MOST_OUT
						if near and far < least then
							target, least = otherId, far
						end
					end
				end
				if target then
					tell({ id }, { Do = "Attack", Squad = target })
				elseif
					foe
					and (
						field.InYard(foe.X, foe.Z)
						or body.Down
						or war.Clock - squad.HurtAt < captain.Numbers.ThinkEvery * 3
					)
				then
					-- Also out of the gate, at a golem that stands there and throws, or when there is nobody left to guard
					tell({ id }, { Do = "Attack", Body = foe.Id })
				else
					tell({ id }, { Do = "Defend", X = inX + 14, Z = inZ, Face = math.pi / 2 })
				end
			end
		end
		if not shut and foe and field.InYard(foe.X, foe.Z) then
			captain.Golems = numbers.Duel
			duel(war, captain, body, foe, castle, ready)
		else
			captain.Golems = nil
			captain.GoX, captain.GoZ = castle.GateX + 74, castle.GateZ
		end
	elseif castle and gate and shut then
		-- It storms one: bows before the wall, the others at the gate
		mood("Attack")
		if war.Clock - captain.Since < numbers.Wait and nearest > CLOSE then
			tell(all, { Do = "Defend", Body = captain.Body })
			captain.GoX, captain.GoZ = body.X, body.Z
		else
			tell(hands, { Do = "Attack", Body = gate.Id })
			tell(bows, { Do = "Defend", X = castle.GateX - 40, Z = castle.GateZ, Face = -math.pi / 2 })
			captain.GoX, captain.GoZ = castle.GateX - 52, castle.GateZ
		end
	else
		if captain.Mood == "Form" then
			if war.Clock - captain.Since > numbers.Wait or nearest < CLOSE then
				mood("Attack")
			end
		elseif captain.Mood == "Attack" and not castle and ours < theirs * numbers.Dare then
			mood("Back")
		elseif captain.Mood == "Back" and (ours > theirs * numbers.Dare * 1.3 or war.Clock - captain.Since > 25) then
			mood("Attack")
		end
		if captain.Mood == "Attack" then
			tell(all, { Do = "Charge" })
			-- Behind its soldiers, but near enough for its fists
			local dx, dz = mx - body.X, mz - body.Z
			local far = math.sqrt(dx * dx + dz * dz)
			if many > 0 and far > 30 then
				captain.GoX, captain.GoZ = mx - dx / far * 24, mz - dz / far * 24
			elseif many == 0 and foe then
				captain.GoX, captain.GoZ = foe.X, foe.Z
			else
				captain.GoX, captain.GoZ = body.X, body.Z
			end
		else
			tell(all, { Do = "Defend", Body = captain.Body })
			captain.GoX, captain.GoZ = body.X, body.Z
		end
	end

	if captain.Mood == "Hold" then
		-- Behind a shut gate only rocks and arrows reach them: apart from each other they lose fewer
		for _, id in all do
			war.Squads[id].Form = if shut then "Loose" else "Line"
		end
	elseif numbers.Forms then
		for _, id in all do
			local squad = war.Squads[id]
			local form: WarSim.Form = "Line"
			if foe and apart(foe.X, foe.Z, squad.X, squad.Z) < NEAR_GOLEM then
				form = "Loose"
			elseif captain.Mood ~= "Attack" and not squad.Fighting and war.Clock - squad.HurtAt < 4 then
				form = "Wall"
			end
			squad.Form = form
		end
	end
end

function Captain.Step(war: WarSim.War, captain: Captain, ready: { [string]: number }): Warlord.Blow?
	local body = war.Bodies[captain.Body]
	if body == nil or war.Sides[captain.Side] == nil then
		return nil
	end
	if war.Clock >= captain.ThinkAt then
		captain.ThinkAt = war.Clock + captain.Numbers.ThinkEvery
		plan(war, captain, body, ready)
	end
	return if body.Down then nil else Warlord.Blow(war, captain :: any, body, ready)
end

return table.freeze(Captain)
