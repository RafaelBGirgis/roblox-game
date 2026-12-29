--!strict
-- The war modes on this player's side (WAR.md): the sheet they start from, the war's screen, map and picture, and what a tap in the
-- world or on the map tells the squads. What is special about a mode is in client/Modes/<Id>. The server has the last word.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AboveMath = require(Shared.AboveMath)
local Battlefield = require(Shared.World.Battlefield)
local FieldConfig = require(Shared.Config.FieldConfig)
local GolemLead = require(Shared.GolemLead)
local Land = require(Shared.World.Land)
local ModeConfig = require(Shared.Config.ModeConfig)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local WarConfig = require(Shared.Config.WarConfig)
local WarView = require(Shared.WarView)

local Client = script.Parent.Parent
local Feel = require(Client:WaitForChild("Ui").Feel)
local Screen = require(Client.Ui.Screen)
local Settings = require(Client.Ui.Settings)
local Theme = require(Client.Ui.Theme)
local AboveView = require(Client:WaitForChild("War").AboveView)
local WarBoard = require(Client:WaitForChild("War").WarBoard)
local WarCover = require(Client.War.WarCover)
local WarField = require(Client:WaitForChild("War").WarField)
local WarMap = require(Client.War.WarMap)
local WarScreen = require(Client.War.WarScreen)
local WarSheets = require(Client.War.WarSheets)

export type Mark = { Id: string, X: number, Z: number, Icon: string, Color: Color3, Text: string? }
export type Kit = {
	Folder: Folder,
	Root: Frame,
	War: WarView.View,
	Info: { [string]: any },
	Me: number,
	Field: Battlefield.Field?, -- the battlefield they are on
	Goal: (text: string, share: number?) -> (),
	Clock: (seconds: number?) -> (),
	Say: (text: string, tone: WarScreen.Tone) -> (),
	Marks: (list: { Mark }) -> (),
	Hint: (text: string?) -> (),
	Notes: (notes: { [string]: { Text: string, Color: Color3 } }) -> (),
	BodyAt: (id: number) -> CFrame?,
	MenAt: (squad: number) -> { CFrame },
	ColorOf: (side: number) -> Color3,
	Free: () -> { X: number, Y: number, W: number, H: number },
	Ask: (action: string, a: (number | string)?, b: (number | string)?, c: (number | string)?) -> (),
	Keys: (list: { WarScreen.ModeKey }, onPress: (id: string) -> (), hideMoves: boolean?) -> (),
	Camera: (fn: ((dt: number) -> CFrame?)?) -> (),
	Controllers: { [string]: any },
}
type Run = {
	Id: string,
	Mode: any,
	Kit: Kit,
	Field: any,
	Battle: Battlefield.Field?,
	Fight: number, -- which of the run's fights
	View: WarView.View,
	Kinds: { [string]: WarConfig.Kind },
	Marks: { Mark },
	ClockEnd: number?, -- os.clock when it is over
	Ready: { [string]: number },
	Camera: ((dt: number) -> CFrame?)?,
	Broken: boolean,
	Above: any, -- the picture and the hand of a battle seen from above (War/AboveView), or nil
	Lead: any, -- and the golem as a piece (War/GolemLead)
}
-- What a tap is about
type Target = { Kind: "Ground" | "Squad" | "Body" | "Place", X: number, Z: number, Id: (number | string)? }

local BATTLE = "Battle" -- the row that leads to Battle Isle
local MOVES: { [string]: { Radius: number, Cooldown: number, Range: number } } = WarConfig.Golem.Moves :: any
-- Ranks on a battlefield, and which comes next
local FORMS: { [string]: { Name: string, Next: string, Say: string } } = {
	Line = { Name = "In line", Next = "Wall", Say = "In line!" },
	Wall = { Name = "Close", Next = "Loose", Say = "Close ranks! Arrows hurt less, but they are slow." },
	Loose = { Name = "Wide", Next = "Line", Say = "Spread out! Rocks and stomps hurt less." },
}
local FINGER = 40 -- pixels round a squad or a golem that are still about it
local FAR = 6000
local CAMERA_STEP = "WarCamera"

local ModeController = {
	Priority = 45,
	Changed = Signal.new(), -- (on: boolean)
}

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local screen: any = nil
local map: any = nil
local sheets: any = nil
local cover: any = nil
local board: any = nil
local rootOfMode: Frame
local mount: Screen.Mount
local run: Run? = nil
local now: any = { In = false, Names = {}, Open = false } -- ModeService.Now
local chosen: { [number]: boolean } = {}
local known: { [number]: boolean } = {} -- squads we have seen
local golemChosen = false -- only in a battle seen from above
local aimIn = 0
local callRow = false -- there too: who waits inside stands where the squads were
local callable: { string } = {} -- and these are the kinds
local clicked: { Id: number, At: number }? = nil -- the last click on a squad there
local mapOpen = false
local boardOpen = false -- the war map of a mode that has one
local slowIn = 0
local unseen: { Text: string, Tone: WarScreen.Tone }? = nil -- said while one was on the way to a battlefield

local function play(name: string)
	local sounds: any = controllers.SoundController
	if sounds then
		sounds.Play(name)
	end
end

local function say(text: string, tone: WarScreen.Tone)
	if cover.IsShown() then
		unseen = { Text = text, Tone = tone }
	else
		screen.Say(text, tone)
	end
	if mapOpen and tone == "Bad" then
		play("No")
	end
end

-- Runs a function of the mode; one that fails is not called again, and the war goes on without it.
local function call(name: string, ...: any)
	local current = run
	local fn = if current and not current.Broken then current.Mode[name] else nil
	if current and fn then
		local ok: boolean, problem: any = (pcall :: any)(fn, current.Kit, ...)
		if not ok then
			current.Broken = true
			warn(`[ModeController] {current.Id}.{name}: {problem}`)
		end
	end
end

function ModeController.IsOn(): boolean
	return run ~= nil
end

function ModeController.Message(text: string, tone: string)
	say(text, if tone == "Good" or tone == "Bad" then tone else "Info")
end

-- Squads -----------------------------------------------------------------------------------------------------------------

local function mine(): { WarView.Squad }
	local current = run
	local list: { WarView.Squad } = {}
	if current then
		for _, squad in current.View.Squads do
			if squad.Side == player.UserId then
				table.insert(list, squad)
			end
		end
	end
	table.sort(list, function(a: WarView.Squad, b: WarView.Squad): boolean
		return a.Id < b.Id
	end)
	return list
end

local function picked(): { number }
	local list: { number } = {}
	for _, squad in mine() do
		if chosen[squad.Id] and #list < WarConfig.Most.SideSquads then
			table.insert(list, squad.Id)
		end
	end
	return list
end

local function lookOf(kind: string): string
	local current = run
	local what = if current then current.Kinds[kind] else nil
	return if what then what.Look else "Spears"
