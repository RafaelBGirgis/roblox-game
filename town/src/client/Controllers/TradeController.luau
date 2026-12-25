--!strict
-- Trade on this player's side: opens the sheet, keeps its clocks running between two states of the town, and sends the
-- player's wishes. The rules are in Sim/Trade; the server has the last word.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GoodsConfig = require(Shared.Config.GoodsConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Remotes = require(Shared.Remotes)
local RealmConfig = require(Shared.Config.RealmConfig)
local Trade = require(Shared.Sim.Trade)
local TradeConfig = require(Shared.Config.TradeConfig)
local Unlocks = require(Shared.Unlocks)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Feel = require(Ui.Feel)
local Screen = require(Ui.Screen)
local TradeView = require(Ui.TradeView)

type KingdomState = KingdomTypes.KingdomState

local ANSWER_SECONDS = 3 -- how long a key waits for the server
local MESSAGE_SECONDS = 5
local COINS = Trade.Coins

local TradeController = { Priority = 61 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local page: TradeView.Page? = nil
local realms: { TradeView.Realm } = {}

-- What the server last said, and when we heard it: it counts on without telling
local heardTrade: any = nil
local tradeAt = 0
local heardClock = -1
local clockAt = 0
local sending: { Caravans: number, Until: number }? = nil
local message: { Text: string, Tone: TradeView.Tone, Until: number }? = nil

local chosen = { Realm = "Harrowmead", Good = "", Back = COINS, Again = false }

local function isFighting(): boolean
	local store = controllers.TownStore
	return store ~= nil and store.IsFighting()
end

-- The town as it should be by now; nil until there is one that knows trade
local function mine(): KingdomState?
	local store = controllers.TownStore
	local state: any = store and store.Mine()
	if not (state and state.Trade and state.Goods and state.Limits) then
		return nil
	end
	local now = os.clock()
	if state.Trade ~= heardTrade then
		heardTrade, tradeAt = state.Trade, now
	end
	if state.Clock ~= heardClock then
		heardClock, clockAt = state.Clock, now
	end
	local passed = now - tradeAt
	local known = {}
	for id, realm in state.Trade.Realms do
		known[id] = {
			Met = realm.Met,
			Trips = realm.Trips,
			Fill = math.max(0, realm.Fill - passed / TradeConfig.Full.Seconds),
		}
	end
	local copy: any = table.clone(state)
	copy.Clock = state.Clock + (now - clockAt)
	copy.Trade = { Caravans = state.Trade.Caravans, Realms = known }
	return copy
end

local function timeName(seconds: number): string
	local minutes = seconds / 60
	return if seconds < 60 then `{math.ceil(seconds)} s` else `{math.ceil(minutes)} min`
end

local function countOf(amount: number, good: string): string
	return if good == COINS then `{amount} coins` else `{amount} {GoodsConfig[good].Name}`
end

-- What a caravan brings home for its pay
local function bringsOf(pay: number, back: string): string
	local goods, coins = Trade.Swap(pay, back)
	if goods == 0 then
		return `{pay} coins`
	end
	return if coins > 0 then `{countOf(goods, back)} and {coins} coins` else countOf(goods, back)
end

local function golemAt(): Vector3
	local store: any = controllers.TownStore
	local golem: Model? = store.Golem()
	return if golem then golem:GetPivot().Position else Vector3.zero
end

local function listCaravans(state: KingdomState): { TradeView.Caravan }
	local list: { TradeView.Caravan } = {}
	for index, caravan in state.Trade.Caravans do
		local realm = RealmConfig.Realms[caravan.Realm]
		if index > #TradeConfig.Caravans or realm == nil then
			break
		end
		local left = if caravan.Left > 0 then math.max(0, caravan.Left - (os.clock() - tradeAt)) else 0
		local whole = caravan.Way * 2 + TradeConfig.MarketSeconds
		local status: string
		if caravan.Waits then
			status = `Waiting for more {string.lower(GoodsConfig[caravan.Good].Name)}`
		elseif left <= 0 then
			status = "Almost home"
		elseif left > caravan.Way + TradeConfig.MarketSeconds then
			status = `On the way there, back in {timeName(left)}`
		elseif left > caravan.Way then
			status = `At the market, back in {timeName(left)}`
		else
			status = `On the way home, {timeName(left)}`
		end
		table.insert(list, {
			Id = caravan.Id,
			Color = TradeConfig.Markets[caravan.Realm].Color,
			Name = realm.Name,
			Status = status,
			Share = if caravan.Waits then 0 else 1 - left / math.max(1, whole),
			Load = `{countOf(caravan.Amount, caravan.Good)} for {bringsOf(caravan.Pay, caravan.Back)}`,
			Again = caravan.Again,
		})
	end
	return list
end

-- Why no other caravan can set out; nil when one can
local function whyNot(state: KingdomState): string?
	local can, reason = Trade.CanTrade(state)
	if not can then
		return reason
	elseif sending then
		return "They load the wagons..."
	elseif #state.Trade.Caravans < Trade.MostCaravans(state) then
		return nil
	end
	for _, step in TradeConfig.Caravans do
		if step.Count > #state.Trade.Caravans then
			return `One more caravan once {step.People} people live here.`
		end
	end
	return "All your caravans are on the road."
end

local function choose(state: KingdomState)
	local market = TradeConfig.Markets[chosen.Realm]
	if table.find(market.Wants, chosen.Good) == nil then
		-- What there is most of, for what it would fetch
		local best, most = market.Wants[1], -1
		local at = golemAt()
		for _, good in market.Wants do
			local pay = Trade.Offer(state, chosen.Realm, good, at.X, at.Z).Pay
			if pay > most then
				best, most = good, pay
			end
		end
		chosen.Good = best
	end
	if chosen.Back ~= COINS and table.find(market.Offers, chosen.Back) == nil then
		chosen.Back = COINS
	end
end

local function refreshPlan(state: KingdomState)
	choose(state)
	local market = TradeConfig.Markets[chosen.Realm]
	for _, realm in realms do
		view.SetLocked(realm.Id, Trade.Shut(state, realm.Id) ~= nil)
	end
	local shut = Trade.Shut(state, chosen.Realm)
	local eager = Trade.Eager(state, chosen.Realm)
	local loads: { TradeView.Choice } = {}
	for _, good in market.Wants do
		table.insert(loads, {
			Id = good,
			Name = GoodsConfig[good].Name,
			Chosen = good == chosen.Good,
			Extra = good == eager,
		})
	end
	local brings: { TradeView.Choice } = { { Id = COINS, Name = "Coins", Chosen = chosen.Back == COINS } }
	for _, good in market.Offers do
		table.insert(brings, { Id = good, Name = GoodsConfig[good].Name, Chosen = good == chosen.Back })
	end
	local at = golemAt()
	local offer = Trade.Offer(state, chosen.Realm, chosen.Good, at.X, at.Z)
	local result: string
	local can = false
	if shut then
		result = shut
	elseif offer.Amount < math.max(1, offer.Full * TradeConfig.LeastLoad) then
		result = `Too little {string.lower(GoodsConfig[chosen.Good].Name)} to load. A full load is {offer.Full}.`
	else
		can = true
		local load = countOf(offer.Amount, chosen.Good)
		result = `{load} for about {bringsOf(offer.Pay, chosen.Back)}. Back in {timeName(offer.Seconds)}.`
	end
	if message then
		view.SetSub(message.Text, message.Tone)
	elseif shut then
		view.SetSub(market.Text, "Info", "Their gate is still shut.")
	else
		local friend = TradeConfig.Friends[Trade.Friendship(state, chosen.Realm)].Name
		local extra = `xtra for {string.lower(GoodsConfig[eager].Name)} now.`
		view.SetSub(`{friend}. They pay e{extra}`, "Info", "E" .. extra)
	end
	view.SetPlan({
		Realm = chosen.Realm,
		Loads = loads,
		Brings = brings,
		Result = result,
		Again = chosen.Again,
		CanSend = can,
	})
end

local function hasTrips(state: KingdomState): boolean
	local hud: any = controllers.HudController
	local ask: any = if hud then hud.HasTrips else nil
	return ask ~= nil and (ask :: (KingdomState) -> boolean)(state)
end

local function refresh()
	if view == nil or page == nil then
		return
	end
	local state = mine()
	if state == nil then
		TradeController.Close()
		return
	end
	local now = os.clock()
	if message and now > message.Until then
		message = nil
	end
	local wait = sending
	if wait and (#state.Trade.Caravans > wait.Caravans or now > wait.Until) then
		sending = nil
	end
	view.SetOther(hasTrips(state))
	if page == "Plan" then
		refreshPlan(state)
		return
	end
	view.SetCaravans(listCaravans(state), whyNot(state))
	if message then
		view.SetSub(message.Text, message.Tone)
	else
		view.SetSub("They walk on while you're away.", "Info")
	end
end

local function show(name: TradeView.Page?)
	page = name
	view.Open(name)
	refresh()
	GuiService.SelectedObject = if name ~= nil and Screen.Input() == "Gamepad" then view.First() else nil
end

function TradeController.IsOpen(): boolean
	return page ~= nil
end

function TradeController.Close()
	if page ~= nil then
		message = nil
		show(nil)
	end
end

-- For a tapped Market and for a key of the HUD. Does nothing in a fight.
function TradeController.Open()
	local state = mine()
	if page == nil and view ~= nil and state and TradeController.IsReady(state) and not isFighting() then
		local hud = controllers.HudController
		if hud and not hud.CloseSheets() then
			return
		end
		show("Caravans")
	end
end

-- Whether this town trades already: then the HUD has a key for it
function TradeController.IsReady(state: KingdomState): boolean
	return state.Trade ~= nil and Unlocks.IsOpen(state, "Trade")
end

local function stay(id: number)
	local state = mine()
	if state then
		for _, caravan in state.Trade.Caravans do
			if caravan.Id == id then
				Remotes.FireServer("CaravanAgain", id, not caravan.Again)
			end
		end
	end
end

local function send()
	local state = mine()
	if state then
		sending = { Caravans = #state.Trade.Caravans, Until = os.clock() + ANSWER_SECONDS }
		Remotes.FireServer("SendCaravan", chosen.Realm, chosen.Good, chosen.Back, chosen.Again)
		Feel.Buzz("Place")
		show("Caravans")
	end
end

function TradeController:Init(loaded: { [string]: any })
	controllers = loaded
	for id, realm in RealmConfig.Realms do
		table.insert(realms, { Id = id, Name = realm.Name, Color = TradeConfig.Markets[id].Color })
	end
	table.sort(realms, function(a: TradeView.Realm, b: TradeView.Realm): boolean
		return RealmConfig.Realms[a.Id].Order < RealmConfig.Realms[b.Id].Order
	end)
	local mount = Screen.Mount("TownTrade", 9, function(width: number, height: number)
		view.Apply(width, height)
	end)
	view = TradeView.new(mount.Root, #TradeConfig.Caravans, realms, {
		Close = TradeController.Close,
		Back = function()
			show("Caravans")
		end,
		Other = function()
			TradeController.Close()
			controllers.HudController.OpenPlace("Expeditions")
		end,
		New = function()
			show("Plan")
		end,
		Stay = stay,
		Realm = function(id: string)
			chosen.Realm = id
			chosen.Good = ""
			refresh()
		end,
		Load = function(good: string)
			chosen.Good = good
			refresh()
		end,
		Bring = function(good: string)
			chosen.Back = good
			refresh()
		end,
		Again = function()
			chosen.Again = not chosen.Again
			refresh()
		end,
		Send = send,
	})
end

function TradeController:Start()
	controllers.TownStore.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			mine() -- notes when it heard
			refresh()
		end
	end)
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		-- The HUD's own message lies under the sheet
		if page ~= nil then
			local kind: TradeView.Tone = if tone == "Good" or tone == "Bad" then tone else "Info"
			message = { Text = text, Tone = kind, Until = os.clock() + MESSAGE_SECONDS }
			sending = nil
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if page ~= nil and input.KeyCode == Enum.KeyCode.ButtonB then
			if page == "Plan" then
				show("Caravans")
			else
				TradeController.Close()
			end
		end
	end)
	while true do
		task.wait(0.5)
		if page ~= nil then
			if isFighting() then
				TradeController.Close()
			else
				refresh()
			end
		end
	end
end

return TradeController
