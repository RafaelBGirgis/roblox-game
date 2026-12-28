--!strict
-- Everything that happens in the Deep: blows, veins, mobs, danger, the bag. Pure Luau: DeepService tells it where the
-- golems are and what they want, and carries out what it reports.
--
-- Every blow of a mob is announced as a mark on the ground (a Mark) and lands on whoever is still on it, unless they
-- are in the middle of a dash or stand in the light of a lift.
local DeepConfig = require(script.Parent.Parent.Config.DeepConfig)
local DeepCrew = require(script.Parent.DeepCrew)
local DeepMap = require(script.Parent.DeepMap)
local Endless = require(script.Parent.Parent.Config.Deep.Endless)
local PartyConfig = require(script.Parent.Parent.Config.PartyConfig)
local Rooms = require(script.Parent.Parent.Config.Deep.Rooms)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)
local PowerPrice = require(script.Parent.Parent.PowerPrice)

local RULES = DeepConfig.Rules
local BOSS = DeepConfig.Boss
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
	Lamp: boolean, -- in light that somebody lit: nothing hurts, but it is no lift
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
	Party: Party?, -- nil: alone, as in the tests of the levels
	Mates: { DeepCrew.Mate },
	Hurt: { [string]: number }, -- those of the party who were knocked out, by kind
	Learned: number, -- experience for the hero since they came down
	Mend: number, -- how many times faster the party heals
	WayX: number, -- where it is walking
	WayZ: number,
	SeenX: number,
	SeenZ: number,
	SkillAt: number, -- when the rune can be called again
	WallUntil: number,
	Bless: number, -- how much harder a rune stone makes them strike, until BlessUntil
	BlessUntil: number,
}

-- Who leads whom: a hero of PartyConfig, their level, and the people that set out
-- `Gift`: what the hero gives with all they wear (Gear.GiftOf); nil is their own gift alone
export type Party = { Hero: string, Level: number, Crew: { [string]: number }, Gift: PartyConfig.Gift? }

-- Something of Level.Sites, or the cracked wall of the secret room (Kind "Nook")
export type Site = {
	Kind: string,
	X: number,
	Z: number,
	Left: number, -- toughness; 0 when used
	UsedAt: number,
	BackAt: number,
	Helpers: { [number]: number },
}

-- `Site`: the coffer it guards. Such vents keep one beat, whoever is there, and rest once the coffer is open.
export type Vent = {
	Hazard: DeepConfig.Hazard,
	X: number,
	Z: number,
	DX: number,
	DZ: number,
	Next: number,
	Site: number?,
}

-- The guards of a coffer, wave by wave. Helpers and Whole: the work on all that have come so far.
export type Fight = { Site: number, Wave: number, By: number, Helpers: { [number]: number }, Whole: number }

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
	State: "Rise" | "Hunt" | "Warn" | "Rest" | "Stun" | "Hide" | "Sleep" | "Flee" | "Under",
	Until: number,
	Target: number?,
	Mark: number?, -- the blow it is winding up for
	Fan: { number }?, -- the other marks of the same blow
	Attack: DeepConfig.Attack?,
	Lonely: number, -- seconds without a golem near
	Helpers: { [number]: number },
	WanderX: number,
	WanderZ: number,
	CallAt: number, -- boss
	Turn: number, -- which attack comes next
	Prey: { Id: number, Goods: Goods, Until: number }?, -- what it stole, and from whom
	Guards: number?, -- the site it belongs to
	Furious: boolean?, -- a guardian, hard pressed
	Home: DeepMap.Spot?, -- where a guardian sleeps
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
	Foes: number, -- damage to mobs
	By: number?, -- the golem who set it off
	Stay: DeepConfig.Stay?,
	Until: number, -- how long the ground goes on hurting
}

-- For = only this golem's player needs to know
export type Event = {
	Kind: string,
	For: number?,
	Id: number?, -- a golem, or the hero who leads
	Mate: number?, -- one of that hero's people
	Mob: number?,
	Vein: number?,
	Site: number?, -- index; 0 is the cracked wall
	Mark: number?,
	Stay: number?, -- seconds that the ground goes on hurting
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
	Level: number?, -- Found and Reward, from DeepService
	Big: boolean?, -- MobHit: the last blow of three, or a rune
}

-- What opens the shaft of a floor of the endless depths (Deep/Floors)
export type Goal = { Kind: string, Done: number, Need: number }

export type Level = {
	Map: DeepMap.Map,
	Number: number,
	Clock: number,
	Miners: { [number]: Miner },
	Veins: { Vein },
	Mobs: { Mob },
	Marks: { Mark },
	Sites: { Site },
	Nook: Site?, -- the cracked wall
	Fights: { Fight },
	Vents: { Vent },
	Lamps: { { X: number, Z: number, Radius: number, Until: number } },
	Events: { Event },
	NextId: number,
	Dice: DeepMap.Dice,
	BossAt: number, -- when it comes back
	Goal: Goal?,
}

local DeepSim = {}

-- Strength ------------------------------------------------------------------------------------------------------

local function bonus(power: { [string]: number }, id: string): number
	local config = PowerConfig[id]
	local level = math.clamp(math.floor(power[id] or 0), 0, config.MostLevel)
	return 1 + level * config.PerLevel
end

-- Finds are one number, a bit for each: three to a level, from the top down.
function DeepSim.HasFind(finds: number, level: number, index: number): boolean
	return bit32.btest(finds, bit32.lshift(1, (level - 1) * 3 + index - 1))
end

function DeepSim.WithFind(finds: number, level: number, index: number): number
	return bit32.bor(finds, bit32.lshift(1, (level - 1) * 3 + index - 1))
end

function DeepSim.HasReward(finds: number, level: number): boolean
	return DeepSim.HasFind(finds, level, 1) and DeepSim.HasFind(finds, level, 2) and DeepSim.HasFind(finds, level, 3)
end

local function giftOf(party: Party): PartyConfig.Gift
	return party.Gift or PartyConfig.Heroes[party.Hero].Gift
end

-- How hard a party's people strike, times what they do untrained: the anvil helps them half as much as the hero, and so
-- does the hero's level.
function DeepSim.CrewForce(miner: Miner): number
	local party = miner.Party
	return if party then (1 + miner.Stats.Fist / RULES.Fist) / 2 / (1 + (giftOf(party).Fist or 0) / 2) else 1
end

-- How strong a golem is in a fight, for the barred shafts
function DeepSim.Might(power: { [string]: number }): number
	return math.floor(power.Skin or 0) + math.floor(power.Fists or 0)
end

-- Whether the shaft down from a level is open to a golem. Its guardian leaves a find, which tells who has beaten it.
function DeepSim.IsGateOpen(number: number, finds: number, power: { [string]: number }): boolean
	local need, boss = DeepConfig.GateMight[number], DeepConfig.Levels[number].Boss
	local find = if boss then DeepConfig.Mobs[boss].Find else nil
	return find == nil or DeepSim.HasFind(finds, number, find) or (need ~= nil and DeepSim.Might(power) >= need)
end

-- `finds`: all three of a level make the golem a little stronger, in the Deep only.
function DeepSim.StatsOf(power: { [string]: number }, finds: number?): Stats
	local more: { [string]: number } = {}
	for number, config in DeepConfig.Levels do
		if finds and DeepSim.HasReward(finds, number) then
			more[config.Reward.Stat] = (more[config.Reward.Stat] or 0) + config.Reward.Share
		end
	end
	return {
		Health = RULES.Health * (bonus(power, "Skin") + (more.Health or 0)),
		Fist = RULES.Fist * (bonus(power, "Fists") + (more.Fist or 0)),
		Pick = RULES.Pick * (bonus(power, "Pick") + (more.Pick or 0)),
		PickLevel = math.floor(power.Pick or 0),
		Bag = math.floor(RULES.Bag * (bonus(power, "Bag") + (more.Bag or 0)) + 0.5),
		Heal = RULES.Heal * (bonus(power, "Core") + (more.Heal or 0)),
	}
