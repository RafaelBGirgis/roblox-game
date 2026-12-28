--!strict
-- The war modes (WAR.md): starts and ends a run of one of them, steps its war, moves the golems in it and passes on what players
-- order. What a mode is about is in server/Modes/<Id>. One run at a time; an error in it ends the run and nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Land = require(Shared.World.Land)
local ModeConfig = require(Shared.Config.ModeConfig)
local Remotes = require(Shared.Remotes)
local Validate = require(Shared.Util.Validate)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)
local WarView = require(Shared.WarView)

export type Tone = "Info" | "Good" | "Bad"
export type Finish = {
	Won: { [Player]: boolean },
	Title: string,
	Titles: { [Player]: string }?, -- instead of Title, for those who are in it
	Text: string,
	Coins: { [Player]: number }?,
}
export type Result = { Id: string, Won: boolean, Title: string, Text: string, Coins: number }
-- What every client knows of the run; no Id: none
export type Now = { Id: string?, In: boolean, Names: { string }, Open: boolean }
export type Run = {
	Id: string,
	Mode: any, -- the table of server/Modes/<Id>
	War: WarSim.War,
	Players: { [Player]: true },
	Clock: number,
	Info: { [string]: any },
	Services: { [string]: any },
	Folder: Folder,
	AddPlayer: (
		player: Player,
		team: number,
		squads: { string }?,
		options: { NoGolem: boolean?, Color: string? }?
	) -> WarSim.Side,
	GolemOf: (player: Player) -> WarSim.Body?,
	Say: (text: string, tone: Tone, player: Player?) -> (),
	Tell: (payload: any, player: Player?) -> (),
	Hold: (player: Player, on: boolean) -> (),
	Finish: (finish: Finish) -> (),
}
type Member = {
	Host: Model?, -- the body it had when we last looked
	Home: CFrame, -- the ground it stood on before
	Body: number?,
	Held: boolean,
	UpAt: number?, -- when it gets up again
	Ready: { [string]: number }, -- when a move can be made again
}
type Blow = { At: number, Side: number, Body: number, Move: string, X: number, Z: number }
type Mode = {
	Start: ((run: Run) -> ())?,
	Join: ((run: Run, player: Player) -> ())?,
	Leave: ((run: Run, player: Player) -> ())?,
	Step: ((run: Run, dt: number, events: { WarSim.Event }) -> ())?,
	Ask: ((run: Run, player: Player, action: string, a: any, b: any, c: any) -> ())?,
	Stop: ((run: Run) -> ())?,
}

local TRY = "TryMode" -- attribute of workspace, only listened to in Studio
local GOLEM = WarConfig.Golem
local MOST_CATCH_UP = 3 -- steps in one frame
local WORLD = 12000 -- studs; nobody orders anybody further away than that

local ModeService = { Priority = 72 }

local services: { [string]: any } = {}
local current: Run? = nil
local members: { [Player]: Member } = {}
local blows: { Blow } = {}
local events: { WarSim.Event } = {} -- for the clients
local ending: Finish? = nil
local ended = false -- while the run that is there is being taken down
local stateAt, movesAt, waited = 0, 0, 0
local stop: (finish: Finish?) -> ()

local function notify(player: Player, text: string, tone: Tone)
	Remotes.FireClient("Notify", player, text, tone)
end

-- Runs a function of the mode. An error ends the run.
local function call(what: string, fn: ((...any) -> ())?, ...: any): boolean
	if fn == nil then
		return true
	end
	local ok: boolean, problem: any = (xpcall :: any)(fn, function(err: any): string
		return `{err}\n{debug.traceback()}`
	end, ...)
	if not ok then
		local run = current
		warn(`[ModeService] {if run then run.Id else "?"}.{what}: {problem}`)
		if run and not ended then
			ending = { Won = {}, Title = "The war is over", Text = "Something went wrong. Everybody goes home." }
		end
	end
	return ok
end

local function tellNow()
	local run = current
	local names: { string } = {}
	if run then
		for player in run.Players do
			table.insert(names, player.DisplayName)
		end
	end
	for _, player in Players:GetPlayers() do
		local now: Now = {
			Id = if run then run.Id else nil,
			In = run ~= nil and run.Players[player] == true,
			Names = names,
			Open = run ~= nil and ModeConfig[run.Id].Open,
		}
		Remotes.FireClient("ModeState", player, now)
	end
