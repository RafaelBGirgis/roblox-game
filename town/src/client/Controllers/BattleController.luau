--!strict
-- The player's side of a fight: going to Battle Isle and back, the moves on thumbs, keys and gamepad, help with
-- aiming, and what the fight screen says. The server decides everything; this sends a move and a direction.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleConfig = require(Shared.Config.BattleConfig)
local BattleFxConfig = require(Shared.Config.BattleFxConfig)
local BattleSim = require(Shared.Sim.BattleSim)
local BoardingConfig = require(Shared.Config.BoardingConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local Body = require(Shared.Body)
local CityConfig = require(Shared.Config.CityConfig)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Parties = require(Shared.Sim.Parties)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

local Client = script.Parent.Parent
local Ui = Client:WaitForChild("Ui")
local BattleView = require(Ui.BattleView)
local PlayerList = require(Ui.PlayerList)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)
local BattleLayout = require(Client:WaitForChild("Battle").BattleLayout)

type BattleMove = Types.BattleMove
type BattleState = Types.BattleState
type Fighter = Types.Fighter
type KingdomState = KingdomTypes.KingdomState
type Press = { At: number, ServerAt: number, Until: number } -- a move sent that the server has not answered yet

local BattleController = {
	Priority = 65,
	Changed = Signal.new(), -- (fighting: boolean)
	StateChanged = Signal.new(), -- (state: Types.BattleState?)
}

local RULES = BattleConfig.Rules
local FX = BattleFxConfig
local AIM = BattleFxConfig.Aim
local ISLE = RULES.Isle
local MOVES: { BattleMove } = { "Shove", "Volley", "Stomp", "Dash", "Brace" }
local TAG_ROOM = Vector2.new(100, 38) -- a name and a little air
local COOLDOWNS: { [BattleMove]: number } = {
	Shove = RULES.Shove.Cooldown,
	Stomp = RULES.Stomp.Cooldown,
	Volley = RULES.Volley.Cooldown,
	Dash = RULES.Dash.Cooldown,
	Brace = RULES.Brace.Cooldown,
}

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local mount: Screen.Mount
local layout: BattleLayout.Fight? = nil

local state: BattleState? = nil
local stateAt = -math.huge
local me: Fighter? = nil
local names: { [number]: string } = {}
local fighting = false

local cardOpen = false
local cardSeen = false
local awaySeen = 0 -- how many soldiers it said were away; it comes back when more are
local cardAction: (() -> ())? = nil
local enteringUntil = 0
local leavingAt: number? = nil -- when the server should let us go

local presses: { [BattleMove]: Press } = {}
local learned: { [BattleMove]: number } = {} -- how long a cooldown really is with this town
local totals: { [BattleMove]: number } = {}
local wasReady: { [BattleMove]: boolean } = {}
local bracingSince: number? = nil
local braced = 0 -- blows taken braced in this round since the last knockout, see BattleSim.WantsBraceHint
local bracedThis = false -- the brace that is held now has taken one
local braceHintUntil = 0

local downUntil = 0
local atEdge = false
local lastTick = 0
local target: number? = nil
local nextAim = 0
local feedLast: { [number]: { Kind: string, At: number, Change: (string) -> boolean } } = {}

local function play(name: string)
	if controllers.SoundController then
		controllers.SoundController.Play(name)
	end
end

local function hostOf(townId: number): Model?
	return controllers.TownStore.HostOf(townId)
end

local function chest(host: Model): Vector3
	local part = host:FindFirstChild("UpperTorso")
	return if part and part:IsA("BasePart") then part.Position else host:GetPivot().Position
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Aiming ----------------------------------------------------------------------------------------------------------

local function lookWay(host: Model): Vector3
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else host:GetPivot().LookVector
	return if flat(look).Magnitude > 0.05 then look else host:GetPivot().LookVector
end