end

-- What the step from `level` to the next one costs, nil at the top.
function DeepSim.PowerCost(id: string, level: number): Goods?
	return PowerPrice(id, level)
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

-- What a hero and the people behind them add to what the anvil gives.
local function led(stats: Stats, party: Party?): Stats
	if party == nil then
		return stats
	end
	local rule, gift = PartyConfig.Level, giftOf(party)
	local more = party.Level - 1
	stats.Health *= (1 + rule.Health * more) * (1 + (gift.Health or 0))
	stats.Fist *= (1 + rule.Fist * more) * (1 + (gift.Fist or 0))
	stats.Pick *= (1 + rule.Pick * more) * (1 + (gift.Dig or 0))
	stats.Heal *= 1 + (gift.Mend or 0)
	local carries = 0
	for kind, count in party.Crew do
		carries += PartyConfig.Kinds[kind].Carries * count
	end
	stats.Bag += math.floor(carries * PartyConfig.BagEach)
	return stats
end

function DeepSim.NewMiner(id: number, power: { [string]: number }, finds: number?, party: Party?): Miner
	local stats = led(DeepSim.StatsOf(power, finds), party)
	return {
		Id = id,
		Stats = stats,
		Health = stats.Health,
		Bag = {},
		X = 0,
		Z = 0,
		Safe = true,
		Lamp = false,
		Down = false,
		HurtAt = -math.huge,
		SafeUntil = 0,
		HitAt = 0,
		DashAt = 0,
		Combo = 0,
		ComboUntil = 0,
		Out = 0,
		NextMob = RULES.Danger.First,
		NextFall = 40,
		FullAt = -math.huge,
		Field = {},
		FieldCell = 0,
		Mined = 0,
		Beaten = 0,
		Party = party,
		Mates = if party then DeepCrew.New(id, party.Crew) else {},
		Hurt = {},
		Learned = 0,
		Mend = if party then 1 + (giftOf(party).Mend or 0) else 1,
		WayX = 0,
		WayZ = -1,
		SeenX = 0,
		SeenZ = 0,
		SkillAt = 0,
		WallUntil = -math.huge,
		Bless = 0,
		BlessUntil = -math.huge,
	}
end

-- Stronger now: the new health comes on top at once.
function DeepSim.SetPower(miner: Miner, power: { [string]: number }, finds: number?)
	local before = miner.Stats.Health
	miner.Stats = led(DeepSim.StatsOf(power, finds), miner.Party)
	miner.Health = math.min(miner.Stats.Health, miner.Health + math.max(0, miner.Stats.Health - before))
	if miner.Party then
		miner.Mend = 1 + (giftOf(miner.Party).Mend or 0)
	end
end

local function bossHealth(level: Level, kind: string): number
	return DeepConfig.Levels[level.Number].BossHealth or DeepConfig.Mobs[kind].Health
end