end

local function sendState(run: Run)
	local packed = WarView.Pack(run.War)
	for player in run.Players do
		Remotes.FireClient("WarState", player, packed, run.Clock, run.Info)
	end
end

local function positionOf(player: Player): Vector3?
	local host: Model? = services.BodyService:GetHost(player)
	return if host then services.BodyService:BodyPosition(host) else nil
end

-- Why this player can't be in a war now, in words for them; nil when they can.
function ModeService:Refusal(player: Player): string?
	local body: any, deep: any, battle: any = services.BodyService, services.DeepService, services.BattleService
	local inside: any = services.InsideService
	local host: Model? = body:GetHost(player)
	local humanoid = if host then host:FindFirstChildOfClass("Humanoid") else nil
	if host == nil or services.TownService:GetState(player.UserId) == nil or (humanoid and humanoid.Health <= 0) then
		return "Your golem is not ready yet."
	elseif members[player] then
		return "You are in a war already."
	elseif deep and deep:IsDeep(player) then
		return "Come up from the Deep first."
	elseif battle and battle:IsFighting(player.UserId) then
		return "Finish your fight first."
	elseif inside and inside:IsInside(player) then
		return "Come out of your golem first."
	end
	return nil
end

function ModeService:IsIn(player: Player): boolean
	return members[player] ~= nil
end

function ModeService:Now(): Run?
	return current
end

-- Coins and goods for the town itself. The one way in which a war changes a town.
function ModeService:Reward(player: Player, coins: number, goods: { [string]: number }?): number
	local paid = if Validate.Number(coins, 0) then math.floor(math.min(coins, WarConfig.MostCoins)) else 0
	if paid > 0 then
		services.TownService:Pay(player, paid)
	end
	if goods then
		services.TownService:Deposit(player, goods)
	end
	return paid
end

local function colorFor(run: Run): string
	for _, color in WarConfig.PlayerColors do
		local free = true
		for _, side in run.War.Sides do
			free = free and side.Color ~= color
		end
		if free then
			return color
		end
	end
	return WarConfig.PlayerColors[1]
end

local function newRun(id: string, mode: Mode): Run
	local own = Shared.Config.Modes:FindFirstChild(id)
	local numbers: any = if own then (require :: any)(own) else {}
	local dice = Random.new()
	local folder = Instance.new("Folder")
	folder.Name = "War"
	local run: Run = {
		Id = id,
		Mode = mode,
		War = WarSim.New(function(): number
			return dice:NextNumber()
		end, numbers.Kinds),
		Players = {},
		Clock = 0,
		Info = {},
		Services = services,
		Folder = folder,
	} :: any

	run.AddPlayer = function(
		player: Player,
		team: number,
		squads: { string }?,
		options: { NoGolem: boolean?, Color: string? }?
	): WarSim.Side
		local member = members[player]
		assert(member, "only players in the run")
		local war = run.War
		local color = if options and options.Color then options.Color else colorFor(run)
		local side = WarSim.AddSide(
			war,
			player.UserId,
			{ Name = player.DisplayName, Team = team, Color = color, Supplies = WarConfig.Supplies.Start }
		)
		local at = positionOf(player) or Vector3.zero
		if not (options and options.NoGolem) then
			local body = WarSim.AddBody(war, {
				Side = side.Id,
				Kind = "Golem",
				Name = player.DisplayName,
				X = at.X,
				Z = at.Z,
				Radius = GOLEM.Radius,
				Health = GOLEM.Health,
				Tag = player.UserId,
			})
			member.Body = if body then body.Id else nil
		end
		local list = squads or WarConfig.Start.Squads
		for index, kind in list do
			local turn = index / #list * math.pi * 2
			local out = WarConfig.Start.Out
			WarSim.AddSquad(war, side.Id, kind, at.X + math.cos(turn) * out, at.Z + math.sin(turn) * out)
		end
		return side
	end
	run.GolemOf = function(player: Player): WarSim.Body?
		local member = members[player]
		return if member and member.Body then run.War.Bodies[member.Body] else nil
	end
	run.Say = function(text: string, tone: Tone, player: Player?)
		for one in run.Players do
			if player == nil or one == player then
				Remotes.FireClient("WarSay", one, text, tone)
			end
		end
	end
	run.Tell = function(payload: any, player: Player?)
		for one in run.Players do
			if player == nil or one == player then
				Remotes.FireClient("ModeTold", one, payload)
			end
		end
	end
	run.Hold = function(player: Player, on: boolean)
		local member = members[player]
		local body = run.GolemOf(player)
		if member then
			member.Held = on
		end
		if body then
			body.Safe = on
		end
	end
	run.Finish = function(finish: Finish)
		ending = ending or finish
	end
	return run
