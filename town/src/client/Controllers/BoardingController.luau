--!strict
-- The player's soldiers: who goes over with the next wave, throwing the ropes, calling everybody home, and training in the
-- barracks. The server decides everything; Boarding/BoardingFx draws what it says.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BoardingConfig = require(Shared.Config.BoardingConfig)
local BoardingFxConfig = require(Shared.Config.BoardingFxConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local Remotes = require(Shared.Remotes)

local Client = script.Parent.Parent
local Ui = Client:WaitForChild("Ui")
local BattleLayout = require(Client:WaitForChild("Battle").BattleLayout)
local BoardingFx = require(Client:WaitForChild("Boarding").BoardingFx)
local BoardingLayout = require(Client.Boarding.BoardingLayout)
local BoardingView = require(Ui.BoardingView)
local Quality = require(Client:WaitForChild("Town").Quality)
local Screen = require(Ui.Screen)
local Settings = require(Ui.Settings)
local Theme = require(Ui.Theme)

local BoardingController = { Priority = 67 }

local KINDS = BoardingConfig.Trained
local KEYS = BoardingFxConfig.Keys

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local picked: { [string]: boolean } = {}
for _, kind in KINDS do
	picked[kind] = true
end
local snapshot: BoardingSim.Snapshot? = nil
local snapshotAt = 0
local mine: BoardingSim.SideView? = nil
local fighting = false
local barracksOpen = false
local picker = Quality.new("Medium", "High")
local quality = ""

local function play(name: string)
	if controllers.SoundController then
		controllers.SoundController.Play(name)
	end
end

local function hostOf(townId: number): Model?
	return controllers.TownStore.HostOf(townId)
end

local function nameOf(townId: number): string
	local town = controllers.TownStore.Get(townId)
	return if town then town.Name else "someone"
end

local function tell(text: string, tone: "Info" | "Good" | "Bad")
	controllers.BattleController.Message(text, tone)
end

local function inRound(): boolean
	local state = controllers.BattleController.State()
	return fighting and state ~= nil and state.Phase == "Round"
end

-- Orders --------------------------------------------------------------------------------------------------------------

local function waveIn(): number
	local side = mine
	return if side then math.max(0, side.WaveIn - (os.clock() - snapshotAt)) else 0
end

-- Is there a golem that the ropes would reach?
local function near(): boolean
	local own = hostOf(player.UserId)
	local torso = if own then own:FindFirstChild("UpperTorso") else nil
	local now = snapshot
	if own == nil or torso == nil or not torso:IsA("BasePart") or now == nil then
		return false
	end
	for _, side in now.Sides do
		local host = if side.TownId ~= player.UserId then hostOf(side.TownId) else nil
		local other = if host then host:FindFirstChild("UpperTorso") else nil
		if host and other and other:IsA("BasePart") then
			local way = other.Position - torso.Position
			local units = Vector2.new(way.X, way.Z).Magnitude / ((Body.Scale(own) + Body.Scale(host)) / 2)
			if units <= BoardingConfig.ReachUnits then
				return true
			end
		end
	end
	return false
end

local function board()
	if not inRound() or waveIn() > 0 then
		return
	end
	local kinds: { string } = {}
	for _, kind in KINDS do
		if picked[kind] then
			table.insert(kinds, kind)
		end
	end
	if #kinds > 0 then
		Remotes.FireServer("BoardingOrder", "Board", kinds)
	else
		tell("Choose who should go over.", "Info")
	end
end

local function callHome()
	local side = mine
	if inRound() and side and side.Away > 0 then
		Remotes.FireServer("BoardingOrder", "Home", {})
	end
end

local show: () -> ()

local function toggle(kind: string)
	picked[kind] = not picked[kind]
	show()
end

-- Screen --------------------------------------------------------------------------------------------------------------

local function gemLine(side: BoardingSim.SideView): BoardingView.Line?
	local own = side.TownId == player.UserId
	local grip = side.Grip
	if own then
		if grip then
			local text = if side.Contested
				then "Your people are fighting for your gem!"
				else "They have hold of your gem!"
			return { Text = text, Share = grip.Share, Color = Theme.Berry }
		elseif side.Boarders > 0 then
			local who = if side.Boarders == 1 then "1 enemy" else `{side.Boarders} enemies`
			return { Text = `{who} aboard! Stomp to shake them off.`, Share = nil, Color = Theme.Berry }
		end
	elseif grip and grip.Owner == player.UserId then
		local text = if side.Contested
			then `Fighting for {nameOf(side.TownId)}'s gem!`
			else `Taking {nameOf(side.TownId)}'s gem!`
		return { Text = text, Share = grip.Share, Color = Theme.Leaf }
	elseif grip then
		return {
			Text = `{nameOf(grip.Owner)} is taking {nameOf(side.TownId)}'s gem!`,
			Share = grip.Share,
			Color = Theme.Honey,
		}
	end
	return nil
end

show = function()
	local side = mine
	local on = inRound() and side ~= nil
	view.SetVisible(on)
	if not on or side == nil then
		return
	end
	local ready = 0
	for _, kind in KINDS do
		local count = side.Home[kind] or 0
		view.SetKind(kind, count, picked[kind])
		ready += if picked[kind] then count else 0
	end
	local wait = waveIn()
	view.SetBoard(ready > 0 and wait <= 0, wait, near())
	view.SetAway(side.Away)

	view.SetLine(1, gemLine(side))
	-- Of the others the one that matters most: mine first, then whichever is nearly lost
	local best: BoardingView.Line? = nil
	local most = -1
	local now = snapshot
	for _, other in if now then now.Sides else {} do
		local grip = other.Grip
		if other.TownId ~= player.UserId and grip then
			local weight = grip.Share + (if grip.Owner == player.UserId then 2 else 0)
			if weight > most then
				best, most = gemLine(other), weight
			end
		end
	end
	view.SetLine(2, best)
end

-- What the server says ------------------------------------------------------------------------------------------------

local function onState(new: BoardingSim.Snapshot)
	snapshot, snapshotAt = new, os.clock()
	mine = nil
	for _, side in new.Sides do
		if side.TownId == player.UserId then
			mine = side
		end
	end
	BoardingFx.Seen(BoardingSim.Read(new), snapshotAt)
	BoardingFx.Sides(new.Sides)
	show()
end

local function onEvents(events: { BoardingSim.Event })
	for _, event in events do
		BoardingFx.Event(event)
		if not fighting then
			continue
		end
		local me = player.UserId
		local from, to = event.From, event.To
		if event.Kind == "Rope" and from and to then
			if to == me then
				tell(`{nameOf(from)}'s soldiers are coming aboard!`, "Bad")
				play("Warning")
			elseif from == me then
				play("BattleThrow")
			end
		elseif event.Kind == "Snap" and from == me then
			tell("The ropes tore. Stay close!", "Bad")
		elseif event.Kind == "Held" and to == me then
			play("Warning")
		elseif event.Kind == "Taken" and from and to then
			local whose = if to == me then "your" else `{nameOf(to)}'s`
			tell(
				`{if from == me then "You" else nameOf(from)} took {whose} gemstone!`,
				if from == me then "Good" elseif to == me then "Bad" else "Info"
			)
			play(if from == me then "BigCheer" else "BattleDown")
		end
	end
end

-- Barracks ------------------------------------------------------------------------------------------------------------

local function showBarracks()
	local state = controllers.TownStore.Mine()
	if not barracksOpen or state == nil then
		view.ShowBarracks(0, 0, nil)
		return
	end
	local army = BoardingSim.CleanArmy(state.Army)
	local courses: { BoardingView.Course } = {}
	for _, kind in KINDS do
		local config = BoardingConfig.Kinds[kind]
		local cost: { string } = {}
		for good, amount in config.Cost or {} :: { [string]: number } do
			table.insert(cost, `{amount} {string.lower(good)}`)
		end
		table.sort(cost)
		table.insert(cost, `{config.Coins} coins`)
		local can, why = BoardingSim.CanTrain(state, army, kind)
		table.insert(courses, {
			Kind = kind,
			Name = config.Name,
			Text = config.Text,
			Have = army[kind] or 0,
			Cost = table.concat(cost, ", "),
			Can = can,
			Why = why,
		})
	end
	view.ShowBarracks(BoardingSim.ArmySize(army), BoardingSim.Room(state), courses)
end

local function closeBarracks()
	barracksOpen = false
	GuiService.SelectedObject = nil
	showBarracks()
end

-- The building screen calls this when the player taps a barracks.
function BoardingController.OpenBarracks()
	if fighting then
		return
	end
	barracksOpen = true
	showBarracks()
	if Screen.Input() == "Gamepad" then
		GuiService.SelectedObject = view.SheetFirst
	end
end

function BoardingController.IsOpen(): boolean
	return barracksOpen
end

-- Every frame ---------------------------------------------------------------------------------------------------------

local function useQuality(name: string)
	if name ~= quality then
		quality = name
		BoardingFx.SetQuality(name)
	end
end

local shownAt = 0
local function step(dt: number)
	local wanted = Settings.GetQuality()
	Quality.Step(picker, dt)
	useQuality(if wanted == "Auto" then Quality.Name(picker) else wanted)
	BoardingFx.Step(dt)
	local now = os.clock()
	if fighting and now - shownAt > 0.15 then
		shownAt = now
		show()
	end
end

function BoardingController:Init(loaded: { [string]: any })
	controllers = loaded
end

function BoardingController:Start()
	local lastPhase = ""
	local mount: Screen.Mount
	mount = Screen.Mount("TownBoarding", 9, function(width: number, height: number, input: Screen.Input)
		if view == nil then
			return
		end
		local around = BattleLayout.Fight(width, height, input == "Touch")
		local hints: { [string]: string }? = nil
		if input ~= "Touch" then
			local names: { [string]: string } = {}
			for name, key in KEYS do
				names[name] = if input == "Gamepad" then key.PadName else key.KeyName
			end
			hints = names
		end
		view.Apply(BoardingLayout.Place(width, height, around), width, height, hints)
	end)
	view = BoardingView.new(mount.Root, KINDS, {
		Board = board,
		Home = callHome,
		Toggle = toggle,
		Train = function(kind: string)
			Remotes.FireServer("Train", kind)
		end,
		Close = closeBarracks,
	})

	BoardingFx.Start(hostOf, function(): number
		return player.UserId
	end)
	Remotes.OnClientEvent("BoardingState", onState)
	Remotes.OnClientEvent("BoardingEvents", onEvents)
	controllers.BattleController.Changed:Connect(function(on: boolean)
		fighting = on
		if on and barracksOpen then
			closeBarracks()
		elseif not on then
			BoardingFx.Clear()
		end
		show()
	end)
	controllers.BattleController.StateChanged:Connect(function(state: any)
		local phase = if state then state.Phase else ""
		if phase == "Round" and lastPhase ~= "Round" then
			BoardingFx.Clear() -- the last winner puts the gem back
		end
		lastPhase = phase
	end)
	controllers.TownStore.Changed:Connect(function(townId: number)
		if barracksOpen and townId == player.UserId then
			showBarracks()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, taken: boolean)
		if input.KeyCode == Enum.KeyCode.ButtonB and barracksOpen then
			closeBarracks()
			return
		elseif taken or not inRound() then
			return
		end
		for name, key in KEYS do
			if input.KeyCode == key.Keyboard or input.KeyCode == key.Gamepad then
				if name == "Board" then
					board()
				elseif name == "Home" then
					callHome()
				else
					toggle(name)
				end
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return BoardingController