local function newMob(level: Level, kind: string, x: number, z: number, state: any, seconds: number): Mob
	local config = DeepConfig.Mobs[kind]
	local plan = DeepConfig.Levels[level.Number]
	-- The boss is made for its level already
	local health = if config.Boss then bossHealth(level, kind) else config.Health * plan.Tough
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
	local arena, plan = level.Map.Arena, DeepConfig.Levels[level.Number]
	local kinds = plan.Guardians or { plan.Boss :: any }
	for index, kind in if arena then kinds else {} do
		-- Two of them sleep side by side
		local x = (arena :: DeepMap.Spot).X + (index - (#kinds + 1) / 2) * BOSS.Beside
		local mob = newMob(level, kind, x, (arena :: DeepMap.Spot).Z, "Sleep", 0)
		mob.Home = { X = mob.X, Z = mob.Z }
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
		Sites = {},
		Nook = nil,
		Vents = {},
		Fights = {},
		Lamps = {},
		Goal = nil,
	}
	local plan = DeepConfig.Levels[number]
	if plan.Goal then
		level.Goal = { Kind = plan.Goal.Kind, Done = 0, Need = plan.Goal.Need }
	end
	for index, site in map.Sites do
		level.Sites[index] = {
			Kind = site.Kind,
			X = site.X,
			Z = site.Z,
			Left = plan.Sites[site.Kind].Toughness or 0,
			UsedAt = -math.huge,
			BackAt = math.huge,
			Helpers = {},
		}
	end
	if map.Nook and plan.Nook then
		level.Nook = {
			Kind = "Nook",
			X = map.Nook.X,
			Z = map.Nook.Z,
			Left = plan.Nook.Toughness,
			UsedAt = -math.huge,
			BackAt = math.huge,
			Helpers = {},
		}
	end
	local plates, trapped = 0, nil :: number?
	for index, site in map.Sites do
		trapped = if site.Kind == "RoomTrapped" then index else trapped
	end
	for _, vent in map.Vents do
		local hazard = plan.Hazards[tonumber(vent.Kind) :: number]
		local plate = hazard.Name == Rooms.Hazard
		plates += if plate then 1 else 0
		table.insert(level.Vents, {
			Hazard = hazard,
			X = vent.X,
			Z = vent.Z,
			DX = vent.DX,
			DZ = vent.DZ,
			Next = if plate then plates * Rooms.Plates.Apart else level.Dice.Range(0, hazard.Every[2]),
			Site = if plate then trapped else nil,
		})
	end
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
		local mob = newMob(level, plan.Lurker or "Lurkstone", place.X, place.Z, "Hide", 0)
		mob.DX, mob.DZ = place.DX, place.DZ
	end
	placeBoss(level)
	return level
end

-- Where a hero steps out at the lift: on it, or beside it if somebody still stands there.
function DeepSim.EntrySpot(level: Level): DeepMap.Spot
	local map, rule = level.Map, RULES.Arrive
	local entry = map.Entry
	local function isFree(x: number, z: number): boolean
		for _, other in level.Miners do
			if (other.X - x) ^ 2 + (other.Z - z) ^ 2 < rule.Apart ^ 2 then
				return false
			end
		end
		return true
	end
	if isFree(entry.X, entry.Z) then
		return entry
	end
	for index = 0, rule.Places - 1 do
		local angle = index / rule.Places * math.pi * 2
		local x, z = entry.X + math.cos(angle) * rule.Aside, entry.Z + math.sin(angle) * rule.Aside
		if DeepMap.Clear(map, entry.X, entry.Z, x, z) and isFree(x, z) then
			return { X = x, Z = z }
		end
	end
	return entry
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
	miner.Lamp = false
	miner.NextFall = level.Dice.Range(32, 55)
	miner.FieldCell = 0
	miner.SeenX, miner.SeenZ = spot.X, spot.Z
	miner.SkillAt, miner.WallUntil = 0, -math.huge
	miner.Bless, miner.BlessUntil = 0, -math.huge
	for _, mate in miner.Mates do
		mate.HitAt, mate.HurtAt = 0, -math.huge
	end
	DeepCrew.Gather(level.Map, miner)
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

-- Whether light that no mob enters reaches this place: a lift's, or one that somebody lit.
function DeepSim.IsLit(level: Level, x: number, z: number): boolean
	for _, lamp in level.Lamps do
		if (lamp.X - x) ^ 2 + (lamp.Z - z) ^ 2 <= lamp.Radius ^ 2 then
			return true
		end
	end
	return DeepSim.LiftAt(level.Map, x, z) ~= nil
end

local function likeOf(attack: DeepConfig.Attack): string
	return attack.Like or attack.Look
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

-- Something was done that the goal of a floor may ask for.
local function advance(level: Level, kind: string, x: number, z: number)
	local goal = level.Goal
	if goal and goal.Kind == kind and goal.Done < goal.Need then
		goal.Done += 1
		report(level, { Kind = "Goal", Name = kind, Amount = goal.Done, Left = goal.Need - goal.Done, X = x, Z = z })
	end
end

-- Whether the goal of a floor is reached; the levels above have none.
function DeepSim.IsGoalDone(level: Level): boolean
	local goal = level.Goal
	return goal == nil or goal.Done >= goal.Need
end

-- Moves as far as there is open ground, sliding along walls.
local function slide(level: Level, mob: Mob, dx: number, dz: number)
	local map = level.Map
	-- Caught by a lamp that was just lit, it may only walk out
	local caught: { X: number, Z: number }? = nil
	for _, lamp in level.Lamps do
		if gap(lamp.X, lamp.Z, mob.X, mob.Z) <= lamp.Radius then
			caught = lamp
		end
	end
	local function free(x: number, z: number): boolean
		return DeepMap.IsOpen(map, x, z)
			and (
				if caught
					then DeepSim.LiftAt(map, x, z) == nil and gap(x, z, caught.X, caught.Z) >= gap(
						mob.X,
						mob.Z,
						caught.X,
						caught.Z
					)
					else not DeepSim.IsLit(level, x, z)
			)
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

-- Loot goes to everyone who did a fair part of the work and is still on this level. `own`: it was theirs before, so there is
-- not more of it on a richer floor.
local function share(
	level: Level,
	helpers: { [number]: number },
	whole: number,
	loot: Goods,
	x: number,
	z: number,
	own: boolean?
)
	local rich = if own then 1 else DeepConfig.Levels[level.Number].Loot or 1
	-- One throw of the dice for all, so that friends get the same
	local goods: Goods = {}
	for _, good in DeepConfig.Worth do
		local amount = loot[good]
		if amount then
			amount *= rich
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
			local party = miner.Party
			local more = if party then giftOf(party).Loot else nil
			local finds = goods
			if more then
				finds = {}
				for good, amount in goods do
					local extra = amount * more
					finds[good] = amount + math.floor(extra) + (if level.Dice.Range(0, 1) < extra % 1 then 1 else 0)
				end
			end
			local got = DeepSim.Pack(miner, finds)
			local count = DeepSim.Count(got)
			if count > 0 then
				miner.Mined += count
				report(level, { Kind = "Loot", Id = id, Goods = got, X = x, Z = z })
			end
			if count < DeepSim.Count(finds) then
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
		local all = mob.Fan or {}
		table.insert(all, mark)
		mob.Mark = nil
		mob.Fan = nil
		mob.Attack = nil
		for _, id in all do
			removeMark(level, id)
			report(level, { Kind = "Cancel", Mark = id, Mob = mob.Id })
		end
	end
end

local addMark, announce, fieldOf, pickKind
local function found(level: Level, helpers: { [number]: number }, whole: number, find: number?)
	for id, work in helpers do
		if find and level.Miners[id] and work >= whole * RULES.HelpShare then
			report(level, { Kind = "Find", Id = id, Amount = find })
		end
	end
end

-- Those who had a hand in it get to look for gear: what there is, the town's own rules say (Sim/Gear)
local function spoils(level: Level, helpers: { [number]: number }, whole: number, source: string, x: number, z: number)
	for id, work in helpers do
		local miner = level.Miners[id]
		if miner and miner.Party and work >= whole * RULES.HelpShare then
			report(level, { Kind = "Spoils", For = id, Id = id, Name = source, X = x, Z = z })
		end
	end
end

local function beat(level: Level, index: number)
	local mob = table.remove(level.Mobs, index) :: Mob
	local config = DeepConfig.Mobs[mob.Kind]
	stopAttack(level, mob)
	report(level, { Kind = "MobDown", Mob = mob.Id, Name = mob.Kind, X = mob.X, Z = mob.Z })
	for _, fight in level.Fights do
		if fight.Site == mob.Guards then
			for id, work in mob.Helpers do
				fight.Helpers[id] = (fight.Helpers[id] or 0) + work
			end
		end
	end
	for id, work in mob.Helpers do
		local miner = level.Miners[id]
		if miner and work >= mob.MaxHealth * RULES.HelpShare then
			miner.Beaten += 1
			local learn = PartyConfig.Experience
			miner.Learned += mob.MaxHealth * learn.Health * (if config.Boss then learn.Boss else 1)
		end
	end
	share(level, mob.Helpers, mob.MaxHealth, config.Loot, mob.X, mob.Z)
	found(level, mob.Helpers, mob.MaxHealth, config.Find)
	local taken = mob.Prey
	if taken then
		-- Back to whom it belongs; if they have left, to those who caught the thief
		local owner = if level.Miners[taken.Id] then { [taken.Id] = math.huge } else mob.Helpers
		share(level, owner, mob.MaxHealth, taken.Goods, mob.X, mob.Z, true)
	end
	if config.Bursts then
		announce(level, addMark(level, config.Bursts, mob.X, mob.Z, 0, 0), config.Bursts.Warning, nil)
	end
	local splits = config.Splits
	if splits then
		for part = 1, splits.Count do
			local angle = part / splits.Count * math.pi * 2 + mob.Id
			local x, z = mob.X + math.cos(angle) * 9, mob.Z + math.sin(angle) * 9
			if not DeepMap.IsOpen(level.Map, x, z) or DeepSim.IsLit(level, x, z) then
				x, z = mob.X, mob.Z
			end
			local piece = newMob(level, splits.Kind, x, z, "Rise", 0.6)
			piece.Target = mob.Target
			report(level, { Kind = "Rise", Mob = piece.Id, Name = splits.Kind, X = x, Z = z, Seconds = 0.6 })
		end
	end
	if config.Boss then
		spoils(level, mob.Helpers, mob.MaxHealth, "Guardian", mob.X, mob.Z)
		if level.Goal == nil then
			level.BossAt = level.Clock + BOSS.BackSeconds
		end
	end
	advance(level, if config.Boss then "Guardian" else "Hunt", mob.X, mob.Z)
end

local function hitMob(level: Level, miner: Miner, mob: Mob, damage: number, big: boolean, dx: number, dz: number)
	local config = DeepConfig.Mobs[mob.Kind]
	if config.Shield and (mob.State == "Hunt" or mob.State == "Warn") then
		local far = math.max(0.01, gap(miner.X, miner.Z, mob.X, mob.Z))
		if ((miner.X - mob.X) * mob.DX + (miner.Z - mob.Z) * mob.DZ) / far > 0.35 then
			damage *= config.Shield
			report(level, { Kind = "Blocked", Id = miner.Id, Mob = mob.Id, X = mob.X, Z = mob.Z })
		end
	end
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
		Name = mob.Kind,
		Big = if big then true else nil,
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
		if big or mob.State == "Warn" or mob.State == "Hunt" or mob.State == "Flee" then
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
		for id in vein.Helpers do
			if level.Miners[id] then
				level.Miners[id].Learned += PartyConfig.Experience.Vein
			end
		end
		share(level, vein.Helpers, config.Toughness, config.Loot, vein.X, vein.Z)
		vein.Helpers = {}
		advance(level, "Dig", vein.X, vein.Z)
	end
end

-- Sites -------------------------------------------------------------------------------------------------------------

-- The next guards of a coffer come out of the ground around it.
local function callGuards(level: Level, fight: Fight)
	local site = level.Sites[fight.Site]
	local does = DeepConfig.Levels[level.Number].Sites[site.Kind].Does
	local guards = does.Guards or { 2, 0 }
	local people = 0
	for _, miner in level.Miners do
		if gap(miner.X, miner.Z, site.X, site.Z) < RULES.Danger.Near then
			people += #miner.Mates
		end
	end
	local count = math.floor(guards[1] + guards[2] * people + 0.5) + fight.Wave
	fight.Wave += 1
	for index = 1, count do
		-- Thieves run off with what they took, and nobody could finish the fight
		local kind = pickKind(level, 2 + 2 * fight.Wave)
		if DeepConfig.Mobs[kind].Steals then
			kind = "Gnawling"
		end
		local angle = index / count * math.pi * 2 + fight.Wave
		local x, z = site.X, site.Z
		for far = 30, 12, -6 do
			local atX, atZ = site.X + math.cos(angle) * far, site.Z + math.sin(angle) * far
			if DeepMap.IsOpen(level.Map, atX, atZ) then
				x, z = atX, atZ
				break
			end
		end
		local mob = newMob(level, kind, x, z, "Rise", RULES.RiseSeconds)
		mob.Target, mob.Guards = fight.By, fight.Site
		fight.Whole += mob.MaxHealth
		report(level, { Kind = "Rise", Mob = mob.Id, Name = kind, X = x, Z = z, Seconds = RULES.RiseSeconds })
	end
end

local function effect(level: Level, does: DeepConfig.Effect, site: Site, whole: number, by: number?)
	local x, z = site.X, site.Z
	local radius = does.Radius or 0
	if does.Kind == "Loot" and does.Loot then
		share(level, site.Helpers, whole, does.Loot, x, z)
	elseif does.Kind == "Stun" then
		for _, mob in level.Mobs do
			local config = DeepConfig.Mobs[mob.Kind]
			if
				gap(mob.X, mob.Z, x, z) <= radius
				and mob.State ~= "Hide"
				and mob.State ~= "Sleep"
				and mob.State ~= "Rise"
			then
				stopAttack(level, mob)
				mob.State = "Stun"
				-- Guardians shake it off sooner
				mob.Until = level.Clock + (does.Seconds or 3) * (if config.Boss then 0.5 else 1)
			end
		end
	elseif does.Kind == "Heal" or does.Kind == "Calm" then
		for _, miner in level.Miners do
			if not miner.Down and gap(miner.X, miner.Z, x, z) <= radius then
				if does.Kind == "Heal" then
					miner.Health = math.min(miner.Stats.Health, miner.Health + miner.Stats.Health * (does.Share or 0))
				else
					miner.Out = math.max(0, DeepSim.Danger(miner) - (does.Steps or 0)) * RULES.Danger.StepSeconds
				end
				for _, mate in if does.Kind == "Heal" then miner.Mates else {} do
					mate.Health = math.min(mate.MaxHealth, mate.Health + mate.MaxHealth * (does.Share or 0))
				end
				report(level, { Kind = does.Kind, Id = miner.Id, X = miner.X, Z = miner.Z })
			end
		end
	elseif does.Kind == "Bless" then
		for _, miner in level.Miners do
			if not miner.Down and gap(miner.X, miner.Z, x, z) <= radius then
				miner.Bless, miner.BlessUntil = does.Share or 0, level.Clock + (does.Seconds or 60)
				report(level, { Kind = "Bless", Id = miner.Id, Seconds = does.Seconds, X = miner.X, Z = miner.Z })
			end
		end
	elseif does.Kind == "Fight" then
		for index, other in level.Sites do
			if other.X == x and other.Z == z and by then
				local fight: Fight = { Site = index, Wave = 0, By = by, Helpers = {}, Whole = 0 }
				table.insert(level.Fights, fight)
				callGuards(level, fight)
			end
		end
	elseif does.Kind == "Lamp" then
		local seconds = does.Seconds or 10
		table.insert(level.Lamps, { X = x, Z = z, Radius = radius, Until = level.Clock + seconds })
		report(level, { Kind = "Lamp", X = x, Z = z, Radius = radius, Seconds = seconds })
	elseif does.Kind == "Burst" and does.Attack then
		local mark = addMark(level, does.Attack, x, z, 0, 0)
		mark.By = by
		announce(level, mark, does.Attack.Warning, nil)
	elseif does.Kind == "Wake" then
		local kinds = does.Kinds or {}
		for index, kind in kinds do
			local angle = index / #kinds * math.pi * 2
			local atX, atZ = x + math.cos(angle) * 24, z + math.sin(angle) * 24
			if DeepMap.IsOpen(level.Map, atX, atZ) and not DeepSim.IsLit(level, atX, atZ) then
				local mob = newMob(level, kind, atX, atZ, "Rise", RULES.RiseSeconds)
				mob.Target = by
				local seconds = RULES.RiseSeconds
				report(level, { Kind = "Rise", Mob = mob.Id, Name = kind, X = atX, Z = atZ, Seconds = seconds })
			end
		end
	end
end

local function openNook(level: Level, site: Site)
	level.Map = DeepMap.Opened(level.Map)
	for _, miner in level.Miners do
		miner.FieldCell = 0 -- there are new ways
	end
	report(level, { Kind = "NookOpen", X = site.X, Z = site.Z })
	local nook = DeepConfig.Levels[level.Number].Nook
	spoils(level, site.Helpers, if nook then nook.Toughness else 1, "Nook", site.X, site.Z)
end

local function useSite(level: Level, site: Site, index: number, by: number)
	local config = DeepConfig.Levels[level.Number].Sites[site.Kind]
	local whole = config.Toughness or 1
	local all = config.All
	site.UsedAt = level.Clock
	site.BackAt = level.Clock + (if all then all.Within else config.Back or math.huge)
	report(level, { Kind = "SiteUsed", Id = by, Site = index, Name = config.Text, X = site.X, Z = site.Z })
	effect(level, config.Does, site, whole, by)
	if config.Does.Kind == "Loot" and config.Does.Gear then
		spoils(level, site.Helpers, whole, "Room", site.X, site.Z)
	end
	found(level, site.Helpers, whole, config.Find)
	if site.Kind == Endless.Seal then
		advance(level, "Seals", site.X, site.Z)
	end
	if all then
		local helpers: { [number]: number } = {}
		local group: { Site } = {}
		local done = true
		for _, other in level.Sites do
			if other.Kind == site.Kind then
				table.insert(group, other)
				done = done and other.Left <= 0 and level.Clock - other.UsedAt <= all.Within
				for id, work in other.Helpers do
					helpers[id] = (helpers[id] or 0) + work
				end
			end
		end
		if done then
			for _, other in group do
				other.BackAt = level.Clock + (config.Back or math.huge)
			end
			report(level, { Kind = "SitesDone", Id = by, Site = index, Name = all.Text, X = site.X, Z = site.Z })
			local together = table.clone(site)
			together.Helpers = helpers
			effect(level, all.Does, together, whole, by)
			found(level, helpers, whole, all.Find)
		end
	end
end

local function hitSite(level: Level, miner: Miner, site: Site, index: number, damage: number)
	local plan = DeepConfig.Levels[level.Number]
	local config: any = if index == 0 then plan.Nook else plan.Sites[site.Kind]
	local pick = config.Pick or 0
	if miner.Stats.PickLevel < pick then
		report(level, { Kind = "TooHard", For = miner.Id, Site = index, Amount = pick, X = site.X, Z = site.Z })
		return
	end
	local dealt = math.min(damage, site.Left)
	site.Left -= dealt
	site.Helpers[miner.Id] = (site.Helpers[miner.Id] or 0) + dealt
	local left = site.Left / config.Toughness
	report(level, { Kind = "SiteHit", Id = miner.Id, Site = index, Left = left, X = site.X, Z = site.Z })
	if site.Left <= 0.001 then
		site.Left = 0
		if index == 0 then
			openNook(level, site)
		else
			useSite(level, site, index, miner.Id)
		end
	end
end

-- Who beats every guard has the coffer; when they are left alone it closes again.
local function stepFights(level: Level)
	for at = #level.Fights, 1, -1 do
		local fight = level.Fights[at]
		local site = level.Sites[fight.Site]
		local does = DeepConfig.Levels[level.Number].Sites[site.Kind].Does
		local left = 0
		for _, mob in level.Mobs do
			left += if mob.Guards == fight.Site then 1 else 0
		end
		if left > 0 then
			continue
		elseif fight.Wave < (does.Waves or 1) then
			callGuards(level, fight)
			report(level, { Kind = "Guards", Site = fight.Site, Amount = fight.Wave, X = site.X, Z = site.Z })
			continue
		end
		table.remove(level.Fights, at)
		report(level, { Kind = "GuardsDown", Site = fight.Site, X = site.X, Z = site.Z })
		share(level, fight.Helpers, fight.Whole, does.Loot or {}, site.X, site.Z)
		if does.Gear then
			spoils(level, fight.Helpers, fight.Whole, "Room", site.X, site.Z)
		end
		advance(level, "Waves", site.X, site.Z)
	end
end

local function leaveFight(level: Level, index: number)
	for at, fight in level.Fights do
		if fight.Site == index then
			table.remove(level.Fights, at)
			level.Sites[index].BackAt = level.Clock
			break
		end
	end
	for _, mob in level.Mobs do
		if mob.Guards == index then
			mob.Guards = nil
		end
	end
end

local function stepSites(level: Level)
	for index, site in level.Sites do
		if site.Left <= 0 and level.Clock >= site.BackAt then
			site.Left = DeepConfig.Levels[level.Number].Sites[site.Kind].Toughness or 0
			site.BackAt = math.huge
			site.Helpers = {}
			report(level, { Kind = "SiteBack", Site = index })
		end
	end
	for index = #level.Lamps, 1, -1 do
		if level.Clock >= level.Lamps[index].Until then
			table.remove(level.Lamps, index)
		end
	end
end

-- One button for everything: strikes the mobs in front, or else the nearest vein or site. `dx, dz` must have length 1.
local function blessing(level: Level, miner: Miner): number
	return if level.Clock < miner.BlessUntil then 1 + miner.Bless else 1
end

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

	local near: { { Mob: Mob, Far: number } } = {}
	for _, mob in level.Mobs do
		local far = inFront(mob.X, mob.Z, rule.Reach + DeepConfig.Mobs[mob.Kind].Radius)
		if far and mob.State ~= "Rise" and mob.State ~= "Under" then
			table.insert(near, { Mob = mob, Far = far })
		end
	end
	table.sort(near, function(a: { Mob: Mob, Far: number }, b: { Mob: Mob, Far: number }): boolean
		return if a.Far == b.Far then a.Mob.Id < b.Mob.Id else a.Far < b.Far
	end)
	if #near > 0 then
		for index = 1, math.min(#near, rule.Most) do
			hitMob(level, miner, near[index].Mob, miner.Stats.Fist * force * blessing(level, miner), big, dx, dz)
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
	local place: Site?, number = nil, 0
	local plan = DeepConfig.Levels[level.Number]
	local function try(site: Site, index: number, size: number)
		local far = if site.Left > 0 then inFront(site.X, site.Z, rule.Reach + size / 2) else nil
		if far and far < nearest then
			place, number, nearest = site, index, far
		end
	end
	for index, site in level.Sites do
		try(site, index, plan.Sites[site.Kind].Size)
	end
	if level.Nook then
		try(level.Nook, 0, 24)
	end
	if place then
		hitSite(level, miner, place, number, miner.Stats.Pick * force)
	elseif best then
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

-- Seconds between two calls of a hero's rune.
function DeepSim.SkillWait(party: Party): number
	return PartyConfig.Heroes[party.Hero].Skill.Cooldown * (1 - (giftOf(party).Quick or 0))
end

-- The rune of the hero who leads a party. True if it was called.
function DeepSim.Skill(level: Level, id: number): boolean
	local miner = level.Miners[id]
	local party = if miner then miner.Party else nil
	if miner == nil or party == nil or miner.Down or level.Clock < miner.SkillAt - 0.06 then
		return false
	end
	local skill = PartyConfig.Heroes[party.Hero].Skill
	local power = skill.Power * (1 + PartyConfig.Level.Skill * (party.Level - 1))
	miner.SkillAt = level.Clock + DeepSim.SkillWait(party)
	report(level, {
		Kind = "Skill",
		Id = id,
		Name = party.Hero,
		X = miner.X,
		Z = miner.Z,
		Radius = skill.Radius,
		Seconds = skill.Seconds,
	})
	if skill.Kind == "Wall" then
		miner.WallUntil = level.Clock + (skill.Seconds or 0)
	elseif skill.Kind == "Mend" then
		miner.Health = math.min(miner.Stats.Health, miner.Health + miner.Stats.Health * power)
		for _, mate in miner.Mates do
			mate.Health = math.min(mate.MaxHealth, mate.Health + mate.MaxHealth * power)
		end
	elseif skill.Kind == "Song" then
		for index, vein in level.Veins do
			if vein.Left > 0 and gap(vein.X, vein.Z, miner.X, miner.Z) <= skill.Radius then
				if miner.Stats.PickLevel >= DeepConfig.Veins[vein.Kind].Pick then
					hitVein(level, miner, index, miner.Stats.Pick * power)
				end
			end
		end
	else
		for _, mob in table.clone(level.Mobs) do
			local far = gap(mob.X, mob.Z, miner.X, miner.Z)
			local config = DeepConfig.Mobs[mob.Kind]
			if far > skill.Radius + config.Radius or mob.State == "Rise" or mob.State == "Under" then
				continue
			elseif skill.Kind == "Blast" then
				local apart = math.max(far, 0.01)
				local dx, dz = (mob.X - miner.X) / apart, (mob.Z - miner.Z) / apart
				hitMob(level, miner, mob, miner.Stats.Fist * power, true, dx, dz)
			elseif mob.State ~= "Hide" and mob.State ~= "Sleep" then
				stopAttack(level, mob)
				mob.State = "Stun"
				mob.Until = level.Clock + (skill.Seconds or 0) * (if config.Boss then 0.5 else 1)
			end
		end
	end
	return true
end

-- Blows of a party's people: smaller than the hero's, and they don't throw a creature off its feet.
local function mateStrikes(level: Level, miner: Miner, mate: DeepCrew.Mate, mob: Mob)
	local party = miner.Party
	if party == nil or table.find(level.Mobs, mob) == nil then
		return
	end
	local gift = giftOf(party)
	local damage = PartyConfig.Kinds[mate.Kind].Fist
		* (1 + (gift.Fist or 0))
		* DeepSim.CrewForce(miner)
		* blessing(level, miner)
	mob.Health -= damage
	mob.Helpers[miner.Id] = (mob.Helpers[miner.Id] or 0) + damage
	mob.Lonely = 0
	report(level, {
		Kind = "MobHit",
		Mate = mate.Id,
		Mob = mob.Id,
		Amount = math.floor(damage + 0.5),
		Left = math.max(0, mob.Health / mob.MaxHealth),
		X = mob.X,
		Z = mob.Z,
	})
	if mob.Health <= 0.001 then
		beat(level, table.find(level.Mobs, mob) :: number)
	end
end

local function stepCrew(level: Level, miner: Miner, dt: number)
	local party = miner.Party
	if party == nil or #miner.Mates == 0 then
		return
	end
	local full = DeepSim.Count(miner.Bag) >= miner.Stats.Bag
	DeepCrew.Step({
		Map = level.Map,
		Clock = level.Clock,
		Mobs = level.Mobs :: { any },
		Veins = level.Veins :: { any },
		Field = fieldOf(level, miner),
		CanDig = function(vein: any): boolean
			return not full and miner.Stats.PickLevel >= DeepConfig.Veins[vein.Kind].Pick
		end,
		Strike = function(mate: DeepCrew.Mate, mob: any)
			mateStrikes(level, miner, mate, mob)
		end,
		Dig = function(mate: DeepCrew.Mate, index: number)
			local power = PartyConfig.Kinds[mate.Kind].Dig * miner.Stats.Pick / RULES.Pick
			hitVein(level, miner, index, power)
		end,
	}, miner, dt)
end

-- Blows of the Deep --------------------------------------------------------------------------------------------------

-- The share of harm that gets through to a party
local function guarded(level: Level, miner: Miner): number
	local party = miner.Party
	if party == nil then
		return 1
	end
	local hero = PartyConfig.Heroes[party.Hero]
	local share = 1 - (giftOf(party).Guard or 0)
	if level.Clock < miner.WallUntil then
		share *= math.max(0, 1 - hero.Skill.Power * (1 + PartyConfig.Level.Skill * (party.Level - 1)))
	end
	return share
end

local function hurtMate(level: Level, miner: Miner, mate: DeepCrew.Mate, mark: Mark)
	local key = miner.Id * 100 - mate.Id -- of this one, among all marks may strike
	if mark.Struck[key] or DeepSim.IsLit(level, mate.X, mate.Z) then
		return
	elseif mark.Until > 0 and level.Clock - mate.HurtAt < 0.45 then
		return
	end
	mark.Struck[key] = true
	mate.HurtAt = level.Clock
	mate.Health -= mark.Damage * PartyConfig.HurtShare * guarded(level, miner)
	report(level, {
		Kind = "MateHurt",
		Id = miner.Id,
		Mate = mate.Id,
		Left = math.max(0, mate.Health / mate.MaxHealth),
		X = mate.X,
		Z = mate.Z,
	})
	if mate.Health <= 0 then
		table.remove(miner.Mates, table.find(miner.Mates, mate))
		miner.Hurt[mate.Kind] = (miner.Hurt[mate.Kind] or 0) + 1
		report(level, { Kind = "MateDown", Id = miner.Id, Mate = mate.Id, Name = mate.Kind, X = mate.X, Z = mate.Z })
	end
end

local function hurt(level: Level, miner: Miner, mark: Mark, dx: number, dz: number)
	if miner.Down or miner.Safe or miner.Lamp or mark.Struck[miner.Id] then
		return
	end
	if mark.Until > 0 and level.Clock - miner.HurtAt < 0.45 then
		return -- pools that overlap hurt like one
	end
	if level.Clock < miner.SafeUntil then
		mark.Struck[miner.Id] = true
		report(level, { Kind = "Dodge", Id = miner.Id, X = miner.X, Z = miner.Z })
		return
	end
	mark.Struck[miner.Id] = true
	local harm = mark.Damage * guarded(level, miner)
	miner.Health = math.max(0, miner.Health - harm)
	miner.HurtAt = level.Clock
	report(level, {
		Kind = "Hurt",
		Id = miner.Id,
		Amount = math.floor(harm + 0.5),
		Left = miner.Health / miner.Stats.Health,
		DX = dx,
		DZ = dz,
		Speed = mark.Push,
	})
	-- A thief takes its share and runs
	for _, mob in if mark.Mob then level.Mobs else {} do
		local steals = DeepConfig.Mobs[mob.Kind].Steals
		if mob.Id == mark.Mob and steals and mob.Prey == nil and miner.Health > 0 then
			local goods = DeepSim.Spill(miner, steals.Share)
			if next(goods) then
				mob.Prey = { Id = miner.Id, Goods = goods, Until = level.Clock + steals.Seconds }
				report(level, { Kind = "Stolen", Id = miner.Id, Mob = mob.Id, Goods = goods, X = mob.X, Z = mob.Z })
			end
		end
	end
	if miner.Health <= 0 then
		miner.Down = true
		report(level, { Kind = "Down", Id = miner.Id, X = miner.X, Z = miner.Z })
	end
end

function addMark(level: Level, attack: DeepConfig.Attack, x: number, z: number, dx: number, dz: number): Mark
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
		Foes = (attack.Foes or 0) * DeepConfig.Levels[level.Number].Tough,
		By = nil,
		Stay = attack.Stay,
		Until = 0,
	}
	table.insert(level.Marks, mark)
	return mark
end

function announce(level: Level, mark: Mark, seconds: number, mob: Mob?)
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
		Stay = if mark.Stay then mark.Stay.Seconds else nil,
		Seconds = seconds,
	})