-- The giant nearest to the middle of the view, and how far off it he is in degrees.
local function findTarget(host: Model, within: number, reach: number): (number?, number)
	local current = state
	if current == nil then
		return nil, 0
	end
	local from = chest(host)
	local ahead = flat(lookWay(host))
	if ahead.Magnitude < 0.05 then
		return nil, 0
	end
	ahead = ahead.Unit
	local best: number?, bestCost, bestAngle = nil, math.huge, 0
	for _, fighter in current.Fighters do
		local other = if fighter.TownId ~= player.UserId and fighter.Status ~= "Down"
			then hostOf(fighter.TownId)
			else nil
		if other then
			local way = flat(chest(other) - from)
			local distance = way.Magnitude
			if distance > 0.1 and distance <= reach then
				local angle = math.deg(math.acos(math.clamp(ahead:Dot(way.Unit), -1, 1)))
				local cost = angle + distance * FX.Aim.FarCost
				if angle <= within and cost < bestCost then
					best, bestCost, bestAngle = fighter.TownId, cost, angle
				end
			end
		end
	end
	return best, bestAngle
end

local function volleyReach(): number
	return AIM.Reach * (if Screen.Input() == "Touch" then AIM.TouchFactor else 1)
end

-- The unit vector the server gets.
local function aimFor(move: BattleMove, host: Model): Vector3
	local look = lookWay(host)
	local ahead = flat(look).Unit
	if move == "Volley" then
		local free = (ahead + Vector3.new(0, math.clamp(look.Y, AIM.PitchMin, AIM.PitchMax), 0)).Unit
		local reach = volleyReach()
		local id, angle = findTarget(host, reach, RULES.Volley.Range)
		local other = if id then hostOf(id) else nil
		if other == nil then
			return free
		end
		local exact = (chest(other) - chest(host)).Unit
		local snap = AIM.Snap * reach / AIM.Reach
		local pull = 1 - math.clamp((angle - snap) / (reach - snap), 0, 1)
		return free:Lerp(exact, pull).Unit
	elseif move == "Shove" then
		local id = findTarget(host, AIM.ShoveAngle, RULES.Shove.Range * Body.Scale(host) * AIM.ShoveReach)
		local other = if id then hostOf(id) else nil
		local way = if other then flat(chest(other) - chest(host)) else ahead
		return if way.Magnitude > 0.05 then way.Unit else ahead
	elseif move == "Dash" then
		local humanoid = host:FindFirstChildOfClass("Humanoid")
		local walking = if humanoid then flat(humanoid.MoveDirection) else Vector3.zero
		return if walking.Magnitude > 0.1 then walking.Unit else ahead
	end
	return ahead
end

-- Moves -----------------------------------------------------------------------------------------------------------

local function cooldownOf(move: BattleMove): number
	return learned[move] or COOLDOWNS[move]
end

-- Seconds until a move can be used again: the server's word, or our own guess just after a press.
local function waitFor(move: BattleMove): number
	local fighter = me
	local left = if fighter then (fighter.ReadyAt[move] or 0) - workspace:GetServerTimeNow() else 0
	local press = presses[move]
	if press then
		left = math.max(left, press.Until - os.clock())
	end
	return math.max(0, left)
end

local function canAct(): boolean
	local fighter, current = me, state
	return fighting
		and fighter ~= nil
		and fighter.Status ~= "Down"
		and current ~= nil
		and current.Phase == "Round"
		and not cardOpen
end

local function noteCooldown(move: BattleMove, seconds: number)
	local now = os.clock()
	presses[move] = { At = now, ServerAt = workspace:GetServerTimeNow(), Until = now + seconds }
	totals[move] = seconds
	wasReady[move] = false
end

local function stopBrace()
	if bracingSince then
		bracingSince = nil
		Remotes.FireServer("BattleMove", "Brace", Vector3.new(0, 0, -1), false)
		noteCooldown("Brace", cooldownOf("Brace"))
	end
end

