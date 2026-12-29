--!strict
-- The war modes (WAR.md): starts and ends a run of one of them, steps its war, moves the golems in it and passes on what players
-- order. What a mode is about is in server/Modes/<Id>. One run at a time; an error in it ends the run and nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Battlefield = require(Shared.World.Battlefield)
local FieldConfig = require(Shared.Config.FieldConfig)
local Land = require(Shared.World.Land)
local ModeConfig = require(Shared.Config.ModeConfig)
local RealmConfig = require(Shared.Config.RealmConfig)
local RegionConfig = require(Shared.Config.RegionConfig)
local Remotes = require(Shared.Remotes)
local Validate = require(Shared.Util.Validate)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)
local WarView = require(Shared.WarView)

local FieldBuilder = require(script.Parent.Parent.World.FieldBuilder)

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
export type Now = {
	Id: string?,
	In: boolean,
	Names: { string },
	Open: boolean,
	Field: Battlefield.Spec?, -- the battlefield they fight on
	Fight: number, -- counts the fights of this run
	Going: string?, -- where to, while its ground is still being made
	Night: boolean?,
	Rise: boolean?, -- a fallen golem gets up again
}
-- What stands on the war map of a mode with a map: armies, wagons, kingdoms. In studs of the overworld
export type Token = {
	X: number,
	Z: number,
	Icon: string,
	Color: string, -- of WarConfig.Look.Colors
	Name: string,
	Men: number?,
	Realm: boolean?,
	Share: number?, -- 0..1, how far something is with it
	ToX: number?,
	ToZ: number?,
	Beside: string?, -- the sign it stands at: it is drawn next to that one, so that one sees both
}
export type Battle = {
	Field: Battlefield.Spec,
	Start: ((run: Run) -> ())?,
	Step: ((run: Run, dt: number, events: { WarSim.Event }) -> ())?,
}
export type Run = {
	Id: string,
	Mode: any, -- the table of server/Modes/<Id>
	War: WarSim.War,
	Players: { [Player]: true },
	Clock: number,
	Info: { [string]: any },
	Services: { [string]: any },
	Folder: Folder,
	AddPlayer: (player: Player, team: number, squads: { string }?, options: Options?) -> WarSim.Side,
	Field: Battlefield.Field?,
	Built: FieldBuilder.Built?,
	Rise: boolean, -- golems that are down get up again after a while
	Board: { Tokens: { [string]: Token } }?,
	Battle: (battle: Battle) -> (),
	EndBattle: () -> (),
	Night: (on: boolean) -> (),
	Fighting: Battle?,
	Fight: number,
	Busy: string?, -- a battlefield is being made: nothing moves
	IsNight: boolean?,
	GolemOf: (player: Player) -> WarSim.Body?,
	Say: (text: string, tone: Tone, player: Player?) -> (),
	Tell: (payload: any, player: Player?) -> (),
	Hold: (player: Player, on: boolean) -> (),
	Finish: (finish: Finish) -> (),
}
export type Options = { NoGolem: boolean?, Color: string?, Troops: { [string]: number }? }
type Member = {
	Host: Model?, -- the body it had when we last looked
	Home: CFrame, -- the ground it stood on before
	Body: number?,
	Held: boolean,
	UpAt: number?, -- when it gets up again
	Ready: { [string]: number }, -- when a move can be made again
	Calls: { string }, -- kinds that march out by themselves at the beginning
}
type Blow = { At: number, Side: number, Body: number, Move: string, X: number, Z: number }
type Mode = {
	Field: ((run: Run, player: Player) -> Battlefield.Spec)?,
	Tap: ((run: Run, player: Player, id: string?, x: number, z: number) -> ())?,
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
-- What a mode says to somebody who is just joining: their screen of the war isn't there yet, and would lose it
local early: { [Player]: { { any } } } = {}
local blows: { Blow } = {}
local events: { WarSim.Event } = {} -- for the clients
local ending: Finish? = nil
local endAt = 0 -- of the run's clock: until then everybody still sees the field
local ended = false -- while the run that is there is being taken down
local stateAt, movesAt, waited, boardAt = 0, 0, 0, 0
local stop: (finish: Finish?) -> ()

local function notify(player: Player, text: string, tone: Tone)
	Remotes.FireClient("Notify", player, text, tone)
end

local function tell(player: Player, remote: string, ...: any)
	local waiting = early[player]
	if waiting then
		table.insert(waiting, { remote, ... })
	else
		Remotes.FireClient(remote, player, ...)
	end
end

-- Runs a function of the mode. An error ends the run.
local function call(what: string, fn: any, ...: any): boolean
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
			Field = if run and run.Field then run.Field.Spec else nil,
			Fight = if run then run.Fight else 0,
			Going = if run and run.Busy and (members[player] or run.Players[player]) then run.Busy else nil,
			Night = if run then run.IsNight else nil,
			Rise = if run then run.Rise else nil,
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

local numbersOf: (id: string) -> any

local function newWar(id: string, field: Battlefield.Field?): WarSim.War
	local dice = Random.new()
	return WarSim.New(function(): number
		return dice:NextNumber()
	end, numbersOf(id).Kinds, field)
end

function numbersOf(id: string): any
	local own = Shared.Config.Modes:FindFirstChild(id)
	return if own then (require :: any)(own) else {}
end

local function nameOf(spec: Battlefield.Spec): string
	if spec.Name then
		return spec.Name
	end
	local land: any = spec.Castle or spec.Land
	local realm = if type(land) == "string" then RealmConfig.Realms[land] else nil
	local region = if type(land) == "string" then (RegionConfig.Regions :: any)[land] else nil
	return if realm then realm.Name elseif region then region.Name else "The battlefield"
end

-- Makes the ground, and a war on it. Yields for seconds; false when the run is gone meanwhile
local function makeField(run: Run, spec: Battlefield.Spec): boolean
	local field = Battlefield.New(spec)
	run.Busy = nameOf(spec)
	tellNow()
	local built = FieldBuilder.Build(field)
	if current ~= run then
		built.Destroy()
		return false
	end
	if run.Built then
		run.Built.Destroy()
	end
	run.Built, run.Field, run.Busy = built, field, nil
	run.War = newWar(run.Id, field)
	run.IsNight = spec.Night
	run.Fight += 1
	return true
end

local function newRun(id: string, mode: Mode): Run
	local folder = Instance.new("Folder")
	folder.Name = "War"
	local run: Run = {
		Id = id,
		Mode = mode,
		War = newWar(id),
		Field = nil,
		Built = nil,
		Rise = true,
		Board = nil,
		Fighting = nil,
		Fight = 0,
		Busy = nil,
		IsNight = nil,
		Players = {},
		Clock = 0,
		Info = {},
		Services = services,
		Folder = folder,
	} :: any

	run.AddPlayer = function(player: Player, team: number, squads: { string }?, options: Options?): WarSim.Side
		local member = members[player]
		assert(member, "only players in the run")
		local war = run.War
		local color = if options and options.Color then options.Color else colorFor(run)
		local side = WarSim.AddSide(
			war,
			player.UserId,
			{ Name = player.DisplayName, Team = team, Color = color, Supplies = WarConfig.Supplies.Start }
		)
		local field = run.Field
		if field then
			-- To the others of the team, one beside the other
			local before = -1
			for _, other in war.Sides do
				if other.Team == team and Players:GetPlayerByUserId(other.Id) then
					before += 1
				end
			end
			local start = field.Starts[if team == 2 then 2 else 1]
			local x, z = start.X, start.Z + math.ceil(before / 2) * 62 * (if before % 2 == 0 then 1 else -1)
			local foot = Vector3.new(x, field.HeightAt(x, z), z)
			local body: any = services.BodyService
			body:HoldScale(player, field.Spec.Golem or FieldConfig.Golem, true)
			body:Teleport(player, CFrame.lookAt(foot, Vector3.new(start.LookX, foot.Y, start.LookZ)))
			WarSim.SetTroops(
				war,
				player.UserId,
				if options and options.Troops then options.Troops else WarConfig.Troops
			)
			side.Supplies = nil
			member.Calls = {}
			for _, kind in squads or WarConfig.Start.Squads :: any do
				table.insert(member.Calls, kind)
			end
			squads = {}
		end
		local at = positionOf(player) or Vector3.zero
		if field then
			local start = field.Starts[if team == 2 then 2 else 1]
			at = Vector3.new(start.X, 0, at.Z)
		end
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
				tell(one, "WarSay", text, tone)
			end
		end
	end
	run.Tell = function(payload: any, player: Player?)
		for one in run.Players do
			if player == nil or one == player then
				tell(one, "ModeTold", payload)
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
		if ending == nil then
			ending = finish
			-- On a battlefield one sees how it ends before one is home again
			endAt = if run.Field then run.Clock + FieldConfig.Aftermath else 0
			if run.Field then
				run.Info.Over = finish.Title
				tellNow()
			end
		end
	end
	run.Night = function(on: boolean)
		run.IsNight = on
		workspace:SetAttribute("BattleNight", on)
	end
	run.Battle = function(battle: Battle)
		if run.Busy or run.Field then
			return
		end
		run.Fighting, run.Busy = battle, nameOf(battle.Field)
		task.spawn(function()
			local fine, made: any = pcall(makeField, run, battle.Field)
			if not fine then
				warn(`[ModeService] {id}, its field: {made}`)
				if current == run then
					run.Busy = nil
					ending =
						{ Won = {}, Title = "The war is over", Text = "Something went wrong. Everybody goes home." }
				end
				return
			elseif not made then
				return
			end
			call("Battle.Start", battle.Start, run)
			tellNow()
			sendState(run)
		end)
	end
	run.EndBattle = function()
		if run.Field == nil then
			return
		end
		run.Field, run.Fighting, run.IsNight = nil, nil, nil
		run.War = newWar(id)
		table.clear(blows)
		for player, member in members do
			member.Body, member.UpAt = nil, nil
			member.Calls, member.Ready = {}, {}
			local body: any = services.BodyService
			body:SetSitting(player, false)
			body:SetSpeedShare(player, GOLEM.Speed) -- whoever fell in this fight walks in the next
			body:HoldScale(player, nil, true)
			body:Teleport(player, member.Home)
		end
		if run.Built then
			run.Built.Destroy()
			run.Built = nil
		end
		tellNow()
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
			local run = current
			if run and run.Fight > 0 then
				body:HoldScale(player, nil, true)
			end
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
		Calls = {},
	}
	run.Players[player] = true
	services.BodyService:SetSitting(player, false)
	services.BodyService:SetSpeedShare(player, GOLEM.Speed)
	local mode: Mode = run.Mode
	early[player] = {}
	call("Join", mode.Join, run, player)
	if ending == nil and run.Board == nil and run.War.Sides[player.UserId] == nil then
		run.AddPlayer(player, 1)
	end
	return true