end

-- How far a place is from a mark, 0 on it, and which way it pushes.
local function offMark(mark: Mark, atX: number, atZ: number): (number, number, number)
	local x, z = atX - mark.X, atZ - mark.Z
	if mark.Length > 0 then
		local along = math.clamp(x * mark.DX + z * mark.DZ, 0, mark.Length)
		local offX, offZ = x - mark.DX * along, z - mark.DZ * along
		return math.max(0, math.sqrt(offX * offX + offZ * offZ) - mark.Radius), mark.DX, mark.DZ
	end
	local far = math.sqrt(x * x + z * z)
	return math.max(0, far - mark.Radius), x / math.max(0.01, far), z / math.max(0.01, far)
end

-- Mobs can be lured into what the place itself does.
local function hurtMobs(level: Level, mark: Mark)
	for _, mob in table.clone(level.Mobs) do
		local waits = mob.State == "Hide" or mob.State == "Sleep" or mob.State == "Under" or mob.State == "Rise"
		if not waits and offMark(mark, mob.X, mob.Z) <= DeepConfig.Mobs[mob.Kind].Radius * 0.5 then
			local dealt = math.min(mark.Foes, mob.Health)
			local by = mark.By or mob.Target
			mob.Health -= dealt
			if by then
				mob.Helpers[by] = (mob.Helpers[by] or 0) + dealt
			end
			report(level, {
				Kind = "MobHit",
				Mob = mob.Id,
				Amount = math.floor(mark.Foes + 0.5),
				Left = math.max(0, mob.Health / mob.MaxHealth),
				X = mob.X,
				Z = mob.Z,
			})
			local index = table.find(level.Mobs, mob)
			if mob.Health <= 0.001 and index then
				beat(level, index)
			end
		end
	end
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
			for _, mate in table.clone(miner.Mates) do
				local off = gap(mate.X, mate.Z, mark.X, mark.Z)
				if math.abs(off - front) <= body + 3 and off <= mark.Radius then
					hurtMate(level, miner, mate, mark)
				end
			end
		end
		return front > mark.Radius
	end
	for _, miner in level.Miners do
		local far, dx, dz = offMark(mark, miner.X, miner.Z)
		if far <= body then
			hurt(level, miner, mark, dx, dz)
		end
		for _, mate in table.clone(miner.Mates) do
			if offMark(mark, mate.X, mate.Z) <= body then
				hurtMate(level, miner, mate, mark)
			end
		end
	end
	if mark.Foes > 0 then
		hurtMobs(level, mark)
	end
	local stay = mark.Stay
	if stay == nil then
		return true
	end
	if mark.Until == 0 then
		mark.Until = mark.At + stay.Seconds
		mark.Damage *= stay.Share
		mark.Foes *= stay.Share
		mark.Push = 0
	end
	mark.At += stay.Every
	mark.Struck = {}
	return mark.At > mark.Until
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