local function press(move: BattleMove)
	if not canAct() or waitFor(move) > 0 or (bracingSince and move ~= "Brace") then
		return
	end
	local host = hostOf(player.UserId)
	if host == nil or bracingSince then
		return
	end
	local aim = aimFor(move, host)
	Remotes.FireServer("BattleMove", move, aim, move == "Brace")
	if move == "Brace" then
		bracingSince = os.clock()
		bracedThis = false
		braceHintUntil = 0
	else
		noteCooldown(move, cooldownOf(move))
	end
	if controllers.BattleFx then
		controllers.BattleFx.Predict(move, aim)
	end
end

local function release(move: BattleMove)
	if move == "Brace" then
		stopBrace()
	end
end

-- Going and coming back -------------------------------------------------------------------------------------------

local function closeCard()
	if cardOpen then
		cardOpen = false
		cardAction = nil
		view.ShowCard(nil)
		GuiService.SelectedObject = nil
	end
end

local function openCard(text: BattleView.CardText, action: (() -> ())?)
	cardOpen = true
	cardAction = action
	view.ShowCard(text)
	if Screen.Input() == "Gamepad" then
		GuiService.SelectedObject = view.CardFirst
	end
end

local function sendEnter()
	enteringUntil = os.clock() + FX.EnterWaitSeconds
	if controllers.BuildController and controllers.BuildController.IsOpen() then
		controllers.BuildController.Toggle()
	end
	Remotes.FireServer("BattleEnter", true)
	play("Bridge")
end

-- "Pumpkin Catapult x2, Water Cannon", or one weapon with what it does.
local WEAPONS_NAMED = 3 -- kinds that a line of the card has room for
local function listWeapons(found: { [string]: number }): string
	local kinds = {}
	for kind in found do
		table.insert(kinds, kind)
	end
	table.sort(kinds, function(a, b)
		local first, second = BattleConfig.Weapons[a], BattleConfig.Weapons[b]
		if first.Amount ~= second.Amount then
			return first.Amount > second.Amount
		end
		return a < b
	end)
	local parts = {}
	for index, kind in kinds do
		if index > WEAPONS_NAMED and #kinds > WEAPONS_NAMED + 1 then
			table.insert(parts, `and {#kinds - WEAPONS_NAMED} more`)
			break
		end
		local count = found[kind]
		table.insert(parts, BattleConfig.Weapons[kind].Name .. (if count > 1 then ` x{count}` else ""))
	end
	if #kinds == 1 then
		return `{parts[1]}. {BattleConfig.Weapons[kinds[1]].Text}`
	end
	return table.concat(parts, ", ")
end

-- "3 spears, 2 archers"
local function listSoldiers(army: BoardingSim.Army): string
	local parts = {}
	for _, kind in BoardingConfig.Trained do
		local count = army[kind] or 0
		if count > 0 then
			table.insert(parts, `{count} {string.lower(BoardingConfig.Kinds[kind].Name)}`)
		end
	end
	return table.concat(parts, ", ")
end

-- What this town gives its giant in a fight, sorted into a few plain lines.
-- Soldiers who are in the mine or resting
local function awayFrom(town: KingdomState): number
	return BoardingSim.ArmySize(town.Army) - BoardingSim.ArmySize(BoardingSim.CleanArmy(Parties.ArmyAtHome(town)))
end

