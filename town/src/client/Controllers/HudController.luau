--!strict
-- Turns the state of this player's kingdom and its events into what the HUD shows: people, goods, the request, one warning
-- at most, big moments one at a time, the kingdom sheet, the town book and settings. Other parts of the game put their own
-- key on it with HudController:AddButton.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomRequestConfig = require(Shared.Config.KingdomRequestConfig)
local LinkConfig = require(Shared.Config.LinkConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local PeopleConfig = require(Shared.Config.PeopleConfig)
local Remotes = require(Shared.Remotes)
local RealmConfig = require(Shared.Config.RealmConfig)
local TownConfig = require(Shared.Config.TownConfig)
local UiConfig = require(Shared.Config.UiConfig)
local Unlocks = require(Shared.Unlocks)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local BookView = require(Ui.BookView)
local CityFeed = require(Ui.CityFeed)
local CityLand = require(Ui.CityLand)
local CityHud = require(Ui.CityHud)
local CityLayout = require(Ui.CityLayout)
local CitySheet = require(Ui.CitySheet)
local CityWarn = require(Ui.CityWarn)
local CityWords = require(Ui.CityWords)
local Feel = require(Ui.Feel)
local FoundWords = require(Ui.FoundWords)
local MenuView = require(Ui.MenuView)
local MomentView = require(Ui.MomentView)
local Screen = require(Ui.Screen)
local Settings = require(Ui.Settings)
local Theme = require(Ui.Theme)

type State = KingdomTypes.KingdomState
type Sheet = "Settings" | "Book" | "Kingdom"

local HudController = { Priority = 50 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local menu: any = nil
local book: any = nil
local sheet: any = nil
local battleKey: CityHud.Slot? = nil
local deepKey: CityHud.Slot? = nil
local tripsKey: CityHud.Slot? = nil
local soldiersKey: CityHud.Slot? = nil
local mount: Screen.Mount
local open: Sheet? = nil -- the sheet over everything
local canvas = { W = 0, H = 0, Input = "Touch" :: Screen.Input }
local layout: CityLayout.Hud? = nil
local castle = false -- whether there is a castle to show
local fighting = false

local doneText: string? = nil
local doneUntil = 0
local warn = CityWarn.new()
local warning: CityWords.Warning? = nil -- on screen
local joinedAt = os.clock()
local newsAt = -math.huge -- when we last told of something elsewhere
type Queued = { Key: string, Weight: number, Moment: MomentView.Moment }
local moments: { Queued } = {}
local celebrating = false

local known: BookView.Fresh? = nil -- everything the book held when we last looked
local fresh: BookView.Fresh = {} -- found since, and not read yet
local packed: { [string]: number }? = nil -- levels of rock on each part when we last looked
local reading: string? = nil -- the page of the book that is open
local stone: { Kind: string, Until: number }? = nil -- picked just now, the server has not said yes yet

local function mine(): State?
	return controllers.TownStore and controllers.TownStore.Mine()
end

local function goalOf(state: State): CityWords.Goal?
	local request = state.Request
	return if request then CityWords.Goal(state, KingdomRequestConfig[request.Kind]) else nil
end

local function showRequest(state: State)
	if doneText and os.clock() < doneUntil then
		view.SetRequest(doneText, 1, true, nil, false)
		return
	end
	local goal = goalOf(state)
	if goal then
		view.SetRequest(goal.Text, goal.Share, false, goal.Counted, CityWords.Leads(goal))
	else
		view.SetRequest(nil, 0, false, nil, false)
	end
end

local function progressOf(kind: string): number
	local state = mine()
	return if state then KingdomSim.CultureProgress(state, kind) else 0
end

-- Which part of the body stands for a part of MassConfig that has just grown
local GROWS = {
	LeftArm = "LeftLowerArm",
	RightArm = "RightLowerArm",
	LeftLeg = "LeftLowerLeg",
	RightLeg = "RightLowerLeg",
	Belly = "LowerTorso",
	Head = "Head",
	Back = "UpperTorso",
}

-- Rock that was packed on, and what was built in it, is heard and seen where it lands
local function feelMass(state: State)
	local before, now = packed, table.clone(state.Mass or {})
	for id, list in (state :: any).Cliffs or {} do
		now[id] = (now[id] or 0) + #list -- either of them grows by one
	end
	packed = now
	local juice: any = controllers.JuiceController
	if before == nil or juice == nil then
		return
	end
	for id, level in now do
		if level <= (before[id] or 0) then
			continue
		end
		for _, host in CollectionService:GetTagged("TownHost") do
			local part = host:FindFirstChild(GROWS[id] or "")
			local scale = host:GetAttribute("BodyScale")
			if host:GetAttribute("TownId") == Players.LocalPlayer.UserId and part and part:IsA("BasePart") then
				juice.Play("Mass", { At = CFrame.new(part.Position), Size = (tonumber(scale) or 4) * 1.5 })
			end
		end
	end
end

-- Compares the book with what it held before. What a town has when it first arrives here is not news.
local function updateBook(state: State)
	local waiting = stone
	if waiting and (state.Golem == waiting.Kind or os.clock() > waiting.Until) then
		stone = nil
	end
	local pages = BookView.Read(state, progressOf, if stone then stone.Kind else nil)
	local before = known
	local now: BookView.Fresh = before or {}
	for _, page in pages do
		local had = now[page.Key] or {}
		now[page.Key] = had
		local new = fresh[page.Key] or {}
		fresh[page.Key] = new
		for _, entry in page.Entries do
			if entry.Found and not had[entry.Id] then
				had[entry.Id] = true
				if before then
					new[entry.Id] = true -- the mark on the book says so
				end
			end
		end
	end
	known = now
	local news = false
	for key, new in fresh do
		news = news or (key ~= reading and next(new) ~= nil)
	end
	view.SetDot(news)
	book.Set(pages, fresh)
	feelMass(state)
end

-- Shows at once; the body follows when the server agrees.
local function pickStone(kind: string)
	local state, config = mine(), GolemConfig.Kinds[kind]
	if state == nil or config == nil or fighting then
		return
	end
	stone = { Kind = kind, Until = os.clock() + UiConfig.GolemPickSeconds }
	Remotes.FireServer("PickGolem", kind)
	Feel.Buzz("Place")
	updateBook(state)
	task.delay(UiConfig.GolemPickSeconds + 0.1, function()
		local now = mine()
		if now and not fighting then
			updateBook(now)
		end
	end)
end

local function packMass(part: string, more: boolean)
	if mine() and not fighting then
		Remotes.FireServer("PackMass", part, more)
		Feel.Buzz("Place")
	end
end

local function settleCliff(part: string, kind: string | false)
	if mine() and not fighting then
		Remotes.FireServer("SettleCliff", part, kind)
		Feel.Buzz("Place")
	end
end

local function buildLink(link: string)
	if mine() and not fighting then
		Remotes.FireServer("BuildLink", link)
		Feel.Buzz("Place")
	end
end

local function forgetPage()
	if reading then
		fresh[reading] = {}
		reading = nil
	end
end

local function relayout()
	if canvas.W > 0 then
		local touch = canvas.Input == "Touch"
		local new = CityLayout.Hud(canvas.W, canvas.H, touch, castle)
		layout = new
		local pad = canvas.Input == "Gamepad"
		view.Apply(new, touch, if pad then "Y" else "B", if pad then "X" else "I")
		menu.Apply(new)
		book.Apply(new)
		sheet.Apply(new)
	end
end

local function showsWayIn(state: State): boolean
	local deep: any = controllers.DeepController
	return CityLand.ShowsWayIn(state, deep ~= nil and deep.IsNear())
end

local function isHero(): boolean
	local inside: any = controllers.InsideController
	return inside ~= nil and inside.IsInside()
end

local function showWayIn(state: State)
	view.SetHero(isHero())
	view.SetWayIn(showsWayIn(state))
	view.SetWayOut(CityLand.ShowsWayOut(state))
end

local function refresh()
	local state = mine()
	if state == nil then
		mount.Root.Visible = false
		return
	end
	if fighting then
		return -- what comes now is the copy that fights
	end
	mount.Root.Visible = true
	if castle ~= CityWords.ShowsCastle(state) then
		castle = not castle
		relayout()
	end
	local tier = TownConfig.Kingdom.Tiers[state.Tier]
	view.SetPeople(CityWords.People(state), CityWords.Beds(state), state.Mood)
	view.SetGoods(CityWords.Bar(state, if layout then layout.GoodsShown else 4))
	view.SetCastle(if castle then state.Castle.Rank else nil)
	if battleKey then
		battleKey.SetVisible(Unlocks.IsOpen(state, "Battle"))
	end
	if deepKey then
		deepKey.SetVisible(CityWords.ShowsDeep(state))
	end
	local trade: any = controllers.TradeController
	if tripsKey and trade then
		-- One key for both; each sheet leads over to the other
		tripsKey.SetText(if HudController.HasTrips(state) then "Trips" else "Trade")
		tripsKey.SetVisible(HudController.HasTrips(state) or trade.IsReady(state))
	elseif tripsKey then
		-- Bags wait to be unpacked even if the hall is gone
		tripsKey.SetVisible(CityWords.HasSheet(state, "Expeditions") or #state.Expeditions > 0)
	end
	if soldiersKey then
		soldiersKey.SetVisible(CityWords.HasSheet(state, "Soldiers"))
	end
	-- A town that has just begun lacks everything: that is what its first request is for
	local wrong = CityWords.Warning(state)
	if wrong and wrong.Key ~= "Flood" and os.clock() - joinedAt < UiConfig.QuietSeconds then
		wrong = nil
	end
	warning = warn(wrong, os.clock())
	view.SetWarning(if warning then warning.Text else nil, if warning then warning.Icon else "Alert")
	showRequest(state)
	view.SetGrowth(CityWords.Growth(state))
	showWayIn(state)
	updateBook(state)
	if open == "Kingdom" then
		sheet.Set(CityFeed.Sheet(state))
	end
end

-- One moment after the other. They wait while something else has the screen.
local function runMoments()
	if celebrating then
		return
	end
	celebrating = true
	task.wait(UiConfig.GatherSeconds) -- what comes together is told together
	while moments[1] do
		if fighting or HudController.IsSheetOpen() or controllers.CityController.IsOpen() then
			task.wait(0.3)
			continue
		end
		local entry = table.remove(moments, 1) :: Queued
		if controllers.JuiceController then
			controllers.JuiceController.Play("Ribbon")
		end
		view.Celebrate(entry.Moment, GuiService.ReducedMotionEnabled)
		task.wait(UiConfig.MomentGap)
	end
	celebrating = false
end

local function celebrate(key: string, moment: MomentView.Moment)
	if #moments >= UiConfig.MaxMoments then
		return -- the mark on the book is enough
	end
	table.insert(moments, { Key = key, Weight = 0, Moment = moment })
	task.spawn(runMoments)
end

-- The town grew. A new size, new land and a new part of the game often come with the same person: that is one moment, with
-- the weightiest of them on it and the names of the others in its first line.
local function grew(weight: number, moment: MomentView.Moment)
	for _, entry in moments do
		if entry.Key == "Growth" then
			local first, second = entry.Moment, moment
			if weight > entry.Weight then
				entry.Weight, entry.Moment = weight, moment
				first, second = moment, first
			end
			first.Over = `Also new: {(string.gsub(second.Title, "!$", ""))}`
			return
		end
	end
	celebrate("Growth", moment)
	local last = moments[#moments]
	if last and last.Moment == moment then
		last.Weight = weight
	end
end

local function plain(weight: number, over: string, title: string, sub: string)
	grew(weight, {
		Over = over,
		Title = title,
		Sub = sub,
		Seconds = UiConfig.CelebrateSeconds,
		Color = Theme.Slate,
		Confetti = true,
	})
end

local function timeAway(seconds: number): string
	local function say(count: number, unit: string): string
		return if count == 1 then `1 {unit}` else `{count} {unit}s`
	end
	if seconds >= 86400 then
		return say(math.floor(seconds / 86400), "day")
	elseif seconds >= 3600 then
		return say(math.floor(seconds / 3600), "hour")
	end
	return say(math.max(1, math.floor(seconds / 60)), "minute")
end

local function buildingName(state: State?, id: number?): string
	local building = if state and id then CityWords.Building(state, id) else nil
	return if building then CityConfig[building.Kind].Name else "building"
end

-- Events about something in the town book. Kinds and ids this client doesn't know are passed over.
local function onFound(kind: string, id: string)
	local found = FoundWords.Discovery(id)
	-- A new resident only leaves a mark on the book
	if kind == "Discovery" and found then
		-- A hidden place, or a rune that a deed wakes: each with its own picture and its own words
		celebrate("Discovery", {
			Over = found.Over,
			Title = found.Title,
			Sub = found.Sub,
			Seconds = UiConfig.StorySeconds,
			Color = found.Color,
			Confetti = true,
			Icon = found.Icon,
		})
	end
end

local function onEvent(townId: number, event: KingdomTypes.KingdomEvent)
	if townId ~= player.UserId or fighting then
		return
	end
	local state = mine()
	local kind, id = event.Kind, event.Id
	local building = controllers.CityController.IsOpen()
	if kind == "Broken" then
		HudController.Toast(`Your {buildingName(state, event.BuildingId)} broke. Repair it!`, "Bad")
	elseif kind == "Left" then
		HudController.Toast("Someone packed a tiny bag and left.", "Bad")
	elseif kind == "Secret" then
		-- CityController lets it jump out of the rock while the cave is in view; the rare ones are worth a word
		if id == "Crystal" or id == "Fossil" or not building then
			HudController.Toast(event.Text or "Something was hidden in the rock!", "Good")
		end
	elseif kind == "Found" or kind == "HeartGrew" then
		-- A hidden place in the rock, or the heart a level bigger (INNER.md): always worth a word
		HudController.Toast(event.Text or "Something big was hidden in the rock!", "Good")
	elseif kind == "RequestDone" then
		if building then
			HudController.Toast(event.Text or "Thank you, giant!", "Good") -- the bubble is not on screen now
		end
		doneText = event.Text or "Thank you, giant!"
		doneUntil = os.clock() + UiConfig.RequestDoneSeconds
		refresh()
		task.delay(UiConfig.RequestDoneSeconds + 0.05, refresh)
	elseif kind == "Linked" and id and LinkConfig.Links[id] then
		local link = LinkConfig.Links[id]
		local level = LinkConfig.Levels[event.Amount or 1]
		HudController.Toast(`{level.Name[link.Look]}: {link.Name}. Lead a street to both ends!`, "Good")
	elseif kind == "DistrictUnlocked" and event.Grid then
		local grid = GridConfig.Grids[event.Grid]
		plain(3, "New land to settle", grid.Name .. "!", grid.Hint)
	elseif kind == "TierUp" then
		local tier = TownConfig.Kingdom.Tiers[event.Amount or (state and state.Tier) or 1]
		if tier then
			plain(1, "Your golem has grown", `You're a {tier.Name}!`, `{tier.People} tiny people call you home.`)
		end
	elseif kind == "RankUp" and id and PeopleConfig.Ranks[id] then
		plain(
			1,
			"They rose!",
			`Your first {PeopleConfig.Ranks[id].Name}!`,
			"They can do new work, and they wish for new things."
		)
	elseif kind == "CastleUp" then
		celebrate("Castle", {
			Over = "Trumpets!",
			Title = `{CityWords.CastleNames[math.clamp(event.Amount or 1, 1, #CityWords.CastleNames)]}!`,
			Sub = "Your castle has a new rank.",
			Seconds = UiConfig.StorySeconds,
			Color = Theme.Slate,
			Confetti = true,
			Icon = "Castle",
		})
	elseif kind == "SiteFound" then
		HudController.Toast(
			`{event.Text or "This place"} is on your map now. Travel back there whenever you like!`,
			"Good"
		)
	elseif kind == "ExpeditionBack" then
		HudController.Toast("Your travellers are back, with full bags!", "Good")
	elseif kind == "CaravanBack" and id then
		local realm = RealmConfig.Realms[id]
		local coins = event.Amount or 0
		local good = if event.Good then GoodsConfig[event.Good] else nil
		local brought = if good then `{event.Level or 0} {good.Name}` else nil
		if brought and coins > 0 then
			brought ..= ` and {coins} coins`
		end
		HudController.Toast(
			`A caravan is back from {if realm then realm.Name else "far away"}: {brought or `{coins} coins`}!`,
			"Good"
		)
	elseif kind == "RealmMet" or kind == "RealmFriend" or kind == "CaravansAway" then
		HudController.Toast(event.Text or "Good news from the road!", "Good")
	elseif kind == "Built" then
		local built = if state and event.BuildingId then CityWords.Building(state, event.BuildingId) else nil
		local config = if built then CityConfig[built.Kind] else nil
		if config and (config.Culture or config.Group == "Kingdom") then
			celebrate("Wonder", {
				Over = "Your people finished something great!",
				Title = config.Name,
				Sub = config.Description,
				Seconds = UiConfig.StorySeconds,
				Color = Theme.Slate,
				Confetti = true,
				Icon = "Wonder",
			})
		end
	elseif id then
		onFound(kind, id)
	elseif kind == "Away" and (event.Amount or 0) >= UiConfig.AwayTellSeconds then
		HudController.Toast(`Welcome back after {timeAway(event.Amount or 0)}! Your stores filled up a bit.`, "Good")
	end
end

-- Closes the sheets of the other controllers. False when one can't be closed now.
local function closeOthers(): boolean
	local trips, soldiers = controllers.ExpeditionController, controllers.BoardingController
	local trade: any, war: any = controllers.TradeController, controllers.ModeController
	if trade and trade.IsOpen() then
		trade.Close()
	end
	if war and war.IsSheetOpen() then
		war.CloseSheet()
	end
	if controllers.MapController and controllers.MapController.IsOpen() then
		controllers.MapController.Close()
	end
	if trips and trips.IsOpen() then
		trips.Close()
	end
	if soldiers and soldiers.IsOpen() then
		if soldiers.Close then
			soldiers.Close()
		end
		return not soldiers.IsOpen()
	end
	return true
end

-- One sheet at a time; nil closes it.
local function show(name: Sheet?, page: CitySheet.Page?)
	-- While building only the kingdom sheet opens; the others would cover the work for no reason
	if name ~= nil and (fighting or (name ~= "Kingdom" and controllers.CityController.IsOpen())) then
		return
	end
	local before = open
	if name == before and page == nil then
		return
	elseif name ~= nil and not closeOthers() then
		return
	end
	open = name
	menu.Open(if name == "Settings" then name else nil)
	if before == "Book" and name ~= "Book" then
		forgetPage()
		book.SetOpen(false)
	end
	if name == "Book" and before ~= "Book" then
		book.SetOpen(true)
	end
	local state = mine()
	if name == "Kingdom" and state then
		sheet.Set(CityFeed.Sheet(state))
	end
	sheet.Open(if name == "Kingdom" then page or "Goods" else nil)
	refresh()
	GuiService.SelectedObject = if name == nil or Screen.Input() ~= "Gamepad"
		then nil
		elseif name == "Book" then book.First
		elseif name == "Kingdom" then sheet.First
		else menu.First()
end

local function toggle(name: "Settings" | "Book")
	show(if open == name then nil else name)
end

-- The kingdom sheet at one of its pages: goods, people or castle.
function HudController.OpenSheet(page: CitySheet.Page?)
	show("Kingdom", page or "Goods")
end

-- Any sheet, also those of expeditions and soldiers.
-- Something of the way through the game has just opened (UnlockController).
function HudController.Opened(step: Unlocks.Step)
	grew(2, {
		Over = "Now open",
		Title = `{step.Name}!`,
		Sub = step.Text,
		Seconds = UiConfig.StorySeconds,
		Color = Theme.Slate,
		Confetti = true,
		Icon = step.Icon,
	})
end

function HudController.IsSheetOpen(): boolean
	local trips, soldiers = controllers.ExpeditionController, controllers.BoardingController
	local trade: any, war: any = controllers.TradeController, controllers.ModeController
	return open ~= nil
		or (war ~= nil and war.IsSheetOpen())
		or (trade ~= nil and trade.IsOpen())
		or (trips ~= nil and trips.IsOpen())
		or (soldiers ~= nil and soldiers.IsOpen())
end

-- Makes room for another sheet. False when there is none to be had.
function HudController.CloseSheets(): boolean
	show(nil)
	return closeOthers()
end

-- Whether parties can be sent out, or are out
function HudController.HasTrips(state: State): boolean
	return CityWords.HasSheet(state, "Expeditions") or #state.Expeditions > 0
end

-- The sheet of a Wayfarers' Hall, a market or of the barracks, the card of Battle Isle, or the page of the book with the golem's
-- shape, instead of whatever is open.
function HudController.OpenPlace(place: CityWords.Sheet)
	local trips: any, soldiers: any = controllers.ExpeditionController, controllers.BoardingController
	local trade: any = controllers.TradeController
	if fighting then
		return
	elseif place == "Expeditions" and trips then
		trips.Open() -- closes the others itself
	elseif place == "Trade" and trade then
		trade.Open() -- so does this one
	elseif place == "Soldiers" and soldiers and HudController.CloseSheets() then
		soldiers.OpenBarracks()
	elseif place == "Battle" then
		HudController.Fight()
	elseif place == "Shape" then
		show("Book")
		book.TurnTo("Mass")
	end
end

local COLORS: { [string]: Color3 } = { Battle = Theme.Plum }

-- One more key on the HUD, for other parts of the game. `icon` is a name of Ui/Icons ("Deep", "Expedition" and "Boarding"
-- are there), `text` about nine letters; lower `order` stands nearer to the middle (Deep 10, Trips 20, Battle 30, Soldiers 40). Four keys fit. Call it from Start, or
-- from an Init later than Priority 50. The answer has SetVisible, SetText, SetDot, SetColor and Pulse.
-- An unknown icon is an empty picture. A second call with the same id replaces the key.
function HudController:AddButton(id: string, icon: string, text: string, order: number, onPress: () -> ()): CityHud.Slot
	assert(view, "HudController has not started yet: call AddButton from Start")
	return view.AddSlot(id, icon, text, order, COLORS[id] or Theme.Stone, function()
		if not fighting and not controllers.CityController.IsOpen() then
			show(nil)
			onPress()
		end
	end)
end

local function hasBattle(): boolean
	local battle: any = controllers.BattleController
	return battle ~= nil and battle.Enter ~= nil
end

-- BattleController explains the isle the first time, and says what is missing when the town is too small.
function HudController.Fight()
	if hasBattle() and not fighting and not controllers.CityController.IsOpen() then
		show(nil)
		local war: any = controllers.ModeController
		if war and war.OpenSheet() then
			return -- Battle Isle is in there, beside the war modes
		end
		local battle: any = controllers.BattleController
		battle.Enter()
	end
end

local function applyQuality()
	controllers.StageController.SetQuality(Settings.GetQuality())
end

-- The battle screen takes over while this player fights, and hands everything back afterwards.
local function onBattle()
	local now = controllers.TownStore.IsFighting()
	if now == fighting then
		return
	end
	if now then
		show(nil)
		view.SetWarning(nil, "Alert")
	end
	if now then
		closeOthers()
	end
	fighting = now
	view.SetFighting(now)
	refresh()
end

-- A short message: "Info", "Good" or "Bad".
function HudController.Toast(text: string, tone: string)
	local loading: any = controllers.LoadingController
	if loading and loading.Open then
		-- Nobody can read it behind the cover, and it may be about their saved town
		task.spawn(function()
			while loading.Open do
				task.wait(0.5)
			end
			HudController.Toast(text, tone)
		end)
		return
	end
	local deep: any = controllers.DeepController
	if view == nil or (deep and deep.IsDeep()) then
		return -- down there DeepController shows what the server says
	end
	local kind: "Info" | "Good" | "Bad" = if tone == "Good" or tone == "Bad" then tone else "Info"
	local war: any = controllers.ModeController
	if war and war.IsOn() then
		war.Message(text, kind)
	elseif fighting and hasBattle() then
		local battle: any = controllers.BattleController
		battle.Message(text, kind)
	else
		view.Toast(text, kind, UiConfig.ToastSeconds)
	end
end

-- What goes on elsewhere, which the player neither caused nor has to act on: not at the start, and seldom after that.
-- False when it was kept quiet.
function HudController.News(text: string): boolean
	local now, state = os.clock(), mine()
	if
		state == nil
		or state.MostPeople < UiConfig.NewsPeople
		or now - joinedAt < UiConfig.QuietSeconds
		or now - newsAt < UiConfig.NewsEvery
	then
		return false
	end
	newsAt = now
	HudController.Toast(text, "Info")
	return true
end

-- On a computer the chat window would sit on the left of our top row; the bottom corner is free there.
local function moveChat(input: Screen.Input)
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat and input ~= "Touch" then
		pcall(function()
			chat.HorizontalAlignment = Enum.HorizontalAlignment.Left
			chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
		end)
	end
end

function HudController:Init(loaded: { [string]: any })
	controllers = loaded
	mount = Screen.Mount("TownHud", 7, function(width, height, input)
		canvas.W, canvas.H, canvas.Input = width, height, input
		relayout()
		refresh()
		moveChat(input)
	end)
	mount.Root.Visible = false
	view = CityHud.new(mount.Root, {
		Request = function()
			controllers.CityController.ShowRequest()
		end,
		Warning = function()
			local now = warning
			if now and now.Building and now.Key == "Road" then
				controllers.CityController.ShowGap(now.Building) -- to what is missing, wherever that is
			elseif now and now.Building then
				controllers.CityController.ShowBuilding(now.Building)
			elseif now and now.Good then
				show("Kingdom", "Goods")
			end
		end,
		People = function()
			show("Kingdom", "People")
		end,
		Goods = function()
			show("Kingdom", "Goods")
		end,
		Castle = function()
			show("Kingdom", "Castle")
		end,
		Inside = function()
			show(nil)
			controllers.CityController.GoInside()
		end,
		Outside = function()
			show(nil)
			controllers.CityController.GoOutside()
		end,
		Book = function()
			toggle("Book")
		end,
		Settings = function()
			toggle("Settings")
		end,
	})
	sheet = CitySheet.new(mount.Root, {
		Close = function()
			show(nil)
		end,
		Turn = function(page: CitySheet.Page)
			show("Kingdom", page)
		end,
	})
	if hasBattle() then
		battleKey = HudController:AddButton("Battle", "Swords", "Battle", 30, HudController.Fight);
		(battleKey :: CityHud.Slot).SetVisible(false)
	end
	if controllers.DeepController then
		deepKey = HudController:AddButton("Deep", "Deep", "Deep", 10, function()
			controllers.DeepController.Enter()
		end);
		(deepKey :: CityHud.Slot).SetVisible(false)
	end
	if controllers.ExpeditionController then
		tripsKey = HudController:AddButton("Expeditions", "Expedition", "Trips", 20, function()
			local state = mine()
			local toTrade = controllers.TradeController and state and not HudController.HasTrips(state)
			HudController.OpenPlace(if toTrade then "Trade" else "Expeditions")
		end);
		(tripsKey :: CityHud.Slot).SetVisible(false)
	end
	if controllers.BoardingController then
		soldiersKey = HudController:AddButton("Boarding", "Boarding", "Soldiers", 40, function()
			HudController.OpenPlace("Soldiers")
		end);
		(soldiersKey :: CityHud.Slot).SetVisible(false)
	end
	book = BookView.new(mount.Root, {
		Close = function()
			show(nil)
		end,
		Turn = function(key: string)
			forgetPage()
			reading = key
		end,
		Preview = function(kind: string, viewport: ViewportFrame)
			controllers.StageController.Preview(kind, viewport)
		end,
		Pick = pickStone,
		Pack = packMass,
		Settle = settleCliff,
		Link = buildLink,
	})
	menu = MenuView.new(mount.Root, {
		Close = function()
			show(nil)
		end,
		Quality = Settings.SetQuality,
		Toggle = function(name: string)
			Settings.Set(name, not Settings.Get(name))
		end,
	})
	for _, name in { "Music", "Shake" } do
		(menu :: any).SetSwitch(name, Settings.Get(name))
	end
	(menu :: any).SetQuality(Settings.GetQuality())
end

function HudController:Start()
	local store, builder = controllers.TownStore, controllers.CityController
	store.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			refresh()
		end
	end)
	store.Event:Connect(onEvent)
	Settings.Changed:Connect(function(name: string, value: any)
		if name == "Quality" then
			menu.SetQuality(value)
			applyQuality()
		elseif name ~= "Level" then
			menu.SetSwitch(name, value)
		end
	end)
	local battle: any = controllers.BattleController
	if battle and battle.Changed then
		battle.Changed:Connect(onBattle)
		onBattle()
	end
	local war: any = controllers.ModeController
	if war then
		war.Changed:Connect(onBattle)
	end
	local inside: any = controllers.InsideController
	if inside then
		inside.Changed:Connect(refresh) -- a hero's keys say something else
	end
	local deep: any = controllers.DeepController
	if deep then
		deep.Changed:Connect(onBattle) -- the same things hide underground
		deep.NearChanged:Connect(function()
			local state = mine()
			if state and not fighting then
				showWayIn(state)
			end
		end)
	end
	local trips: any = controllers.ExpeditionController
	if trips and tripsKey then
		local key = tripsKey
		trips.Changed:Connect(function(waiting: number)
			key.SetDot(waiting > 0)
		end)
		key.SetDot(trips.Waiting() > 0)
	end
	builder.Opened:Connect(function()
		HudController.CloseSheets()
		view.SetBuilding(builder.Layout())
	end)
	builder.Relaid:Connect(function()
		if builder.IsOpen() then
			view.SetBuilding(builder.Layout())
		end
	end)
	builder.Closed:Connect(function()
		view.SetBuilding(nil)
	end)
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		HudController.Toast(text, tone)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB and open then
			show(nil)
		elseif open == "Book" and (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1) then
			book.Step(if key == Enum.KeyCode.ButtonL1 then -1 else 1)
		elseif processed or fighting or builder.IsOpen() then
			return
		elseif key == Enum.KeyCode.G or (key == Enum.KeyCode.DPadRight and open == nil) then
			show(if open == "Kingdom" then nil else "Kingdom", "Goods")
		elseif key == Enum.KeyCode.P then
			show("Kingdom", "People")
		elseif key == Enum.KeyCode.ButtonX and open == nil and not (deep and deep.IsNear()) then
			builder.GoInside()
		elseif key == Enum.KeyCode.M or (key == Enum.KeyCode.DPadUp and open == nil) then
			toggle("Book")
		elseif key == Enum.KeyCode.DPadLeft and open == nil then
			toggle("Settings")
		elseif (key == Enum.KeyCode.V or (key == Enum.KeyCode.DPadDown and open == nil)) and hasBattle() then
			HudController.Fight()
		end
	end)
	-- Roblox's camera zooms with O: the settings take it first
	ContextActionService:BindActionAtPriority(
		"KingdomSettings",
		function(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
			if fighting or builder.IsOpen() or mine() == nil or UserInputService:GetFocusedTextBox() ~= nil then
				return Enum.ContextActionResult.Pass
			elseif inputState == Enum.UserInputState.Begin then
				toggle("Settings")
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.O
	)
	refresh()
	-- While the people wait for something to be built or dug, the key that leads there breathes.
	while true do
		task.wait(2)
		local state = mine()
		if state and not builder.IsOpen() and not fighting and open == nil then
			refresh() -- warnings come and go with time as well
			local goal = goalOf(state)
			if showsWayIn(state) then
				view.PulseWayIn()
			elseif goal and (goal.Kind or goal.Tool) then
				if goal.Grid == "Chest" then
					view.PulseInside()
				else
					view.PulseBuild()
				end
			end
		end
	end
end

return HudController