end

-- The ranks of the first squad that is chosen
local function formNow(): string
	local current, first = run, picked()[1]
	local squad = if current and first then current.View.Squads[first] else nil
	return if squad and FORMS[squad.Form] then squad.Form else "Line"
end

local function showSquads()
	local current = run
	if current == nil then
		return
	end
	local chips: { WarScreen.Chip } = {}
	for _, squad in mine() do
		table.insert(chips, {
			Id = squad.Id,
			Look = lookOf(squad.Kind),
			Men = squad.Men,
			Share = squad.Men / squad.Most,
			Chosen = chosen[squad.Id] == true,
			Fighting = squad.Fighting == true,
		})
	end
	screen.SetSquads(chips)
	if current.Battle then
		screen.SetForm(FORMS[formNow()].Name)
	end
	screen.SetGolem(golemChosen)
	map.SetSquads(chips)
	current.Field.SetChosen(chosen, golemChosen)
end

local function chooseAll()
	table.clear(chosen)
	for _, squad in mine() do
		chosen[squad.Id] = true
	end
	showSquads()
end

local function toggle(id: number)
	-- The first tap takes only this one, further taps add others
	if #picked() == #mine() and #mine() > 1 then
		table.clear(chosen)
		chosen[id] = true
	elseif chosen[id] then
		chosen[id] = nil
	else
		chosen[id] = true
	end
	showSquads()
end

-- Orders -----------------------------------------------------------------------------------------------------------------

local function golemOf(side: number): WarView.Body?
	local current = run
	if current == nil then
		return nil
	end
	for _, body in current.View.Bodies do
		if body.Side == side and body.Kind == "Golem" then
			return body
		end
	end
	return nil
end

local function send(order: string, x: number?, z: number?, kind: string?, id: (number | string)?, color: Color3)
	local current = run
	local list = picked()
	if current == nil then
		return
	elseif #list == 0 then
		if not golemChosen then
			say("Choose a squad first.", "Bad")
		end
		return
	end
	Remotes.FireServer("WarOrder", order, list, x, z, kind, id)
	Feel.Buzz("Tap")
	play("Pick")
	if x and z then
		current.Field.Mark(x, z, color)
	end
end

local function command(target: Target)
	local current = run
	if current == nil then
		return
	end
	local view = current.View
	if target.Kind == "Squad" then
		local squad = view.Squads[target.Id :: number]
		if squad == nil then
			return
		elseif squad.Side == player.UserId then
			table.clear(chosen)
			chosen[squad.Id] = true
			play("Pick")
			showSquads()
		elseif WarView.Enemies(view, player.UserId, squad.Side) then
			send("Attack", target.X, target.Z, "Squad", squad.Id, Theme.Berry)
		else
			send("Move", target.X, target.Z, nil, nil, Theme.Leaf)
		end
	elseif target.Kind == "Body" then
		local body = view.Bodies[target.Id :: number]
		if body == nil then
			return
		elseif WarView.Enemies(view, player.UserId, body.Side) then
			send("Attack", target.X, target.Z, "Body", body.Id, Theme.Berry)
		else
			send("Defend", target.X, target.Z, "Body", body.Id, Theme.Leaf)
		end
	elseif target.Kind == "Place" then
		local place = view.Places[target.Id :: string]
		if place == nil then
			return
		elseif WarView.Enemies(view, player.UserId, place.Owner) then
			send("Capture", place.X, place.Z, "Place", place.Id, Theme.Berry)
			if #picked() > 0 then
				screen.Say(`To {place.Name}!`, "Info")
			end
		else
			send("Defend", place.X, place.Z, "Place", place.Id, Theme.Leaf)
		end
	else
		send("Move", target.X, target.Z, nil, nil, Theme.Leaf)
	end
end

local function follow()
	local body = golemOf(player.UserId)
	if body then
		send("Defend", nil, nil, "Body", body.Id, Theme.Leaf)
		if #picked() > 0 then
			screen.Say("They stay with your golem.", "Info")
		end
	end
end

local function charge()
	local current = run
	if current and current.Battle then
		send("Charge", nil, nil, nil, nil, Theme.Berry)
		if #picked() > 0 then
			screen.Say("Charge!", "Info")
		end
	end
end

local function changeForm()
	local current, list = run, picked()
	if current == nil or current.Battle == nil then
		return
	elseif #list == 0 then
		say("Choose a squad first.", "Bad")
		return
	end
	local new = FORMS[formNow()].Next
	Remotes.FireServer("WarForm", list, new)
	for _, id in list do
		current.View.Squads[id].Form = new -- the server says the same in a moment
	end
	play("Pick")
	screen.Say(FORMS[new].Say, "Info")
	screen.SetForm(FORMS[new].Name)
end

local function hold()
	local current = run
	if current == nil then
		return
	end
	-- Each where it stands
	for _, id in picked() do
		local squad = current.View.Squads[id]
		Remotes.FireServer("WarOrder", "Defend", { id }, squad.X, squad.Z)
	end
	play("Pick")
end

-- What is there, on the ground
local function groundTarget(x: number, z: number, reach: number, squadsToo: boolean): Target
	local current = run :: Run
	local best: Target = { Kind = "Ground", X = x, Z = z }
	local least = math.huge
	if squadsToo then
		for id, body in current.View.Bodies do
			local far = math.sqrt((body.X - x) ^ 2 + (body.Z - z) ^ 2) - body.Radius
			if far < reach and far < least and not body.Safe then
				best, least = { Kind = "Body", X = body.X, Z = body.Z, Id = id }, far
			end
		end
		for id, squad in current.View.Squads do
			-- Our own squads are chosen from the bar: on the map they would only be in the way
			local far = math.sqrt((squad.X - x) ^ 2 + (squad.Z - z) ^ 2)
			if far < reach and far < least and WarView.Enemies(current.View, player.UserId, squad.Side) then
				best, least = { Kind = "Squad", X = squad.X, Z = squad.Z, Id = id }, far
			end
		end
	end
	for id, place in current.View.Places do
		local far = math.sqrt((place.X - x) ^ 2 + (place.Z - z) ^ 2) - place.Radius
		-- Who stands in a ring is there because of it
		if far < (if squadsToo then reach else 0) then
			return { Kind = "Place", X = place.X, Z = place.Z, Id = id }
		end
	end
	return best :: any
end