end

-- They are in it: everybody sees it, and they hear what the mode had to say to them
local function welcome(run: Run, player: Player)
	tellNow()
	sendState(run)
	local waiting: { { any } } = early[player] or {}
	early[player] = nil
	for _, words in waiting do
		Remotes.FireClient(words[1], player, table.unpack(words, 2))
	end
end

local function leave(player: Player, quiet: boolean?)
	early[player] = nil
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
	if run.Built then
		run.Built.Destroy()
	end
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
	elseif run.Busy then
		return false, "They are on their way to the battlefield. Try again in a moment."
	elseif many >= config.Most then
		return false, `{config.Name} is full.`
	elseif not enter(run, player) then
		return false, "Your golem is not ready yet."
	end
	welcome(run, player)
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
	current, ending, ended, endAt = run, nil, false, 0
	stateAt, movesAt, waited = 0, 0, 0
	run.Folder.Parent = workspace
	local pick = (mode :: Mode).Field
	if pick then
		local spec: Battlefield.Spec? = nil
		run.Players[player] = true -- so that they see where they are going
		if call("Field", function()
			spec = pick(run, player)
		end) and spec then
			local ground, problem = pcall(makeField, run, spec)
			if not ground then
				warn(`[ModeService] {id}, its field: {problem}`)
			end
		end
		if current ~= run then
			return false, nil
		end
		run.Players[player] = nil
		if run.Field == nil or player.Parent ~= Players or ModeService:Refusal(player) then
			run.Busy = nil
			stop(nil)
			return false, "Something went wrong."
		end
	end
	if call("Start", mode.Start, run) and enter(run, player) then
		welcome(run, player)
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
			member.UpAt = if run.Rise then war.Clock + GOLEM.DownSeconds else math.huge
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
	-- The first soldiers come out without being asked
	for player, member in members do
		local side = war.Sides[player.UserId]
		if side and member.Calls[1] and war.Clock > 1.5 and war.Clock >= side.NextOut then
			WarSim.Recruit(war, side.Id, table.remove(member.Calls, 1) :: string)
		end
	end
	local gate = if war.Gate then war.Bodies[war.Gate] else nil
	if gate and gate.Down and run.Built then
		run.Built.BreakGate()
	end
	-- Whoever moves a golem, a player or a mode, it takes heart again when it is left alone
	-- But not in a battle where whoever falls has fallen: that has to come to an end
	for _, body in war.Bodies do
		if run.Rise and body.Kind == "Golem" and not body.Down and war.Clock - body.HurtAt >= GOLEM.HealAfter then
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
		local share = if run.Field then WarConfig.Line.Blow else 1
		WarSim.Strike(war, blow.Side, x, z, move.Radius, move.Squads * share, "Squads")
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
	local war, battle = run.War, run.Fighting
	if battle then
		call("Battle.Step", battle.Step, run, dt, happened)
	end
	call("Step", mode.Step, run, dt, happened)
	if run.War ~= war then
		return -- that fight is over
	end
	for _, event in happened do
		-- Clients count the men themselves
		if event.Kind ~= "ManLost" then
			table.insert(events, event)
		end
	end
