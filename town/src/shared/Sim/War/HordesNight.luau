--!strict
-- The night of the mode Hordes (WAR.md, HORDES.md): the waves, who comes out of which hole, and what creatures do until they
-- climb a golem. On the ground they are squads and bodies of WarSim, on a golem they belong to HordesTown. Pure.
local Shared = script.Parent.Parent.Parent
local Hordes = require(Shared.Config.Modes.Hordes)
local HordesTown = require(script.Parent.HordesTown)
local KingdomTypes = require(Shared.KingdomTypes)
local WarSim = require(script.Parent.Parent.WarSim)

type War = WarSim.War
export type Phase = "Dusk" | "Wave" | "Calm" | "Dawn" | "Lost"
export type Coming = { Kind: string, Men: number, Hole: number, At: number } -- Kind: of Hordes.Kinds, "Ram" or "King"

-- One golem that is defended
export type Golem = {
	Side: number,
	Body: number, -- of WarSim
	Town: HordesTown.Town,
	Scale: number, -- the mode keeps these two up to date
	Yaw: number, -- 0 looks to -Z
	Men: { [string]: number }, -- soldiers by kind, as the night began
}
type Pack = { Squad: number, Kind: string, Men: number, OrderAt: number, ClimbAt: number, SpitAt: number }
type Ram = { Body: number, King: boolean, RamAt: number, Angle: number }