-- What is under a point of the screen, from the corner of the window
local function screenTarget(at: Vector2): Target?
	local current, camera = run, workspace.CurrentCamera :: Camera?
	if current == nil or camera == nil then
		return nil
	end
	local best: Target?, least = nil, math.huge
	local function try(kind: "Squad" | "Body", id: number, place: Vector3, tall: number, wide: number)
		local seen, inView = camera:WorldToViewportPoint(place + Vector3.new(0, tall / 2, 0))
		if not inView or seen.Z <= 0 then
			return
		end
		local perStud = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * seen.Z)
		local dx = math.max(0, math.abs(seen.X - at.X) - wide * perStud)
		local dy = math.max(0, math.abs(seen.Y - at.Y) - tall / 2 * perStud)
		local far = math.sqrt(dx * dx + dy * dy)
		-- Little men before the golem behind them
		if far < FINGER and far + (if kind == "Body" then 12 else 0) < least then
			best = { Kind = kind, X = place.X, Z = place.Z, Id = id }
			least = far + (if kind == "Body" then 12 else 0)
		end
	end
	for id in current.View.Squads do
		local place = current.Field.SquadAt(id)
		if place then
			try("Squad", id, place, 10, 7)
		end
	end
	for id, body in current.View.Bodies do
		local place = current.Field.BodyAt(id)
		if place and body.Side ~= player.UserId and not body.Safe then
			try("Body", id, place.Position, body.Radius * 2.4, body.Radius * 0.6)
		end
	end
	if best then
		return best
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged("TownHost")
	local hit = workspace:Raycast(ray.Origin, ray.Direction * FAR, params)
	local spot: Vector3
	if hit then
		spot = hit.Position
	elseif ray.Direction.Y < -0.02 then
		-- Where nothing is loaded yet: the height of the sea will do
		spot = ray.Origin - ray.Direction * (ray.Origin.Y / ray.Direction.Y)
	else
		return nil
	end
	local battle = current.Battle
	local ours = if battle then Battlefield.IsThere(spot.X, spot.Z) else Land.IsInside(spot.X, spot.Z)
	if not ours then
		return nil
	end
	return groundTarget(spot.X, spot.Z, 0, false)
end

-- A battle seen from above (WAR.md) ----------------------------------------------------------------------------------------

local HAND, POINTER = 30, 12 -- pixels round somebody that still mean them, for a finger and for the mouse

local function studsOf(pixels: number): number
	local current = run
	local camera = workspace.CurrentCamera :: Camera?
	return if current
			and current.Above
			and camera
		then pixels * AboveMath.PerPixel(current.Above.Aim().Far, camera.ViewportSize.Y)
		else pixels
end

-- Who stands under a point of the picture; ours before others when `oursFirst`
local function whoAt(at: Vector2, finger: number, oursFirst: boolean): Target?
	local current = run
	if current == nil or current.Above == nil then
		return nil
	end
	-- A man is touched at his chest, a golem anywhere up to its head
	local x, z = current.Above.GroundAt(at)
	local reach = studsOf(finger) + 5
	local best: Target?, least = nil, math.huge
	for id, squad in current.View.Squads do
		local away = current.Field.AwayFrom(id, x, z)
		local cost = away - (if oursFirst and squad.Side == player.UserId then reach else 0)
		if away < reach and cost < least then
			best, least = { Kind = "Squad", X = squad.X, Z = squad.Z, Id = id } :: Target, cost
		end
	end
	if best then
		return best
	end
	local camera = workspace.CurrentCamera :: Camera
	for id, body in current.View.Bodies do
		local place = current.Field.BodyAt(id)
		if place and not body.Safe then
			local foot = camera:WorldToViewportPoint(place.Position)
			local head = camera:WorldToViewportPoint(place.Position + Vector3.new(0, body.Radius * 2.2, 0))
			local wide = body.Radius / studsOf(1) + finger
			local dx = math.abs(foot.X - at.X)
			local dy = math.max(0, at.Y - foot.Y - wide * 0.4, head.Y - at.Y)
			if dx < wide and dy < finger and dx < least then
				best, least = { Kind = "Body", X = body.X, Z = body.Z, Id = id } :: Target, dx
			end
		end
	end
	return best
end

local function isMine(target: Target?): boolean
	local current = run
	if current == nil or target == nil then
		return false
	end
	local list: any = if target.Kind == "Squad" then current.View.Squads else current.View.Bodies
	local one = list[target.Id :: any]
	return one ~= nil and one.Side == player.UserId and (target.Kind == "Squad" or one.Kind == "Golem")
end

local function chooseTarget(target: Target?, more: boolean)
	local current = run
	if current == nil then
		return
	end
	if not more then
		table.clear(chosen)
		golemChosen = false
	end
	if target and target.Kind == "Body" then
		golemChosen = not (more and golemChosen)
		play("Pick")
	elseif target then
		local id = target.Id :: number
		local last = clicked
		if last and last.Id == id and os.clock() - last.At < FieldConfig.Above.Twice then
			-- Twice: all of that kind
			local kind = current.View.Squads[id].Kind
			for _, squad in mine() do
				if squad.Kind == kind then
					chosen[squad.Id] = true
				end
			end
		else
			chosen[id] = (if more and chosen[id] then nil else true) :: any
		end
		clicked = { Id = id, At = os.clock() }
		play("Pick")
	end
	showSquads()
end

-- Squads and golem go there, or for whoever is there
local function orderAt(at: Vector2, finger: number)
	local current = run
	if current == nil or current.Above == nil then
		return
	elseif next(chosen) == nil and not golemChosen then
		say("Choose soldiers first.", "Bad")
		return
	end
	local target = whoAt(at, finger, false)
	local x, z = current.Above.GroundAt(at)
	local ours = isMine(target)
	if target == nil or (ours and target.Kind == "Squad") then
		target = { Kind = "Ground", X = x, Z = z }
	end
	local goal = target :: Target
	command(goal)
	if golemChosen and not ours then
		local side: number? = nil
		if goal.Kind == "Squad" then
			side = current.View.Squads[goal.Id :: number].Side
		elseif goal.Kind == "Body" then
			side = current.View.Bodies[goal.Id :: number].Side
		end
		if side and WarView.Enemies(current.View, player.UserId, side) then
			current.Lead.Attack(goal.Kind, goal.Id, goal.X, goal.Z)
			current.Field.Mark(goal.X, goal.Z, Theme.Berry)
		else
			current.Lead.Go(goal.X, goal.Z)
			current.Field.Mark(goal.X, goal.Z, Theme.Leaf)
		end
		play("Pick")
	end
end

local function chooseBox(from: Vector2, to: Vector2, more: boolean)
	local current, camera = run, workspace.CurrentCamera :: Camera?
	if current == nil or camera == nil then
		return
	end
	if not more then
		table.clear(chosen)
		golemChosen = false
	end
	local left, right = math.min(from.X, to.X), math.max(from.X, to.X)
	local top, foot = math.min(from.Y, to.Y), math.max(from.Y, to.Y)
	local function inside(place: Vector3): boolean
		local at = camera:WorldToViewportPoint(place)
		return at.X >= left and at.X <= right and at.Y >= top and at.Y <= foot
	end
	local any = false
	for _, squad in mine() do
		for _, place in current.Field.Stands(squad.Id) do
			if inside(place) then
				chosen[squad.Id], any = true, true
				break
			end
		end
	end
	local body = golemOf(player.UserId)
	local place = if body then current.Field.BodyAt(body.Id) else nil
	-- Soldiers before the golem, when both are in it: it has other work
	if place and inside(place.Position + Vector3.new(0, 10, 0)) and (not any or more) then
		golemChosen, any = true, true
	end
	if any then
		play("Pick")
	end
	showSquads()