end

local function send(run: Run)
	local board = run.Board
	if board and run.Field == nil then
		boardAt += WarConfig.StepSeconds
		if boardAt >= WarConfig.MovesEvery - 1e-6 then
			boardAt = 0
			for player in run.Players do
				Remotes.FireClient("WarBoard", player, board.Tokens)
			end
		end
	end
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
	elseif run.Busy then
		return -- the ground is still being made
	end
	waited = math.min(waited + dt, WarConfig.StepSeconds * MOST_CATCH_UP)
	while waited >= WarConfig.StepSeconds and (ending == nil or run.Clock < endAt) and not run.Busy do
		waited -= WarConfig.StepSeconds
		local ok: boolean, problem: any = (pcall :: any)(step, run, WarConfig.StepSeconds)
		if not ok then
			warn(`[ModeService] {run.Id}: {problem}`)
			ending = ending
				or { Won = {}, Title = "The war is over", Text = "Something went wrong. Everybody goes home." }
			endAt = 0
		elseif current == run then
			send(run)
		else
			return
		end
	end
	if ending and run.Clock >= endAt then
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

local function readSquads(squads: unknown): { number }?
	if type(squads) ~= "table" then
		return nil
	end
	local chosen: { number } = {}
	for index = 1, WarConfig.Most.SideSquads do
		local one = (squads :: any)[index]
		if one == nil then
			break
		elseif not Validate.Integer(one, 1) then
			return nil
		end
		table.insert(chosen, one)
	end
	return chosen