end

-- The golem is an ordinary one again, where it stood before
local function release(player: Player, member: Member)
	local body: any = services.BodyService
	local ok, problem = pcall(function()
		body:SetSitting(player, false)
		body:SetSpeedShare(player, 1)
		if player.Parent == Players then
			body:Teleport(player, member.Home)
		end
	end)
	if not ok then
		warn(`[ModeService] {player.Name} going home: {problem}`)
	end
end

local function enter(run: Run, player: Player): boolean
	local host: Model? = services.BodyService:GetHost(player)
	local at = positionOf(player)
	if host == nil or at == nil then
		return false
	end
	local look: Vector3 = services.BodyService:Look(player)
	local ground = Vector3.new(at.X, Land.TravelAt(at.X, at.Z), at.Z)
	members[player] = {
		Host = host,
		Home = CFrame.lookAt(ground, ground + look),
		Body = nil,
		Held = false,
		UpAt = nil,
		Ready = {},
	}
	run.Players[player] = true
	services.BodyService:SetSitting(player, false)
	services.BodyService:SetSpeedShare(player, GOLEM.Speed)
	local mode: Mode = run.Mode
	call("Join", mode.Join, run, player)
	if ending == nil and run.War.Sides[player.UserId] == nil then
		run.AddPlayer(player, 1)
	end
	return true
end

local function leave(player: Player, quiet: boolean?)
	local run, member = current, members[player]
	if run == nil or member == nil then
		return
	end
	members[player] = nil
	run.Players[player] = nil
	WarSim.RemoveSide(run.War, player.UserId)
	release(player, member)
	if quiet then
		return
	end
	local mode: Mode = run.Mode
	call("Leave", mode.Leave, run, player)
	if next(run.Players) == nil then
		stop(nil)
	else
		tellNow()
	end
end

-- Ends the run that is there. With `finish` everybody sees how it went.
function stop(finish: Finish?)
	local run = current
	if run == nil or ended then
		return
	end
	ended = true
	local mode: Mode = run.Mode
	local results: { [Player]: Result } = {}
	if finish then
		for player in run.Players do
			local coins = if finish.Coins then finish.Coins[player] or 0 else 0
			results[player] = {
				Id = run.Id,
				Won = finish.Won[player] == true,
				Title = if finish.Titles then finish.Titles[player] or finish.Title else finish.Title,
				Text = finish.Text,
				Coins = ModeService:Reward(player, coins),
			}
		end
	end
	call("Stop", mode.Stop, run)
	for player in table.clone(run.Players) do
		leave(player, true)
	end
	run.Folder:Destroy()
	current, ending, ended = nil, nil, false
	table.clear(blows)
	table.clear(events)
	tellNow()
	for player, result in results do
		Remotes.FireClient("WarResult", player, result)
	end
end

local function mayPlay(player: Player, id: string, free: boolean): string?
	local reason = ModeService:Refusal(player)
	if reason or free then
		return reason
	end
	local state: any = services.TownService:GetState(player.UserId)
	local people = ModeConfig[id].People
	local all = RunService:IsStudio() and workspace:GetAttribute("OpenAllPlaces") == true
	if state.MostPeople < people and not all then
		return `{ModeConfig[id].Name} opens when {people} people live on you.`
	end
	return nil
end