end

local function pickGolem()
	local current, body = run, golemOf(player.UserId)
	if current and current.Above and body then
		if golemChosen and next(chosen) == nil then
			current.Above.LookAt(body.X, body.Z) -- the second time
		end
		table.clear(chosen)
		golemChosen = true
		play("Pick")
		showSquads()
	end
end

local function lookHome()
	local current, body = run, golemOf(player.UserId)
	if current and current.Above and body then
		current.Above.LookAt(body.X, body.Z)
	end
end

local function drawAbove()
	local current, camera = run, workspace.CurrentCamera :: Camera?
	if current == nil or current.Above == nil or camera == nil then
		return
	end
	local dots: { any } = {}
	for id, squad in current.View.Squads do
		table.insert(
			dots,
			{ X = squad.X, Z = squad.Z, Size = 7, Color = current.Field.ColorOf(squad.Side), Ring = chosen[id] }
		)
	end
	for _, body in current.View.Bodies do
		if not body.Down then
			table.insert(dots, {
				X = body.X,
				Z = body.Z,
				Size = if body.Kind == "Golem" then 14 else 9,
				Color = current.Field.ColorOf(body.Side),
				Ring = golemChosen and body.Side == player.UserId,
			})
		end
	end
	screen.Map.Set(dots)
	screen.Map.SetAim(current.Above.Aim(), camera.ViewportSize)
end

local throwAt: (body: WarView.Body) -> (number?, number?)

local function setAbove(battle: Battlefield.Field?)
	local current = run
	if current == nil then
		return
	end
	local on = battle ~= nil and battle.Spec.Above == true
	if current.Above then
		current.Above.Destroy()
		current.Lead.Stop()
		current.Above, current.Lead = nil, nil
		controllers.HeftController.Lead(false)
		controllers.CameraController.SetAway(false)
		GuiService.TouchControlsEnabled = true
	end
	screen.Map.SetField(if on then battle else nil)
	golemChosen, clicked = false, nil
	callRow = false
	screen.SetCalls(nil)
	if battle == nil or not on then
		return
	end
	local start = battle.Starts[1]
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") and Battlefield.IsThere(root.Position.X, root.Position.Z) then
		start = { X = root.Position.X, Z = root.Position.Z, LookX = 0, LookZ = 0 }
	end
	controllers.CameraController.SetAway(true)
	controllers.HeftController.Lead(true)
	GuiService.TouchControlsEnabled = false
	current.Above = AboveView.new(
		battle,
		{ X = start.X + FieldConfig.Above.FirstAt.X, Z = start.Z + FieldConfig.Above.FirstAt.Z },
		{
			Pick = function(at: Vector2, more: boolean)
				local target = whoAt(at, POINTER, true)
				chooseTarget(if isMine(target) then target else nil, more)
			end,
			Order = function(at: Vector2)
				orderAt(at, POINTER)
			end,
			Tap = function(at: Vector2)
				local target = whoAt(at, HAND, true)
				if isMine(target) then
					chooseTarget(target, false)
				else
					orderAt(at, HAND)
				end
			end,
			Box = chooseBox,
			Free = function(): boolean
				return sheets.Open() == nil and not cover.IsShown() and current.Camera == nil
			end,
		}
	)
	current.Lead = GolemLead.new(battle, current.View, {
		Me = player.UserId,
		Body = function(): WarView.Body?
			return golemOf(player.UserId)
		end,
		At = function(): (number?, number?)
			local host = player.Character
			local part = if host then host:FindFirstChild("HumanoidRootPart") else nil
			if part and part:IsA("BasePart") then
				return part.Position.X, part.Position.Z
			end
			return nil, nil
		end,
		Steer = controllers.HeftController.Steer,
		Ready = function(name: string): boolean
			return os.clock() >= (current.Ready[name] or 0)
		end,
		Move = function(name: string, x: number, z: number)
			local body = golemOf(player.UserId)
			if name == "Throw" and body then
				-- Where the ground shows it
				local toX, toZ = throwAt(body)
				x, z = toX or x, toZ or z
			end
			current.Ready[name] = os.clock() + MOVES[name].Cooldown
			Remotes.FireServer("WarMove", name, x, z)
		end,
	})
end

local function tapWorld(at: Vector2)
	if run and run.Above == nil and not mapOpen and not boardOpen and sheets.Open() == nil and not run.Camera then
		local target = screenTarget(at)
		if target then
			command(target)
		end
	end
end

-- The golem --------------------------------------------------------------------------------------------------------------

-- A rock flies at the enemy nearest to where the player looks
function throwAt(body: WarView.Body): (number?, number?)
	local current, camera = run, workspace.CurrentCamera :: Camera?
	if current == nil or camera == nil then
		return nil, nil
	end
	local look = camera.CFrame.LookVector
	local above = current.Above
	if above then
		-- At whom the pointer is near, or at whoever is nearest to the golem
		look = Vector3.new(0, -1, 0)
	end
	local toX: number, toZ: number = body.X, body.Z
	if above and Screen.Input() == "Keys" then
		toX, toZ = above.GroundAt(UserInputService:GetMouseLocation())
	end
	local level = math.max(0.01, math.sqrt(look.X * look.X + look.Z * look.Z))
	local bx: number?, bz: number?, least = nil, nil, math.huge
	local function try(side: number, x: number, z: number, radius: number)
		local dx, dz = x - body.X, z - body.Z
		local far = math.sqrt(dx * dx + dz * dz)
		if far - radius <= MOVES.Throw.Range and WarView.Enemies(current.View, player.UserId, side) then
			if above then
				local away = math.sqrt((x - toX) ^ 2 + (z - toZ) ^ 2)
				-- Whom one points at comes first, then whom the golem goes for, then whoever is nearest to it
				local cost = if away - radius < FieldConfig.Above.Point then away - 1000 else far
				if cost < least then
					bx, bz, least = x, z, cost
				end
				return
			end
			local ahead = if far > 1 then (dx * look.X + dz * look.Z) / far / level else 1
			local cost = far + (1 - ahead) * 160
			if cost < least then
				bx, bz, least = x, z, cost
			end
		end
	end
	for _, squad in current.View.Squads do
		try(squad.Side, squad.X, squad.Z, 0)
	end
	for _, other in current.View.Bodies do
		if not other.Down and not other.Safe then
			try(other.Side, other.X, other.Z, other.Radius)
		end
	end
	if above and current.Lead and least >= 0 then
		local x, z = current.Lead.Aim()
		if x and z then
			return x, z
		end
	end
	return bx, bz