-- Beside the events of HordesTown, which come with Side: "Wave", "Calm" (Count: which one), "Dawn", "Lost" (the night), "Out" (X, Z:
-- a pack comes out), "Open" and "Shut" (Count: which hole), "Bolt" (Side, Node: of the tower, X, Z), "Spit" (X, Z, Side,
-- BuildingId), "Ram" (Body, Side, BuildingId), "Fallen" (Side: this golem's gemstone is gone)
export type Event = {
	Kind: string,
	Side: number?,
	Count: number?,
	X: number?,
	Z: number?,
	Body: number?,
	Id: number?,
	Node: number?,
	Grid: string?,
	BuildingId: number?,
}

export type Night = {
	War: War,
	Wild: number, -- their side
	Team: number, -- of the players
	Level: number, -- 1 is the first night
	Clock: number,
	Phase: Phase,
	PhaseEnds: number,
	Wave: number,
	Coming: { Coming },
	Packs: { Pack },
	Rams: { Ram },
	Golems: { [number]: Golem }, -- by side
	Shut: { [number]: boolean }, -- holes
	Rest: number, -- of a step
	Beaten: number,
	Events: { Event },
	Random: () -> number,
	X: number, -- the middle of the battlefield
	Z: number,
}

local HordesNight = {}

local KINDS = Hordes.Kinds
local BIG = Hordes.Ram

local function report(night: Night, event: Event)
	table.insert(night.Events, event)
end

-- `middle`: of the battlefield
function HordesNight.new(
	war: War,
	level: number,
	team: number,
	random: () -> number,
	middle: { X: number, Z: number }?
): Night
	local wild = WarSim.WildId(war)
	WarSim.AddSide(war, wild, { Name = "The horde", Team = wild, Color = "Red" })
	return {
		War = war,
		Wild = wild,
		Team = team,
		Level = math.max(1, math.floor(level)),
		Clock = 0,
		Phase = "Dusk",
		PhaseEnds = Hordes.DuskSeconds,
		Wave = 0,
		Coming = {},
		Packs = {},
		Rams = {},
		Golems = {},
		Shut = {},
		Rest = 0,
		Beaten = 0,
		Events = {},
		Random = random,
		X = if middle then middle.X else 0,
		Z = if middle then middle.Z else 0,
	}
end

-- Where a hole is, in the studs of the war
function HordesNight.HoleAt(night: Night, hole: number): (number, number)
	local at = Hordes.Holes[hole].At
	return night.X + at.X, night.Z + at.Z
end

-- A player's golem, whose town is `state`: a copy, buildings break on it. `soldiers`: the army that guards it.
function HordesNight.Join(
	night: Night,
	side: number,
	body: number,
	state: KingdomTypes.KingdomState,
	soldiers: { [string]: number },
	scale: number
): Golem
	local golem: Golem = {
		Side = side,
		Body = body,
		Town = HordesTown.new(state, soldiers, night.Random),
		Scale = scale,
		Yaw = 0,
		Men = WarSim.MenOf(night.War, side),
	}
	night.Golems[side] = golem
	return golem
end

function HordesNight.Leave(night: Night, side: number)
	night.Golems[side] = nil
end

-- How strong the horde is: for all towns together.
function HordesNight.SizeOf(night: Night): number
	local size = 0
	for _, golem in night.Golems do
		size += HordesTown.SizeOf(golem.Town.State)
	end
	return size
end

-- Waves ---------------------------------------------------------------------------------------------------------------

-- Who comes in this wave, in the order they come out.
function HordesNight.Muster(night: Night, number: number): { Coming }
	local wave = Hordes.Waves[number]
	local size = HordesNight.SizeOf(night)
	local strength = wave.Strength * size * (1 + Hordes.NightStrength * (night.Level - 1))
	local shares = 0
	for _, name in Hordes.KindOrder do
		shares += if KINDS[name].From <= number then KINDS[name].Share else 0
	end
	local list: { { Kind: string, Men: number } } = {}
	for _, name in Hordes.KindOrder do
		local kind = KINDS[name]
		if kind.From > number then
			continue
		end
		local left = math.max(1, math.round(strength * kind.Share / shares / kind.Worth))
		while left > 0 do
			local men = math.min(left, kind.Men)
			table.insert(list, { Kind = name, Men = men })
			left -= men
		end
	end
	-- Mixed, so that the slow ones are not all last
	for index = #list, 2, -1 do
		local other = math.min(index, 1 + math.floor(night.Random() * index))
		list[index], list[other] = list[other], list[index]
	end
	local rams = if wave.Rams == 0 then 0 else math.max(1, math.round(wave.Rams * math.min(size, 1.6)))
	for index = 1, rams do
		local place = math.max(1, math.ceil(#list * index / (rams + 1)))
		table.insert(list, place, { Kind = if wave.King and index == rams then "King" else "Ram", Men = 1 })
	end
	local coming: { Coming } = {}
	local clocks: { [number]: number } = {}
	for index, one in list do
		local hole = wave.Holes[(index - 1) % #wave.Holes + 1]
		local gap = Hordes.GapSeconds
		local at = clocks[hole] or night.Clock
		clocks[hole] = at + gap[1] + (gap[2] - gap[1]) * night.Random()
		table.insert(coming, { Kind = one.Kind, Men = one.Men, Hole = hole, At = at })
	end
	table.sort(coming, function(a: Coming, b: Coming)
		return a.At < b.At
	end)
	return coming
end

local function burrowId(hole: number): string
	return `Burrow{hole}`
end

local function enter(night: Night, phase: Phase, seconds: number)
	night.Phase = phase
	night.PhaseEnds = night.Clock + seconds
end

local function startWave(night: Night)
	night.Wave += 1
	for _, one in HordesNight.Muster(night, night.Wave) do
		table.insert(night.Coming, one)
	end
	for _, hole in Hordes.Waves[night.Wave].Holes do
		night.Shut[hole] = nil
		if hole > 1 and night.War.Places[burrowId(hole)] == nil then
			local rule = Hordes.Burrow
			local x, z = HordesNight.HoleAt(night, hole)
			WarSim.AddPlace(night.War, {
				Id = burrowId(hole),
				Name = `The burrow in {Hordes.Holes[hole].Name}`,
				X = x,
				Z = z,
				Radius = rule.Radius,
				Owner = night.Wild,
				Seconds = rule.Seconds,
				Income = rule.Income,
				For = night.Team,
			})
			report(night, { Kind = "Open", Count = hole, X = x, Z = z })
		end
	end
	enter(night, "Wave", Hordes.WaveMost)
	report(night, { Kind = "Wave", Count = night.Wave })
end

-- A burrow that squads hold is shut, and goes when the wave is over.
local function lookAtBurrows(night: Night)
	for hole = 2, #Hordes.Holes do
		local place = night.War.Places[burrowId(hole)]
		if place and place.Owner ~= night.Wild and not night.Shut[hole] then
			night.Shut[hole] = true
			report(night, { Kind = "Shut", Count = hole })
		end
	end
end

-- After a wave the wounded are on their feet again, inside the golem
local function healMen(night: Night)
	for side, golem in night.Golems do
		local own = night.War.Sides[side]
		local troops = if own then own.Troops else nil
		if troops then
			local now = WarSim.MenOf(night.War, side)
			for kind, first in golem.Men do
				local fallen = math.max(0, first - (now[kind] or 0))
				troops[kind] = (troops[kind] or 0) + math.floor(fallen * Hordes.Back + 0.5)
			end
		end
	end
end

local function closeBurrows(night: Night)
	for hole = 2, #Hordes.Holes do
		if night.War.Places[burrowId(hole)] then
			WarSim.RemovePlace(night.War, burrowId(hole))
		end
	end
end

local function alive(night: Night): number
	local count = #night.Rams
	for _, pack in night.Packs do
		local squad = night.War.Squads[pack.Squad]
		count += if squad then WarSim.Men(squad) else 0
	end
	for _, golem in night.Golems do
		count += #golem.Town.Foes
	end
	return count
end

local function healthShare(night: Night): number
	return 1 + Hordes.NightHealth * (night.Level - 1)
end

local function comeOut(night: Night)
	while #night.Coming > 0 and night.Coming[1].At <= night.Clock do
		local one = night.Coming[1]
		if #night.Packs >= Hordes.MostPacks or alive(night) + one.Men > Hordes.MostAlive then
			return
		end
		table.remove(night.Coming, 1)
		local x, z = HordesNight.HoleAt(night, if night.Shut[one.Hole] then 1 else one.Hole)
		x += (night.Random() - 0.5) * 12
		z += (night.Random() - 0.5) * 12
		if one.Kind == "Ram" or one.Kind == "King" then
			local king = one.Kind == "King"
			local body = WarSim.AddBody(night.War, {
				Side = night.Wild,
				Kind = one.Kind,
				Name = if king then Hordes.King.Name else BIG.Name,
				X = x,
				Z = z,
				Radius = BIG.Radius * (if king then Hordes.King.Size else 1),
				Health = BIG.Health * healthShare(night) * (if king then Hordes.King.Health else 1),
				Damage = BIG.Damage,
				Reach = BIG.Reach,
				Every = BIG.Every,
				Tag = nil,
			})
			if body then
				table.insert(night.Rams, { Body = body.Id, King = king, RamAt = 0, Angle = 0 })
			end
		else
			local squad = WarSim.AddSquad(night.War, night.Wild, one.Kind, x, z, one.Men)
			if squad then
				table.insert(night.Packs, {
					Squad = squad.Id,
					Kind = one.Kind,
					Men = one.Men,
					OrderAt = 0,
					ClimbAt = 0,
					SpitAt = 0,
				})
			end
		end
		report(night, { Kind = "Out", X = x, Z = z })
	end
end

-- On the ground -------------------------------------------------------------------------------------------------------

-- The nearest golem that still has its gemstone, and how far its middle is.
local function nearestGolem(night: Night, x: number, z: number): (Golem?, number)
	local best: Golem? = nil
	local nearest = math.huge
	for _, golem in night.Golems do
		local body = night.War.Bodies[golem.Body]
		if body and not golem.Town.Taken then
			local away = math.sqrt((body.X - x) ^ 2 + (body.Z - z) ^ 2)
			if away < nearest then
				best, nearest = golem, away
			end
		end
	end
	return best, nearest
end

-- From a golem to a spot on the ground, in the space of its body: X right, Z back.
function HordesNight.SideOf(dx: number, dz: number, yaw: number): { X: number, Y: number, Z: number }
	local length = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
	local sin, cos = math.sin(yaw), math.cos(yaw)
	return { X = (dx * cos - dz * sin) / length, Y = 0, Z = (dx * sin + dz * cos) / length }
end

local function stepPack(night: Night, pack: Pack): boolean
	local war = night.War
	local squad = war.Squads[pack.Squad]
	local men = if squad then WarSim.Men(squad) else 0
	night.Beaten += math.max(0, pack.Men - men)
	pack.Men = men
	if squad == nil then
		return false
	end
	local kind = KINDS[pack.Kind]
	local golem, away = nearestGolem(night, squad.X, squad.Z)
	if golem == nil then
		return true
	end
	local body = war.Bodies[golem.Body]
	local bothered: any = nil
	local nearest = Hordes.Bothered
	for _, other in (WarSim.Near(war, squad.X, squad.Z, Hordes.Bothered, night.Wild)) do
		local gap = math.sqrt((other.X - squad.X) ^ 2 + (other.Z - squad.Z) ^ 2)
		if gap < nearest then
			bothered, nearest = other, gap
		end
	end
	local hold = math.max(Hordes.Grab * golem.Scale, body.Radius + kind.Reach) + 3
	local climbs = kind.Goal == "Heart" or kind.Goal == "Houses"
	if climbs and away <= hold and night.Clock >= pack.ClimbAt then
		-- At its feet nothing holds them back any more
		pack.ClimbAt = night.Clock + Hordes.ClimbEvery
		if WarSim.TakeMen(war, squad.Id, 1) > 0 then
			pack.Men -= 1
			local side = HordesNight.SideOf(squad.X - body.X, squad.Z - body.Z, golem.Yaw)
			HordesTown.Climb(golem.Town, pack.Kind, kind.Health * healthShare(night), side)
		end
		return war.Squads[pack.Squad] ~= nil
	end
	if not climbs and away <= Hordes.SpitFrom + 8 and night.Clock >= pack.SpitAt then
		pack.SpitAt = night.Clock + Hordes.SpitEvery
		if bothered == nil then
			for _ = 1, WarSim.Men(squad) do
				local building = HordesTown.Batter(golem.Town, kind.Batter, true)
				report(night, { Kind = "Spit", X = squad.X, Z = squad.Z, Side = golem.Side, BuildingId = building })
			end
		end
	end
	if night.Clock >= pack.OrderAt then
		pack.OrderAt = night.Clock + Hordes.OrderEvery
		if bothered then
			WarSim.Order(war, night.Wild, { squad.Id }, { Do = "Attack", Squad = bothered.Id })
		elseif climbs then
			WarSim.Order(war, night.Wild, { squad.Id }, { Do = "Attack", Body = golem.Body })
		elseif away > Hordes.SpitFrom + 6 or away < Hordes.SpitFrom - 14 then
			local share = Hordes.SpitFrom / math.max(1, away)
			WarSim.Order(war, night.Wild, { squad.Id }, {
				Do = "Move",
				X = body.X + (squad.X - body.X) * share,
				Z = body.Z + (squad.Z - body.Z) * share,
			})
		end
	end
	return true
end

local function stepRam(night: Night, ram: Ram, dt: number): boolean
	local war = night.War
	local body = war.Bodies[ram.Body]
	if body == nil then
		return false
	elseif body.Down then
		WarSim.RemoveBody(war, ram.Body)
		night.Beaten += 1
		return false
	end
	local golem, away = nearestGolem(night, body.X, body.Z)
	if golem == nil then
		return true
	end
	local goal = war.Bodies[golem.Body]
	local dx, dz = goal.X - body.X, goal.Z - body.Z
	ram.Angle = math.atan2(-dx, -dz)
	local stop = Hordes.Grab * golem.Scale + body.Radius * 0.6
	if away > stop then
		local step = math.min(away - stop, BIG.Speed * dt) / math.max(away, 1e-3)
		WarSim.MoveBody(war, ram.Body, body.X + dx * step, body.Z + dz * step)
		ram.RamAt = math.max(ram.RamAt, night.Clock + BIG.Every * 0.4)
	elseif night.Clock >= ram.RamAt then
		ram.RamAt = night.Clock + BIG.Every
		HordesTown.Daze(golem.Town, BIG.Daze)
		local building = HordesTown.Batter(golem.Town, BIG.Batter * (if ram.King then Hordes.King.Batter else 1), false)
		report(night, { Kind = "Ram", Body = ram.Body, Side = golem.Side, BuildingId = building })
	end
	return true
end

type Target = { Squad: number?, Body: number?, X: number, Z: number, Away: number }

-- Who the towers of a golem can hit down there, the nearest first.
local function inReach(night: Night, golem: Golem): { Target }
	local list: { Target } = {}
	local body = night.War.Bodies[golem.Body]
	if body == nil then
		return list
	end
	local function look(squad: number?, big: number?, x: number, z: number)
		local away = math.sqrt((x - body.X) ^ 2 + (z - body.Z) ^ 2)
		if away <= Hordes.Tower.GroundReach then
			table.insert(list, { Squad = squad, Body = big, X = x, Z = z, Away = away })
		end
	end
	for _, pack in night.Packs do
		local squad = night.War.Squads[pack.Squad]
		if squad then
			look(squad.Id, nil, squad.X, squad.Z)
		end
	end
	for _, ram in night.Rams do
		local big = night.War.Bodies[ram.Body]
		if big and not big.Down then
			look(nil, ram.Body, big.X, big.Z)
		end
	end
	table.sort(list, function(a: Target, b: Target)
		return a.Away < b.Away
	end)
	return list
end

local function stepGolem(night: Night, golem: Golem, dt: number)
	local town = golem.Town
	if town.Taken then
		return
	end
	local targets = inReach(night, golem)
	for _, bolt in HordesTown.Step(town, #targets > 0, dt) do
		local target = targets[bolt.Turn % #targets + 1]
		report(night, { Kind = "Bolt", Side = golem.Side, Node = bolt.Node, X = target.X, Z = target.Z })
		if target.Squad and night.War.Squads[target.Squad] then
			WarSim.HurtSquad(night.War, target.Squad, bolt.Damage, golem.Side)
		elseif target.Body and night.War.Bodies[target.Body] then
			WarSim.HurtBody(night.War, target.Body, bolt.Damage, golem.Side)
		end
	end
	for _, event in town.Events do
		if event.Kind == "Gone" then
			night.Beaten += 1
		elseif event.Kind == "Taken" then
			report(night, { Kind = "Fallen", Side = golem.Side })
		end
		report(night, {
			Kind = event.Kind,
			Side = golem.Side,
			Id = event.Id,
			Node = event.Node,
			Grid = event.Grid,
			BuildingId = event.BuildingId,
		})
	end
	table.clear(town.Events)
end

-- One step ------------------------------------------------------------------------------------------------------------

local function finish(night: Night, phase: "Dawn" | "Lost")
	table.clear(night.Coming)
	for _, pack in night.Packs do
		if night.War.Squads[pack.Squad] then
			WarSim.RemoveSquad(night.War, pack.Squad)
		end
	end
	for _, ram in night.Rams do
		if night.War.Bodies[ram.Body] then
			WarSim.RemoveBody(night.War, ram.Body)
		end
	end
	table.clear(night.Packs)
	table.clear(night.Rams)
	closeBurrows(night)
	enter(night, phase, Hordes.DawnSeconds)
	report(night, { Kind = phase })
end

local function stepPhase(night: Night, dt: number)
	if next(night.Golems) == nil then
		finish(night, "Lost")
		return
	end
	local standing = false
	for _, golem in night.Golems do
		standing = standing or not golem.Town.Taken
	end
	if not standing then
		finish(night, "Lost")
		return
	end
	if night.Phase == "Dusk" or night.Phase == "Calm" then
		for _, golem in night.Golems do
			if night.Phase == "Calm" then
				HordesTown.Mend(golem.Town, dt)
			end
		end
		if night.Clock >= night.PhaseEnds then
			startWave(night)
		end
		return
	end
	local last = night.Wave >= #Hordes.Waves
	if #night.Coming == 0 and alive(night) == 0 then
		if last then
			finish(night, "Dawn")
		else
			closeBurrows(night)
			healMen(night)
			enter(night, "Calm", Hordes.CalmSeconds)
			report(night, { Kind = "Calm", Count = night.Wave })
		end
	elseif night.Clock >= night.PhaseEnds then
		if not last then
			healMen(night)
			startWave(night)
		elseif night.Clock >= night.PhaseEnds + Hordes.WaveMost then
			finish(night, "Dawn") -- the sun is up, and the rest of them run
		end
	end
end

-- After WarSim.Step, with its events. Read and empty Night.Events afterwards.
function HordesNight.Step(night: Night, dt: number, events: { WarSim.Event })
	night.Clock += dt
	if night.Phase == "Dawn" or night.Phase == "Lost" then
		return
	end
	for _, event in events do
		if event.Kind == "Stomp" and event.Body then
			for _, golem in night.Golems do
				if golem.Body == event.Body then
					HordesTown.Stomp(golem.Town)
				end
			end
		end
	end
	lookAtBurrows(night)
	comeOut(night)
	for index = #night.Packs, 1, -1 do
		if not stepPack(night, night.Packs[index]) then
			table.remove(night.Packs, index)
		end
	end
	for index = #night.Rams, 1, -1 do
		if not stepRam(night, night.Rams[index], dt) then
			table.remove(night.Rams, index)
		end
	end
	night.Rest += dt
	while night.Rest >= Hordes.StepSeconds - 1e-6 do
		night.Rest -= Hordes.StepSeconds
		for _, golem in night.Golems do
			stepGolem(night, golem, Hordes.StepSeconds)
		end
	end
	stepPhase(night, dt)
end

-- How many creatures of this wave are still to be beaten.
function HordesNight.Left(night: Night): number
	local count = alive(night)
	for _, one in night.Coming do
		count += one.Men
	end
	return count
end

function HordesNight.Coins(night: Night, state: KingdomTypes.KingdomState): number
	local won = night.Phase == "Dawn"
	local waves = if won then #Hordes.Waves else math.max(0, night.Wave - 1)
	local rule = Hordes.Coins
	return math.floor((waves * rule.Wave + (if won then rule.Night else 0)) * HordesTown.SizeOf(state))
end

-- What a town wins: for every wave that was beaten, and more for a whole night.
function HordesNight.Spoils(night: Night, state: KingdomTypes.KingdomState): { [string]: number }
	local won = night.Phase == "Dawn"
	local waves = if won then #Hordes.Waves else math.max(0, night.Wave - 1)
	local share = HordesTown.SizeOf(state) * (1 + 0.2 * (night.Level - 1))
	local goods: { [string]: number } = {}
	for good, amount in Hordes.Spoils :: { [string]: number } do
		local count = math.floor(amount * waves * share)
		goods[good] = if count > 0 then count else nil
	end
	if won then
		for good, amount in Hordes.Won :: { [string]: number } do
			goods[good] = math.max(1, math.floor(amount * share))
		end
	end
	return goods
end

return table.freeze(HordesNight)
