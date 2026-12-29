--!strict
-- Caravans to the little kingdoms (TRADE.md). Pure functions on KingdomState, for KingdomSim to call. The goods leave the stores
-- when the wagons set out, and what they will fetch is agreed at that moment; coins or goods come in by themselves on the way back.
local Shared = script.Parent.Parent
local CityConfig = require(Shared.Config.CityConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local RealmConfig = require(Shared.Config.RealmConfig)
local SaveConfig = require(Shared.Config.SaveConfig)
local TownConfig = require(Shared.Config.TownConfig)
local TradeConfig = require(Shared.Config.TradeConfig)
local TradeRoute = require(Shared.World.TradeRoute)
local Unlocks = require(Shared.Unlocks)

type Caravan = KingdomTypes.Caravan
type KingdomEvent = KingdomTypes.KingdomEvent
type KingdomState = KingdomTypes.KingdomState

export type Offer = {
	Amount: number, -- that goes on the wagons
	Full: number, -- what would fit on them
	Pay: number, -- coins for it
	Seconds: number, -- there and back
	Way: number, -- one way
}

local NEAR = 1e-6
local COINS = "Coins"

local Trade = { Coins = COINS }

function Trade.new(): KingdomTypes.Trade
	return { Caravans = {}, Realms = {} }
end

local function countOf(list: { { People: number, Count: number } }, people: number): number
	local count = 0
	for _, step in list do
		if people >= step.People then
			count = step.Count
		end
	end
	return count
end

function Trade.Wagons(state: KingdomState): number
	return countOf(TradeConfig.Wagons, state.MostPeople)
end

function Trade.MostCaravans(state: KingdomState): number
	return countOf(TradeConfig.Caravans, state.MostPeople)
end

-- What this town has had to do with a kingdom
local function dealings(state: KingdomState, realm: string): KingdomTypes.Dealings
	local known = state.Trade.Realms[realm]
	if known == nil then
		known = { Met = false, Trips = 0, Fill = 0 }
		state.Trade.Realms[realm] = known
	end
	return known
end

function Trade.IsMet(state: KingdomState, realm: string): boolean
	local known = state.Trade.Realms[realm]
	return TradeConfig.Markets[realm].Known == true or (known ~= nil and known.Met)
end

-- 1 for strangers, up to #TradeConfig.Friends
function Trade.Friendship(state: KingdomState, realm: string): number
	local known = state.Trade.Realms[realm]
	local level = 1
	for index, step in TradeConfig.Friends do
		if known and known.Trips >= step.Trips then
			level = index
		end
	end
	return level
end

-- Which of their goods they pay extra for right now, and for how many more seconds
function Trade.Eager(state: KingdomState, realm: string): (string, number)
	local wants = TradeConfig.Markets[realm].Wants
	local time = state.Clock / TradeConfig.Eager.Seconds + RealmConfig.Realms[realm].Order * 0.37
	local index = math.floor(time)
	return wants[index % #wants + 1], (1 - time % 1) * TradeConfig.Eager.Seconds
end

-- Coins for one of this good, brought `length` studs along the road
function Trade.Price(state: KingdomState, realm: string, good: string, length: number): number
	local far = TradeConfig.Far
	local price = TradeConfig.Worth[good] * (far.Least + (far.Most - far.Least) * math.clamp(length / far.At, 0, 1))
	price *= 1 + TradeConfig.Friends[Trade.Friendship(state, realm)].Share
	if Trade.Eager(state, realm) == good then
		price *= 1 + TradeConfig.Eager.Share
	end
	local known = state.Trade.Realms[realm]
	return price * (1 - TradeConfig.Full.Drop * math.clamp(if known then known.Fill else 0, 0, 1))
end

-- What a caravan would take along and fetch if it set out now from x, z
function Trade.Offer(state: KingdomState, realm: string, good: string, x: number, z: number): Offer
	local wagons = Trade.Wagons(state)
	local room = (state.Limits[good] or 0) * TradeConfig.LoadShare
	local full = math.max(1, math.floor(math.min(wagons * TradeConfig.Load / TradeConfig.Worth[good], room) + NEAR))
	local amount = math.min(full, math.floor((state.Goods[good] or 0) + NEAR))
	local length = TradeRoute.Find(realm, x, z).Length
	local way = TradeRoute.Seconds(length)
	return {
		Amount = amount,
		Full = full,
		Pay = math.max(if amount > 0 then 1 else 0, math.floor(amount * Trade.Price(state, realm, good, length) + 0.5)),
		Seconds = way * 2 + TradeConfig.MarketSeconds,
		Way = way,
	}
end

-- What comes home for so many coins: whole goods, and the coins that are left over
function Trade.Swap(pay: number, back: string): (number, number)
	if back == COINS then
		return 0, pay
	end
	local worth = TradeConfig.Worth[back]
	local amount = math.floor(pay / worth + NEAR)
	return amount, math.floor(pay - amount * worth + NEAR)
end

-- Whether a caravan can set out at all, wherever to
function Trade.CanTrade(state: KingdomState): (boolean, string?)
	local shut = Unlocks.Refusal(state, "Trade")
	if shut then
		return false, shut
	end
	local name = CityConfig[TradeConfig.From].Name
	local reason: string? = `Build a {name} first. Caravans set out from there.`
	for _, building in state.Buildings do
		if building.Kind == TradeConfig.From then
			if building.Progress < 1 then
				reason = `The {name} isn't finished yet.`
			elseif building.Health < TownConfig.BrokenBelow then
				reason = `Repair the {name} first.`
			elseif building.Lacks == "Road" then
				reason = `The {name} needs a road.`
			else
				return true, nil
			end
		end
	end
	return false, reason
end

-- Why no caravan can go to this kingdom; nil when it can
function Trade.Shut(state: KingdomState, realm: string): string?
	local config = RealmConfig.Realms[realm]
	local step = Unlocks.OfRegion(config.Region)
	if step and not Unlocks.IsOpen(state, step.Id) then
		return `The road there opens when {step.People} people live on you.`
	elseif not Trade.IsMet(state, realm) then
		return `They don't know you yet. Walk to the gate of {config.Name} once.`
	end
	return nil
end

local function has(list: { string }, value: any): boolean
	return type(value) == "string" and table.find(list, value) ~= nil
end

-- Puts the goods on the wagons and sends them off
local function depart(state: KingdomState, caravan: Caravan, x: number, z: number)
	local offer = Trade.Offer(state, caravan.Realm, caravan.Good, x, z)
	state.Goods[caravan.Good] = math.max(0, state.Goods[caravan.Good] - offer.Amount)
	caravan.Amount = offer.Amount
	caravan.Pay = offer.Pay
	caravan.Wagons = Trade.Wagons(state)
	caravan.Way = offer.Way
	caravan.Left = offer.Seconds
	caravan.X, caravan.Z = math.round(x), math.round(z)
	caravan.Waits = nil
	local known = dealings(state, caravan.Realm)
	known.Fill = math.min(1, known.Fill + TradeConfig.Full.Add)
end

-- `back`: Trade.Coins, or one of their Offers. `again`: they load and set out anew by themselves. x, z: where the golem stands.
function Trade.Send(
	state: KingdomState,
	realm: string,
	good: string,
	back: string,
	again: boolean,
	x: number,
	z: number
): (boolean, string?)
	local market = if type(realm) == "string" then TradeConfig.Markets[realm] else nil
	if market == nil then
		return false, "Nobody knows that kingdom."
	elseif not has(market.Wants, good) then
		return false, "They don't buy that."
	elseif back ~= COINS and not has(market.Offers, back) then
		return false, "They don't sell that."
	end
	local can, reason = Trade.CanTrade(state)
	if not can then
		return false, reason
	end
	local shut = Trade.Shut(state, realm)
	if shut then
		return false, shut
	elseif #state.Trade.Caravans >= Trade.MostCaravans(state) then
		return false, "All your caravans are on the road."
	end
	local offer = Trade.Offer(state, realm, good, x, z)
	if offer.Amount < math.max(1, offer.Full * TradeConfig.LeastLoad) then
		return false, `Too little {string.lower(GoodsConfig[good].Name)} for a wagon. Gather some more.`
	end
	local caravan: Caravan = {
		Id = state.NextId,
		Realm = realm,
		Good = good,
		Amount = 0,
		Back = back,
		Pay = 0,
		Wagons = 1,
		X = 0,
		Z = 0,
		Way = 0,
		Left = 0,
		Again = again,
	}
	state.NextId += 1
	depart(state, caravan, x, z)
	table.insert(state.Trade.Caravans, caravan)
	return true, nil
end

-- Whether a caravan sets out again by itself when it is back. One that waits at home for goods goes for good.
function Trade.SetAgain(state: KingdomState, id: number, again: boolean): (boolean, string?)
	for index, caravan in state.Trade.Caravans do
		if caravan.Id == id then
			caravan.Again = again
			if caravan.Waits and not again then
				table.remove(state.Trade.Caravans, index)
			end
			return true, nil
		end
	end
	return false, "That caravan is home already."
end

-- The golem stands at a kingdom's gate
function Trade.Meet(state: KingdomState, realm: string): { KingdomEvent }
	if Trade.IsMet(state, realm) then
		return {}
	end
	dealings(state, realm).Met = true
	local name = RealmConfig.Realms[realm].Name
	return {
		{ Kind = "RealmMet", Id = realm, Text = `{name} opened its gate for you. Your caravans can go there now.` },
	}
end

-- Puts goods into the stores; what has no room there is sold on the way for its plain worth
local function bring(state: KingdomState, good: string, amount: number): (number, number)
	local have = state.Goods[good] or 0
	local fits = math.floor(math.clamp((state.Limits[good] or 0) - have, 0, amount) + NEAR)
	state.Goods[good] = have + fits
	return fits, (amount - fits) * TradeConfig.Worth[good]
end

local function arrive(state: KingdomState, caravan: Caravan, events: { KingdomEvent })
	local name = RealmConfig.Realms[caravan.Realm].Name
	local goods, coins = Trade.Swap(caravan.Pay, caravan.Back)
	local stored = 0
	if goods > 0 then
		local sold
		stored, sold = bring(state, caravan.Back, goods)
		coins += sold
	end
	coins = math.floor(coins + 0.5)
	state.Coins += coins
	table.insert(events, {
		Kind = "CaravanBack",
		Id = caravan.Realm,
		Amount = coins,
		Good = if stored > 0 then caravan.Back else nil,
		Level = if stored > 0 then stored else nil,
	})

	local before = Trade.Friendship(state, caravan.Realm)
	local known = dealings(state, caravan.Realm)
	known.Trips += 1
	state.Totals.Caravans = (state.Totals.Caravans or 0) + 1
	local level = Trade.Friendship(state, caravan.Realm)
	if level > before then
		local step = TradeConfig.Friends[level]
		local gift = TradeConfig.Markets[caravan.Realm].Offers[1]
		local got, sold = bring(state, gift, math.floor(step.Gift / TradeConfig.Worth[gift]))
		state.Coins += math.floor(sold)
		local text = if got > 0
			then `{name}: {step.Name}! They pay more now, and sent {got} {string.lower(GoodsConfig[gift].Name)}.`
			else `{name}: {step.Name}! They pay more now, and sent {math.floor(sold)} coins.`
		table.insert(events, { Kind = "RealmFriend", Id = caravan.Realm, Amount = level, Text = text })
	end
end

-- Whether there is enough at home for a full load, with something left
local function canGoAgain(state: KingdomState, caravan: Caravan): boolean
	local good = caravan.Good
	local limit = state.Limits[good] or 0
	local full =
		math.min(Trade.Wagons(state) * TradeConfig.Load / TradeConfig.Worth[good], limit * TradeConfig.LoadShare)
	return state.Goods[good] - math.max(1, full) >= limit * TradeConfig.Keep and Trade.CanTrade(state)
end

-- `x`, `z`: where the golem is, or was last seen above ground; nil when nobody knows
function Trade.Step(state: KingdomState, dt: number, x: number?, z: number?): { KingdomEvent }
	local events: { KingdomEvent } = {}
	if not (dt > 0) then
		return events
	end
	for _, known in state.Trade.Realms do
		if known.Fill > 0 then
			known.Fill = math.max(0, known.Fill - dt / TradeConfig.Full.Seconds)
		end
	end
	local caravans = state.Trade.Caravans
	for index = #caravans, 1, -1 do
		local caravan = caravans[index]
		if caravan.Left > 0 then
			caravan.Left = math.max(0, caravan.Left - dt)
			if caravan.Left > NEAR then
				continue
			end
			caravan.Left = 0
			arrive(state, caravan, events)
			if not caravan.Again then
				table.remove(caravans, index)
				continue
			end
			caravan.Waits = true
		end
		if caravan.Waits and canGoAgain(state, caravan) then
			depart(state, caravan, x or caravan.X, z or caravan.Z)
		end
	end
	return events
end

-- The time the player was gone. Who is on the road comes home. Caravans that go again and again earn on, for what the town
-- makes itself, as long as its homes do (TownConfig.Kingdom.AwayCoinMinutes), at the price of a kingdom that has seen many wagons.
function Trade.Away(state: KingdomState, seconds: number, makes: { [string]: boolean }): { KingdomEvent }
	local events = Trade.Step(state, math.min(seconds, SaveConfig.AwayFullSeconds))
	if seconds < SaveConfig.AwayFromSeconds then
		return events
	end
	local share = math.min(seconds / SaveConfig.AwayFullSeconds, 1)
	local busy = math.min(seconds, TownConfig.Kingdom.AwayCoinMinutes * 60 * math.sqrt(share))
	local earned = 0
	for _, caravan in state.Trade.Caravans do
		if caravan.Again and makes[caravan.Good] then
			local length = TradeRoute.Find(caravan.Realm, caravan.X, caravan.Z).Length
			local worth = Trade.Wagons(state) * TradeConfig.Load
			local far = TradeConfig.Far
			local price = (far.Least + (far.Most - far.Least) * math.clamp(length / far.At, 0, 1))
				* (1 - TradeConfig.Full.Drop)
			local round = TradeRoute.Seconds(length) * 2 + TradeConfig.MarketSeconds
			earned += worth * price * busy / round
		end
	end
	earned = math.floor(earned)
	if earned > 0 then
		state.Coins += earned
		table.insert(events, {
			Kind = "CaravansAway",
			Amount = earned,
			Text = `Your caravans kept trading while you slept: {earned} coins.`,
		})
	end
	return events
end

return table.freeze(Trade)
