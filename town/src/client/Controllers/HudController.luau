--!strict
-- Turns the state of this player's town and its events into what the HUD shows.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildingConfig = require(Shared.Config.BuildingConfig)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local Remotes = require(Shared.Remotes)
local RequestConfig = require(Shared.Config.RequestConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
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
local mount: Screen.Mount
local menuOpen = false
local buildLayout: Layout.Build? = nil

local rates: { [string]: number } = {}
local lastState: { Clock: number, Resources: { [string]: number } }? = nil
local doneText: string? = nil
local doneUntil = 0
local shortageUntil: { [string]: number } = {}
local moments: { { Over: string, Title: string, Sub: string } } = {}
local celebrating = false

local function mine(): TownState?
	return controllers.TownStore and controllers.TownStore.Mine()
end

local function hasWorking(state: TownState, resource: string): boolean
	for _, building in state.Buildings do
		local makes = BuildingConfig[building.Kind].Makes
		if makes and makes.Resource == resource then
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
			if hasWorking(state, "Water")
				then "We're thirsty! Stand under the rain cloud."
				else "We're thirsty! Build a rain barrel.",
			"Water",
			Theme.Berry
		)
	elseif isLow(state, "Food") then
		view.SetWarning(
			if hasWorking(state, "Food")
				then "We're hungry! Take our farms into the sun."
				else "We're hungry! Build a farm.",
			"Food",
			Theme.Berry
		)
	else
		view.SetWarning(nil, "Alert", Theme.Berry)
	end
end

local function showRequest(state: TownState)
	if doneText and os.clock() < doneUntil then
		view.SetRequest(doneText, 1, true)
		return
	end
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	if request and config then
		view.SetRequest(config.Text, request.Progress, false)
	else
		view.SetRequest(nil, 0, false)
	end
end

local function refresh()
	local state = mine()
	if state == nil then
		mount.Root.Visible = false
		return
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
	menu.SetLegends(state.Legends)
end

local function runMoments()
	if celebrating then
		return
	end
	celebrating = true
	while moments[1] do
		local moment = table.remove(moments, 1) :: any
		Feel.Buzz("Place")
		view.Celebrate(
			moment.Over,
			moment.Title,
			moment.Sub,
			UiConfig.CelebrateSeconds,
			GuiService.ReducedMotionEnabled
		)
		task.wait(0.3)
	end
	celebrating = false
end

local function celebrate(over: string, title: string, sub: string)
	table.insert(moments, { Over = over, Title = title, Sub = sub })
	task.spawn(runMoments)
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

local function onEvent(townId: number, event: Types.TownEvent)
	if townId ~= player.UserId then
		return
	end
	local state = mine()
	local kind = event.Kind
	if kind == "Broken" then
		HudController.Toast(`Your {buildingName(state, event.BuildingId)} broke. Sit down to repair it.`, "Bad")
	elseif kind == "Left" then
		HudController.Toast("Someone packed a tiny bag and left.", "Bad")
	elseif kind == "Shortage" and event.Resource then
		shortageUntil[event.Resource] = os.clock() + UiConfig.WarningSeconds
		refresh()
	elseif kind == "FloodEnd" then
		HudController.Toast("The streets are dry again.", "Good")
	elseif kind == "RequestDone" then
		doneText = event.Text or "Thank you, giant!"
		doneUntil = os.clock() + UiConfig.RequestDoneSeconds
		refresh()
		task.delay(UiConfig.RequestDoneSeconds + 0.05, refresh)
	elseif kind == "Legend" then
		HudController.Toast("A new story in your town book.", "Info")
		view.SetDot(not menuOpen)
	elseif kind == "DistrictUnlocked" and event.District then
		local district = DistrictConfig[event.District]
		celebrate("New land to settle", district.Name .. "!", district.Hint)
	elseif kind == "TierUp" then
		local tier = TownConfig.Tiers[event.Amount or (state and state.Tier) or 1]
		if tier then
			celebrate("Look how big you are!", `You're a {tier.Name}!`, `{tier.Population} tiny people call you home.`)
		end
	end
end

local function setMenu(open: boolean)
	if open and controllers.BuildController.IsOpen() then
		return
	end
	menuOpen = open
	menu.SetOpen(open)
	if open then
		view.SetDot(false)
	end
	GuiService.SelectedObject = if open and Screen.Input() == "Gamepad" then menu.First else nil
end

-- A short message: "Info", "Good" or "Bad".
function HudController.Toast(text: string, tone: string)
	if view == nil then
		return
	end
	view.Toast(text, if tone == "Good" or tone == "Bad" then tone else "Info", UiConfig.ToastSeconds)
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
	mount = Screen.Mount("TownHud", 5, function(width, height, input)
		local layout = Layout.Hud(width, height, input == "Touch")
		buildLayout = Layout.Build(width, height)
		view.Apply(layout, input == "Touch", if input == "Gamepad" then "Y" else "B")
		view.SetBuilding(if controllers.BuildController.IsOpen() then buildLayout else nil)
		menu.Apply(layout)
		moveChat(input)
	end)
	mount.Root.Visible = false
	view = HudView.new(mount.Root, {
		Build = function()
			controllers.BuildController.Toggle()
		end,
		Menu = function()
			setMenu(not menuOpen)
		end,
	})
	menu = MenuView.new(mount.Root, {
		Close = function()
			setMenu(false)
		end,
		Toggle = function(name: string)
			Settings.Set(name, not Settings.Get(name))
		end,
	})
	for _, name in { "Music", "Shake" } do
		(menu :: any).SetSwitch(name, Settings.Get(name))
	end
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
	Settings.Changed:Connect(menu.SetSwitch)
	builder.Opened:Connect(function()
		setMenu(false)
		view.SetBuilding(buildLayout)
	end)
	builder.Closed:Connect(function()
		view.SetBuilding(nil)
	end)
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		HudController.Toast(text, tone)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.ButtonB and menuOpen then
			setMenu(false)
		elseif processed then
			return
		elseif input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.DPadUp then
			if not builder.IsOpen() then
				setMenu(not menuOpen)
			end
		end
	end)
	local first = mine()
	if first then
		measure(first)
	end
	refresh()
	-- While the people wait for a building, the Build key breathes.
	while true do
		task.wait(2)
		local state = mine()
		local request = state and state.Request
		local config = request and RequestConfig[request.Kind]
		if config and string.find(config.Goal, "^Build:") and not builder.IsOpen() then
			view.PulseBuild(true)
		end
	end
end

return HudController
