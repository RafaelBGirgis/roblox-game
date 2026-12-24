--!strict
-- Everything that happens in the Deep: blows, veins, mobs, danger, the bag. Pure Luau: DeepService tells it where the
-- golems are and what they want, and carries out what it reports.
--
-- Every blow of a mob is announced as a mark on the ground (a Mark) and lands on whoever is still on it, unless they
-- are in the middle of a dash or stand in the light of a lift.
local DeepConfig = require(script.Parent.Parent.Config.DeepConfig)
local DeepMap = require(script.Parent.DeepMap)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)

local RULES = DeepConfig.Rules
local BOSS = DeepConfig.Boss
local CAVE_IN = DeepConfig.CaveIn :: any
local FIELD_CELLS = 24

export type Goods = { [string]: number }

export type Stats = {
	Health: number,
	Fist: number,
	Pick: number,
	PickLevel: number,
	Bag: number,
	Heal: number,
}

export type Miner = {
	Id: number,
	Stats: Stats,
	Health: number,
	Bag: Goods,
	X: number,
	Z: number,
	Safe: boolean, -- in the light of a lift
	Down: boolean,
	HurtAt: number,
	SafeUntil: number, -- dashing
	HitAt: number, -- when the next blow is possible
	DashAt: number,
	Combo: number,
	ComboUntil: number,
	Out: number, -- seconds outside the light since coming to this level
	NextMob: number, -- seconds
	NextFall: number,
	FullAt: number, -- when they were last told that the bag is full
	Field: { [number]: number },
	FieldCell: number,
	Mined: number, -- since they came down
	Beaten: number,
}

export type Vein = {
	Kind: string,
	X: number,
	Z: number,
	Left: number, -- toughness
	BackAt: number, -- when broken
	Helpers: { [number]: number },
}

export type Mob = {
	Id: number,
	Kind: string,
	X: number,
	Z: number,
	DX: number, -- the way it faces
	DZ: number,
	Health: number,
	MaxHealth: number,
	State: "Rise" | "Hunt" | "Warn" | "Rest" | "Stun" | "Hide" | "Sleep",
	Until: number,
	Target: number?,
	Mark: number?, -- the blow it is winding up for
	Attack: DeepConfig.Attack?,
	Lonely: number, -- seconds without a golem near
	Helpers: { [number]: number },
	WanderX: number,
	WanderZ: number,
	CallAt: number, -- boss
	Turn: number, -- which attack comes next
}

export type Mark = {
	Id: number,
	Look: string,
	X: number,
	Z: number,
	DX: number,
	DZ: number,
	Radius: number,
	Length: number, -- 0 for a circle
	At: number, -- when it lands
	Speed: number, -- of a ring
	Damage: number,
	Push: number,
	Mob: number?,
	Struck: { [number]: boolean },
}

-- For = only this golem's player needs to know
export type Event = {
	Kind: string,
	For: number?,
	Id: number?, -- a golem
	Mob: number?,
	Vein: number?,
	Mark: number?,
	Name: string?, -- of a mob or an attack
	X: number?,
	Z: number?,
	DX: number?,
	DZ: number?,
	Radius: number?,
	Length: number?,
	Speed: number?,
	Seconds: number?,
	Amount: number?,
	Left: number?,
	Goods: Goods?,
}

export type Level = {
	Map: DeepMap.Map,
	Number: number,
	Clock: number,
	Miners: { [number]: Miner },
	Veins: { Vein },
	Mobs: { Mob },
	Marks: { Mark },
	Events: { Event },
	NextId: number,
	Dice: DeepMap.Dice,
	BossAt: number, -- when it comes back
}

local DeepSim = {}

-- Strength ------------------------------------------------------------------------------------------------------

local function bonus(power: { [string]: number }, id: string): number
	local config = PowerConfig[id]
	local level = math.clamp(math.floor(power[id] or 0), 0, config.MostLevel)
	return 1 + level * config.PerLevel
end

function DeepSim.StatsOf(power: { [string]: number }): Stats
	return {
		Health = RULES.Health * bonus(power, "Skin"),
		Fist = RULES.Fist * bonus(power, "Fists"),
		Pick = RULES.Pick * bonus(power, "Pick"),
		PickLevel = math.floor(power.Pick or 0),
		Bag = math.floor(RULES.Bag * bonus(power, "Bag") + 0.5),
		Heal = RULES.Heal * bonus(power, "Core"),
	}
end

-- What the step from `level` to the next one costs, nil at the top. Goods that round to nothing are left out, so
-- finer things join in as the levels rise.
function DeepSim.PowerCost(id: string, level: number): Goods?
	local config = PowerConfig[id]
	if config == nil or level >= config.MostLevel then
		return nil
	end
	local cost: Goods = {}
	for good, amount in config.Cost do
		local rounded = math.floor(amount * config.Growth ^ level + 0.5)
		if rounded > 0 then
			cost[good] = rounded
		end
	end
	return cost
end

-- Bag -------------------------------------------------------------------------------------------------------------

function DeepSim.Count(goods: Goods): number
	local count = 0
	for _, amount in goods do
		count += amount
	end
	return count
end