local function attack(level: Level, mob: Mob, target: { X: number, Z: number }, with: DeepConfig.Attack)
	face(mob, target.X, target.Z)
	local pace = 1
	if DeepConfig.Mobs[mob.Kind].Boss and mob.Health < mob.MaxHealth * BOSS.Angry then
		pace = BOSS.AngryPause
	end
	local like = likeOf(with)
	mob.State = "Warn"
	mob.Until = level.Clock + with.Warning
	mob.Attack = with
	mob.Fan = nil
	if like == "Rocks" then
		mob.Mark = nil
		report(level, { Kind = "Roar", Mob = mob.Id, Seconds = with.Warning })
		dropRocks(level, with, target.X, target.Z, 55, mob)
		mob.Until = level.Clock + with.Warning * pace
		return
	end
	local x, z = mob.X, mob.Z
	if like == "Spit" then
		x, z = target.X, target.Z
	elseif like == "Slam" and not DeepConfig.Mobs[mob.Kind].Boss then
		-- It leans towards the golem
		x += mob.DX * 4
		z += mob.DZ * 4
	end
	local mark = addMark(level, with, x, z, mob.DX, mob.DZ)
	mark.Mob = mob.Id
	mob.Mark = mark.Id
	announce(level, mark, with.Warning, mob)
	local fan = with.Fan
	for index = 1, if fan then fan.Count - 1 else 0 do
		-- One to the left, one to the right, and so on
		local side = if index % 2 == 0 then 1 else -1
		local turn = math.rad((fan :: any).Degrees * math.ceil(index / 2) * side)
		local cos, sin = math.cos(turn), math.sin(turn)
		local dx, dz = mob.DX * cos - mob.DZ * sin, mob.DX * sin + mob.DZ * cos
		local atX, atZ = x, z
		if like == "Spit" then
			local far = gap(x, z, mob.X, mob.Z)
			atX, atZ = mob.X + dx * far, mob.Z + dz * far
		end
		local more = addMark(level, with, atX, atZ, dx, dz)
		more.Mob = mob.Id
		more.Struck = mark.Struck -- one blow hits once
		local others = mob.Fan or {}
		mob.Fan = others
		table.insert(others, more.Id)
		announce(level, more, with.Warning, mob)
	end