local function join(player: Player, free: boolean): (boolean, string?)
	local run = current
	if run == nil then
		return false, "There is no war now."
	end
	local config = ModeConfig[run.Id]
	local many = 0
	for _ in run.Players do
		many += 1
	end
	local reason = mayPlay(player, run.Id, free)
	if reason then
		return false, reason
	elseif not config.Open and not free then
		return false, `{config.Name} is under way. Wait until it is over.`
	elseif many >= config.Most then
		return false, `{config.Name} is full.`
	elseif not enter(run, player) then
		return false, "Your golem is not ready yet."
	end
	tellNow()
	sendState(run)
	return true, nil
end

local function start(player: Player, id: string, free: boolean): (boolean, string?)
	local config = ModeConfig[id]
	if config == nil or not config.On then
		return false, "Nobody plays that here."
	elseif current then
		if current.Id == id then
			return join(player, free)
		end
		return false, `{ModeConfig[current.Id].Name} is under way. Wait until it is over.`
	end
	local reason = mayPlay(player, id, free)
	if reason then
		return false, reason
	end
	local module = script.Parent.Parent.Modes:FindFirstChild(id)
	if module == nil then
		return false, "Nobody plays that here."
	end
	local ok, mode = pcall(require :: any, module)
	if not ok then
		warn(`[ModeService] {id} does not load: {mode}`)
		return false, "Something went wrong."
	end
	local made, run = pcall(newRun, id, mode)
	if not made then
		warn(`[ModeService] {id} does not start: {run}`)
		return false, "Something went wrong."
	end
	current, ending, ended = run, nil, false
	stateAt, movesAt, waited = 0, 0, 0
	run.Folder.Parent = workspace
	if call("Start", mode.Start, run) and enter(run, player) then
		tellNow()
		sendState(run)
		return true, nil
	end
	stop(nil)
	return false, "Something went wrong."
end

-- Starts a mode for this player, or joins it when it runs already. Says why not.
function ModeService:Go(player: Player, id: string): (boolean, string?)
	return start(player, id, false)
end

function ModeService:Join(player: Player): (boolean, string?)
	return join(player, false)
end

function ModeService:Leave(player: Player)
	leave(player)
end

-- Golems -----------------------------------------------------------------------------------------------------------------

local function moveGolems(run: Run)
	local war = run.War
	for player, member in members do
		local body = if member.Body then war.Bodies[member.Body] else nil
		if body == nil then
			continue
		end
		local host: Model? = services.BodyService:GetHost(player)
		if host and host ~= member.Host then
			-- A new body knows nothing of the war
			member.Host = host
			services.BodyService:SetSpeedShare(player, if body.Down then 0 else GOLEM.Speed)
			services.BodyService:SetSitting(player, body.Down)
		end
		local at = positionOf(player)
		if at and not member.Held then
			WarSim.MoveBody(war, body.Id, at.X, at.Z)
		end
		if body.Down and member.UpAt == nil then
			member.UpAt = war.Clock + GOLEM.DownSeconds
			services.BodyService:SetSpeedShare(player, 0)
			services.BodyService:SetSitting(player, true)
		elseif member.UpAt and (war.Clock >= member.UpAt or not body.Down) then
			member.UpAt = nil
			services.BodyService:SetSitting(player, false)
			services.BodyService:SetSpeedShare(player, GOLEM.Speed)
			if body.Down then
				WarSim.RaiseBody(war, body.Id, body.Most * GOLEM.UpShare)
			end
		end
	end
	-- Whoever moves a golem, a player or a mode, it takes heart again when it is left alone
	for _, body in war.Bodies do
		if body.Kind == "Golem" and not body.Down and war.Clock - body.HurtAt >= GOLEM.HealAfter then
			body.Health = math.min(body.Most, body.Health + GOLEM.HealPerSecond * WarConfig.StepSeconds)
		end
	end
end