-- Puts goods in the bag and returns what went in. What is worth more pushes out what is worth less.
function DeepSim.Pack(miner: Miner, goods: Goods): Goods
	local got: Goods = {}
	local worth = DeepConfig.Worth
	for index = #worth, 1, -1 do
		local good = worth[index]
		local amount = math.floor(goods[good] or 0)
		if amount <= 0 then
			continue
		end
		local room = miner.Stats.Bag - DeepSim.Count(miner.Bag)
		for lower = 1, index - 1 do
			local have = miner.Bag[worth[lower]] or 0
			local out = math.min(have, amount - room)
			if out > 0 then
				miner.Bag[worth[lower]] = if have > out then have - out else nil
				room += out
			end
		end
		local put = math.min(amount, room)
		if put > 0 then
			miner.Bag[good] = (miner.Bag[good] or 0) + put
			got[good] = put
		end
	end
	return got
end

-- Takes a share of everything out of the bag, rounded up.
function DeepSim.Spill(miner: Miner, share: number): Goods
	local out: Goods = {}
	for good, amount in table.clone(miner.Bag) do
		local lost = math.min(amount, math.ceil(amount * share))
		if lost > 0 then
			out[good] = lost
			miner.Bag[good] = if amount > lost then amount - lost else nil
		end
	end
	return out
end

-- Coming and going --------------------------------------------------------------------------------------------------

function DeepSim.NewMiner(id: number, power: { [string]: number }): Miner
	local stats = DeepSim.StatsOf(power)
	return {
		Id = id,
		Stats = stats,
		Health = stats.Health,
		Bag = {},
		X = 0,
		Z = 0,
		Safe = true,
		Down = false,
		HurtAt = -math.huge,
		SafeUntil = 0,
		HitAt = 0,
		DashAt = 0,
		Combo = 0,
		ComboUntil = 0,
		Out = 0,
		NextMob = RULES.Danger.First,
		NextFall = RULES.CaveIn.Every[2],
		FullAt = -math.huge,
		Field = {},
		FieldCell = 0,
		Mined = 0,
		Beaten = 0,
	}
end

-- Stronger now: the new health comes on top at once.
function DeepSim.SetPower(miner: Miner, power: { [string]: number })
	local before = miner.Stats.Health
	miner.Stats = DeepSim.StatsOf(power)
	miner.Health = math.min(miner.Stats.Health, miner.Health + math.max(0, miner.Stats.Health - before))
end

local function newMob(level: Level, kind: string, x: number, z: number, state: any, seconds: number): Mob
	local config = DeepConfig.Mobs[kind]
	local plan = DeepConfig.Levels[level.Number]
	-- The boss is made for its level already
	local health = config.Health * (if config.Boss then 1 else plan.Tough)
	level.NextId += 1
	local angle = level.Dice.Range(0, math.pi * 2)
	local mob: Mob = {
		Id = level.NextId,
		Kind = kind,
		X = x,
		Z = z,
		DX = math.cos(angle),
		DZ = math.sin(angle),
		Health = health,
		MaxHealth = health,
		State = state,
		Until = level.Clock + seconds,
		Target = nil,
		Mark = nil,
		Attack = nil,
		Lonely = 0,
		Helpers = {},
		WanderX = x,
		WanderZ = z,
		CallAt = 0,
		Turn = 1,
	}
	table.insert(level.Mobs, mob)
	return mob
end

local function placeBoss(level: Level)
	local arena, kind = level.Map.Arena, DeepConfig.Levels[level.Number].Boss
	if arena and kind then
		newMob(level, kind, arena.X, arena.Z, "Sleep", 0)
	end
end

function DeepSim.NewLevel(number: number, day: number, seed: number?): Level
	local map = DeepMap.Make(number, day)
	local level: Level = {
		Map = map,
		Number = number,
		Clock = 0,
		Miners = {},
		Veins = {},
		Mobs = {},
		Marks = {},
		Events = {},
		NextId = 0,
		Dice = DeepMap.Dice(seed or day * 13 + number),
		BossAt = math.huge,
	}
	for index, vein in map.Veins do
		level.Veins[index] = {
			Kind = vein.Kind,
			X = vein.X,
			Z = vein.Z,
			Left = DeepConfig.Veins[vein.Kind].Toughness,
			BackAt = 0,
			Helpers = {},
		}
	end
	for _, place in map.Lurkers do
		local mob = newMob(level, "Lurkstone", place.X, place.Z, "Hide", 0)
		mob.DX, mob.DZ = place.DX, place.DZ
	end
	placeBoss(level)
	return level
end

function DeepSim.Enter(level: Level, miner: Miner, spot: DeepMap.Spot)
	miner.X, miner.Z = spot.X, spot.Z
	miner.Safe = true
	miner.Down = false
	miner.Out = 0
	miner.Combo = 0
	miner.HitAt, miner.DashAt, miner.ComboUntil = 0, 0, 0
	miner.HurtAt = -math.huge
	miner.SafeUntil = level.Clock + 2
	miner.FullAt = -math.huge
	miner.NextMob = RULES.Danger.First
	miner.NextFall = level.Dice.Range(RULES.CaveIn.Every[1], RULES.CaveIn.Every[2])
	miner.FieldCell = 0
	level.Miners[miner.Id] = miner
end