end

-- What the place itself does around a golem.
local function hazardAt(level: Level, with: DeepConfig.Attack, x: number, z: number)
	local like = likeOf(with)
	if like == "Rocks" then
		dropRocks(level, with, x, z, RULES.Hazard.Spread, nil)
		return
	end
	local angle = level.Dice.Range(0, math.pi * 2)
	local dx, dz = math.cos(angle), math.sin(angle)
	local half = (with.Length or 0) / 2
	announce(level, addMark(level, with, x - dx * half, z - dz * half, dx, dz), with.Warning, nil)
end

local function stepVents(level: Level, dt: number)
	for _, vent in level.Vents do
		local coffer = if vent.Site then level.Sites[vent.Site] else nil
		if coffer and coffer.Left <= 0 then
			continue
		end
		local near = false
		for _, miner in level.Miners do
			near = near or gap(miner.X, miner.Z, vent.X, vent.Z) < RULES.Hazard.Near
		end
		if near or coffer then
			vent.Next -= dt
			if vent.Next <= 0 then
				local with = vent.Hazard.Attack
				if coffer then
					vent.Next += vent.Hazard.Every[1]
					if near then
						announce(level, addMark(level, with, vent.X, vent.Z, vent.DX, vent.DZ), with.Warning, nil)
					end
					continue
				end
				vent.Next = with.Warning + level.Dice.Range(vent.Hazard.Every[1], vent.Hazard.Every[2])
				if likeOf(with) == "Rocks" then
					dropRocks(level, with, vent.X, vent.Z, RULES.Hazard.Spread, nil)
				else
					announce(level, addMark(level, with, vent.X, vent.Z, vent.DX, vent.DZ), with.Warning, nil)
				end
			end
		end
	end