local function strikeBlows(run: Run)
	local war = run.War
	for index = #blows, 1, -1 do
		local blow = blows[index]
		if war.Clock < blow.At then
			continue
		end
		table.remove(blows, index)
		local body, move = war.Bodies[blow.Body], (GOLEM.Moves :: any)[blow.Move]
		if body == nil or body.Down or war.Sides[blow.Side] == nil then
			continue
		end
		local x, z = blow.X, blow.Z
		if blow.Move == "Stomp" then
			x, z = body.X, body.Z
		end
		local before = #war.Events
		WarSim.Strike(war, blow.Side, x, z, move.Radius, move.Squads, "Squads")
		WarSim.Strike(war, blow.Side, x, z, move.Radius, move.Bodies, "Bodies")
		for at = #war.Events, before + 1, -1 do
			if war.Events[at].Kind == "Struck" then
				table.remove(war.Events, at)
			end
		end
		table.insert(war.Events, {
			Kind = blow.Move,
			Side = blow.Side,
			Body = blow.Body,
			X = x,
			Z = z,
			Amount = move.Radius,
		})
	end
end

-- A golem winds up for Stomp or Throw. Also for golems that a mode leads: `ready` is where their pauses are kept.
function ModeService:Strike(bodyId: number, move: string, x: number, z: number, ready: { [string]: number }): boolean
	local run = current
	local body = if run then run.War.Bodies[bodyId] else nil
	local what = (GOLEM.Moves :: any)[move]
	if run == nil or body == nil or what == nil or body.Down or body.Safe then
		return false
	end
	local war = run.War
	if war.Clock < (ready[move] or 0) then
		return false
	end
	ready[move] = war.Clock + what.Cooldown
	local dx, dz = x - body.X, z - body.Z
	local far = math.sqrt(dx * dx + dz * dz)
	if far > what.Range then
		local share = what.Range / far
		x, z = body.X + dx * share, body.Z + dz * share
	end
	table.insert(blows, { At = war.Clock + what.WindUp, Side = body.Side, Body = bodyId, Move = move, X = x, Z = z })
	table.insert(war.Events, {
		Kind = `Wind{move}`,
		Side = body.Side,
		Body = bodyId,
		X = x,
		Z = z,
		Amount = what.Radius,
	})
	return true
end

-- Steps ------------------------------------------------------------------------------------------------------------------

local function step(run: Run, dt: number)
	run.Clock += dt
	moveGolems(run)
	strikeBlows(run)
	local happened = WarSim.Step(run.War, dt)
	local mode: Mode = run.Mode
	call("Step", mode.Step, run, dt, happened)
	for _, event in happened do
		table.insert(events, event)
	end
end

local function send(run: Run)
	movesAt += WarConfig.StepSeconds
	stateAt += WarConfig.StepSeconds
	-- Something was born, lost or taken: that can't wait for the next state
	local whole = stateAt >= WarConfig.StateEvery - 1e-6
	for _, event in events do
		whole = whole or event.Kind ~= "Struck"
	end
	if whole then
		stateAt = 0
		sendState(run)
	end
	if movesAt >= WarConfig.MovesEvery - 1e-6 then
		movesAt = 0
		local moves = WarView.PackMoves(run.War)
		for player in run.Players do
			Remotes.FireClient("WarMoves", player, moves)
		end
	end
	if #events > 0 then
		for player in run.Players do
			Remotes.FireClient("WarEvents", player, events)
		end
		events = {}
	end
end

-- One frame of the server
function ModeService:Beat(dt: number)
	local run = current
	if run == nil then
		return
	end
	waited = math.min(waited + dt, WarConfig.StepSeconds * MOST_CATCH_UP)
	while waited >= WarConfig.StepSeconds and ending == nil do
		waited -= WarConfig.StepSeconds
		local ok: boolean, problem: any = (pcall :: any)(step, run, WarConfig.StepSeconds)
		if not ok then
			warn(`[ModeService] {run.Id}: {problem}`)
			ending = { Won = {}, Title = "The war is over", Text = "Something went wrong. Everybody goes home." }
		elseif current == run then
			send(run)
		else
			return
		end
	end
	if ending then
		stop(ending)
	end
end

-- What clients ask for ---------------------------------------------------------------------------------------------------

local function onGo(player: Player, id: unknown)
	if not Validate.Key(id, ModeConfig :: any) then
		return
	end
	local ok, reason = start(player, id :: string, false)
	if not ok and reason then
		notify(player, reason, "Bad")
	end