end

local function move(name: string)
	local current, body = run, golemOf(player.UserId)
	if current == nil or body == nil or body.Safe then
		return
	elseif body.Down then
		say(if now.Rise == false then "Your golem has fallen." else "Your golem has to catch its breath.", "Bad")
		return
	elseif os.clock() < (current.Ready[name] or 0) then
		return
	end
	local x: number?, z: number? = body.X, body.Z
	if name == "Throw" then
		x, z = throwAt(body)
		if x == nil or z == nil then
			say("No enemy is near enough.", "Bad")
			return
		end
	end
	current.Ready[name] = os.clock() + MOVES[name].Cooldown
	Remotes.FireServer("WarMove", name, x, z)
	Feel.Buzz("Tap")
end

-- Before it is thrown one sees where the rock would land
local function showAim()
	local current, body = run, golemOf(player.UserId)
	if current == nil then
		return
	end
	local x: number?, z: number? = nil, nil
	if
		body
		and not body.Down
		and not body.Safe
		and os.clock() >= (current.Ready.Throw or 0) - FieldConfig.Above.AimEarly
	then
		x, z = throwAt(body)
	end
	current.Field.SetAim(x, z)
end

local function showMoves()
	local current, body = run, golemOf(player.UserId)
	if current == nil then
		return
	end
	for name, what in MOVES do
		local left = math.max(0, (current.Ready[name] or 0) - os.clock())
		screen.SetMove(name, left / what.Cooldown, left, body ~= nil and not body.Down and not body.Safe)
	end
end

-- Sheets -----------------------------------------------------------------------------------------------------------------

local function peopleHere(): number
	local store: any = controllers.TownStore
	local state = if store then store.Mine() else nil
	return if state then state.MostPeople else 0
end

local function showModes()
	local rows: { WarSheets.Row } = {}
	local all = workspace:GetAttribute("OpenAllPlaces") == true
	local people = peopleHere()
	for id, mode in ModeConfig do
		if mode.On then
			local open = all or people >= mode.People
			local text, key, can = mode.Text, "Start", open and now.Id == nil
			if not open then
				text = `Opens when {mode.People} people live on you.`
			elseif now.Id == id then
				key, can = "Join", mode.Open
				text = `Under way: {table.concat(now.Names, ", ")}.`
			elseif now.Id then
				text = `Wait until {ModeConfig[now.Id].Name} is over.`
			end
			table.insert(rows, { Id = id, Icon = mode.Icon, Name = mode.Name, Text = text, Key = key, Can = can })
		end
	end
	table.sort(rows, function(a: WarSheets.Row, b: WarSheets.Row): boolean
		return ModeConfig[a.Id].Order < ModeConfig[b.Id].Order
	end)
	table.insert(rows, 1, {
		Id = BATTLE,
		Icon = "Swords",
		Name = "Battle Isle",
		Text = "Golem against golem. Your buildings are your weapons.",
		Key = "Go",
		Can = true,
	})
	sheets.Show("Modes", "To battle", rows)
end

local function showCalls()
	local current = run
	if current == nil then
		return
	end
	local side = current.View.Sides[player.UserId]
	local have = if side then side.Supplies or 0 else 0
	local many = #mine()
	local rows: { WarSheets.Row } = {}
	local troops = if side then side.Troops else nil
	if troops then
		local all = 0
		for id, men in troops do
			local kind = current.Kinds[id]
			if kind and men > 0 then
				all += men
				table.insert(rows, {
					Id = id,
					Icon = kind.Look,
					Name = `{kind.Name}, {men} inside`,
					Text = kind.Text,
					Key = "Call",
					Can = many < WarConfig.Most.SideSquads,
				})
			end
		end
		table.sort(rows, function(a: WarSheets.Row, b: WarSheets.Row): boolean
			return current.Kinds[a.Id].Order < current.Kinds[b.Id].Order
		end)
		if #rows > 1 then
			table.insert(rows, 1, {
				Id = "All",
				Icon = "Ranks",
				Name = "Everybody",
				Text = `One squad after the other, until {WarConfig.Most.SideSquads} are out.`,
				Key = "Call",
				Can = many < WarConfig.Most.SideSquads,
			})
		end
		sheets.Show("Calls", if all > 0 then `{all} soldiers wait inside` else "Nobody is left inside", rows)
		return
	end
	for id, kind in current.Kinds do
		local held = table.find(WarConfig.Trained, id) ~= nil
		for _, place in current.View.Places do
			held = held or (place.Unit == id and place.Owner == player.UserId)
		end
		if held then
			table.insert(rows, {
				Id = id,
				Icon = kind.Look,
				Name = `{kind.Name}, {kind.Men}`,
				Text = kind.Text,
				Key = tostring(kind.Cost),
				Can = have >= kind.Cost and many < WarConfig.Most.SideSquads,
			})
		end
	end
	table.sort(rows, function(a: WarSheets.Row, b: WarSheets.Row): boolean
		return current.Kinds[a.Id].Order < current.Kinds[b.Id].Order
	end)
	sheets.Show("Calls", `Call squads: {have} supplies`, rows)
end

local function setMap(open: boolean)
	mapOpen = open and run ~= nil and run.Battle == nil and not boardOpen
	map.SetOpen(mapOpen)
	if mapOpen then
		sheets.Close()
		slowIn = 0
	end
end

local function setBoard(open: boolean)
	boardOpen = open
	board.SetOpen(open)
	screen.SetBoard(open)
	if open then
		setMap(false)
	end
end

-- In a battle seen from above: who waits inside stands where the squads were, and the field stays free
local function showCallRow()
	local current = run
	local side = if current then current.View.Sides[player.UserId] else nil
	local troops = if side then side.Troops else nil
	callable = {}
	local own = golemOf(player.UserId)
	local fallen = own ~= nil and own.Down and now.Rise == false
	if current == nil or troops == nil or fallen or not callRow then
		callRow = false
		screen.SetCalls(nil)
		return
	end
	local chips: { WarScreen.Chip } = {}
	for id in current.Kinds do
		local men = troops[id] or 0
		if men > 0 then
			table.insert(callable, id)
		end
	end
	table.sort(callable, function(a: string, b: string): boolean
		return current.Kinds[a].Order < current.Kinds[b].Order
	end)
	for _, id in callable do
		local kind, men = current.Kinds[id], troops[id] or 0
		table.insert(chips, {
			Id = kind.Order,
			Look = kind.Look,
			Men = men,
			Share = math.min(1, men / kind.Men),
			Chosen = false,
			Fighting = false,
		})
	end
	callRow = #chips > 0
	screen.SetCalls(if callRow then chips else nil)