end

-- Mobs ---------------------------------------------------------------------------------------------------------------

function fieldOf(level: Level, miner: Miner): { [number]: number }
	local cell = DeepMap.CellAt(level.Map.Size, miner.X, miner.Z)
	if cell and cell ~= miner.FieldCell then
		miner.FieldCell = cell
		miner.Field = DeepMap.Field(level.Map, cell, FIELD_CELLS)
	end
	return miner.Field
end

local function prey(level: Level, mob: Mob): Miner?
	local current = if mob.Target then level.Miners[mob.Target] else nil
	if current and (current.Down or current.Safe or current.Lamp) then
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
		if not miner.Down and not miner.Safe and not miner.Lamp then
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
	if mob.Furious and config.Fury then
		attacks = table.clone(attacks)
		table.insert(attacks, 1, config.Fury.Attack)
	end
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
			and (clear or likeOf(choice) == "Rocks")
			and not (likeOf(choice) == "Charge" and far < reach * 0.3)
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
	local aim: { X: number, Z: number } = target
	local mate = if #target.Mates > 0 then DeepCrew.Tempting(level.Map, target, mob, far) else nil
	if mate and not DeepSim.IsLit(level, mate.X, mate.Z) then
		aim = mate
		far = gap(aim.X, aim.Z, mob.X, mob.Z)
	end
	local clear = DeepMap.Clear(level.Map, mob.X, mob.Z, aim.X, aim.Z)
	if config.Burrows then
		if mob.State == "Under" then
			if far <= config.Burrows then
				mob.State = "Rise"
				mob.Until = level.Clock + 0.6
				report(level, { Kind = "Woke", Mob = mob.Id, Name = mob.Kind, X = mob.X, Z = mob.Z, Seconds = 0.6 })
				return
			end
		elseif far > config.Burrows * 1.6 then
			mob.State = "Under"
		end
	end
	if mob.State == "Under" then
		local dx, dz = wayTo(level, mob, target)
		walk(level, mob, dx, dz, config.Speed, dt)
		return
	end
	local choice = pickAttack(level, mob, config, far, clear)
	if choice then
		attack(level, mob, aim, choice)
		return
	end
	local dx, dz = wayTo(level, mob, target)
	if aim ~= target and far > 0.01 then
		dx, dz = (aim.X - mob.X) / far, (aim.Z - mob.Z) / far -- nothing is between them
	end
	if config.Keep and clear and far < config.Keep then
		dx, dz = -dx, -dz
	end
	walk(level, mob, dx, dz, config.Speed, dt)
end