function DeepSim.Leave(level: Level, id: number)
	level.Miners[id] = nil
	for _, mob in level.Mobs do
		if mob.Target == id then
			mob.Target = nil
		end
	end
end

-- How dangerous it has become for this golem, 0 .. Danger.Most with fractions.
function DeepSim.Danger(miner: Miner): number
	return math.min(RULES.Danger.Most, miner.Out / RULES.Danger.StepSeconds)
end

-- The lift whose light reaches this place.
function DeepSim.LiftAt(map: DeepMap.Map, x: number, z: number): "Entry" | "Shaft" | nil
	local reach = RULES.LiftRadius ^ 2
	if (map.Entry.X - x) ^ 2 + (map.Entry.Z - z) ^ 2 <= reach then
		return "Entry"
	end
	local shaft = map.Shaft
	if shaft and (shaft.X - x) ^ 2 + (shaft.Z - z) ^ 2 <= reach then
		return "Shaft"
	end
	return nil
end

-- Small helpers -----------------------------------------------------------------------------------------------------

local function report(level: Level, event: Event)
	table.insert(level.Events, event)
end

local function gap(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function removeMark(level: Level, id: number)
	for index, mark in level.Marks do
		if mark.Id == id then
			table.remove(level.Marks, index)
			return
		end
	end
end

-- Moves as far as there is open ground, sliding along walls.
local function slide(level: Level, mob: Mob, dx: number, dz: number)
	local map = level.Map
	local function free(x: number, z: number): boolean
		return DeepMap.IsOpen(map, x, z) and DeepSim.LiftAt(map, x, z) == nil
	end
	if free(mob.X + dx, mob.Z + dz) then
		mob.X += dx
		mob.Z += dz
	elseif free(mob.X + dx, mob.Z) then
		mob.X += dx
	elseif free(mob.X, mob.Z + dz) then
		mob.Z += dz
	end
end

-- For long moves in one go: no jumping over walls.
local function slideFar(level: Level, mob: Mob, dx: number, dz: number)
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / (RULES.Cell * 0.4)))
	for _ = 1, steps do
		slide(level, mob, dx / steps, dz / steps)
	end
end

local function face(mob: Mob, x: number, z: number)
	local far = gap(x, z, mob.X, mob.Z)
	if far > 0.01 then
		mob.DX, mob.DZ = (x - mob.X) / far, (z - mob.Z) / far
	end
end

-- Loot goes to everyone who did a fair part of the work and is still on this level.
local function share(level: Level, helpers: { [number]: number }, whole: number, loot: Goods, x: number, z: number)
	-- One throw of the dice for all, so that friends get the same
	local goods: Goods = {}
	for _, good in DeepConfig.Worth do
		local amount = loot[good]
		if amount then
			local count = math.floor(amount)
			if amount > count and level.Dice.Range(0, 1) < amount - count then
				count += 1
			end
			goods[good] = if count > 0 then count else nil
		end
	end
	for id, work in helpers do
		local miner = level.Miners[id]
		if miner and not miner.Down and work >= whole * RULES.HelpShare then
			local got = DeepSim.Pack(miner, goods)
			local count = DeepSim.Count(got)
			if count > 0 then
				miner.Mined += count
				report(level, { Kind = "Loot", Id = id, Goods = got, X = x, Z = z })
			end
			if count < DeepSim.Count(goods) then
				report(level, { Kind = "Full", For = id, Id = id })
			end
		end
	end
end

-- Blows of the golems ------------------------------------------------------------------------------------------------

local function wake(level: Level, mob: Mob, seconds: number)
	if mob.State == "Hide" or mob.State == "Sleep" then
		mob.State = "Rise"
		mob.Until = level.Clock + seconds
		mob.CallAt = level.Clock + BOSS.CallSeconds
		report(level, { Kind = "Woke", Mob = mob.Id, Name = mob.Kind, X = mob.X, Z = mob.Z, Seconds = seconds })
	end
end

local function stopAttack(level: Level, mob: Mob)
	local mark = mob.Mark
	if mark then
		mob.Mark = nil
		mob.Attack = nil
		removeMark(level, mark)
		report(level, { Kind = "Cancel", Mark = mark, Mob = mob.Id })
	end
end

local function beat(level: Level, index: number)
	local mob = table.remove(level.Mobs, index) :: Mob
	local config = DeepConfig.Mobs[mob.Kind]
	stopAttack(level, mob)
	report(level, { Kind = "MobDown", Mob = mob.Id, Name = mob.Kind, X = mob.X, Z = mob.Z })
	for id, work in mob.Helpers do
		local miner = level.Miners[id]
		if miner and work >= mob.MaxHealth * RULES.HelpShare then
			miner.Beaten += 1
		end
	end
	share(level, mob.Helpers, mob.MaxHealth, config.Loot, mob.X, mob.Z)
	if config.Boss then
		level.BossAt = level.Clock + BOSS.BackSeconds
	end
end