end

local function callKind(id: string)
	if #mine() >= WarConfig.Most.SideSquads then
		say(`{WarConfig.Most.SideSquads} squads are out already.`, "Bad")
		return
	end
	Remotes.FireServer("WarRecruit", id)
	play("Pick")
	if id == "All" then
		callRow = false
		showCallRow()
	end
end

local function openCalls()
	if run and run.Above then
		callRow = not callRow
		local wanted = callRow
		showCallRow()
		if wanted and not callRow then
			say("Nobody is left inside.", "Bad")
		end
		return
	end
	if sheets.Open() == "Calls" then
		sheets.Close()
	else
		setMap(false)
		showCalls()
	end
end

-- For the HUD's Battle key: the sheet with all modes. False when no mode is on, and Battle Isle is all there is.
function ModeController.OpenSheet(): boolean
	for _, mode in ModeConfig do
		if mode.On then
			showModes()
			GuiService.SelectedObject = if Screen.Input() == "Gamepad" then sheets.First() else nil
			return true
		end
	end
	return false
end

function ModeController.IsSheetOpen(): boolean
	return run == nil and sheets ~= nil and sheets.Open() ~= nil
end

function ModeController.CloseSheet()
	if sheets then
		sheets.Close()
	end
end

local function pickRow(sheet: string, id: string)
	if sheet == "Calls" then
		Remotes.FireServer("WarRecruit", id)
		play("Pick")
		if id == "All" then
			sheets.Close()
		end
		return
	end
	sheets.Close()
	if id == BATTLE then
		controllers.BattleController.Enter()
	else
		Remotes.FireServer("ModeGo", id)
	end
end

-- The map ----------------------------------------------------------------------------------------------------------------

local function placeAt(view: WarView.View, x: number, z: number): boolean
	for _, place in view.Places do
		if (place.X - x) ^ 2 + (place.Z - z) ^ 2 < place.Radius ^ 2 then
			return true
		end
	end
	return false
end

local function drawMap()
	local current = run
	if current == nil or not mapOpen then
		return
	end
	local view, field = current.View, current.Field
	local signs: { WarMap.Sign }, dots: { WarMap.Dot }, lines: { WarMap.Line } = {}, {}, {}
	for id, place in view.Places do
		table.insert(signs, {
			Key = id,
			X = place.X,
			Z = place.Z,
			Color = field.ColorOf(place.Owner),
			Icon = if place.For then "Gems" else "Castle",
			Text = place.Name,
			Share = place.Share,
		})
	end
	for _, mark in current.Marks do
		table.insert(signs, {
			Key = `Mark {mark.Id}`,
			X = mark.X,
			Z = mark.Z,
			Color = mark.Color,
			Icon = mark.Icon,
			Text = mark.Text,
		})
	end
	for id, squad in view.Squads do
		-- Free people guard their kingdom: that goes without saying, and would hide its sign
		if squad.Side == 0 and placeAt(view, squad.X, squad.Z) then
			continue
		end
		table.insert(dots, {
			Key = `Squad {id}`,
			X = squad.X,
			Z = squad.Z,
			Color = field.ColorOf(squad.Side),
			Look = "Squad" :: "Squad" | "Body" | "Mine",
			Chosen = chosen[id],
		})
		if squad.Side == player.UserId and squad.ToX and squad.ToZ and squad.Moving then
			table.insert(lines, {
				AX = squad.X,
				AZ = squad.Z,
				BX = squad.ToX,
				BZ = squad.ToZ,
				Color = field.ColorOf(squad.Side),
			})
		end
	end
	for id, body in view.Bodies do
		table.insert(dots, {
			Key = `Body {id}`,
			X = body.X,
			Z = body.Z,
			Color = field.ColorOf(body.Side),
			Look = (if body.Side == player.UserId then "Mine" else "Body") :: "Squad" | "Body" | "Mine",
			Chosen = body.Side == player.UserId,
		})
	end
	map.SetSigns(signs)
	map.SetDots(dots)
	map.SetLines(lines)
end

-- A run ------------------------------------------------------------------------------------------------------------------

local function setCamera(fn: ((dt: number) -> CFrame?)?)
	local current = run
	if current == nil then
		return
	end
	local had = current.Camera ~= nil
	current.Camera = fn
	if had ~= (fn ~= nil) then
		controllers.CameraController.SetAway(fn ~= nil)
		if fn then
			RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 5, function(dt: number)
				local camera: Camera? = workspace.CurrentCamera
				local frame = fn(dt)
				if camera and frame then
					camera.CameraType = Enum.CameraType.Scriptable
					camera.CFrame = frame
				end
			end)
		else
			RunService:UnbindFromRenderStep(CAMERA_STEP)
			local camera: Camera? = workspace.CurrentCamera
			if camera then
				camera.CameraType = Enum.CameraType.Custom
			end
		end
	elseif fn then
		-- Another one in its place
		RunService:UnbindFromRenderStep(CAMERA_STEP)
		current.Camera = nil
		controllers.CameraController.SetAway(false)
		setCamera(fn)
	end
end

local function stop()
	local current = run
	if current == nil then
		return
	end
	call("Stop")
	setCamera(nil)
	setAbove(nil)
	controllers.CameraController.SetFight(nil)
	run = nil
	current.Kit.Folder:Destroy()
	current.Field.Destroy()
	rootOfMode:ClearAllChildren()
	screen.SetKeys({}, function() end)
	screen.SetOpen(false)
	setBoard(false)
	board.SetHint(nil)
	board.SetNotes({})
	setMap(false)
	sheets.Close()
	table.clear(chosen)
	table.clear(known)
	ModeController.Changed:Fire(false)
end

-- The ground they fight on, a battlefield or the overworld, and an empty picture of the war there
local function raise(current: Run, spec: Battlefield.Spec?, fight: number)
	if current.Field then
		current.Field.Destroy()
	end
	local view = current.View
	WarView.Read(view, { Clock = 0, Sides = {}, Squads = {}, Bodies = {}, Places = {} })
	local battle = if spec then Battlefield.New(spec) else nil
	local sounds: any = controllers.SoundController
	local field = WarField.new(
		controllers.TownStore.BodyOf,
		controllers.CameraController.Shake,
		function(name: string, at: Vector3)
			local camera: Camera? = workspace.CurrentCamera
			local far = if camera then (camera.CFrame.Position - at).Magnitude else 0
			if sounds and far < 600 then
				sounds.Play(name, 1 - far / 700)
			end
		end,
		battle
	)
	field.Start(view, current.Kinds, player.UserId)
	current.Field, current.Battle, current.Fight = field, battle, fight
	current.Kit.Field = battle
	table.clear(chosen)
	table.clear(known)
	local above = battle ~= nil and battle.Spec.Above == true
	screen.SetField(battle ~= nil, above)
	setBoard(false)
	controllers.CameraController.SetFight(
		if battle and not above then FieldConfig.Camera else nil,
		battle ~= nil and not above
	)
	setAbove(battle)
	if above then
		say(
			if Screen.Input() == "Touch"
				then "Tap a squad, then tap where to go. Hold and drag to choose many."
				else "Drag round soldiers to choose them. Right click sends them.",
			"Info"
		)
	end
	setMap(false)