local function finishAttack(level: Level, mob: Mob, config: DeepConfig.MobKind)
	local done = mob.Attack
	mob.Attack = nil
	mob.Mark = nil
	mob.Fan = nil
	mob.State = "Rest"
	mob.Until = level.Clock + (if done then done.Rest else 1)
	local like = if done then likeOf(done) else ""
	if done and (like == "Lunge" or like == "Charge") then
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
					local helper = newMob(
						level,
						DeepConfig.Levels[level.Number].Calls or "Gnawling",
						x,
						z,
						"Rise",
						RULES.RiseSeconds
					)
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
			mob.MaxHealth = bossHealth(level, mob.Kind) * (1 + BOSS.PerHelper * (near - 1))
			mob.Health = mob.MaxHealth
			wake(level, mob, 2.2)
		end
	elseif mob.Lonely > BOSS.ForgetSeconds then
		mob.State = "Sleep"
		mob.Lonely = 0
		local home = mob.Home or arena
		mob.X, mob.Z = home.X, home.Z
		mob.Health = mob.MaxHealth
		mob.Helpers = {}
		mob.Furious = nil
		report(level, { Kind = "Slept", Mob = mob.Id })
	elseif
		DeepConfig.Mobs[mob.Kind].Fury
		and not mob.Furious
		and mob.State ~= "Rise"
		and mob.Health < mob.MaxHealth * BOSS.Angry
	then
		stopAttack(level, mob)
		mob.Furious = true
		mob.Turn = 1
		mob.State = "Rise"
		mob.Until = level.Clock + BOSS.FurySeconds
		report(level, {
			Kind = "Fury",
			Mob = mob.Id,
			Name = mob.Kind,
			X = mob.X,
			Z = mob.Z,
			Seconds = BOSS.FurySeconds,
		})
	end
end

-- Away from whom it robbed. True when it got away.
local function flee(level: Level, mob: Mob, config: DeepConfig.MobKind, dt: number): boolean
	local taken = mob.Prey
	if taken == nil or level.Clock >= taken.Until then
		return true
	end
	mob.Lonely = 0
	local victim = level.Miners[taken.Id]
	local cell = DeepMap.CellAt(level.Map.Size, mob.X, mob.Z)
	if victim == nil or cell == nil then
		return true
	end
	local field = fieldOf(level, victim)
	local size = level.Map.Size
	local toX, toZ, most = mob.X, mob.Z, -1
	for _, next in { cell, cell - size, cell + size, cell - 1, cell + 1 } do
		local steps = field[next]
		local x, z = DeepMap.Middle(size, next)
		if steps and steps > most and not DeepSim.IsLit(level, x, z) then
			most = steps
			toX, toZ = x, z
		end
	end
	local far = gap(toX, toZ, mob.X, mob.Z)
	if far > 0.5 then
		walk(level, mob, (toX - mob.X) / far, (toZ - mob.Z) / far, config.Speed, dt)
	end
	return false
end

local function mend(level: Level, mob: Mob, mends: { Radius: number, Share: number }, dt: number)
	for _, other in level.Mobs do
		if other ~= mob and other.Health < other.MaxHealth and gap(other.X, other.Z, mob.X, mob.Z) <= mends.Radius then
			other.Health = math.min(other.MaxHealth, other.Health + other.MaxHealth * mends.Share * dt)
		end
	end
end

local function stepMob(level: Level, mob: Mob, dt: number)
	local config = DeepConfig.Mobs[mob.Kind]
	if config.Mends and (mob.State == "Hunt" or mob.State == "Rest" or mob.State == "Warn") then
		mend(level, mob, config.Mends, dt)
	end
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
	elseif mob.State == "Hunt" and mob.Prey then
		mob.State = "Flee"
	elseif mob.State == "Hunt" or mob.State == "Under" then
		hunt(level, mob, config, dt)
	elseif mob.State == "Flee" then
		local index = table.find(level.Mobs, mob)
		if flee(level, mob, config, dt) and index then
			table.remove(level.Mobs, index)
			report(level, { Kind = "Gone", Mob = mob.Id })
		end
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

function pickKind(level: Level, danger: number): string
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
		math.floor(
			(rule.Mobs[1] + rule.Mobs[2] * danger + PartyConfig.MorePerMate * #miner.Mates)
					* (DeepConfig.Levels[level.Number].Crowd or 1)
				+ 0.5
		) - mobsNear(level, miner),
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
		if DeepMap.IsOpen(level.Map, x, z) and not DeepSim.IsLit(level, x, z) then
			local mob = newMob(level, kind, x, z, "Rise", RULES.RiseSeconds)
			mob.Target = miner.Id
			report(level, { Kind = "Rise", Mob = mob.Id, Name = kind, X = x, Z = z, Seconds = RULES.RiseSeconds })
		end
	end
end

local function stepMiner(level: Level, miner: Miner, dt: number)
	-- Where it is going, for those who walk behind
	local moved = gap(miner.X, miner.Z, miner.SeenX, miner.SeenZ)
	if moved > 4 then
		miner.WayX, miner.WayZ = (miner.X - miner.SeenX) / moved, (miner.Z - miner.SeenZ) / moved
		miner.SeenX, miner.SeenZ = miner.X, miner.Z
	end
	local stats = miner.Stats
	local lit = DeepSim.LiftAt(level.Map, miner.X, miner.Z) ~= nil
	if lit ~= miner.Safe then
		miner.Safe = lit
		report(level, { Kind = if lit then "Lit" else "Dark", For = miner.Id, Id = miner.Id })
	end
	miner.Lamp = not lit and DeepSim.IsLit(level, miner.X, miner.Z)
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
	if miner.Bless > 0 and level.Clock >= miner.BlessUntil then
		miner.Bless = 0
		report(level, { Kind = "BlessOver", For = miner.Id, Id = miner.Id })
	end
	local before = math.floor(DeepSim.Danger(miner))
	miner.Out += dt * (DeepConfig.Levels[level.Number].Haste or 1)
	local danger = DeepSim.Danger(miner)
	if math.floor(danger) > before then
		report(level, { Kind = "Danger", For = miner.Id, Id = miner.Id, Amount = math.floor(danger) })
	end

	-- Where they have to be beaten, nobody waits long for the next ones
	local eager = DeepConfig.Levels[level.Number].Eager
	miner.NextMob -= if eager and mobsNear(level, miner) == 0 then dt * eager else dt
	if miner.NextMob <= 0 then
		local pause = RULES.Danger.Pause
		miner.NextMob = pause[1] + (pause[2] - pause[1]) * danger / RULES.Danger.Most
		sendMobs(level, miner, danger)
	end
	if miner.Lamp then
		return
	end
	miner.NextFall -= dt * (1 + RULES.Hazard.Faster * danger)
	if miner.NextFall <= 0 then
		local seeking: { DeepConfig.Hazard } = {}
		for _, hazard in DeepConfig.Levels[level.Number].Hazards do
			if hazard.Where == "Golem" then
				table.insert(seeking, hazard)
			end
		end
		local hazard = seeking[level.Dice.Whole(1, #seeking)]
		if hazard == nil then
			miner.NextFall = math.huge
			return
		end
		miner.NextFall = level.Dice.Range(hazard.Every[1], hazard.Every[2])
		report(level, { Kind = "Hazard", For = miner.Id, Id = miner.Id, Name = hazard.Notice })
		hazardAt(level, hazard.Attack, miner.X, miner.Z)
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
		stepCrew(level, miner, dt)
	end
	stepSites(level)
	stepVents(level, dt)
	-- What is beaten takes its marks away and may leave new ones
	for _, mark in table.clone(level.Marks) do
		if land(level, mark) then
			removeMark(level, mark.Id)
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
			if mob.Guards then
				leaveFight(level, mob.Guards)
			end
		end
	end
	stepFights(level)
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