local function hitMob(level: Level, miner: Miner, mob: Mob, damage: number, big: boolean, dx: number, dz: number)
	local config = DeepConfig.Mobs[mob.Kind]
	local dealt = math.min(damage, mob.Health)
	mob.Health -= dealt
	mob.Helpers[miner.Id] = (mob.Helpers[miner.Id] or 0) + dealt
	mob.Target = miner.Id
	mob.Lonely = 0
	report(level, {
		Kind = "MobHit",
		Id = miner.Id,
		Mob = mob.Id,
		Amount = math.floor(damage + 0.5),
		Left = math.max(0, mob.Health / mob.MaxHealth),
		X = mob.X,
		Z = mob.Z,
	})
	if mob.Health <= 0.001 then
		local index = table.find(level.Mobs, mob)
		if index then
			beat(level, index)
		end
		return
	end
	if mob.State == "Hide" or mob.State == "Sleep" then
		wake(level, mob, if config.Boss then 1.6 else 0.5)
	elseif not config.Firm and mob.State ~= "Rise" then
		-- A mob that was just stunned can't be held there for ever by small blows
		if big or mob.State == "Warn" or mob.State == "Hunt" then
			stopAttack(level, mob)
			mob.State = "Stun"
			mob.Until = level.Clock + (if big then RULES.Combo.Stun else RULES.Hit.Stun)
		end
		local knock = if big then RULES.Combo.Knock else RULES.Hit.Knock
		slideFar(level, mob, dx * knock, dz * knock)
	end
end

local function hitVein(level: Level, miner: Miner, index: number, damage: number)
	local vein = level.Veins[index]
	local config = DeepConfig.Veins[vein.Kind]
	if miner.Stats.PickLevel < config.Pick then
		report(level, { Kind = "TooHard", For = miner.Id, Vein = index, Amount = config.Pick, X = vein.X, Z = vein.Z })
		return
	end
	-- Nothing in it would fit: better to say so than to waste it
	local bag = DeepSim.Count(miner.Bag)
	if bag >= miner.Stats.Bag then
		local fits = false
		for order, good in DeepConfig.Worth do
			if config.Loot[good] then
				for lower = 1, order - 1 do
					fits = fits or (miner.Bag[DeepConfig.Worth[lower]] or 0) > 0
				end
			end
		end
		if not fits then
			report(level, { Kind = "Full", For = miner.Id, Id = miner.Id })
			return
		end
	end
	local dealt = math.min(damage, vein.Left)
	vein.Left -= dealt
	vein.Helpers[miner.Id] = (vein.Helpers[miner.Id] or 0) + dealt
	report(level, {
		Kind = "VeinHit",
		Id = miner.Id,
		Vein = index,
		Left = vein.Left / config.Toughness,
		X = vein.X,
		Z = vein.Z,
	})
	if vein.Left <= 0.001 then
		vein.Left = 0
		vein.BackAt = level.Clock + level.Dice.Range(RULES.VeinBackSeconds[1], RULES.VeinBackSeconds[2])
		report(level, { Kind = "VeinBroken", Id = miner.Id, Vein = index, X = vein.X, Z = vein.Z })
		share(level, vein.Helpers, config.Toughness, config.Loot, vein.X, vein.Z)
		vein.Helpers = {}
	end
end

