--!strict
-- Expeditions on this player's side: opens the sheet, keeps its clocks running between two states of the town, and sends
-- the player's wishes. The rules are in Sim/Expeditions; the server has the last word.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ExpeditionConfig = require(Shared.Config.ExpeditionConfig)
local Expeditions = require(Shared.Sim.Expeditions)
local DeepConfig = require(Shared.Config.DeepConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Parties = require(Shared.Sim.Parties)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local ExpeditionView = require(Ui.ExpeditionView)
local Feel = require(Ui.Feel)
local Screen = require(Ui.Screen)

type KingdomState = KingdomTypes.KingdomState
type Expedition = KingdomTypes.Expedition

local ANSWER_SECONDS = 3 -- how long a key waits for the server
local MESSAGE_SECONDS = 5
local FIRST_PEOPLE = 4

local ExpeditionController = {
	Priority = 60,
	-- (waiting: number) how many parties are back and packed; for a mark on a key of the HUD
	Changed = Signal.new(),
}

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local page: ExpeditionView.Page? = nil
local spots: { ExpeditionView.Spot } = {}

-- What the server last said about each party, and when we heard it
local heard: { [number]: { Left: number, At: number } } = {}
local waiting = 0
local greeted = false
local busy: { [number]: number } = {} -- party → until when we wait for it to be unpacked
local sending: { Parties: number, Until: number }? = nil
local message: { Text: string, Tone: "Info" | "Good" | "Bad", Until: number }? = nil

local chosen = { Place = "", People = FIRST_PEOPLE, Seconds = 3600 }

-- nil until the town is one that knows expeditions
local function mine(): KingdomState?
	local store = controllers.TownStore
	local state: any = store and store.Mine()
	return if state and state.Expeditions and state.Workers then state else nil
end

local function isFighting(): boolean
	local store = controllers.TownStore
	return store ~= nil and store.IsFighting()
end

-- How long a party still walks, counted on from what the server said last.
local function leftOf(expedition: Expedition): number
	local known = heard[expedition.Id]
	if expedition.Left <= 0 or known == nil then
		return expedition.Left
	end
	return math.max(0, known.Left - (os.clock() - known.At))
end

local function listen(state: KingdomState)
	local now = os.clock()
	local seen: { [number]: boolean } = {}
	local back = 0
	for _, expedition in state.Expeditions do
		seen[expedition.Id] = true
		local known = heard[expedition.Id]
		-- A state in which only something else changed repeats the old number
		if known == nil or known.Left ~= expedition.Left then
			heard[expedition.Id] = { Left = expedition.Left, At = now }
		end
		if expedition.Left <= 0 then
			back += 1
		end
	end
	for id in heard do
		if not seen[id] then
			heard[id] = nil
			busy[id] = nil
		end
	end
	if back ~= waiting then
		waiting = back
		ExpeditionController.Changed:Fire(back)
	end
end

-- "15 min", "2 h"
local function timeName(seconds: number): string
	return if seconds < 3600 then `{math.round(seconds / 60)} min` else `{math.round(seconds / 3600)} h`
end

local function shortTime(seconds: number): string
	return if seconds < 3600 then `{math.round(seconds / 60)}m` else `{math.round(seconds / 3600)}h`
end

local function timeLeft(seconds: number): string
	local minutes = math.ceil(seconds / 60)
	if seconds <= 0 then
		return "Almost home"
	elseif seconds < 60 then
		return `{math.ceil(seconds)} s left`
	elseif minutes < 60 then
		return `{minutes} min left`
	elseif minutes % 60 == 0 then
		return `{minutes // 60} h left`
	end
	return `{minutes // 60} h {minutes % 60} min left`
end

local function goodLines(goods: KingdomTypes.Goods, about: boolean): { ExpeditionView.GoodLine }
	local ids: { string } = {}
	for good in goods do
		if GoodsConfig[good] then
			table.insert(ids, good)
		end
	end
	table.sort(ids, function(a: string, b: string)
		return GoodsConfig[a].Order < GoodsConfig[b].Order
	end)
	local lines: { ExpeditionView.GoodLine } = {}
	for _, good in ids do
		local amount = goods[good]
		local shown = if about and amount < 1 then "0-1" else tostring(math.max(1, math.round(amount)))
		table.insert(lines, {
			Id = good,
			Text = `{shown} {GoodsConfig[good].Name}`,
			Color = GoodsConfig[good].Color,
		})
	end
	return lines
end

-- Where they are, and who they are
local function describe(expedition: Expedition): (string, string)
	local place = ExpeditionConfig.Places[expedition.Place]
	local level, hero = expedition.Level, expedition.Hero
	if level and hero then
		local who, depth = InsideConfig.Heroes[hero], DeepConfig.Levels[level]
		local crew = Parties.Count(expedition.Crew or {})
		return if depth then depth.Name else "The mine", `{if who then who.Name else "A hero"} and {crew}`
	end
	return if place then place.Name else "Far away", `{expedition.People} people`
end

local function partiesOf(state: KingdomState): { ExpeditionView.Party }
	local list: { ExpeditionView.Party } = {}
	for index, expedition in state.Expeditions do
		if index > ExpeditionConfig.MostParties then
			break
		end
		local name, who = describe(expedition)
		local isBack = expedition.Left <= 0
		local left = leftOf(expedition)
		table.insert(list, {
			Id = expedition.Id,
			Place = expedition.Place,
			Name = name,
			Status = if isBack
				then "Back home!"
				elseif expedition.Led then `{who}, led by you`
				else `{who}, {timeLeft(left)}`,
			Share = 1 - left / math.max(1, expedition.Seconds),
			Back = isBack,
			Busy = os.clock() < (busy[expedition.Id] or 0),
			Goods = goodLines(expedition.Brings, false),
		})
	end
	return list
end

local function choose(state: KingdomState)
	local place = ExpeditionConfig.Places[chosen.Place]
	if place == nil then
		chosen.Place = spots[1].Id
	end
	local most = math.max(ExpeditionConfig.LeastPeople, Expeditions.MostPeople(state))
	chosen.People = math.clamp(chosen.People, ExpeditionConfig.LeastPeople, most)
end

local function refresh()
	local state = mine()
	if view == nil or page == nil then
		return
	elseif state == nil then
		ExpeditionController.Close()
		return
	end
	local now = os.clock()
	if message and now > message.Until then
		message = nil
	end
	local wait = sending
	if wait and (#state.Expeditions > wait.Parties or now > wait.Until) then
		sending = nil
	end

	local trade: any = controllers.TradeController
	view.SetOther(trade ~= nil and trade.IsReady(state))
	local can, reason = Expeditions.CanSend(state)
	if page == "Parties" then
		view.SetParties(
			partiesOf(state),
			if sending then "They pack their bags..." elseif can then nil else reason or "Not now."
		)
		local out = Expeditions.Out(state)
		if message then
			view.SetSub(message.Text, message.Tone)
		elseif waiting > 0 then
			view.SetSub("They are back! See what they found.", "Good")
		elseif out > 0 then
			view.SetSub(`{out} of {ExpeditionConfig.MostPeople} are out, also while you're away.`, "Info")
		else
			view.SetSub("Safe and slow. They go on while you're away.", "Info")
		end
		return
	end

	choose(state)
	for _, spot in spots do
		view.SetLocked(spot.Id, state.MostPeople < ExpeditionConfig.Places[spot.Id].People)
	end
	local place = ExpeditionConfig.Places[chosen.Place]
	local most = Expeditions.MostPeople(state)
	local locked = state.MostPeople < place.People
	local note: string? = nil
	if locked then
		note = `They find the way once {place.People} people live here.`
	elseif not can then
		note = reason
	end
	if message then
		view.SetSub(message.Text, message.Tone)
	else
		view.SetSub(if locked then "Nobody knows the way yet." else place.Text, "Info")
	end
	view.SetPlan({
		Place = chosen.Place,
		People = chosen.People,
		Free = `{most} can go`,
		CanLess = chosen.People > ExpeditionConfig.LeastPeople,
		CanMore = chosen.People < most,
		Seconds = chosen.Seconds,
		Note = note,
		Goods = goodLines(Expeditions.Expected(chosen.Place, chosen.People, chosen.Seconds), true),
		Send = `Send {chosen.People} for {timeName(chosen.Seconds)}`,
		CanSend = note == nil,
	})
end

local function show(name: ExpeditionView.Page?)
	page = name
	view.Open(name)
	refresh()
	GuiService.SelectedObject = if name ~= nil and Screen.Input() == "Gamepad" then view.First() else nil
end

function ExpeditionController.IsOpen(): boolean
	return page ~= nil
end

function ExpeditionController.Close()
	if page ~= nil then
		message = nil
		show(nil)
	end
end

-- For a tapped Wayfarers' Hall and for a key of the HUD. Does nothing in a fight.
function ExpeditionController.Open()
	if page == nil and view ~= nil and mine() ~= nil and not isFighting() then
		local hud = controllers.HudController
		if hud and not hud.CloseSheets() then
			return
		end
		show("Parties")
	end
end

-- Parties that are back and still packed.
function ExpeditionController.Waiting(): number
	return waiting
end

local function unpack(id: number)
	busy[id] = os.clock() + ANSWER_SECONDS
	Remotes.FireServer("Unpack", id)
	if controllers.JuiceController then
		controllers.JuiceController.Play("Collect")
	end
	refresh()
end

local function send()
	local state = mine()
	if state == nil then
		return
	end
	sending = { Parties = #state.Expeditions, Until = os.clock() + ANSWER_SECONDS }
	Remotes.FireServer("SendExpedition", chosen.Place, chosen.People, chosen.Seconds)
	Feel.Buzz("Place")
	show("Parties")
end

function ExpeditionController:Init(loaded: { [string]: any })
	controllers = loaded
	for id, place in ExpeditionConfig.Places do
		table.insert(spots, { Id = id, Name = place.Name, Locked = false })
	end
	table.sort(spots, function(a: ExpeditionView.Spot, b: ExpeditionView.Spot)
		return ExpeditionConfig.Places[a.Id].Order < ExpeditionConfig.Places[b.Id].Order
	end)
	local mount = Screen.Mount("TownExpeditions", 9, function(width: number, height: number)
		view.Apply(width, height)
	end)
	view = ExpeditionView.new(mount.Root, ExpeditionConfig.MostParties, spots, ExpeditionConfig.Seconds, shortTime, {
		Close = ExpeditionController.Close,
		Back = function()
			show("Parties")
		end,
		Other = function()
			ExpeditionController.Close()
			controllers.HudController.OpenPlace("Trade")
		end,
		New = function()
			show("Plan")
		end,
		Unpack = unpack,
		Place = function(id: string)
			chosen.Place = id
			refresh()
		end,
		People = function(change: number)
			chosen.People += change
			refresh()
		end,
		Time = function(seconds: number)
			chosen.Seconds = seconds
			refresh()
		end,
		Send = send,
	})
end

function ExpeditionController:Start()
	local store = controllers.TownStore
	local function onState()
		local state = mine()
		if state == nil then
			return
		end
		listen(state)
		if not greeted then
			-- Back from a while away: the first thing to see is what they found
			greeted = true
			if waiting > 0 then
				ExpeditionController.Open()
			end
		end
		refresh()
	end
	store.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			onState()
		end
	end)
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		-- The HUD's own message lies under the sheet
		if page ~= nil then
			local kind: "Info" | "Good" | "Bad" = if tone == "Good" or tone == "Bad" then tone else "Info"
			message = { Text = text, Tone = kind, Until = os.clock() + MESSAGE_SECONDS }
			sending = nil
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if page ~= nil and input.KeyCode == Enum.KeyCode.ButtonB then
			if page == "Plan" then
				show("Parties")
			else
				ExpeditionController.Close()
			end
		end
	end)
	onState()
	while true do
		task.wait(0.5)
		if page ~= nil then
			if isFighting() then
				ExpeditionController.Close()
			else
				refresh()
			end
		end
	end
end

return ExpeditionController