end

local function onOrder(
	player: Player,
	order: unknown,
	squads: unknown,
	x: unknown,
	z: unknown,
	kind: unknown,
	id: unknown
)
	local run = current
	if run == nil or members[player] == nil or type(squads) ~= "table" then
		return
	elseif order ~= "Move" and order ~= "Attack" and order ~= "Defend" and order ~= "Capture" then
		return
	end
	local chosen: { number } = {}
	for index = 1, WarConfig.Most.SideSquads do
		local one = (squads :: any)[index]
		if one == nil then
			break
		elseif not Validate.Integer(one, 1) then
			return
		end
		table.insert(chosen, one)
	end
	local new: WarSim.Order = { Do = order :: any }
	if kind == nil then
		if not Validate.Number(x, -WORLD, WORLD) or not Validate.Number(z, -WORLD, WORLD) then
			return
		end
		new.X, new.Z = x :: number, z :: number
	elseif kind == "Place" then
		if not Validate.String(id, 40) then
			return
		end
		new.Place = id :: string
	elseif kind == "Squad" or kind == "Body" then
		if not Validate.Integer(id, 1) then
			return
		end
		if kind == "Squad" then
			new.Squad = id :: number
		else
			new.Body = id :: number
		end
	else
		return
	end
	local many, reason = WarSim.Order(run.War, player.UserId, chosen, new)
	if many == 0 and reason then
		run.Say(reason, "Bad", player)
	end
	stateAt = WarConfig.StateEvery -- the answer is on its way with the next step
end

local function onRecruit(player: Player, kind: unknown)
	local run = current
	if run == nil or members[player] == nil or not Validate.Key(kind, run.War.Kinds) then
		return
	end
	local squad, reason = WarSim.Recruit(run.War, player.UserId, kind :: string)
	if squad == nil and reason then
		run.Say(reason, "Bad", player)
	end
end

local function onMove(player: Player, move: unknown, x: unknown, z: unknown)
	local member = members[player]
	if
		member
		and member.Body
		and not member.Held
		and Validate.Key(move, GOLEM.Moves :: any)
		and Validate.Number(x, -WORLD, WORLD)
		and Validate.Number(z, -WORLD, WORLD)
	then
		ModeService:Strike(member.Body, move :: string, x :: number, z :: number, member.Ready)
	end
end

local function onAsk(player: Player, action: unknown, a: unknown, b: unknown, c: unknown)
	local run = current
	if run == nil or members[player] == nil or not Validate.String(action, 40) then
		return
	end
	for _, value in { a, b, c } :: { unknown } do
		if not (Validate.Number(value) or Validate.String(value, 40)) then
			return
		end
	end
	local mode: Mode = run.Mode
	call("Ask", mode.Ask, run, player, action, a, b, c)
end

local function listenToStudio()
	local function read()
		local id = workspace:GetAttribute(TRY)
		if type(id) ~= "string" then
			return
		elseif id == "" then
			stop(nil)
			return
		end
		for _, player in Players:GetPlayers() do
			if not members[player] then
				local ok, reason = start(player, id, true)
				if not ok then
					warn(`[ModeService] {TRY} {id}, {player.Name}: {reason}`)
				end
			end
		end
	end
	workspace:GetAttributeChangedSignal(TRY):Connect(read)
end

function ModeService:Init(loaded: { [string]: any })
	services = loaded
end

function ModeService:Start()
	Remotes.OnServerEvent("ModeGo", onGo)
	Remotes.OnServerEvent("ModeLeave", function(player: Player)
		leave(player)
	end)
	Remotes.OnServerEvent("ModeAsk", onAsk)
	Remotes.OnServerEvent("WarOrder", onOrder)
	Remotes.OnServerEvent("WarRecruit", onRecruit)
	Remotes.OnServerEvent("WarMove", onMove)
	Players.PlayerAdded:Connect(tellNow)
	Players.PlayerRemoving:Connect(function(player: Player)
		leave(player)
	end)
	if RunService:IsStudio() then
		listenToStudio()
	end
	RunService.Heartbeat:Connect(function(dt: number)
		ModeService:Beat(dt)
	end)
end

return ModeService