end

local function start(id: string, spec: Battlefield.Spec?, fight: number)
	local module = Client.Modes:FindFirstChild(id)
	local ok, mode = true, {} :: any
	if module then
		ok, mode = pcall(require :: any, module)
		if not ok then
			warn(`[ModeController] {id} does not load: {mode}`)
			mode = {}
		end
	end
	local own = Shared.Config.Modes:FindFirstChild(id)
	local numbers: any = if own then (require :: any)(own) else {}
	local kinds = table.clone(WarConfig.Kinds) :: { [string]: WarConfig.Kind }
	for name, kind in numbers.Kinds or {} do
		kinds[name] = kind
	end
	local view = WarView.New()
	local folder = Instance.new("Folder")
	folder.Name = `War{id}`
	folder.Parent = workspace
	local new: Run
	local kit: Kit = {
		Folder = folder,
		Root = rootOfMode,
		War = view,
		Info = {},
		Me = player.UserId,
		Field = nil,
		Goal = screen.SetGoal,
		Clock = function(seconds: number?)
			local over: number? = if seconds then os.clock() + seconds else nil
			new.ClockEnd = over
			screen.SetClock(seconds)
		end,
		Say = say,
		Marks = function(list: { Mark })
			new.Marks = list
		end,
		Hint = function(text: string?)
			board.SetHint(text)
		end,
		Notes = function(notes: { [string]: { Text: string, Color: Color3 } })
			board.SetNotes(notes)
		end,
		BodyAt = function(body: number): CFrame?
			return new.Field.BodyAt(body)
		end,
		MenAt = function(squad: number): { CFrame }
			return new.Field.MenAt(squad)
		end,
		ColorOf = function(side: number): Color3
			return new.Field.ColorOf(side)
		end,
		Free = screen.Free,
		Ask = function(action: string, a: (number | string)?, b: (number | string)?, c: (number | string)?)
			Remotes.FireServer("ModeAsk", action, a, b, c)
		end,
		Keys = screen.SetKeys,
		Camera = setCamera,
		Controllers = controllers,
	}
	new = {
		Id = id,
		Mode = mode,
		Kit = kit,
		Field = nil,
		Battle = nil,
		Fight = fight,
		View = view,
		Kinds = kinds,
		Marks = {},
		ClockEnd = nil,
		Ready = {},
		Camera = nil,
		Broken = false,
	} :: any
	run = new
	raise(new, spec, fight)
	sheets.Close()
	screen.SetGoal(ModeConfig[id].Text)
	screen.SetClock(nil)
	screen.SetOpen(true)
	ModeController.Changed:Fire(true)
	call("Start")
end

local function onNow(state: any)
	if type(state) ~= "table" then
		return
	end
	now = state
	if state.In and state.Going then
		cover.Show(state.Going :: string)
		sheets.Close()
	else
		cover.Hide(not state.In)
	end
	local current = run
	if current and (not state.In or state.Id ~= current.Id) then
		stop()
		current = nil
	end
	if state.In and state.Id and not state.Going then
		local fight: number = state.Fight or 0
		if current == nil then
			start(state.Id :: string, state.Field, fight)
		elseif current.Fight ~= fight or (current.Battle ~= nil) ~= (state.Field ~= nil) then
			raise(current, state.Field, fight)
		end
	end
	if sheets.Open() == "Modes" then
		showModes()
	end
end

local function onState(packed: any, _: number, info: any)
	local current = run
	if current == nil then
		return
	end
	WarView.Read(current.View, packed)
	current.Kit.Info = info
	-- New squads obey as well when all the others do
	local all = true
	for _, squad in mine() do
		all = all and (chosen[squad.Id] == true or not known[squad.Id])
	end
	for _, squad in mine() do
		if not known[squad.Id] then
			known[squad.Id] = true
			if all then
				chosen[squad.Id] = true
			end
		end
	end
	for id in chosen do
		if current.View.Squads[id] == nil then
			chosen[id] = nil
		end
	end
	current.Field.Update()
	showSquads()
	local side, body = current.View.Sides[player.UserId], golemOf(player.UserId)
	local waiting: number? = nil
	if side and side.Troops then
		local sum = 0
		for _, men in side.Troops do
			sum += men
		end
		-- Nobody comes out of a golem that has fallen for good
		waiting = if body and body.Down and now.Rise == false then 0 else sum
	end
	screen.SetHave(
		if side then side.Supplies else nil,
		if side then side.PerMinute else 0,
		if body then body.Health / body.Most else nil,
		body ~= nil and body.Down == true,
		waiting
	)
	if sheets.Open() == "Calls" then
		showCalls()
	end
	if callRow then
		showCallRow()
	end
	drawMap()
	call("Update")
end

local function onEvents(events: any)
	local current = run
	if current == nil then
		return
	end
	local view = current.View
	for _, event in events do
		current.Field.Event(event)
		if event.Kind == "PlaceTaken" then
			local place, owner = view.Places[event.Place], view.Sides[event.Side]
			if place and event.Side == player.UserId then
				say(`{place.Name} is ours!`, "Good")
				play("Trumpets")
			elseif place and owner and event.By == player.UserId then
				say(`{owner.Name} took {place.Name} from us.`, "Bad")
				play("Warning")
			elseif place and owner and event.Side ~= 0 then
				say(`{owner.Name} holds {place.Name}.`, "Info")
			end
		elseif event.Kind == "PlaceAttacked" and event.Side == player.UserId then
			local place = view.Places[event.Place]
			if place then
				say(`{place.Name} is under attack!`, "Bad")
				play("Warning")
			end
		elseif event.Kind == "BodyDown" then
			local own = golemOf(player.UserId)
			if own and own.Id == event.Body then
				say(
					if now.Rise == false
						then "Your golem has fallen! Nobody else can come out of it."
						else "Your golem is down. It gets up in a moment.",
					"Bad"
				)
			end
		elseif event.Kind == "SquadFled" and event.Side == player.UserId then
			local own = golemOf(player.UserId)
			say(
				if own and not own.Down
					then "A squad has lost heart and runs back into your golem."
					else "A squad has lost heart and runs away.",
				"Bad"
			)
		end
	end
	call("Events", events)
end

