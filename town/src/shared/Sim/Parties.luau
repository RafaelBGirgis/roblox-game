--!strict
-- A hero and people of the town on their way into the mine (DEEP.md, "Parties"): who can go, how ready they are, and what
-- happens to them. Pure functions on KingdomState. A party is one of KingdomState.Expeditions, with Level, Hero and Crew;
-- `Led` while its player is with it: then it has no clock, and Parties.Return ends it. Nobody dies: the hurt rest at home.
local Shared = script.Parent.Parent
local DeepConfig = require(Shared.Config.DeepConfig)
local Endless = require(script.Parent.Endless)
local ExpeditionConfig = require(Shared.Config.ExpeditionConfig)
local Gear = require(script.Parent.Gear)
local GolemConfig = require(Shared.Config.GolemConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local PartyConfig = require(Shared.Config.PartyConfig)

type Expedition = KingdomTypes.Expedition
type Goods = KingdomTypes.Goods
type KingdomState = KingdomTypes.KingdomState
export type Crew = KingdomTypes.Crew

local ALONE = PartyConfig.Alone
local NEAR = 1e-6

local Parties = {
	Place = "Mine", -- what Expedition.Place says of a party in the mine
}

function Parties.Count(crew: Crew): number
	local count = 0
	for _, amount in crew do
		count += amount
	end
	return count
end

-- Whole numbers of kinds there are, or nil: for what a client sent.
function Parties.Clean(value: any): Crew?
	if type(value) ~= "table" then
		return nil
	end
	local crew: Crew = {}
	local fields = 0
	for kind, amount in value do
		fields += 1
		if
			fields > #PartyConfig.Order
			or type(kind) ~= "string"
			or PartyConfig.Kinds[kind] == nil
			or type(amount) ~= "number"
			or not (amount >= 0 and amount <= PartyConfig.Most)
			or amount % 1 ~= 0
		then
			return nil
		end
		if amount > 0 then
			crew[kind] = amount
		end
	end
	return crew
end

-- Heroes ----------------------------------------------------------------------------------------------------------

-- The level of a hero with this much experience, and the share of the way to the next one.
function Parties.LevelOf(experience: number): (number, number)
	local rule = PartyConfig.Level
	local level, left = 1, math.max(0, experience)
	while level < rule.Most do
		local need = rule.Step * level ^ rule.Power
		if left < need then
			return level, left / need
		end
		left -= need
		level += 1
	end
	return level, 1
end

function Parties.HeroLevel(state: KingdomState, hero: string): (number, number)
	local all = state.Heroes
	return Parties.LevelOf(if all then all[hero] or 0 else 0)
end

function Parties.Teach(state: KingdomState, hero: string, experience: number)
	if PartyConfig.Heroes[hero] and experience > 0 and experience < math.huge then
		local all = state.Heroes or {}
		all[hero] = (all[hero] or 0) + experience
		state.Heroes = all
	end
end

-- Why this hero can't lead now, or nil. A hero comes to the town with the first golem of their stone.
function Parties.HeroRefusal(state: KingdomState, hero: string): string?
	local config, who = GolemConfig.Kinds[hero], InsideConfig.Heroes[hero]
	if config == nil or who == nil or PartyConfig.Heroes[hero] == nil then
		return "Nobody knows that hero."
	elseif state.MostPeople < config.UnlockPopulation then
		return `{who.Name} comes with {config.UnlockPopulation} people.`
	end
	for _, party in state.Expeditions do
		if party.Hero == hero and party.Left > 0 then
			return `{who.Name} is in the mine already.`
		end
	end
	return nil
end

-- People ------------------------------------------------------------------------------------------------------------

-- Of one kind: away with a party, and resting.
local function gone(state: KingdomState, kind: string): number
	local count = 0
	for _, party in state.Expeditions do
		if party.Left > 0 then
			if party.Crew then
				count += party.Crew[kind] or 0
			elseif kind == "Settlers" then
				count += party.People
			end
		end
	end
	return count + Parties.Resting(state, kind)
end

function Parties.Resting(state: KingdomState, kind: string): number
	local count = 0
	for _, rest in state.Hurt or {} do
		if rest.Kind == kind then
			count += rest.Count
		end
	end
	return count
end

-- How many of this kind could go now.
function Parties.Free(state: KingdomState, kind: string): number
	local config = PartyConfig.Kinds[kind]
	if config == nil then
		return 0
	elseif config.Army then
		return math.max(0, (state.Army[kind] or 0) - gone(state, kind))
	end
	local people = 0
	for _, count in state.People :: { [any]: number } do
		people += math.floor(count + NEAR)
	end
	return math.max(0, math.floor(people * PartyConfig.PeopleShare) - gone(state, kind))
end

-- The soldiers who are in the town now: neither with a party in the mine nor resting. They fight on Battle Isle.
function Parties.ArmyAtHome(state: KingdomState): { [string]: number }
	local army: { [string]: number } = {}
	for kind in state.Army do
		local count = Parties.Free(state, kind)
		army[kind] = if count > 0 then count else nil
	end
	return army
end

-- How strong a party is, in the measure of PartyConfig.Depths. A town in a good mood packs better food.
function Parties.Strength(state: KingdomState, hero: string, crew: Crew): number
	local rule = PartyConfig.Strength
	local might = (state.Power.Skin or 0) + (state.Power.Fists or 0)
	local strength = rule.Hero
		+ rule.Level * (Parties.HeroLevel(state, hero) - 1)
		+ rule.Might * might
		+ Gear.Strength(state, hero)
	for kind, count in crew do
		strength += PartyConfig.Kinds[kind].Strength * count
	end
	return strength * (1 + rule.Fed * (state.Mood - 0.5))
end

-- 1 is ready for the level; less is a risk.
function Parties.Ready(state: KingdomState, level: number, hero: string, crew: Crew): number
	return Parties.Strength(state, hero, crew) / Endless.Need(level)
end

function Parties.ReadyWord(ready: number): string
	return if ready >= 1.4
		then "Strong."
		elseif ready >= 0.95 then "Ready."
		elseif ready > 0.55 then "Risky."
		else "Too weak."
end

-- Whether they can set out: as a party of their own, or with their player.
function Parties.CanGo(state: KingdomState, level: number, hero: string, crew: Crew): (boolean, string?)
	if DeepConfig.Levels[level] == nil then
		return false, "Nobody knows that level."
	elseif Endless.IsFloor(level) then
		if not Endless.MayStart(state.Totals.Depth or 0, level) then
			return false, "Nobody can start on that floor yet."
		end
	elseif level > math.max(1, state.Totals.Deepest) then
		return false, `Lead a party to the shaft on level {level - 1} first.`
	end
	local reason = Parties.HeroRefusal(state, hero)
	if reason then
		return false, reason
	end
	local count = Parties.Count(crew)
	if count < PartyConfig.Least then
		return false, `Take at least {PartyConfig.Least} people along.`
	elseif count > PartyConfig.Most then
		return false, `At most {PartyConfig.Most} can go with one hero.`
	end
	for kind, wanted in crew do
		local free = Parties.Free(state, kind)
		if wanted > free then
			local name = string.lower(PartyConfig.Kinds[kind].Name)
			return false,
				if free > 0 then `Only {free} of your {name} can go now.` else `None of your {name} can go now.`
		end
	end
	if #state.Expeditions >= ExpeditionConfig.MostParties then
		for _, party in state.Expeditions do
			if party.Left <= 0 then
				return false, "Unpack a party that is back first."
			end
		end
		return false, "All your parties are out."
	end
	return true, nil
end

-- Setting out ---------------------------------------------------------------------------------------------------------

-- A number from 0 to 1 that is always the same for the same three.
local function dice(townId: number, id: number, order: number): number
	local seed = (math.abs(townId) * 31 + id * 7919 + order * 104729) % 2147483646 + 1
	for _ = 1, 3 do
		seed = seed * 48271 % 2147483647
	end
	return seed / 2147483647
end

-- What a party sent alone brings on average, not rounded.
function Parties.Expected(state: KingdomState, level: number, hero: string, crew: Crew, seconds: number): Goods
	local depth = PartyConfig.Depths[level]
	local carriers = 0
	for kind, count in crew do
		carriers += PartyConfig.Kinds[kind].Carries * count
	end
	local gift = Gear.GiftOf(state, hero)
	local worth = ExpeditionConfig.DeepWorthPerHour
		* ALONE.Share
		* depth.Worth
		* math.min(1, carriers / ALONE.Full)
		* math.min(1, Parties.Ready(state, level, hero, crew)) ^ ALONE.Power
		* (1 + (gift.Loot or 0) + (gift.Dig or 0) / 2)
		* (seconds / 3600)
	local goods: Goods = {}
	for good, share in depth.Mix do
		goods[good] = worth * share / ExpeditionConfig.Worth[good]
	end
	return goods
end

-- The chance for each of them to come home hurt.
function Parties.Risk(state: KingdomState, level: number, hero: string, crew: Crew): number
	local ready = math.min(1, Parties.Ready(state, level, hero, crew))
	local chance = ALONE.Hurt[1] + ALONE.Hurt[2] * (1 - ready)
	return math.min(ALONE.HurtMost, chance) * (1 - (Gear.GiftOf(state, hero).Guard or 0))
end

local function add(state: KingdomState, level: number, hero: string, crew: Crew, seconds: number): Expedition
	local party: Expedition = {
		Id = state.NextId,
		Place = Parties.Place,
		People = crew.Settlers or 0,
		Seconds = seconds,
		Left = seconds,
		Brings = {},
		Level = level,
		Hero = hero,
		Crew = table.clone(crew),
	}
	state.NextId += 1
	table.insert(state.Expeditions, party)
	return party
end

-- They go alone, for one of ExpeditionConfig.Seconds. All of it is decided now.
function Parties.Send(state: KingdomState, level: number, hero: string, crew: Crew, seconds: number): (boolean, string?)
	if table.find(ExpeditionConfig.Seconds, seconds) == nil then
		return false, "Pick how long they stay out."
	elseif Endless.IsFloor(level) then
		return false, "Nobody goes this deep without you."
	end
	local can, reason = Parties.CanGo(state, level, hero, crew)
	if not can then
		return false, reason
	end
	local expected = Parties.Expected(state, level, hero, crew, seconds)
	local risk = Parties.Risk(state, level, hero, crew)
	local ready = math.min(1, Parties.Ready(state, level, hero, crew))
	local party = add(state, level, hero, crew, seconds)
	for good, amount in expected do
		local whole = math.floor(amount + NEAR)
		if dice(state.TownId, party.Id, GoodsConfig[good].Order) < amount - whole then
			whole += 1
		end
		party.Brings[good] = if whole > 0 then whole else nil
	end
	local hurt: Crew = {}
	local order = 100
	for _, kind in PartyConfig.Order do
		for _ = 1, crew[kind] or 0 do
			order += 1
			if dice(state.TownId, party.Id, order) < risk then
				hurt[kind] = (hurt[kind] or 0) + 1
			end
		end
	end
	party.Hurt = if next(hurt) then hurt else nil
	party.Learned = ALONE.ExperiencePerHour * level * ready * seconds / 3600
	return true, nil
end

-- Their player goes with them. Returns the party's Id.
function Parties.Lead(state: KingdomState, level: number, hero: string, crew: Crew): (number?, string?)
	local can, reason = Parties.CanGo(state, level, hero, crew)
	if not can then
		return nil, reason
	end
	local party = add(state, level, hero, crew, 1)
	party.Led = true
	return party.Id, nil
end

-- Coming home -----------------------------------------------------------------------------------------------------------

local function rest(state: KingdomState, hurt: Crew)
	local rule = PartyConfig.Hurt
	local seconds = rule.RestSeconds * (if state.Mood >= rule.HappyMood then rule.HappyShare else 1)
	local list = state.Hurt or {}
	for _, kind in PartyConfig.Order do
		local count = hurt[kind] or 0
		if count > 0 then
			table.insert(list, { Kind = kind, Count = count, Left = seconds })
		end
	end
	state.Hurt = if #list > 0 then list else nil
end

-- For Expeditions, when a party sent alone is home: the hurt lie down, the hero has learned something.
function Parties.Back(state: KingdomState, party: Expedition)
	if party.Hurt then
		rest(state, party.Hurt)
	end
	if party.Hero and party.Learned then
		Parties.Teach(state, party.Hero, party.Learned)
		party.Learned = nil
	end
end

-- A party that was led is home. `hurt`: those who were knocked out.
function Parties.Return(state: KingdomState, id: number, hurt: Crew)
	for index, party in state.Expeditions do
		if party.Id == id and party.Led then
			table.remove(state.Expeditions, index)
			local most = party.Crew or {}
			local down: Crew = {}
			for kind, count in hurt do
				down[kind] = math.clamp(count, 0, most[kind] or 0)
			end
			rest(state, down)
			state.Totals.Expeditions = (state.Totals.Expeditions or 0) + 1
			return
		end
	end
end

-- Those who rest get well.
function Parties.Step(state: KingdomState, dt: number)
	local list = state.Hurt
	if list == nil then
		return
	end
	for index = #list, 1, -1 do
		list[index].Left -= dt
		if list[index].Left <= 0 then
			table.remove(list, index)
		end
	end
	if #list == 0 then
		state.Hurt = nil
	end
end

return table.freeze(Parties)