local function townLines(town: KingdomState): { BattleView.Line }
	local shots: { [string]: number } = {}
	local moves: { [string]: number } = {}
	local helpers: { [string]: number } = {}
	local homes = 0
	local shielded: { [GridConfig.GridId]: boolean } = {}
	for _, building in town.Buildings do
		local weapon = BattleConfig.Weapons[building.Kind]
		if weapon == nil or not BattleSim.IsWorking(building) then
			continue
		end
		local role = weapon.Role
		if role == "Heart" then
			homes += 1
		elseif role == "Shield" then
			shielded[building.Grid] = true
		else
			local group = if role == "Shot" then shots elseif role == "Reload" or role == "Mend" then helpers else moves
			group[building.Kind] = (group[building.Kind] or 0) + 1
		end
	end
	local folk = 0
	for _, count in town.People do
		folk += count
	end
	folk = math.floor(folk + 1e-6)
	local lines: { BattleView.Line } = {
		{
			Icon = "Volley",
			Color = Theme.Berry,
			Title = "Your volley",
			Text = if next(shots) then listWeapons(shots) else "Only pebbles. Rain barrels and quarries shoot better.",
		},
		{
			Icon = "HeartPale",
			Color = Theme.Persimmon,
			Title = "Your courage",
			Text = `{folk} {if folk == 1 then "person" else "people"} and {homes} {if homes == 1
				then "home"
				else "homes"} cheer you on.`,
		},
	}
	local army = BoardingSim.CleanArmy(Parties.ArmyAtHome(town))
	local away = awayFrom(town)
	local absent = if away > 0 then ` {away} {if away == 1 then "is" else "are"} in the mine or resting.` else ""
	table.insert(lines, {
		Icon = "Brace",
		Color = Theme.Plum,
		Title = "Your soldiers",
		Text = if next(army)
			then `{listSoldiers(army)}. Stay close to send them over.{absent}`
			elseif away > 0 then `None at home.{absent}`
			else "None yet. Barracks train them.",
	})
	if next(moves) then
		table.insert(lines, { Icon = "Stomp", Color = Theme.Wood, Title = "Stronger moves", Text = listWeapons(moves) })
	end
	if next(shielded) then
		local places = {}
		for id in shielded do
			table.insert(places, GridConfig.Grids[id].Name)
		end
		table.sort(places)
		table.insert(lines, {
			Icon = "Brace",
			Color = Theme.Leaf,
			Title = "Your armour",
			Text = "Protects: " .. table.concat(places, ", ") .. ".",
		})
	end
	if next(helpers) then
		table.insert(lines, { Icon = "Dash", Color = Theme.Sky, Title = "Your helpers", Text = listWeapons(helpers) })
	end
	return lines
end

function BattleController.IsFighting(): boolean
	return fighting
end

-- The latest news from the isle, whoever fights there; nil when there is none.
-- News during a fight goes into the feed: the winner's banner covers the place where it shows at home.
function BattleController.Message(text: string, tone: "Info" | "Good" | "Bad")
	view.Feed(text, tone, FX.FeedSeconds)
end

function BattleController.State(): BattleState?
	return state
end

-- The Battle button: the card the first time, straight to the isle after that.
function BattleController.Enter()
	if fighting or cardOpen or os.clock() < enteringUntil then
		return
	end
	local town = controllers.TownStore.Mine() :: KingdomState?
	if town == nil then
		return
	end
	local finished, rising = BattleSim.FinishedCount(town), 0
	for _, building in town.Buildings do
		if building.Progress < 1 and not CityConfig[building.Kind].Decor then
			rising += 1
		end
	end
	if finished < RULES.MinBuildings then
		local missing = RULES.MinBuildings - finished
		local text = if rising >= missing
			then "They are still building. Come back in a moment."
			else `Build {missing - rising} more, then come back.`
		openCard({
			Title = "Too small to fight",
			Sub = `You need {RULES.MinBuildings} finished buildings. You have {finished}.`,
			Lines = {
				{ Icon = "Volley", Color = Theme.Berry, Title = "Why?", Text = "Your buildings are your weapons." },
			},
			Foot = text,
			Yes = "OK",
		}, nil)
		return
	end
	local away = awayFrom(town)
	if cardSeen and away <= awaySeen then
		awaySeen = away
		sendEnter()
		return
	end
	openCard({
		Title = "Battle Isle",
		Sub = "Knock giants out for points, or let your soldiers take a gemstone and win at once.",
		Lines = townLines(town),
		Foot = if RULES.KeepDamageShare <= 0
			then "Your town is whole again after the fight."
			elseif RULES.KeepDamageShare < 1 then "Some of the damage stays after the fight."
			else "Damage stays after the fight.",
		Yes = "Enter",
		No = "Not now",
	}, function()
		cardSeen, awaySeen = true, away
		sendEnter()
	end)
end

function BattleController.Leave()
	if not fighting or leavingAt then
		return
	end
	stopBrace()
	leavingAt = os.clock() + RULES.LeaveSeconds
	view.SetLeaving(true)
	Remotes.FireServer("BattleEnter", false)