-- One button for everything: strikes the mobs in front, or else the nearest vein. `dx, dz` must have length 1.
function DeepSim.Hit(level: Level, id: number, dx: number, dz: number): boolean
	local miner = level.Miners[id]
	local now = level.Clock
	-- A blow a moment too early still counts: clocks and lines differ
	if miner == nil or miner.Down or now < miner.HitAt - 0.06 then
		return false
	end
	local rule = RULES.Hit
	miner.HitAt = now + rule.Cooldown
	miner.Combo = if now <= miner.ComboUntil then miner.Combo % RULES.Combo.Every + 1 else 1
	miner.ComboUntil = now + RULES.Combo.Within
	local big = miner.Combo == RULES.Combo.Every
	local force = if big then RULES.Combo.Force else 1
	report(level, { Kind = "Swing", Id = id, DX = dx, DZ = dz, Amount = miner.Combo })

	local least = math.cos(math.rad(rule.Angle))
	local function inFront(x: number, z: number, reach: number): number?
		local far = gap(x, z, miner.X, miner.Z)
		if far > reach then
			return nil
		end
		-- Right on top of it, every way is in front
		if far > RULES.BodyRadius and ((x - miner.X) * dx + (z - miner.Z) * dz) / far < least then
			return nil
		end
		return far
	end

	local found: { { Mob: Mob, Far: number } } = {}
	for _, mob in level.Mobs do
		local far = inFront(mob.X, mob.Z, rule.Reach + DeepConfig.Mobs[mob.Kind].Radius)
		if far and mob.State ~= "Rise" then
			table.insert(found, { Mob = mob, Far = far })
		end
	end
	table.sort(found, function(a: { Mob: Mob, Far: number }, b: { Mob: Mob, Far: number }): boolean
		return if a.Far == b.Far then a.Mob.Id < b.Mob.Id else a.Far < b.Far
	end)
	if #found > 0 then
		for index = 1, math.min(#found, rule.Most) do
			hitMob(level, miner, found[index].Mob, miner.Stats.Fist * force, big, dx, dz)
		end
		return true
	end

	local best: number?, nearest = nil, math.huge
	for index, vein in level.Veins do
		if vein.Left > 0 then
			local far = inFront(vein.X, vein.Z, rule.Reach + DeepConfig.Veins[vein.Kind].Size / 2)
			if far and far < nearest then
				best, nearest = index, far
			end
		end
	end
	if best then
		hitVein(level, miner, best, miner.Stats.Pick * force)
	end
	return true
end

-- True if the golem may dash now; moving the body is the service's work.
function DeepSim.Dash(level: Level, id: number): boolean
	local miner = level.Miners[id]
	if miner == nil or miner.Down or level.Clock < miner.DashAt - 0.06 then
		return false
	end
	miner.DashAt = level.Clock + RULES.Dash.Cooldown
	miner.SafeUntil = level.Clock + RULES.Dash.SafeSeconds
	report(level, { Kind = "Dash", Id = id })
	return true
end

-- Blows of the Deep --------------------------------------------------------------------------------------------------

local function hurt(level: Level, miner: Miner, mark: Mark, dx: number, dz: number)
	if miner.Down or miner.Safe or mark.Struck[miner.Id] then
		return
	end
	if level.Clock < miner.SafeUntil then
		mark.Struck[miner.Id] = true
		report(level, { Kind = "Dodge", Id = miner.Id, X = miner.X, Z = miner.Z })
		return
	end
	mark.Struck[miner.Id] = true
	miner.Health = math.max(0, miner.Health - mark.Damage)
	miner.HurtAt = level.Clock
	report(level, {
		Kind = "Hurt",
		Id = miner.Id,
		Amount = math.floor(mark.Damage + 0.5),
		Left = miner.Health / miner.Stats.Health,
		DX = dx,
		DZ = dz,
		Speed = mark.Push,
	})
	if miner.Health <= 0 then
		miner.Down = true
		report(level, { Kind = "Down", Id = miner.Id, X = miner.X, Z = miner.Z })
	end
end

local function addMark(level: Level, attack: DeepConfig.Attack, x: number, z: number, dx: number, dz: number): Mark
	level.NextId += 1
	local mark: Mark = {
		Id = level.NextId,
		Look = attack.Look,
		X = x,
		Z = z,
		DX = dx,
		DZ = dz,
		Radius = attack.Radius,
		Length = attack.Length or 0,
		At = level.Clock + attack.Warning,
		Speed = attack.Speed or 0,
		Damage = attack.Damage * DeepConfig.Levels[level.Number].Fierce,
		Push = attack.Push,
		Mob = nil,
		Struck = {},
	}
	table.insert(level.Marks, mark)
	return mark
end

local function announce(level: Level, mark: Mark, seconds: number, mob: Mob?)
	report(level, {
		Kind = "Mark",
		Mark = mark.Id,
		Name = mark.Look,
		Mob = if mob then mob.Id else nil,
		X = mark.X,
		Z = mark.Z,
		DX = mark.DX,
		DZ = mark.DZ,
		Radius = mark.Radius,
		Length = if mark.Length > 0 then mark.Length else nil,
		Speed = if mark.Speed > 0 then mark.Speed else nil,
		Seconds = seconds,
	})
end

-- True when the mark is done.
local function land(level: Level, mark: Mark): boolean
	local age = level.Clock - mark.At
	if age < 0 then
		return false
	end
	local body = RULES.BodyRadius * 0.6 -- a toe over the line is no hit
	if mark.Speed > 0 then
		local front = age * mark.Speed
		for _, miner in level.Miners do
			local far = gap(miner.X, miner.Z, mark.X, mark.Z)
			if math.abs(far - front) <= body + 3 and far > 0.01 and far <= mark.Radius then
				hurt(level, miner, mark, (miner.X - mark.X) / far, (miner.Z - mark.Z) / far)
			end
		end
		return front > mark.Radius
	end
	for _, miner in level.Miners do
		local x, z = miner.X - mark.X, miner.Z - mark.Z
		local along = if mark.Length > 0 then math.clamp(x * mark.DX + z * mark.DZ, 0, mark.Length) else 0
		local offX, offZ = x - mark.DX * along, z - mark.DZ * along
		if math.sqrt(offX * offX + offZ * offZ) <= mark.Radius + body then
			if mark.Length > 0 then
				hurt(level, miner, mark, mark.DX, mark.DZ)
			else
				local far = math.max(0.01, math.sqrt(x * x + z * z))
				hurt(level, miner, mark, x / far, z / far)
			end
		end
	end
	return true
end

-- A few rocks: one where the golem stands, the others around it.
local function dropRocks(level: Level, attack: DeepConfig.Attack, x: number, z: number, spread: number, mob: Mob?)
	for index = 1, attack.Count or 1 do
		local angle = level.Dice.Range(0, math.pi * 2)
		local far = if index == 1 then 0 else level.Dice.Range(attack.Radius, spread)
		local atX, atZ = x + math.cos(angle) * far, z + math.sin(angle) * far
		if DeepMap.IsOpen(level.Map, atX, atZ) then
			local mark = addMark(level, attack, atX, atZ, 0, 0)
			local late = level.Dice.Range(0, 0.5) * (if index == 1 then 0 else 1)
			mark.At += late
			announce(level, mark, attack.Warning + late, mob)
		end
	end
end

local function attack(level: Level, mob: Mob, target: Miner, with: DeepConfig.Attack)
	face(mob, target.X, target.Z)
	local pace = 1
	if mob.Kind == DeepConfig.Levels[level.Number].Boss and mob.Health < mob.MaxHealth * BOSS.Angry then
		pace = BOSS.AngryPause
	end
	mob.State = "Warn"
	mob.Until = level.Clock + with.Warning
	mob.Attack = with
	if with.Look == "Rocks" then
		mob.Mark = nil
		report(level, { Kind = "Roar", Mob = mob.Id, Seconds = with.Warning })
		dropRocks(level, with, target.X, target.Z, 55, mob)
		mob.Until = level.Clock + with.Warning * pace
		return
	end
	local x, z = mob.X, mob.Z
	if with.Look == "Spit" then
		x, z = target.X, target.Z
	elseif with.Look == "Slam" and not DeepConfig.Mobs[mob.Kind].Boss then
		-- It leans towards the golem
		x += mob.DX * 4
		z += mob.DZ * 4
	end
	local mark = addMark(level, with, x, z, mob.DX, mob.DZ)
	mark.Mob = mob.Id
	mob.Mark = mark.Id
	announce(level, mark, with.Warning, mob)
end

-- Mobs ---------------------------------------------------------------------------------------------------------------

local function fieldOf(level: Level, miner: Miner): { [number]: number }
	local cell = DeepMap.CellAt(level.Map.Size, miner.X, miner.Z)
	if cell and cell ~= miner.FieldCell then
		miner.FieldCell = cell
		miner.Field = DeepMap.Field(level.Map, cell, FIELD_CELLS)
	end
	return miner.Field
end

local function prey(level: Level, mob: Mob): Miner?
	local current = if mob.Target then level.Miners[mob.Target] else nil
	if current and (current.Down or current.Safe) then
		current = nil
	end
	local cell = DeepMap.CellAt(level.Map.Size, mob.X, mob.Z) or 0
	local best, nearest = nil, math.huge
	if current then
		local steps = fieldOf(level, current)[cell]
		if steps and steps <= FIELD_CELLS then
			best, nearest = current, steps - 4 -- it does not change its mind for a little
		end
	end
	for _, miner in level.Miners do
		if not miner.Down and not miner.Safe then
			local steps = fieldOf(level, miner)[cell]
			if steps and steps < nearest and (steps <= RULES.NoticeCells or miner == current) then
				best, nearest = miner, steps
			end
		end
	end
	mob.Target = if best then best.Id else nil
	return best
end

-- One step downhill in the golem's field, or straight at it when nothing is between.
local function wayTo(level: Level, mob: Mob, miner: Miner): (number, number)
	local toX, toZ = miner.X, miner.Z
	if not DeepMap.Clear(level.Map, mob.X, mob.Z, toX, toZ) then
		local size = level.Map.Size
		local cell = DeepMap.CellAt(size, mob.X, mob.Z)
		local field = fieldOf(level, miner)
		if cell then
			local lowest = field[cell] or math.huge
			for _, next in { cell - size, cell + size, cell - 1, cell + 1 } do
				local value = field[next]
				if value and value < lowest then
					lowest = value
					toX, toZ = DeepMap.Middle(size, next)
				end
			end
		end
	end
	local far = gap(toX, toZ, mob.X, mob.Z)
	if far < 0.01 then
		return 0, 0
	end
	return (toX - mob.X) / far, (toZ - mob.Z) / far
end

local function walk(level: Level, mob: Mob, dx: number, dz: number, speed: number, dt: number)
	-- Not on top of each other
	for _, other in level.Mobs do
		if other ~= mob then
			local far = gap(other.X, other.Z, mob.X, mob.Z)
			local room = DeepConfig.Mobs[other.Kind].Radius + DeepConfig.Mobs[mob.Kind].Radius
			if far < room and far > 0.01 then
				dx += (mob.X - other.X) / far * 0.9
				dz += (mob.Z - other.Z) / far * 0.9
			end
		end
	end
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 0.05 then
		return
	end
	dx, dz = dx / length, dz / length
	mob.DX, mob.DZ = dx, dz
	slide(level, mob, dx * speed * dt, dz * speed * dt)
end

local function pickAttack(
	level: Level,
	mob: Mob,
	config: DeepConfig.MobKind,
	far: number,
	clear: boolean
): DeepConfig.Attack?
	local attacks = config.Attacks
	-- In turn, so that a boss shows all it can do; the first one that fits the distance
	for offset = 0, #attacks - 1 do
		local index = (mob.Turn - 1 + offset) % #attacks + 1
		local choice = attacks[index]
		local reach = choice.Range + RULES.BodyRadius
		-- A boss walks up for a while to do what is next, instead of only throwing things
		if config.Boss and offset > 0 and level.Clock - mob.Until < BOSS.PatienceSeconds then
			return nil
		end
		if
			far <= reach
			and (clear or choice.Look == "Rocks")
			and not (choice.Look == "Charge" and far < reach * 0.3)
		then
			mob.Turn = index % #attacks + 1
			return choice
		end
	end
	return nil
end

local function hunt(level: Level, mob: Mob, config: DeepConfig.MobKind, dt: number)
	local target = prey(level, mob)
	if config.Boss and target then
		local arena = level.Map.Arena
		if arena and gap(target.X, target.Z, arena.X, arena.Z) > BOSS.Leash then
			target = nil
		end
	end
	if target == nil then
		mob.Lonely += dt
		if gap(mob.X, mob.Z, mob.WanderX, mob.WanderZ) < 6 or level.Dice.Range(0, 1) < dt * 0.15 then
			mob.WanderX = mob.X + level.Dice.Range(-50, 50)
			mob.WanderZ = mob.Z + level.Dice.Range(-50, 50)
			if config.Boss and level.Map.Arena then
				mob.WanderX, mob.WanderZ = level.Map.Arena.X, level.Map.Arena.Z
			end
		else
			local far = gap(mob.X, mob.Z, mob.WanderX, mob.WanderZ)
			walk(level, mob, (mob.WanderX - mob.X) / far, (mob.WanderZ - mob.Z) / far, config.Speed * 0.35, dt)
		end
		return
	end
	mob.Lonely = 0
	local far = gap(target.X, target.Z, mob.X, mob.Z)
	local clear = DeepMap.Clear(level.Map, mob.X, mob.Z, target.X, target.Z)
	local choice = pickAttack(level, mob, config, far, clear)
	if choice then
		attack(level, mob, target, choice)
		return
	end
	local dx, dz = wayTo(level, mob, target)
	if config.Keep and clear and far < config.Keep then
		dx, dz = -dx, -dz
	end
	walk(level, mob, dx, dz, config.Speed, dt)
end

local function finishAttack(level: Level, mob: Mob, config: DeepConfig.MobKind)
	local done = mob.Attack
	mob.Attack = nil
	mob.Mark = nil
	mob.State = "Rest"
	mob.Until = level.Clock + (if done then done.Rest else 1)
	if done and (done.Look == "Lunge" or done.Look == "Charge") then
		-- It ends where its line ends
		slideFar(level, mob, mob.DX * ((done.Length or 0) - 4), mob.DZ * ((done.Length or 0) - 4))
	end
	if config.Boss and mob.Health < mob.MaxHealth * BOSS.Angry then
		mob.Until = level.Clock + (if done then done.Rest else 1) * BOSS.AngryPause
		if level.Clock >= mob.CallAt then
			mob.CallAt = level.Clock + BOSS.CallSeconds
			for _ = 1, BOSS.Calls do
				local angle = level.Dice.Range(0, math.pi * 2)
				local x, z = mob.X + math.cos(angle) * 40, mob.Z + math.sin(angle) * 40
				if DeepMap.IsOpen(level.Map, x, z) and #level.Mobs < RULES.Danger.Together then
					local helper = newMob(level, "Gnawling", x, z, "Rise", RULES.RiseSeconds)
					report(level, {
						Kind = "Rise",
						Mob = helper.Id,
						Name = helper.Kind,
						X = x,
						Z = z,
						Seconds = RULES.RiseSeconds,
					})
				end
			end
		end
	end
end

local function stepBoss(level: Level, mob: Mob)
	local arena = level.Map.Arena
	if arena == nil then
		return
	end
	if mob.State == "Sleep" then
		local near = 0
		for _, miner in level.Miners do
			if not miner.Down and gap(miner.X, miner.Z, arena.X, arena.Z) < BOSS.Wakes then
				near += 1
			end
		end
		if near > 0 then
			mob.MaxHealth = DeepConfig.Mobs[mob.Kind].Health * (1 + BOSS.PerHelper * (near - 1))
			mob.Health = mob.MaxHealth
			wake(level, mob, 2.2)
		end
	elseif mob.Lonely > BOSS.ForgetSeconds then
		mob.State = "Sleep"
		mob.Lonely = 0
		mob.X, mob.Z = arena.X, arena.Z
		mob.Health = mob.MaxHealth
		mob.Helpers = {}
		report(level, { Kind = "Slept", Mob = mob.Id })
	end
end

local function stepMob(level: Level, mob: Mob, dt: number)
	local config = DeepConfig.Mobs[mob.Kind]
	if config.Boss then
		stepBoss(level, mob)
	end
	if mob.State == "Sleep" then
		return
	elseif mob.State == "Hide" then
		for _, miner in level.Miners do
			if not miner.Down and gap(miner.X, miner.Z, mob.X, mob.Z) < 13 then
				mob.Until += dt -- counts how long someone has been standing there
				if mob.Until > 1.2 then
					wake(level, mob, 0.5)
				end
				return
			end
		end
		mob.Until = 0
	elseif mob.State == "Hunt" then
		hunt(level, mob, config, dt)
	elseif level.Clock >= mob.Until then
		if mob.State == "Warn" then
			finishAttack(level, mob, config)
		else
			mob.State = "Hunt"
		end
	end
end

-- Danger ---------------------------------------------------------------------------------------------------------------

local function mobsNear(level: Level, miner: Miner): number
	local count = 0
	for _, mob in level.Mobs do
		if mob.State ~= "Hide" and mob.State ~= "Sleep" and gap(mob.X, mob.Z, miner.X, miner.Z) < RULES.Danger.Near then
			count += 1
		end
	end
	return count
end

local function pickKind(level: Level, danger: number): string
	local plan = DeepConfig.Levels[level.Number]
	local sum = 0
	for _, entry in plan.Mobs do
		sum += if danger >= entry.From then entry.Share else 0
	end
	local roll = level.Dice.Range(0, sum)
	for _, entry in plan.Mobs do
		if danger >= entry.From then
			roll -= entry.Share
			if roll <= 0 then
				return entry.Kind
			end
		end
	end
	return plan.Mobs[1].Kind
end

local function sendMobs(level: Level, miner: Miner, danger: number)
	local rule = RULES.Danger
	local room = math.min(
		math.floor(rule.Mobs[1] + rule.Mobs[2] * danger + 0.5) - mobsNear(level, miner),
		rule.Together - #level.Mobs
	)
	if room <= 0 then
		return
	end
	local kind = pickKind(level, danger)
	local places: { number } = {}
	for cell, steps in fieldOf(level, miner) do
		if steps >= rule.Paths[1] and steps <= rule.Paths[2] then
			table.insert(places, cell)
		end
	end
	if #places == 0 then
		return
	end
	table.sort(places) -- the order of a dictionary is anybody's guess
	local pack = DeepConfig.Mobs[kind].Pack
	local middleX, middleZ = DeepMap.Middle(level.Map.Size, places[level.Dice.Whole(1, #places)])
	for _ = 1, math.min(room, level.Dice.Whole(pack[1], pack[2])) do
		local x, z = middleX + level.Dice.Range(-9, 9), middleZ + level.Dice.Range(-9, 9)
		if DeepMap.IsOpen(level.Map, x, z) and DeepSim.LiftAt(level.Map, x, z) == nil then
			local mob = newMob(level, kind, x, z, "Rise", RULES.RiseSeconds)
			mob.Target = miner.Id
			report(level, { Kind = "Rise", Mob = mob.Id, Name = kind, X = x, Z = z, Seconds = RULES.RiseSeconds })
		end
	end
end

local function stepMiner(level: Level, miner: Miner, dt: number)
	local stats = miner.Stats
	local lit = DeepSim.LiftAt(level.Map, miner.X, miner.Z) ~= nil
	if lit ~= miner.Safe then
		miner.Safe = lit
		report(level, { Kind = if lit then "Lit" else "Dark", For = miner.Id, Id = miner.Id })
	end
	if miner.Down then
		return
	end
	if lit then
		miner.Health = math.min(stats.Health, miner.Health + stats.Heal * RULES.LiftHeal * dt)
		return
	end
	if level.Clock - miner.HurtAt >= RULES.HealAfter then
		miner.Health = math.min(stats.Health, miner.Health + stats.Heal * dt)
	end
	local before = math.floor(DeepSim.Danger(miner))
	miner.Out += dt
	local danger = DeepSim.Danger(miner)
	if math.floor(danger) > before then
		report(level, { Kind = "Danger", For = miner.Id, Id = miner.Id, Amount = math.floor(danger) })
	end

	miner.NextMob -= dt
	if miner.NextMob <= 0 then
		local pause = RULES.Danger.Pause
		miner.NextMob = pause[1] + (pause[2] - pause[1]) * danger / RULES.Danger.Most
		sendMobs(level, miner, danger)
	end
	miner.NextFall -= dt * (1 + RULES.CaveIn.Faster * danger)
	if miner.NextFall <= 0 then
		miner.NextFall = level.Dice.Range(RULES.CaveIn.Every[1], RULES.CaveIn.Every[2])
		report(level, { Kind = "CaveIn", For = miner.Id, Id = miner.Id })
		dropRocks(level, CAVE_IN, miner.X, miner.Z, RULES.CaveIn.Spread, nil)
	end
end

local function regrow(level: Level)
	for index, vein in level.Veins do
		if vein.Left <= 0 and level.Clock >= vein.BackAt then
			local watched = false
			for _, miner in level.Miners do
				watched = watched or gap(miner.X, miner.Z, vein.X, vein.Z) < RULES.VeinBackApart
			end
			if not watched then
				vein.Left = DeepConfig.Veins[vein.Kind].Toughness
				report(level, { Kind = "VeinBack", Vein = index })
			end
		end
	end
end

-- Moves a level on by dt seconds and returns what happened, golems' own blows since the last step included.
function DeepSim.Step(level: Level, dt: number): { Event }
	level.Clock += dt
	for _, miner in level.Miners do
		stepMiner(level, miner, dt)
	end
	for index = #level.Marks, 1, -1 do
		local mark = level.Marks[index]
		if land(level, mark) then
			table.remove(level.Marks, index)
		end
	end
	for _, mob in table.clone(level.Mobs) do
		stepMob(level, mob, dt)
	end
	for index = #level.Mobs, 1, -1 do
		local mob = level.Mobs[index]
		if mob.Lonely > RULES.ForgetSeconds and not DeepConfig.Mobs[mob.Kind].Boss then
			table.remove(level.Mobs, index)
			report(level, { Kind = "Gone", Mob = mob.Id })
		end
	end
	if level.Clock >= level.BossAt then
		level.BossAt = math.huge
		placeBoss(level)
	end
	regrow(level)
	local events = level.Events
	level.Events = {}
	return events
end

return table.freeze(DeepSim)