-- Under the war map the world would still be drawn, for nothing: the camera looks at the sky there, which leaves hardly anything of it
-- (games can't switch drawing off). Asked anew each frame and before anything else, so that it comes back whatever happens to a mode
local home: CFrame? = nil -- where the camera looked before
local function hideWorld()
	local hide = run ~= nil and run.Battle == nil and boardOpen and not cover.IsShown()
	local camera = workspace.CurrentCamera :: Camera?
	if camera == nil then
		return
	end
	local before = home
	if hide then
		if before == nil then
			before = camera.CFrame
			home = before
			controllers.CameraController.SetAway(true)
		end
		local at = (before :: CFrame).Position
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(at, at + Vector3.new(0, 1, 0.001))
	elseif before then
		home = nil
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame = before
		controllers.CameraController.SetAway(false)
	end
end

local function step(dt: number)
	hideWorld()
	cover.Step(dt)
	local current = run
	local words = unseen
	if words and not cover.IsShown() then
		unseen = nil
		if current then
			screen.Say(words.Text, words.Tone)
		end
	end
	if current == nil then
		return
	end
	if current.Above then
		aimIn -= dt
		if aimIn <= 0 then
			aimIn = 0.1
			showAim()
		end
		current.Field.SetFocus(current.Above.Focus())
		current.Lead.Step(dt)
	end
	current.Field.Step(dt)
	showMoves()
	local over = current.ClockEnd
	slowIn -= dt
	if slowIn <= 0 then
		slowIn = 0.2
		if over then
			screen.SetClock(over - os.clock())
		end
		drawAbove()
		drawMap()
	end
	call("Step", dt)
end

-- Fingers, mouse and keys ------------------------------------------------------------------------------------------------

local NUMBERS: { Enum.KeyCode } = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
}
local KEYS: { [string]: () -> () } = {
	Q = function()
		move("Stomp")
	end,
	E = function()
		move("Throw")
	end,
	ButtonX = function()
		move("Stomp")
	end,
	ButtonY = function()
		move("Throw")
	end,
	Z = follow,
	DPadDown = follow,
	X = hold,
	R = charge,
	DPadLeft = charge,
	F = changeForm,
	ButtonR1 = changeForm,
	C = openCalls,
	DPadRight = openCalls,
	M = function()
		setMap(not mapOpen)
	end,
	DPadUp = function()
		setMap(not mapOpen)
	end,
	Zero = chooseAll,
	G = pickGolem,
	Space = lookHome,
	ButtonL1 = chooseAll,
	ButtonR2 = function()
		local camera: Camera? = workspace.CurrentCamera
		if camera then
			tapWorld(camera.ViewportSize / 2)
		end
	end,
}

local function onBegan(input: InputObject, processed: boolean)
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonB then
		if sheets.Open() then
			sheets.Close()
		elseif callRow then
			openCalls()
		elseif mapOpen then
			setMap(false)
		end
		return
	elseif run == nil or processed then
		return
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		tapWorld(UserInputService:GetMouseLocation())
		return
	end
	local index = table.find(NUMBERS, key)
	if index and callRow then
		if callable[index] then
			callKind(callable[index])
		end
	elseif index then
		local squad = mine()[index]
		if squad then
			toggle(squad.Id)
		end
	elseif KEYS[key.Name] then
		KEYS[key.Name]()
	end
end

function ModeController:Init(loaded: { [string]: any })
	controllers = loaded
	mount = Screen.Mount("TownWar", 8, function(width: number, height: number, input: Screen.Input)
		screen.Apply(width, height, input == "Touch", input == "Keys")
		board.Apply(width, height, input == "Touch")
	end)
	board = WarBoard.new(mount.Root, function(id: string?, x: number, z: number)
		if run and boardOpen then
			Remotes.FireServer("WarTap", id, x, z)
			play("Pick")
		end
	end)
	screen = WarScreen.new(mount.Root, {
		All = chooseAll,
		Squad = toggle,
		Follow = follow,
		Hold = hold,
		Call = openCalls,
		Map = function()
			setMap(true)
		end,
		Charge = charge,
		Form = changeForm,
		Move = move,
		Golem = pickGolem,
		CallAll = function()
			callKind("All")
		end,
		CallKind = function(order: number)
			local current = run
			for _, id in callable do
				if current and current.Kinds[id].Order == order then
					callKind(id)
					break
				end
			end
		end,
		Look = function(x: number, z: number)
			if run and run.Above then
				run.Above.LookAt(x, z)
			end
		end,
		Leave = function()
			Remotes.FireServer("ModeLeave")
		end,
	})
	local own = Instance.new("Frame")
	own.Name = "Mode"
	own.BackgroundTransparency = 1
	own.Size = UDim2.fromScale(1, 1)
	own.Parent = mount.Root
	rootOfMode = own
	local over = Screen.Mount("TownWarSheets", 11, function(width: number, height: number)
		map.Apply(width, height)
		sheets.Apply(width, height)
	end)
	map = WarMap.new(over.Root, {
		Close = function()
			setMap(false)
		end,
		Tap = function(x: number, z: number, reach: number)
			if run then
				command(groundTarget(x, z, reach, true))
			end
		end,
		All = chooseAll,
		Squad = toggle,
		Follow = follow,
	})
	cover = WarCover.new(over.Root)
	sheets = WarSheets.new(over.Root, {
		Close = function()
			sheets.Close()
		end,
		Pick = pickRow,
		Again = function(id: string)
			sheets.Close()
			Remotes.FireServer("ModeGo", id)
		end,
	})
end

function ModeController:Start()
	Remotes.OnClientEvent("ModeState", onNow)
	Remotes.OnClientEvent("WarState", onState)
	Remotes.OnClientEvent("WarMoves", function(moves: buffer)
		if run then
			WarView.ReadMoves(run.View, moves)
		end
	end)
	Remotes.OnClientEvent("WarEvents", onEvents)
	Remotes.OnClientEvent("WarBoard", function(tokens: any)
		if run and run.Battle == nil then
			board.Set(tokens)
			if not boardOpen then
				setBoard(true)
			end
		end
	end)
	Remotes.OnClientEvent("WarSay", function(text: string, tone: string)
		if run then
			ModeController.Message(text, tone)
			if tone == "Bad" and not mapOpen then
				play("No")
			end
		end
	end)
	Remotes.OnClientEvent("ModeTold", function(payload: any)
		call("Told", payload)
	end)
	Remotes.OnClientEvent("WarResult", function(result: any)
		sheets.ShowResult(result)
		play(if result.Won then "BigCheer" else "Left")
	end)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.TouchTapInWorld:Connect(function(at: Vector2, processed: boolean)
		if not processed then
			-- Taps are counted from under Roblox's own bar, rays from the window's corner
			tapWorld(at + GuiService:GetGuiInset())
		end
	end)
	RunService.RenderStepped:Connect(step)
	Settings.Changed:Connect(function(name: string)
		if name == "Level" and run then
			run.Field.Rebuild()
		end
	end)
end

return ModeController