end

local function setFighting(on: boolean)
	if fighting == on then
		return
	end
	fighting = on
	enteringUntil = 0
	leavingAt = nil
	bracingSince = nil
	braced, bracedThis, braceHintUntil = 0, false, 0
	target = nil
	atEdge = false
	table.clear(presses)
	table.clear(learned)
	table.clear(totals)
	table.clear(wasReady)
	table.clear(feedLast)
	closeCard()
	view.SetLeaving(false)
	view.SetNotice(nil)
	view.SetFighting(on)
	local builder = controllers.BuildController :: any
	if on and builder and builder.IsOpen() then
		builder.Toggle()
	end
	-- Roblox's player list would lie over the leave button
	PlayerList.Hide("Battle", on)
	if controllers.CameraController.SetFight then
		task.spawn(controllers.CameraController.SetFight, if on then FX.CameraUnits else nil)
	end
	BattleController.Changed:Fire(on)
end

-- What the server says ---------------------------------------------------------------------------------------------

local function showPoints(current: BattleState)
	-- Whoever won the round stands on top in the break, also with a gemstone and no points
	local winner = if current.Phase == "Break" then current.Winner else nil
	local list: { Fighter } = BattleSim.Ranking(current.Fighters, winner)
	local rows: { BattleView.Row } = {}
	for _, fighter in list do
		local mine = fighter.TownId == player.UserId
		table.insert(rows, {
			Name = if mine then "You" else fighter.Name,
			Points = fighter.Points,
			Mine = mine,
			Down = fighter.Status == "Down",
		})
	end
	view.SetPoints(rows)
end

local function onState(new: BattleState)
	local before = me
	state, stateAt = new, os.clock()
	me = nil
	for _, fighter in new.Fighters do
		names[fighter.TownId] = fighter.Name
		if fighter.TownId == player.UserId then
			me = fighter
		end
	end
	local fighter = me
	setFighting(fighter ~= nil)
	if fighter then
		for move, sent in presses do
			local readyAt = fighter.ReadyAt[move] or 0
			if os.clock() - sent.At > FX.TrustServerAfter then
				-- The server has heard of it by now: its answer counts, and tells how long this town's cooldown is.
				if readyAt > sent.ServerAt then
					learned[move] = math.min(readyAt - sent.ServerAt, COOLDOWNS[move] * 2)
					totals[move] = learned[move]
				end
				presses[move] = nil
			end
		end
		if fighter.Status == "Down" then
			if before == nil or before.Status ~= "Down" then
				downUntil = os.clock() + RULES.DownSeconds
				bracingSince = nil
			end
		end
		if before and fighter.Courage < before.Courage - 0.5 then
			view.BumpCourage()
		end
		showPoints(new)
	end
	BattleController.StateChanged:Fire(new)
end

local function nameOf(townId: number?): string
	if townId == nil then
		return "Someone"
	end
	local town = controllers.TownStore.Get(townId) :: KingdomState?
	return names[townId] or (if town then town.Name else "Someone")
end

local function tell(event: Types.BattleEvent)
	local loser = event.To
	if loser == nil then
		return
	end
	local mine = player.UserId
	local winner = if event.From ~= loser then event.From else nil
	local fell = event.Kind == "Fell"
	local whom = if loser == mine then "you" else nameOf(loser)
	local text: string
	if winner then
		local who = if winner == mine then "You" else nameOf(winner)
		text = if fell then `{who} pushed {whom} off` else `{who} knocked {whom} out`
	else
		local who = if loser == mine then "You" else whom
		text = if fell then `{who} fell off` else `{who} went down`
	end
	local last = feedLast[loser]
	if last and os.clock() - last.At < FX.FeedMergeSeconds and last.Kind ~= event.Kind then
		if fell and winner then
			last.Change(text)
		end
		return
	end
	local tone: "Info" | "Good" | "Bad" = if winner == mine then "Good" elseif loser == mine then "Bad" else "Info"
	feedLast[loser] = { Kind = event.Kind, At = os.clock(), Change = view.Feed(text, tone, FX.FeedSeconds) }
