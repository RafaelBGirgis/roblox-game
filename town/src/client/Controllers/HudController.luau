--!strict
-- Turns the state of this player's town and its events into what the HUD shows: the numbers, the town's requests, big
-- moments one at a time, the town book, settings, and the door to Battle Isle.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local FestivalConfig = require(Shared.Config.FestivalConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local Remotes = require(Shared.Remotes)
local RequestConfig = require(Shared.Config.RequestConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local BookView = require(Ui.BookView)
local Feel = require(Ui.Feel)
local HudView = require(Ui.HudView)
local Layout = require(Ui.Layout)
local MenuView = require(Ui.MenuView)
local Screen = require(Ui.Screen)
local Settings = require(Ui.Settings)
local Theme = require(Ui.Theme)

type TownState = Types.TownState

local HudController = { Priority = 50 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local menu: any = nil
local book: any = nil
local mount: Screen.Mount
local open: "Settings" | "Book" | nil = nil -- the sheet over everything
local fighting = false

local rates: { [string]: number } = {}
local lastState: { Clock: number, Resources: { [string]: number } }? = nil
local doneText: string? = nil
local doneUntil = 0
local shortageUntil: { [string]: number } = {}
type Queued = { Key: string, Moment: HudView.Moment }
local moments: { Queued } = {}
local celebrating = false

local known: BookView.Fresh? = nil -- everything the book held when we last looked
local fresh: BookView.Fresh = {} -- found since, and not read yet
local reading: string? = nil -- the page of the book that is open
local stone: { Kind: string, Until: number }? = nil -- picked just now, the server has not said yes yet

local function mine(): TownState?
	return controllers.TownStore and controllers.TownStore.Mine()
end

-- Whether something stands that turns the sun, or the rain, into this
local function hasWorking(state: TownState, resource: string, from: string): boolean
	for _, building in state.Buildings do
		local makes = BuildingConfig[building.Kind].Makes
		if makes and makes.Resource == resource and makes.From == from then
			return true
		end
	end
	return false
end

-- What the body is making right now, from how the stores change. Payments and gifts are left out.
local function measure(state: TownState)
	local before = lastState
	if before and state.Clock <= before.Clock then
		return -- the same moment again, sent after a build
	end
	if before then
		local seconds = state.Clock - before.Clock
		for _, id in HudView.Order do
			local rate = (state.Resources[id :: any] - (before.Resources[id] or 0)) / seconds
			if rate >= 0 and rate < UiConfig.RateJump then
				rates[id] = (rates[id] or 0) * (1 - UiConfig.RateSmoothing) + rate * UiConfig.RateSmoothing
			elseif rate < 0 and rate > -1 then
				rates[id] = (rates[id] or 0) * (1 - UiConfig.RateSmoothing)
			end
		end
	end
	lastState = { Clock = state.Clock, Resources = table.clone(state.Resources) :: any }
end

local function isLow(state: TownState, id: string): boolean
	if id ~= "Water" and id ~= "Food" then
		return false
	end
	return state.Resources[id :: any] < state.Capacity[id :: any] * UiConfig.LowShare
		or os.clock() < (shortageUntil[id] or 0)
end

local function warn(state: TownState)
	if state.Flood > TownConfig.FloodDamageAbove then
		view.SetWarning("The flood is breaking homes! Get out of the rain!", "Drain", Theme.Sky)
	elseif state.Flood > 0.08 then
		view.SetWarning("Streets are flooding. Stay out of the rain for a while.", "Drain", Theme.Sky)
	elseif isLow(state, "Water") then
		view.SetWarning(
			if hasWorking(state, "Water", "Rain")
				then "We're thirsty! Stand under the rain cloud."
				else "We're thirsty! Build a rain barrel.",
			"Water",
			Theme.Berry
		)
	elseif isLow(state, "Food") then
		view.SetWarning(
			if hasWorking(state, "Food", "Sun")
				then "We're hungry! Take our farms into the sun."
				else "We're hungry! Build a farm.",
			"Food",
			Theme.Berry
		)
	else
		view.SetWarning(nil, "Alert", Theme.Berry)
	end
end

-- What the people ask to be built or dug, if that is what they ask for, and whether it belongs inside the golem.
local function buildRequest(state: TownState): (boolean, boolean)
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	if config == nil then
		return false, false
	end
	local land = if config.District then DistrictConfig[config.District] else nil
	local kind = string.match(config.Goal, "^Build:(%w+)$")
	local place = if kind and BuildingConfig[kind] then BuildingConfig[kind].Place else nil
	return kind ~= nil or config.Goal == "Dig",
		config.Goal == "Dig" or place == "Inside" or (land ~= nil and land.Inside == true)
end

local function showRequest(state: TownState)
	if doneText and os.clock() < doneUntil then
		view.SetRequest(doneText, 1, true)
		return
	end
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	if request and config then
		local done, amount = controllers.CaveController.Goal(state)
		if done == nil and config.Amount > 1 and string.find(config.Goal, "^Build:") then
			done, amount = math.floor(request.Progress * config.Amount + 0.01), config.Amount
		end
		view.SetRequest(
			config.Text,
			request.Progress,
			false,
			if done then `{done} of {amount}` else nil,
			(buildRequest(state))
		)
	else
		view.SetRequest(nil, 0, false)
	end
end

local function progressOf(kind: string): number
	local state = mine()
	return if state then controllers.TownStore.WonderProgress(state, kind) else 0
end

-- Compares the book with what it held before. What a town has when it first arrives here is not news.
local function updateBook(state: TownState)
	local waiting = stone
	if waiting and ((state :: any).Golem == waiting.Kind or os.clock() > waiting.Until) then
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
					new[entry.Id] = true
					if page.Key == "Golems" then
						HudController.Toast(`New stone for you: {entry.Title}! Look in your book.`, "Good")
					end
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
end

-- Shows at once; the body follows when the server agrees.
local function pickStone(kind: string)
	local state, config = mine(), GolemConfig.Kinds[kind]
	if state == nil or config == nil or fighting then
		return
	end
	stone = { Kind = kind, Until = os.clock() + UiConfig.GolemPickSeconds }
	Remotes.FireServer("GolemPick", kind)
	Feel.Buzz("Place")
	updateBook(state)
	task.delay(UiConfig.GolemPickSeconds + 0.1, function()
		local now = mine()
		if now and not fighting then
			updateBook(now)
		end
	end)
end

local function forgetPage()
	if reading then
		fresh[reading] = {}
		reading = nil
	end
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
	local tier = TownConfig.Tiers[state.Tier]
	view.SetPeople(math.floor(state.Population), state.Housing, if tier then tier.Name else "Camp")
	view.SetMood(state.Mood)
	for _, id in HudView.Order do
		local rate = rates[id] or 0
		view.SetResource(
			id,
			state.Resources[id :: any],
			state.Capacity[id :: any],
			if rate > UiConfig.RateShownAbove then rate else nil,
			isLow(state, id)
		)
	end
	warn(state)
	showRequest(state)
	updateBook(state)
end

-- One moment after the other. They wait while something else has the screen.
local function runMoments()
	if celebrating then
		return
	end
	celebrating = true
	while moments[1] do
		if fighting or open ~= nil or controllers.CaveController.Tool() ~= nil then
			task.wait(0.3)
			continue
		end
		local entry = table.remove(moments, 1) :: Queued
		Feel.Buzz("Place")
		view.Celebrate(entry.Moment, GuiService.ReducedMotionEnabled)
		task.wait(UiConfig.MomentGap)
	end
	celebrating = false
end

local function celebrate(key: string, moment: HudView.Moment)
	if #moments >= UiConfig.MaxMoments then
		return -- the mark on the book is enough
	end
	table.insert(moments, { Key = key, Moment = moment })
	task.spawn(runMoments)
end

local function plain(over: string, title: string, sub: string)
	celebrate("Growth", {
		Over = over,
		Title = title,
		Sub = sub,
		Seconds = UiConfig.CelebrateSeconds,
		Color = Theme.Persimmon,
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

local function buildingName(state: TownState?, id: number?): string
	if state and id then
		for _, building in state.Buildings do
			if building.Id == id then
				return BuildingConfig[building.Kind].Name
			end
		end
	end
	return "building"
end

local function finishedWonder(state: TownState?, id: number?): BuildingConfig.Building?
	for _, building in if state then state.Buildings else {} do
		if building.Id == id then
			local config = BuildingConfig[building.Kind]
			return if config.Culture then config else nil
		end
	end
	return nil
end

-- Events about something in the town book. Kinds and ids this client doesn't know are passed over.
local function onFound(kind: string, id: string)
	local resident, festival, place = ResidentConfig[id], FestivalConfig[id], DiscoveryConfig[id]
	if kind == "Resident" and resident then
		celebrate("Resident", {
			Over = `New in town: {resident.Role}`,
			Title = resident.Name,
			Sub = `"{resident.Hello}"`,
			Seconds = UiConfig.StorySeconds,
			Color = Theme.Persimmon,
			Confetti = true,
			Person = {
				Coat = Color3.fromRGB(resident.Color[1], resident.Color[2], resident.Color[3]),
				Hat = resident.Hat,
			},
		})
	elseif kind == "FestivalStart" and festival then
		celebrate("Festival", {
			Over = "The festival begins!",
			Title = festival.Name,
			Sub = "Stay calm and your people will dance.",
			Seconds = UiConfig.StorySeconds,
			Color = Theme.Berry,
			Confetti = true,
			Icon = id,
		})
	elseif kind == "FestivalEnd" and festival then
		for index = #moments, 1, -1 do
			if moments[index].Key == "Festival" then
				table.remove(moments, index) -- too late to announce it
			end
		end
		HudController.Toast(`{festival.Name} is over. What a party!`, "Good")
	elseif kind == "Discovery" and place then
		celebrate("Discovery", {
			Over = "A hidden place!",
			Title = place.Name,
			Sub = place.Story,
			Seconds = UiConfig.StorySeconds,
			Color = Theme.Sky:Lerp(Theme.Ink, 0.25),
			Confetti = true,
			Icon = id,
		})
	end
end

local function onEvent(townId: number, event: Types.TownEvent)
	if townId ~= player.UserId or fighting then
		return
	end
	local state = mine()
	local kind, id = event.Kind, event.Id
	if kind == "Broken" then
		HudController.Toast(`Your {buildingName(state, event.BuildingId)} broke. Sit down to repair it.`, "Bad")
	elseif kind == "Left" then
		HudController.Toast("Someone packed a tiny bag and left.", "Bad")
	elseif kind == "Shortage" and event.Resource then
		shortageUntil[event.Resource] = os.clock() + UiConfig.WarningSeconds
		refresh()
	elseif kind == "FloodEnd" then
		HudController.Toast("The streets are dry again.", "Good")
	elseif kind == "Secret" then
		-- CaveController lets it jump out of the rock while the cave is in view; the rare ones are worth a word
		local rare = id == "Crystal" or id == "Fossil"
		if rare or controllers.CaveController.Tool() == nil then
			HudController.Toast(event.Text or "Something was hidden in the rock!", "Good")
		end
	elseif kind == "RequestDone" then
		if controllers.BuildController.IsOpen() then
			HudController.Toast(event.Text or "Thank you, giant!", "Good") -- the bubble is not on screen now
		end
		doneText = event.Text or "Thank you, giant!"
		doneUntil = os.clock() + UiConfig.RequestDoneSeconds
		refresh()
		task.delay(UiConfig.RequestDoneSeconds + 0.05, refresh)
	elseif kind == "Legend" then
		HudController.Toast("A new story in your town book.", "Info")
	elseif kind == "DistrictUnlocked" and event.District then
		local district = DistrictConfig[event.District]
		plain("New land to settle", district.Name .. "!", district.Hint)
	elseif kind == "TierUp" then
		local tier = TownConfig.Tiers[event.Amount or (state and state.Tier) or 1]
		if tier then
			plain("Look how big you are!", `You're a {tier.Name}!`, `{tier.Population} tiny people call you home.`)
		end
	elseif kind == "Built" then
		local built = finishedWonder(state, event.BuildingId)
		if built then
			celebrate("Wonder", {
				Over = "Your people built a wonder!",
				Title = built.Name,
				Sub = built.Description,
				Seconds = UiConfig.StorySeconds,
				Color = Theme.Persimmon,
				Confetti = true,
				Icon = "Wonder",
			})
		end
	elseif id then
		onFound(kind, id)
	elseif kind == "Away" then
		celebrate("Away", {
			Over = `Away for {timeAway(event.Amount or 0)}`,
			Title = "Welcome back!",
			Sub = event.Text or "Your people kept a light on for you.",
			Seconds = UiConfig.AwaySeconds,
			Color = Theme.Leaf:Lerp(Theme.Ink, 0.25),
			Confetti = false,
			Icon = "People",
		})
	end
end

-- One sheet at a time; nil closes it.
local function show(name: "Settings" | "Book" | nil)
	if name ~= nil and (fighting or controllers.BuildController.IsOpen()) then
		return
	end
	local before = open
	if name == before then
		return
	end
	open = name
	menu.Open(if name == "Settings" then name else nil)
	if before == "Book" then
		forgetPage()
		book.SetOpen(false)
	end
	if name == "Book" then
		book.SetOpen(true)
	end
	refresh()
	GuiService.SelectedObject = if name == nil or Screen.Input() ~= "Gamepad"
		then nil
		elseif name == "Book" then book.First
		else menu.First()
end

local function toggle(name: "Settings" | "Book")
	show(if open == name then nil else name)
end

local function hasBattle(): boolean
	local battle: any = controllers.BattleController
	return battle ~= nil and battle.Enter ~= nil
end

-- BattleController explains the isle the first time, and says what is missing when the town is too small.
local function fight()
	if hasBattle() and not fighting and not controllers.BuildController.IsOpen() then
		show(nil)
		local battle: any = controllers.BattleController
		battle.Enter()
	end
end

local function applyQuality()
	local set: ((level: Settings.Quality) -> ())? = controllers.TownRenderer and controllers.TownRenderer.SetQuality
	if set then
		set(Settings.GetQuality())
	end
end

-- The battle screen takes over while this player fights, and hands everything back afterwards.
local function onBattle()
	local now = controllers.TownStore.IsFighting()
	if now == fighting then
		return
	end
	if now then
		show(nil)
		view.SetWarning(nil, "Alert", Theme.Berry)
	end
	fighting = now
	lastState = nil -- spoils are not production
	view.SetFighting(now)
	refresh()
end

-- A short message: "Info", "Good" or "Bad".
function HudController.Toast(text: string, tone: string)
	if view == nil then
		return
	end
	local kind: "Info" | "Good" | "Bad" = if tone == "Good" or tone == "Bad" then tone else "Info"
	if fighting and hasBattle() then
		local battle: any = controllers.BattleController
		battle.Message(text, kind)
	else
		view.Toast(text, kind, UiConfig.ToastSeconds)
	end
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
		local layout = Layout.Hud(width, height, input == "Touch")
		view.Apply(layout, input == "Touch", if input == "Gamepad" then "Y" else "B")
		menu.Apply(layout)
		book.Apply(layout)
		moveChat(input)
	end)
	mount.Root.Visible = false
	view = HudView.new(mount.Root, {
		Request = function()
			local state = mine()
			if state then
				local _, inside = buildRequest(state)
				if inside then
					controllers.BuildController.GoInside()
				else
					controllers.BuildController.Toggle()
				end
			end
		end,
		Inside = function()
			controllers.BuildController.GoInside()
		end,
		Build = function()
			controllers.BuildController.Toggle()
		end,
		Book = function()
			toggle("Book")
		end,
		Settings = function()
			toggle("Settings")
		end,
		Battle = fight,
	})
	book = BookView.new(mount.Root, {
		Close = function()
			show(nil)
		end,
		Turn = function(key: string)
			forgetPage()
			reading = key
		end,
		Preview = function(kind: string, viewport: ViewportFrame)
			controllers.BuildController.Preview(kind, viewport)
		end,
		Pick = pickStone,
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
	local store, builder = controllers.TownStore, controllers.BuildController
	store.Changed:Connect(function(townId: number, state: TownState)
		if townId == player.UserId then
			measure(state)
			refresh()
		end
	end)
	store.Event:Connect(onEvent)
	view.SetCanBattle(hasBattle())
	Settings.Changed:Connect(function(name: string, value: any)
		if name == "Quality" then
			menu.SetQuality(value)
			applyQuality()
		else
			menu.SetSwitch(name, value)
		end
	end)
	local battle: any = controllers.BattleController
	if battle and battle.Changed then
		battle.Changed:Connect(onBattle)
		onBattle()
	end
	builder.Opened:Connect(function()
		show(nil)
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
		elseif key == Enum.KeyCode.M or (key == Enum.KeyCode.DPadUp and open == nil) then
			toggle("Book")
		elseif key == Enum.KeyCode.O or (key == Enum.KeyCode.DPadLeft and open == nil) then
			toggle("Settings")
		elseif (key == Enum.KeyCode.V or (key == Enum.KeyCode.DPadDown and open == nil)) and hasBattle() then
			fight()
		end
	end)
	local first = mine()
	if first then
		measure(first)
	end
	refresh()
	-- While the people wait for a building or a room, the key that leads there breathes.
	while true do
		task.wait(2)
		local state = mine()
		if state and not builder.IsOpen() and not fighting then
			local building, inside = buildRequest(state)
			if building and inside then
				view.PulseInside()
			elseif building then
				view.PulseBuild(true)
			end
		end
	end
end

return HudController