end

local function onForm(player: Player, squads: unknown, form: unknown)
	local run = current
	local chosen = readSquads(squads)
	if run and members[player] and chosen and run.Field and Validate.Key(form, WarConfig.Forms) then
		WarSim.Form(run.War, player.UserId, chosen, form :: any)
		stateAt = WarConfig.StateEvery
	end
end

local function onTap(player: Player, id: unknown, x: unknown, z: unknown)
	local run = current
	if run == nil or members[player] == nil or run.Field or run.Busy or run.Board == nil then
		return
	elseif not Validate.Number(x, -WORLD, WORLD) or not Validate.Number(z, -WORLD, WORLD) then
		return
	elseif id ~= nil and not (Validate.String(id, 40) and run.Board.Tokens[id :: string]) then
		return
	end
	local mode: Mode = run.Mode
	call("Tap", mode.Tap, run, player, id, x, z)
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
	elseif order ~= "Move" and order ~= "Attack" and order ~= "Defend" and order ~= "Capture" and order ~= "Charge" then
		return
	end
	local chosen = readSquads(squads)
	if chosen == nil then
		return
	end
	local new: WarSim.Order = { Do = order :: any }
	if order == "Charge" then
		-- At whoever is nearest
	elseif kind == nil then
		if not Validate.Number(x, -WORLD, WORLD) or not Validate.Number(z, -WORLD, WORLD) then
			return
		end
		new.X, new.Z = x :: number, z :: number
		local field = run.Field
		if field and not field.IsInside(new.X :: number, new.Z :: number) then
			-- As far as one can go
			local dx, dz = (new.X :: number) - field.X, (new.Z :: number) - field.Z
			local share = field.Radius / math.sqrt(dx * dx + dz * dz)
			new.X, new.Z = field.X + dx * share, field.Z + dz * share
		end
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
	local member = members[player]
	if run == nil or member == nil then
		return
	end
	local side = run.War.Sides[player.UserId]
	if kind == "All" and side and side.Troops then
		-- Everybody who is inside, one squad after the other
		table.clear(member.Calls)
		local room = WarConfig.Most.SideSquads - WarSim.CountSquads(run.War, side.Id)
		for id, men in side.Troops do
			for _ = 1, math.ceil(men / run.War.Kinds[id].Men) do
				table.insert(member.Calls, id)
			end
		end
		table.sort(member.Calls, function(a: string, b: string): boolean
			return run.War.Kinds[a].Order < run.War.Kinds[b].Order
		end)
		while #member.Calls > math.max(0, room) do
			table.remove(member.Calls)
		end
		return
	elseif not Validate.Key(kind, run.War.Kinds) then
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
	Remotes.OnServerEvent("WarForm", onForm)
	Remotes.OnServerEvent("WarTap", onTap)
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