end

local function onEvents(events: { Types.BattleEvent })
	if not fighting then
		return
	end
	for _, event in events do
		if event.Kind == "Down" or event.Kind == "Fell" then
			tell(event)
			if event.To == player.UserId then
				braced, braceHintUntil = 0, 0 -- the hint to brace comes back after a knockout
			end
		elseif event.Kind == "Hit" and event.To == player.UserId then
			if bracingSince and not bracedThis then
				bracedThis = true
				braced += 1
			end
		elseif event.Kind == "Warn" and event.To == player.UserId then
			if BattleSim.WantsBraceHint(braced, bracingSince ~= nil) then
				braceHintUntil = os.clock() + RULES.BraceHint.ShowSeconds
			end
		elseif event.Kind == "RoundStart" then
			braced, braceHintUntil = 0, 0
			view.Banner("Fight!", "Most points wins, or the first gemstone.", Theme.Persimmon, FX.BannerSeconds)
		elseif event.Kind == "RoundEnd" then
			stopBrace()
			local mine = me
			local points = if mine then mine.Points else 0
			local score = if points == 1 then "You got 1 point." else `You got {points} points.`
			if event.Reason == "Gemstone" and event.To then
				score = if event.To == player.UserId
					then "Your soldiers took a gemstone!"
					else "with a stolen gemstone!"
			end
			if event.To == nil then
				view.Banner("Nobody wins!", score, Theme.Sky, FX.WinnerSeconds)
			elseif event.To == player.UserId then
				view.Banner("You win!", score, Theme.Leaf, FX.WinnerSeconds)
			else
				-- A long name needs the big line for itself
				local name = nameOf(event.To)
				local long = #name > 12
				view.Banner(
					if long then name else `{name} wins!`,
					if long then `wins the round{if event.Reason == "Gemstone" then " " else "! "}{score}` else score,
					Theme.Sky,
					FX.WinnerSeconds
				)
			end
		end
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------

local function showNotice(fighter: Fighter, current: BattleState, host: Model?, now: number)
	local serverNow = workspace:GetServerTimeNow()
	local close = false
	if host and fighter.Status ~= "Down" then
		local out = flat(chest(host) - ISLE.Center).Magnitude
		close = out > ISLE.Radius - FX.EdgeWarnStuds and out < ISLE.Radius * FX.IsleReach
	end
	if close and not atEdge then
		play("BattleEdge")
	end
	atEdge = close

	if leavingAt then
		local left = math.max(1, math.ceil(leavingAt - now))
		view.SetNotice(`Going home in {left}...`, Theme.Stone)
	elseif fighter.Status == "Down" then
		local left = math.max(1, math.ceil(downUntil - now))
		view.SetNotice(`You're out! Back in {left}`, Theme.Berry)
	elseif now < braceHintUntil and current.Phase == "Round" then
		local input = Screen.Input()
		local key = FX.Keys.Brace
		view.SetNotice(
			BattleSim.BraceHintText(
				if input == "Touch" then nil elseif input == "Gamepad" then key.PadName else key.KeyName
			),
			Theme.Berry
		)
	elseif close then
		view.SetNotice("Careful! The edge is close.", Theme.Berry)
	elseif current.Phase == "Break" then
		local left = math.max(1, math.ceil(current.EndsAt - serverNow))
		view.SetNotice(`Next round in {left}`, Theme.Sky)
	elseif current.Phase == "Waiting" then
		view.SetNotice("Waiting for more giants...", Theme.Sky)
	elseif fighter.Status == "Safe" then
		view.SetNotice("Get ready! Nobody can hit you yet.", Theme.Leaf)
	else
		view.SetNotice(nil)
	end
end

