--!strict
-- The player's side of the Deep: leading a hero and their party through it, striking, dashing and the rune on thumbs, keys
-- and gamepad, what one stands at, and passing the server's news on to whoever draws it. Who goes down is PartyController's.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local Feel = require(Shared.Config.Deep.Feel)
local Endless = require(Shared.Sim.Endless)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local Gear = require(Shared.Sim.Gear)
local GearConfig = require(Shared.Config.GearConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local Parties = require(Shared.Sim.Parties)
local PartyConfig = require(Shared.Config.PartyConfig)
local HeroLook = require(Shared.HeroLook)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

local Client = script.Parent.Parent
local Deep = Client:WaitForChild("Deep")
local DeepAir = require(Deep.DeepAir)
local DeepCamera = require(Deep.DeepCamera)
local DeepFx = require(Deep.DeepFx)
local DeepLegend = require(Deep.DeepLegend)
local DeepLight = require(Deep.DeepLight)
local DeepMobs = require(Deep.DeepMobs)
local DeepSight = require(Deep.DeepSight)
local DeepParty = require(Deep.DeepParty)
local DeepWorld = require(Deep.DeepWorld)
local CampArea = require(Deep:WaitForChild("Areas").Camp)
local CampConfig = require(Shared.Config.Deep.Camp)
local HeroPose = require(Client:WaitForChild("Inside").HeroPose)
local Ui = Client:WaitForChild("Ui")
local DeepView = require(Ui.DeepView)
local PlayerList = require(Ui.PlayerList)
local Screen = require(Ui.Screen)
local Settings = require(Ui.Settings)

local DeepController = {
	Priority = 67,
	Changed = Signal.new(), -- (deep: boolean)
	NearChanged = Signal.new(), -- (near: boolean), what IsNear says
}

local RULES = DeepConfig.Rules
local CAMP = DeepConfig.Camp
local LAST = #DeepConfig.Levels -- the endless depths are below it
-- What opens the shaft of a floor down there, as it stands on the screen while there is still some of it to do
local GOALS: { [string]: string } = {
	Hunt = "Beat creatures",
	Dig = "Break veins of ore",
	Seals = "Break the rune seals",
	Waves = "Open the guarded coffer",
	Guardian = "Beat the guardian",
}
local WAIT_SECONDS = 2 -- for the server's answer to a wish to go somewhere

type Place = DeepView.Place

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local state: DeepPlace.State? = nil
local number: number? = nil -- the level that is drawn
local bannerUntil = 0 -- a banner that must not be replaced
local striking = false
local storesUntil = 0 -- before that it isn't said again that the stores are full
local hitUntil, dashUntil, skillUntil = 0, 0, 0
local combo, comboUntil = 0, 0
local askedUntil = 0
local fullUntil, hardUntil, downUntil = 0, 0, 0
local shownPlace: Place? = nil
local danger = 0

-- The hero down there; the golem while the player is above
local function host(): Model?
	if number ~= nil then
		return player.Character
	end
	local store: any = controllers.TownStore
	return store.MyHost()
end

local function bodyPlace(): Vector3?
	local body = host()
	local torso = body and body:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else nil
end

function DeepController.IsDeep(): boolean
	return number ~= nil
end

function DeepController.State(): DeepPlace.State?
	return state
end

-- Whether a key is offered for what the player stands at: then E and X on a gamepad are taken.
function DeepController.IsNear(): boolean
	return shownPlace ~= nil
end

-- Everything else that wants the screen.
local function busy(): boolean
	local build, battle, hud = controllers.BuildController, controllers.BattleController, controllers.HudController
	return (build and build.IsOpen()) or (battle and battle.IsFighting()) or (hud and hud.IsSheetOpen()) or false
end

-- The party screen is open
local function choosing(): boolean
	local party: any = controllers.PartyController
	return party ~= nil and party.IsOpen()
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Where the picture looks, level.
local function cameraWay(): Vector3
	local camera = workspace.CurrentCamera
	local way = if camera then flat(camera.CFrame.LookVector) else Vector3.zero
	return if way.Magnitude > 0.05 then way.Unit else Vector3.new(0, 0, -1)
end

local function walkWay(body: Model): Vector3?
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local way = if humanoid then flat(humanoid.MoveDirection) else Vector3.zero
	return if way.Magnitude > 0.1 then way.Unit else nil
end

-- Striking -------------------------------------------------------------------------------------------------------------

local misses, hintedUntil = 0, 0 -- strikes at nothing in a row, and when the next word about it may come

-- At the nearest mob in reach, else the nearest vein, else where the hero goes or looks.
local function strikeWay(body: Model, from: Vector3): Vector3
	local best: Vector3?, nearest = nil, RULES.Hit.Reach
	local id, far = DeepMobs.Nearest(from, RULES.Hit.Reach)
	if id then
		best = DeepMobs.PlaceOf(id)
		nearest = far
	else
		local vein = DeepWorld.NearestVein(from)
		if vein and flat(vein - from).Magnitude < nearest + 12 then
			best = vein
		end
	end
	if best then
		local way = flat(best - from)
		if way.Magnitude > 0.5 then
			return way.Unit
		end
	end
	local look = flat(body:GetPivot().LookVector)
	return walkWay(body) or (if look.Magnitude > 0.05 then look.Unit else cameraWay())
end

-- Who strikes at nothing a few times in a row is told what there is to hit, and where.
local function tellWhere(from: Vector3)
	local hint = RULES.MissHint
	local vein = DeepWorld.NearestVein(from)
	local way = if vein then flat(vein - from) else nil
	local far = if way then way.Magnitude else math.huge
	local now = os.clock()
	if DeepMobs.Guardian(from, 0) or DeepMobs.Nearest(from, RULES.Hit.Reach) or far < RULES.Hit.Reach + 12 then
		misses = 0
		return
	end
	misses += 1
	if misses < hint.After or now < hintedUntil then
		return
	end
	misses, hintedUntil = 0, now + hint.Pause
	if way == nil then
		view.Notice("Nothing to hit here. Strike at monsters and at ore in the walls.", "Info")
		return
	end
	local ahead = cameraWay()
	local forward, right = way.Unit:Dot(ahead), way.Unit:Dot(Vector3.new(-ahead.Z, 0, ahead.X))
	local side = if forward > 0.7
		then "ahead"
		elseif forward < -0.7 then "behind you"
		elseif right > 0 then "to your right"
		else "to your left"
	view.Notice(
		`Nothing to hit here. The nearest ore is {side}, {math.max(1, math.floor(far / 10 + 0.5))} steps away.`,
		"Info"
	)
end

local function canAct(): boolean
	return state ~= nil and number ~= nil and number > 0 and not state.Down and not view.IsOpen()
end

-- The hero faces the blow, and goes into it.
local function turnTo(body: Model, way: Vector3)
	local root = body:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and way.Magnitude > 0.5 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
		root.AssemblyLinearVelocity += way * Feel.Lunge
	end
end

local function strike()
	local now = os.clock()
	local body, from = host(), bodyPlace()
	if not canAct() or now < hitUntil or body == nil or from == nil then
		return
	end
	hitUntil = now + RULES.Hit.Cooldown
	combo = if now <= comboUntil then combo % RULES.Combo.Every + 1 else 1
	comboUntil = now + RULES.Combo.Within
	local way = strikeWay(body, from)
	Remotes.FireServer("DeepHit", way)
	turnTo(body, way)
	DeepFx.Swing(player.UserId, combo, way)
	tellWhere(from)
end

local function dash()
	local now = os.clock()
	local body = host()
	if not canAct() or now < dashUntil or body == nil then
		return
	end
	dashUntil = now + RULES.Dash.Cooldown
	Remotes.FireServer("DeepDash", walkWay(body) or cameraWay())
end

local function skill()
	local now = os.clock()
	local leads = if state then PartyConfig.Heroes[state.Party.Hero] else nil
	if not canAct() or now < skillUntil or leads == nil then
		return
	end
	skillUntil = now + leads.Skill.Cooldown
	Remotes.FireServer("DeepSkill")
end

-- Going places -----------------------------------------------------------------------------------------------------------

local function ask(level: number)
	if os.clock() < askedUntil then
		return
	end
	askedUntil = os.clock() + WAIT_SECONDS
	Remotes.FireServer("DeepEnter", level)
end

-- For the stair and for the key of the HUD: first comes who goes along.
function DeepController.Enter()
	local party: any = controllers.PartyController
	if number == nil and party and not busy() then
		party.Open()
	end
end

local function focusCard()
	if Screen.Input() == "Gamepad" then
		GuiService.SelectedObject = view.CardFirst
	end
end

-- The next thing somebody in the camp has to say; the first word may be about how deep one may go.
local said: { [string]: number } = {}

local function talk(folk: CampConfig.Folk, deepest: number)
	local lines = table.clone(folk.Lines)
	local level = DeepConfig.Levels[math.clamp(deepest, 1, #DeepConfig.Levels)]
	local way = CampConfig.Ways[math.clamp(deepest, 1, #CampConfig.Ways)]
	if folk.Ways and level and way then
		table.insert(lines, 1, string.format(way, level.Name))
	end
	if #lines == 0 then
		return
	end
	local index = (said[folk.Key] or 0) % #lines + 1
	said[folk.Key] = index
	view.Say(`{folk.Name} {folk.Job}`, lines[index])
	if controllers.SoundController then
		controllers.SoundController.Play("Click", 0.6)
	end
end

-- The guardian who bars the shaft of a level, or nil when it is open to this golem.
local function barredBy(now: DeepPlace.State, level: number): string?
	local boss = if level > 0 and level <= LAST then DeepConfig.Levels[level].Boss else nil
	if boss == nil or now.Deepest > level or DeepSim.IsGateOpen(level, now.Finds, now.Power) then
		return nil
	end
	return DeepConfig.Mobs[boss].Name
end

-- Whether the shaft of the level one stands on can be taken.
local function shaftOpen(now: DeepPlace.State, level: number): boolean
	local goal = now.Goal
	return if goal then goal.Done >= goal.Need else barredBy(now, level) == nil
end

local function goalText(goal: DeepSim.Goal): string
	local text = GOALS[goal.Kind] or ""
	if goal.Kind == "Guardian" and goal.Need > 1 then
		text = "Beat both guardians"
	end
	return if goal.Need > 1 then `{text}: {goal.Done} of {goal.Need}` else text
end

-- Where two guardians have to be beaten: how many are, for the bar of the one that is awake
local function beatenText(): string?
	local goal = if state then state.Goal else nil
	return if goal and goal.Kind == "Guardian" and goal.Need > 1 then `{goal.Done} of {goal.Need} beaten` else nil
end

local function showGoal(goal: DeepSim.Goal?)
	if goal == nil then
		view.Goal(nil)
	elseif goal.Done >= goal.Need then
		view.Goal("The shaft is open", 1)
	else
		view.Goal(goalText(goal), goal.Done / goal.Need)
	end
end

local function use(place: Place)
	local now = state
	if place == "Door" then
		DeepController.Enter()
	elseif now == nil or now.Down then
		return
	elseif place == "Stair" then
		Remotes.FireServer("DeepLeave")
	elseif place == "Anvil" then
		view.OpenAnvil()
		focusCard()
	elseif place == "Lift" then
		local level, guardian = number or 0, barredBy(now, now.Deepest)
		local might = DeepSim.Might(now.Power)
		-- The same word as on the sheet at the door: whoever rides on from below never saw that
		local risk: { [number]: string } = {}
		local store: any = controllers.TownStore
		local town: any = if store then store.Mine() else nil
		local led: any = nil
		for _, party in if town then town.Expeditions else {} do
			led = if party.Led then party else led
		end
		if led and led.Crew then
			local crew: { [string]: number } = {}
			for kind, count in led.Crew do
				crew[kind] = math.max(0, count - (now.Party.Hurt[kind] or 0))
			end
			for deep = 1, LAST do
				local ready = Parties.Ready(town, deep, now.Party.Hero, crew)
				if ready < 0.95 then
					risk[deep] = Parties.ReadyWord(ready)
				end
			end
		end
		view.OpenLift({
			Current = level,
			Deepest = now.Deepest,
			CanGoDown = now.Lift == "Shaft" and shaftOpen(now, level),
			Floor = Endless.Start(now.Depth),
			Risk = risk,
			Gate = if guardian and now.Deepest >= LAST
				then `Beat {guardian}.`
				elseif
					guardian
				then `Beat {guardian}, or raise Skin and Fists to {DeepConfig.GateMight[now.Deepest]} at the anvil (now {might}).`
				else nil,
		})
		focusCard()
	elseif place == "Shelf" then
		view.OpenShelf()
		focusCard()
	else
		for _, folk in CampConfig.Folk do
			if folk.Key == place then
				talk(folk, now.Deepest)
			end
		end
	end
end

local function near(at: Vector3, spot: { X: number, Z: number }, within: number?): boolean
	local x, z = DeepPlace.ToLocal(0, at)
	return (x - spot.X) ^ 2 + (z - spot.Z) ^ 2 <= (within or RULES.UseRadius) ^ 2
end

local function placeNow(): Place?
	local at = bodyPlace()
	if at == nil or view.IsOpen() then
		return nil
	end
	local now = state
	if number == nil then
		local door = DeepConfig.Door
		return if not busy()
				and not choosing()
				and flat(at - door.Position).Magnitude <= door.Radius
			then "Door"
			else nil
	elseif number == 0 then
		for _, folk in CampConfig.Folk do
			if near(at, folk, CampConfig.TalkRadius) then
				return folk.Key :: Place
			end
		end
		if near(at, CampConfig.Shelf, CampConfig.ShelfRadius) then
			return "Shelf"
		elseif near(at, CAMP.Lift) then
			return "Lift"
		elseif near(at, CAMP.Anvil) then
			return "Anvil"
		elseif near(at, CAMP.Stair) then
			return "Stair"
		end
		return nil
	end
	return if now and now.Lift and not now.Down then "Lift" else nil
end

-- News -------------------------------------------------------------------------------------------------------------------

local function quality(): "High" | "Medium" | "Low"
	local chosen = Settings.GetQuality()
	if chosen ~= "Auto" then
		return chosen
	end
	return if Screen.Input() == "Touch" or Settings.Level() == "Low" then "Low" else "Medium"
end

-- Roblox makes the body see-through when its own camera comes near, which it does behind walls. This one never does.
local function keepSolid()
	local character = player.Character
	local folder = if character then character:FindFirstChild(HeroLook.Folder) else nil
	for _, home in { character, folder } :: { Instance } do
		for _, part in home:GetChildren() do
			if part:IsA("BasePart") and part.LocalTransparencyModifier ~= 0 then
				part.LocalTransparencyModifier = 0
			end
		end
	end
end

local function leave()
	if number == nil then
		return
	end
	number = nil
	striking = false
	view.Boss({})
	DeepFx.Clear()
	DeepLegend.Clear()
	DeepMobs.Clear()
	DeepParty.Clear()
	DeepWorld.Clear()
	DeepAir.Clear()
	DeepLight.Leave()
	DeepLight.Step(host())
	DeepCamera.Leave()
	controllers.CameraController.SetAway(false)
	HeroPose.Clear()
	PlayerList.Hide("Deep", false)
	DeepController.Changed:Fire(false)
end

local function draw(new: DeepPlace.State, level: number)
	local first = number == nil
	number = level
	danger = 0
	askedUntil = 0
	view.Close()
	view.Boss({})
	DeepMobs.Clear()
	DeepParty.Enter(level)
	DeepFx.Enter(level)
	DeepWorld.Enter(level, new.Map, new.Left, quality(), new.SiteLeft)
	DeepAir.Enter(level, quality())
	DeepLight.Enter(level)
	controllers.CameraController.SetAway(true)
	DeepCamera.Enter()
	if first then
		PlayerList.Hide("Deep", true) -- it would lie over Leave
		DeepController.Changed:Fire(true)
	end
	local look = DeepConfig.Levels[level]
	if look and new.Goal then
		view.Banner(`Floor {level}: {look.Name}`, look.Text, 3.2)
		bannerUntil = os.clock() + 3.2
	elseif look then
		view.Banner(look.Name, look.Text, 2.6)
	elseif first then
		view.Banner(CAMP.Name, "Safe and warm. The lift goes down.", 2.6)
	end
end

local function onState(new: DeepPlace.State)
	local level = new.Level
	if level == nil then
		state = nil
		leave()
		return
	end
	local before = state
	state = new
	CampArea.SetFinds(new.Finds)
	if level ~= number or new.Map then
		-- A level without its map: the state with the map is still on its way
		if level > 0 and new.Map == nil then
			return
		end
		draw(new, level)
	end
	view.State(new)
	skillUntil = os.clock() + new.Party.Skill
	if level == 0 then
		DeepParty.Rest(new.Party.Up)
	end
	local guardian = barredBy(new, level)
	DeepWorld.SetShaft(shaftOpen(new, level))
	showGoal(new.Goal)
	if guardian and new.Lift == "Shaft" and (before == nil or before.Lift ~= "Shaft") then
		local need, have = DeepConfig.GateMight[level], DeepSim.Might(new.Power)
		view.Notice(
			if need == nil
				then `{guardian} bars this shaft. Beat it, and the endless depths are open to you.`
				else `{guardian} bars this shaft. Beat it, or forge Thick Skin and Heavy Fists to {need} together. You have {have}.`,
			"Bad"
		)
	elseif not shaftOpen(new, level) and new.Lift == "Shaft" and (before == nil or before.Lift ~= "Shaft") then
		view.Notice("This shaft is still barred. Look at the bar above for what opens it.", "Bad")
	end
	local stash = new.Stash
	DeepWorld.SetStash(if stash and stash.Level == level then DeepPlace.ToWorld(level, stash.X, stash.Z) else nil)
end

local function playSound(name: string, loudness: number?)
	if controllers.SoundController then
		controllers.SoundController.Play(name, loudness)
	end
end

local function listGoods(goods: { [string]: number }): string
	local parts = {}
	for index = #DeepConfig.Worth, 1, -1 do
		local good = DeepConfig.Worth[index]
		if goods[good] then
			table.insert(parts, `{goods[good]} {string.lower(GoodsConfig[good].Name)}`)
		end
	end
	return table.concat(parts, ", ")
end

local function onEvent(event: DeepSim.Event)
	local kind, now = event.Kind, os.clock()
	local mine = event.Id == player.UserId
	if kind == "VeinHit" and event.Vein then
		DeepWorld.VeinHit(event.Vein, event.Left or 0)
	elseif kind == "VeinBroken" and event.Vein then
		DeepFx.Event(event) -- while the vein still has its place
		DeepWorld.VeinBroken(event.Vein)
		return
	elseif kind == "VeinBack" and event.Vein then
		DeepWorld.VeinBack(event.Vein)
	elseif kind == "Loot" and mine and event.Goods then
		view.Loot(event.Goods)
	elseif kind == "Hurt" and mine then
		view.Hurt(math.clamp((event.Amount or 0) / 40, 0.2, 1))
	elseif kind == "Down" and mine then
		striking = false
		-- A level that nobody is on stands still for a while, its guardian too
		local hurt: string? = nil
		for _, boss in if (number or 0) <= LAST then DeepMobs.Bosses() else {} do
			hurt = if boss.Share < 0.9 then boss.Name else hurt
		end
		view.Down(RULES.DownSeconds, hurt, math.floor(RULES.KeepSeconds / 60))
	elseif kind == "MateDown" and mine then
		local fallen = PartyConfig.Kinds[event.Name or ""]
		if fallen and now > downUntil then
			downUntil = now + 4
			view.Notice(`Somebody of your {string.lower(fallen.Name)} is hurt and goes home to rest.`, "Bad")
		end
	elseif kind == "LevelUp" and mine then
		local hero = InsideConfig.Heroes[event.Name or ""]
		view.Banner(
			`{if hero then hero.Name else "Your hero"} is level {event.Amount or 1}`,
			"Stronger, and so is their rune.",
			2.6
		)
	elseif kind == "Gear" and mine and GearConfig.Pieces[event.Name or ""] then
		local id = event.Name :: string
		local piece, grade = GearConfig.Pieces[id], Gear.GradeOf(event.Amount or 1)
		local title = if grade > 1 then `{piece.Name}, grade {grade}` else piece.Name
		-- After what the guardian left for the shelf
		task.delay(math.max(0.8, bannerUntil - now), function()
			if number ~= nil then
				view.Banner(title, `{Gear.Words(id, grade)}.`, 3.6)
				playSound("Secret")
			end
		end)
	elseif kind == "Skill" and mine then
		local leads = PartyConfig.Heroes[event.Name or ""]
		if leads then
			view.Notice(`{leads.Skill.Name}!`, "Good")
		end
	elseif kind == "Banked" and event.Goods then
		view.Notice(`Sent home: {listGoods(event.Goods)}.`, "Good")
		if controllers.SoundController then
			controllers.SoundController.Play("Cheer")
		end
	elseif kind == "StoresFull" then
		-- It comes again as long as one stands in the light
		if now >= storesUntil then
			storesUntil = now + 120
			view.Notice("The town's stores are full. The rest stays in your bag.", "Info")
		end
	elseif kind == "Goal" and state and state.Goal then
		local goal = state.Goal
		goal.Done = math.max(goal.Done, event.Amount or 0)
		showGoal(goal)
		if event.Left == 0 then
			DeepWorld.SetShaft(true)
			view.Banner("The shaft is open!", "Follow the blue mark further down.", 3)
			bannerUntil = now + 3
			playSound("BigCheer")
		end
	elseif kind == "Record" then
		-- After the name of the floor
		task.delay(3.4, function()
			if number ~= nil then
				view.Notice(`Floor {event.Amount or 0}: nobody of your town has been deeper!`, "Good")
				playSound("Cheer")
			end
		end)
	elseif kind == "Landmark" then
		local more = math.floor(EndlessConfig.Mark.Health * (event.Amount or 1) * 100 + 0.5)
		task.delay(6.8, function()
			if number ~= nil then
				view.Banner(
					"A mark of the depths",
					`In the mine your heroes have {more}% more health and force, for good. You can start from here now.`,
					4
				)
				playSound("Secret")
			end
		end)
	elseif kind == "Deeper" then
		view.Banner("You found the shaft!", `Level {event.Amount or 0} is open now.`, 3)
		if controllers.SoundController then
			controllers.SoundController.Play("BigCheer")
		end
	elseif kind == "Full" and now > fullUntil then
		fullUntil = now + 4
		view.Notice("Your bag is full. Take it to a lift.", "Info")
	elseif kind == "TooHard" and now > hardUntil then
		hardUntil = now + 3
		view.Notice(`Too hard. It takes a level {event.Amount or 0} pick.`, "Bad")
	elseif kind == "Hazard" then
		if event.Name then
			view.Notice(event.Name, "Bad")
		end
	elseif kind == "SiteHit" and event.Site then
		DeepWorld.SiteHit(event.Site, event.Left or 0)
	elseif kind == "SiteUsed" and event.Site then
		local fight = number ~= nil and DeepWorld.SiteDoes(event.Site) == "Fight"
		if not fight then
			DeepWorld.SiteUsed(event.Site) -- a guarded coffer opens when its guards are beaten
		end
		if (mine or fight) and event.Name then
			view.Notice(event.Name, if fight then "Bad" else "Good")
		end
	elseif kind == "Guards" then
		view.Notice("More guards are coming!", "Bad")
	elseif kind == "GuardsDown" and event.Site then
		DeepWorld.SiteUsed(event.Site)
		view.Notice("The guards are beaten. The coffer is open!", "Good")
		playSound("Secret")
	elseif kind == "BlessOver" then
		view.Notice("The strength of the runes fades.", "Info")
	elseif kind == "SitesDone" and event.Name then
		view.Notice(event.Name, "Good")
	elseif kind == "SiteBack" and event.Site then
		DeepWorld.SiteBack(event.Site)
	elseif kind == "NookOpen" then
		DeepWorld.NookOpen()
		local nook = if number then DeepConfig.Levels[number].Nook else nil
		if nook then
			view.Notice(nook.Text, "Good")
		end
	elseif kind == "Stolen" and mine then
		view.Notice("A thief! Catch it before it gets away.", "Bad")
	elseif kind == "Found" and event.Level and event.Amount then
		local find = DeepConfig.Levels[event.Level].Finds[event.Amount]
		if find then
			view.Banner(find.Name, find.Text, 3.4)
			bannerUntil = now + 3.4
			playSound("Secret")
			local boss = DeepConfig.Levels[event.Level].Boss
			if boss and DeepConfig.Mobs[boss].Find == event.Amount and DeepConfig.Levels[event.Level + 1] then
				view.Notice(
					if event.Level == LAST
						then "The last shaft is open. Nobody knows how deep it goes."
						else `The shaft to level {event.Level + 1} is open.`,
					"Good"
				)
			end
		end
	elseif kind == "Reward" and event.Level then
		local reward = DeepConfig.Levels[event.Level].Reward
		view.Notice(`All three found: {reward.Name}. {reward.Text}`, "Good")
		playSound("BigCheer")
	elseif (kind == "Woke" or kind == "Fury") and event.Name then
		local config = DeepConfig.Mobs[event.Name]
		if config and config.Boss then
			view.Wake(config.Name, if kind == "Fury" and config.Fury then config.Fury.Text else config.Text, 2.8)
		end
	elseif kind == "Danger" then
		danger = event.Amount or 0
		if danger == 3 then
			view.Notice("The Deep has noticed you. More are coming.", "Info")
		elseif danger == RULES.Danger.Most then
			view.Notice("They are everywhere. Get to a lift!", "Bad")
		end
	end
	DeepMobs.Event(number or 0, event)
	DeepParty.Event(event)
	DeepFx.Event(event)
end

-- Every frame ------------------------------------------------------------------------------------------------------------

-- Clockwise from where the picture looks.
local function angleTo(from: Vector3, to: Vector3): (number, number)
	local way = flat(to - from)
	local ahead = cameraWay()
	local right = ahead:Cross(Vector3.yAxis)
	return math.atan2(way:Dot(right), way:Dot(ahead)), way.Magnitude
end

local function compass(from: Vector3): { DeepView.Mark }
	local marks: { DeepView.Mark } = {}
	local now, level = state, number
	local map = DeepWorld.Map()
	if now == nil or level == nil or map == nil then
		return marks
	end
	local function add(name: string, x: number, z: number)
		local angle, far = angleTo(from, DeepPlace.ToWorld(level, x, z))
		if far > RULES.LiftRadius then
			table.insert(marks, { Name = name, Angle = angle, Far = far })
		end
	end
	local shut = not shaftOpen(now, level)
	if shut and now.Goal then
		local kind = now.Goal.Kind
		local site = if kind == "Seals"
			then DeepWorld.NearestSite(EndlessConfig.Seal, from)
			elseif kind == "Waves" then DeepWorld.NearestSite("RoomGuarded", from)
			else nil
		if site then
			local angle, far = angleTo(from, site)
			table.insert(marks, { Name = if kind == "Seals" then "Seal" else "Coffer", Angle = angle, Far = far })
		end
	end
	if shut and map.Arena then
		add("Guardian", map.Arena.X, map.Arena.Z)
	end
	add("Lift", map.Entry.X, map.Entry.Z)
	if map.Shaft and not (shut and now.Goal) then
		add("Shaft", map.Shaft.X, map.Shaft.Z)
	end
	if now.Stash and now.Stash.Level == level then
		add("Stash", now.Stash.X, now.Stash.Z)
	end
	return marks
end

local function step(dt: number)
	local mode = "None"
	if number ~= nil then
		mode = if number == 0 then "Camp" else "Mine"
	elseif not busy() then
		mode = "Door"
	end
	view.Mode(mode)
	local place = placeNow()
	if place ~= shownPlace then
		shownPlace = place
		view.Near(place)
		DeepController.NearChanged:Fire(place ~= nil)
	end
	if number == nil then
		return
	end
	if striking then
		strike()
	end
	local at = bodyPlace()
	local feet = if at then Vector3.new(at.X, DeepPlace.ToWorld(number, 0, 0).Y, at.Z) else nil
	local guardian: Vector3?, heads: { Vector3 } = nil, {}
	if feet and number > 0 then
		guardian, heads = DeepMobs.Guardian(feet, Feel.Camera.Guardian.Within)
	end
	DeepCamera.Step(dt, feet, {
		Lean = if feet and number > 0 then DeepMobs.Crowd(feet, Feel.Camera.Fight.Within) else nil,
		Guardian = guardian,
		Heads = heads,
		Covered = view.Covered(),
	})
	DeepLight.Step(host())
	DeepWorld.Step(dt, feet)
	DeepAir.Step(dt, playSound)
	local camera = workspace.CurrentCamera
	DeepSight.Look(if camera then camera.CFrame.Position else nil, feet)
	DeepMobs.Step(dt)
	DeepParty.Step(dt)
	DeepLegend.Step(dt)
	DeepFx.Step(dt)
	keepSolid()
	if number > 0 and at then
		local now = os.clock()
		view.Tick({
			Hit = 0, -- its pause is too short to show
			Dash = math.clamp((dashUntil - now) / RULES.Dash.Cooldown, 0, 1),
			Skill = math.max(0, skillUntil - now),
		}, compass(at))
		view.Boss(DeepMobs.Bosses(), beatenText())
	end
end

local function useNearest()
	if view.IsOpen() then
		view.Close()
	elseif shownPlace then
		use(shownPlace)
	end
end

local function onBegan(input: InputObject, processed: boolean)
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonB and number ~= nil and view.IsOpen() then
		view.Close()
		return
	end
	if processed then
		return
	end
	if key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonX then
		useNearest()
	elseif number == nil then
		return
	elseif
		key == Enum.KeyCode.F
		or key == Enum.KeyCode.ButtonR2
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		striking = true
		strike()
	elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonB then
		dash()
	elseif key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonY then
		skill()
	end
end

local function onEnded(input: InputObject)
	local key = input.KeyCode
	if
		key == Enum.KeyCode.F
		or key == Enum.KeyCode.ButtonR2
		or input.UserInputType == Enum.UserInputType.MouseButton1
	then
		striking = false
	end
end

function DeepController:Init(loaded: { [string]: any })
	controllers = loaded
end

function DeepController:Start()
	if RemoteConfig.DeepEnter == nil then
		return -- DeepService says so on the server
	end
	DeepCamera.Start()
	DeepFx.Start(controllers, player.UserId)
	DeepWorld.OnRedrawn(DeepMobs.Clear)
	local actions: DeepView.Actions = {
		HitDown = function()
			striking = true
			strike()
		end,
		HitUp = function()
			striking = false
		end,
		Dash = dash,
		Skill = skill,
		Leave = function()
			Remotes.FireServer("DeepLeave")
		end,
		Use = use,
		Go = function(level: number)
			view.Close()
			ask(level)
		end,
		Buy = function(id: string)
			Remotes.FireServer("BuyPower", id)
		end,
		Closed = function()
			GuiService.SelectedObject = nil
		end,
	}
	Screen.Mount("Deep", 6, function(width: number, height: number, input: Screen.Input, mount: Screen.Mount)
		if view == nil then
			view = DeepView.new(mount.Root, actions)
		end
		view.Layout(width, height, input)
	end)
	while view == nil do
		task.wait()
	end
	Remotes.OnClientEvent("DeepState", onState)
	Remotes.OnClientEvent("DeepEvents", function(events: { DeepSim.Event })
		if number == nil then
			return
		end
		for _, event in events do
			onEvent(event)
		end
	end)
	-- The island's own messages are hidden down here
	Remotes.OnClientEvent("Notify", function(text: string, tone: any)
		if number ~= nil then
			view.Notice(text, tone)
		end
	end)
	Remotes.OnClientEvent("DeepMoves", function(packed: buffer)
		if number and number > 0 then
			DeepMobs.Moves(number, DeepPlace.UnpackMoves(packed), os.clock())
		end
	end)
	Remotes.OnClientEvent("DeepCrew", function(packed: buffer)
		if number and number > 0 then
			DeepParty.Moves(DeepPlace.UnpackCrew(packed), os.clock())
		end
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		if number ~= nil then
			HeroPose.Step(player.Character, dt)
		end
	end)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputEnded:Connect(onEnded)
	RunService:BindToRenderStep("TownDeep", Enum.RenderPriority.Camera.Value + 3, step)
end

return DeepController