local function showClock(current: BattleState)
	local left = math.max(0, current.EndsAt - workspace:GetServerTimeNow())
	if current.Phase == "Waiting" then
		view.SetClock("...", "Waiting", false)
		return
	end
	local seconds = math.ceil(left)
	local hurry = current.Phase == "Round" and seconds <= 10
	view.SetClock(
		string.format("%d:%02d", seconds // 60, seconds % 60),
		if current.Phase == "Round" then "Round" else "Break",
		hurry
	)
	if seconds ~= lastTick then
		lastTick = seconds
		if seconds > 0 and seconds <= 5 then
			play("BattleTick")
		end
	end
end

local function showMoves()
	local able = canAct()
	local now = os.clock()
	if bracingSince and now - bracingSince >= RULES.Brace.MaxSeconds then
		stopBrace()
	end
	for _, move in MOVES do
		local left = waitFor(move)
		local total = math.max(totals[move] or 0, left)
		totals[move] = total
		local held = move == "Brace" and bracingSince ~= nil
		view.SetMove(move, if total > 0 and not held then left / total else 0, left, held, able)
		local ready = left <= 0
		if ready and wasReady[move] == false then
			if total > 1.5 and able then
				view.FlashMove(move)
				play("BattleReady")
			end
			totals[move] = 0
		end
		wasReady[move] = ready
	end
end

local function headTop(host: Model): Vector3
	local head = host:FindFirstChild("Head")
	local from = if head and head:IsA("BasePart") then head.Position else chest(host)
	return from + Vector3.new(0, 1.5 * Body.Scale(host), 0) -- clear of the houses up there
end

local function showTags(current: BattleState, camera: Camera)
	local where = layout
	if where == nil then
		return
	end
	local free = where.Free
	local tags: { BattleView.Tag } = {}
	local seen = false
	local nearest: Vector3?, nearestDistance = nil, math.huge
	for _, fighter in current.Fighters do
		local host = if fighter.TownId ~= player.UserId then hostOf(fighter.TownId) else nil
		if host == nil then
			continue
		end
		local top = headTop(host)
		local distance = (top - camera.CFrame.Position).Magnitude
		local point, visible = camera:WorldToScreenPoint(top)
		local at = mount.ToLayout(Vector2.new(point.X, point.Y))
		local onScreen = visible and at.X > free.X and at.X < free.X + free.W
		if onScreen then
			seen = true
		elseif distance < nearestDistance and fighter.Status ~= "Down" then
			nearest, nearestDistance = top, distance
		end
		if onScreen and distance < FX.TagStuds then
			table.insert(tags, {
				-- Close giants are taller than the screen: their name stays in view
				At = Vector2.new(
					math.clamp(at.X, free.X + 50, free.X + free.W - 50),
					math.clamp(at.Y, free.Y + 34, free.Y + free.H)
				),
				Name = fighter.Name,
				Share = if fighter.MaxCourage > 0 then fighter.Courage / fighter.MaxCourage else 0,
				Target = fighter.TownId == target,
				Down = fighter.Status == "Down",
			})
		end
	end
	-- Two giants side by side: the second name goes under the first
	table.sort(tags, function(a: BattleView.Tag, b: BattleView.Tag)
		return a.At.Y < b.At.Y
	end)
	for index, tag in tags do
		for before = 1, index - 1 do
			local other = tags[before].At
			if math.abs(other.X - tag.At.X) < TAG_ROOM.X and math.abs(other.Y - tag.At.Y) < TAG_ROOM.Y then
				tag.At = Vector2.new(tag.At.X, other.Y + TAG_ROOM.Y)
			end
		end
	end
	view.SetTags(tags)
	if seen or nearest == nil then
		view.SetSeeker(nil)
	else
		-- Nobody in view: an arrow at the side to turn to
		local side = camera.CFrame:PointToObjectSpace(nearest).X
		view.SetSeeker(
			Vector2.new(if side >= 0 then free.X + free.W - 24 else free.X + 24, free.Y + free.H * 0.5),
			if side >= 0 then 0 else 180
		)
	end
end

local function step()
	local now = os.clock()
	local current, fighter = state, me
	if not fighting or current == nil or fighter == nil then
		return
	end
	local host = hostOf(player.UserId)
	if now - stateAt > FX.StaleSeconds then
		local away = host ~= nil and (chest(host) - ISLE.Center).Magnitude > ISLE.Radius * FX.IsleReach
		if away then
			state, me = nil, nil
			setFighting(false)
			BattleController.StateChanged:Fire(nil)
			return
		end
	end
	if leavingAt and now > leavingAt + FX.LeaveGraceSeconds then
		leavingAt = nil -- it did not work; let the player try again
		view.SetLeaving(false)
	end
	if now >= nextAim then
		nextAim = now + FX.AimSeconds
		target = if host and fighter.Status ~= "Down"
			then (findTarget(host, volleyReach(), RULES.Volley.Range))
			else nil
	end
	local slowed = fighter.SlowUntil > workspace:GetServerTimeNow()
	view.SetCourage(
		fighter.Courage,
		fighter.MaxCourage,
		if slowed then "Frozen feet!" else "Courage",
		if slowed then Theme.Sky else nil
	)
	showClock(current)
	showNotice(fighter, current, host, now)
	showMoves()
	local camera = workspace.CurrentCamera
	if camera then
		showTags(current, camera)
	end
end

-- Keys and gamepad ------------------------------------------------------------------------------------------------

local function moveOf(input: InputObject): BattleMove?
	for move, key in FX.Keys do
		if
			(key.Mouse and input.UserInputType == Enum.UserInputType.MouseButton1)
			or (key.Keyboard and input.KeyCode == key.Keyboard)
			or input.KeyCode == key.Gamepad
		then
			return move
		end
	end
	return nil
end

local function onBegan(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.ButtonB and cardOpen then
		closeCard()
		return
	end
	if processed or not fighting then
		return
	end
	if input.KeyCode == FX.LeavePad then
		if leavingAt == nil then
			local open = view.AskLeave()
			GuiService.SelectedObject = if open then view.LeaveFirst else nil
		end
		return
	end
	local move = moveOf(input)
	if move then
		press(move)
	end
end

local function onEnded(input: InputObject)
	local move = moveOf(input)
	-- A finger on the screen is no mouse button: it has its own keys, which report for themselves.
	if move and fighting then
		release(move)
	end
end

function BattleController:Init(loaded: { [string]: any })
	controllers = loaded
	mount = Screen.Mount("TownBattle", 8, function(width, height, input)
		local place = BattleLayout.Fight(width, height, input == "Touch")
		layout = place
		local hints: { [string]: string }? = nil
		if input ~= "Touch" then
			local texts: { [string]: string } = {}
			for move, key in FX.Keys do
				texts[move] = if input == "Gamepad" then key.PadName else key.KeyName
			end
			hints = texts
		end
		view.Apply(place, width, height, hints)
	end)
	view = BattleView.new(mount.Root, {
		Down = function(move: string)
			press(move :: BattleMove)
		end,
		Up = function(move: string)
			release(move :: BattleMove)
		end,
		Leave = function()
			GuiService.SelectedObject = nil
			BattleController.Leave()
		end,
		CardYes = function()
			local action = cardAction
			closeCard()
			if action then
				action()
			end
		end,
		CardNo = closeCard,
	})
end

function BattleController:Start()
	Remotes.OnClientEvent("BattleState", onState)
	Remotes.OnClientEvent("BattleEvents", onEvents)
	Remotes.OnClientEvent("Notify", function(_text: string, tone: string)
		if tone == "Bad" and not fighting then
			enteringUntil = 0 -- the server said why not; the HUD shows it
		end
	end)
	local builder = controllers.BuildController
	if builder and builder.Opened then
		builder.Opened:Connect(function()
			-- Nobody sits down in a fight
			while fighting and builder.IsOpen() do
				builder.Toggle()
				task.wait(0.3)
			end
		end)
	end
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.WindowFocusReleased:Connect(stopBrace)
	RunService:BindToRenderStep("TownBattle", Enum.RenderPriority.Camera.Value + 2, step)
end

return BattleController
