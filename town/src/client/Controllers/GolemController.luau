--!strict
-- What is alive about a golem, on every giant near the camera: stone grows over the chest and draws back,
-- as the `ChestDoor` attribute says, the heart beats (faster on the run, brighter in a happy town, dimmer as courage goes in a fight), the eyes
-- blink. It also keeps arms and legs from swinging through the towns, and sits the golem down so that one can see into
-- his chest. Golems far from the camera show only their big stones (GolemConfig.DetailWithin). All of it is drawn on this
-- screen only.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BodyConfig = require(Shared.Config.BodyConfig)
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemCliffs = require(Shared.GolemCliffs)
local GolemMass = require(Shared.GolemMass)
local GolemShape = require(Shared.Config.GolemShape)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Types = require(Shared.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local Heft = require(script.Parent.Parent:WaitForChild("Juice"):WaitForChild("Heft"))
local Settings = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Settings"))
local LimbDoors = require(script.Parent.Parent:WaitForChild("City"):WaitForChild("LimbDoors"))

local GolemController = { Priority = 70 }

local HOST_TAG = "TownHost"
local SIDES: { [string]: number } = { Left = -1, Right = 1 }

type Joint = Motor6D -- or an AnimationConstraint, which has a Transform just the same

-- The stone before the cave in an arm, a leg or the skull
type Limb = { Doors: LimbDoors.Doors?, Open: number, Speed: number, Shown: number, ShownScale: number, Looked: boolean }

type Life = {
	Shell: Instance,
	Limbs: { [GridConfig.GridId]: Limb },
	Doors: { Golem.DoorStone },
	Door: number, -- like ChestDoor: 0 shut .. 100 open
	DoorSpeed: number,
	DoorShown: number, -- 0..1, what its stones were last set for
	DoorsAt: number, -- when to look for its stones again
	Heart: BasePart?,
	Light: PointLight?,
	HeartColor: Color3,
	Beat: number, -- 0..1, where in a beat
	BlinkAt: number,
	Lids: string, -- what the eyelids were last set for
	Sit: number, -- 0 standing .. 1 seated
}

local heartSize = Vector3.one
for _, stone in GolemShape.Chest do
	if stone.Name == "Heart" then
		heartSize = stone.Size
	end
end

-- What was last shown of a golem: every stone, or the big ones only
type Look =
	{ Shell: Instance, Near: boolean, At: number, Light: boolean, Shadow: boolean, Count: number, Rock: boolean? }

local lives: { [Instance]: Life } = {}
local looks: { [Instance]: Look } = {}
local random = Random.new()
local store: any = nil
local battle: any = nil
local stage: any = nil
local feet: any = nil
local view: any = nil

-- Parts of a shell may arrive one after the other, so whatever is missing is looked up again.
local function find(life: Life, now: number)
	if now >= life.DoorsAt then
		life.DoorsAt = now + 1
		life.Doors = Golem.Doors(life.Shell)
	end
	if life.Heart == nil then
		local heart = life.Shell:FindFirstChild("Heart")
		if heart and heart:IsA("BasePart") then
			life.Heart = heart
			life.HeartColor = heart.Color
		end
	end
	if life.Heart and life.Light == nil then
		life.Light = life.Heart:FindFirstChildOfClass("PointLight")
	end
end

local function lifeOf(host: Model): Life?
	local shell = host:FindFirstChild(Golem.Folder)
	if shell == nil then
		lives[host] = nil
		return nil
	end
	local life = lives[host]
	if life == nil or life.Shell ~= shell then
		local goal = host:GetAttribute("ChestDoor")
		local before = life
		local new: Life = {
			Shell = shell,
			Limbs = {}, -- their stones went with the old shell
			Doors = {},
			-- A new shell on the same body goes on where the old one was
			Door = if before then before.Door elseif typeof(goal) == "number" then goal else GolemConfig.DoorAjar,
			DoorSpeed = 0,
			DoorShown = -1,
			DoorsAt = 0,
			Heart = nil,
			Light = nil,
			HeartColor = Color3.new(1, 1, 1),
			Beat = random:NextNumber(),
			BlinkAt = os.clock() + random:NextNumber(0, GolemConfig.BlinkEvery[2]),
			Lids = "",
			Sit = if before then before.Sit else 0,
		}
		lives[host] = new
		life = new
	end
	find(life, os.clock())
	return life
end

-- Far away nobody can tell the fingers apart: the small stones are not shown there. Nothing of the shell itself is
-- changed, so the server's parts stay as they came.
local function showDetail(host: Model, far: number, now: number)
	local shell = host:FindFirstChild(Golem.Folder)
	if shell == nil then
		looks[host] = nil
		return
	end
	local look = looks[host]
	local same = look ~= nil and look.Shell == shell
	local reach = GolemConfig.DetailWithin * Body.Scale(host)
	local near = far <= reach * (if same and look.Near then GolemConfig.DetailSlack else 1)
	-- Stones of a far shell may still arrive: looked through again now and then
	if look == nil or not same or look.Near ~= near or (not near and now >= look.At) then
		local new: Look = {
			Shell = shell,
			Near = near,
			At = now + GolemConfig.DetailLookSeconds,
			-- As the server dresses it, until showWear has been here
			Light = look == nil or not same or look.Light,
			Shadow = look == nil or not same or look.Shadow,
			Count = if look and same then look.Count else 0,
			Rock = if look and same then look.Rock else nil,
		}
		looks[host] = new
		Golem.ShowDetail(shell, near)
	end
end

-- A sculpted golem wears lighter meshes on phones and far away. The server's parts stay; only their shape changes here.
local function showWear(host: Model, far: number)
	local look = looks[host]
	if look == nil or look.Shell:GetAttribute(Golem.Sculpted) ~= true then
		return
	end
	local light, shadow = Golem.Wears(Settings.Level(), far, Body.Scale(host), look.Light, look.Shadow)
	local count = #look.Shell:GetChildren()
	local more = count ~= look.Count -- stones that arrived late came as the server made them
	look.Count = count
	if shadow ~= look.Shadow or (more and not shadow) then
		look.Shadow = shadow
		Golem.Shade(look.Shell, shadow)
	end
	local kind = host:GetAttribute("GolemKind")
	if
		typeof(kind) == "string"
		and (light ~= look.Light or (more and not light))
		and Golem.Wear(look.Shell, kind, light)
	then
		look.Light = light
	end
	-- The rock that a player packed onto it has light meshes of its own, which may come later
	if more then
		look.Rock = nil
	end
	if
		typeof(kind) == "string"
		and light ~= look.Rock
		and GolemMass.Wear(look.Shell, kind, light)
		and GolemCliffs.Wear(look.Shell, kind, light)
	then
		look.Rock = light
	end
end

local function number(host: Instance, name: string, default: number): number
	local value = host:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

-- Heavy stone: gets going slowly and knocks together when it shuts
local function swing(door: number, speed: number, goal: number, dt: number): (number, number)
	local step = math.min(dt, 1 / 20)
	speed += ((goal - door) * GolemConfig.DoorStiffness - speed * GolemConfig.DoorDamping) * step
	door += speed * step
	if math.abs(goal - door) < 0.2 and math.abs(speed) < 2 then
		return goal, 0
	elseif door < 0 then
		return 0, math.abs(speed) * 0.25
	end
	return door, speed
end

local function moveDoors(host: Model, life: Life, scale: number, dt: number)
	local goal = number(host, "ChestDoor", GolemConfig.DoorAjar)
	life.Door, life.DoorSpeed = swing(life.Door, life.DoorSpeed, goal, dt)
	local open = math.clamp(life.Door / 100, 0, 1)
	-- Nothing is written while nothing moves. The server's own sizes come back when the body grows: those are put right.
	for _, stone in life.Doors do
		if
			open ~= life.DoorShown
			or (stone.Part.Size - stone.ShutSize:Lerp(stone.OpenSize, Golem.DoorShare(stone, open)) * scale).Magnitude
				> 0.002 * scale
		then
			life.DoorShown = open
			Golem.SetDoors(life.Doors, scale, open)
			break
		end
	end
end

-- Arms, legs and skull open while CityRenderer draws the caves in them.
local function moveLimbs(host: Model, life: Life, scale: number, dt: number)
	local renderer = if stage then stage.Renderer else nil
	if renderer == nil then
		return
	end
	local seated = host:GetAttribute("Sitting") == true
	for id in GridConfig.Shells do
		local goal = renderer.DoorGoal(host, id)
		local limb: any = life.Limbs[id]
		if limb == nil then
			if goal <= 0 then
				continue
			end
			local new: Limb =
				{ Doors = nil :: LimbDoors.Doors?, Open = 0, Speed = 0, Shown = -1, ShownScale = 0, Looked = false }
			life.Limbs[id] = new
			limb = new
		end
		if limb.Doors == nil or not LimbDoors.Holds(limb.Doors :: LimbDoors.Doors, host) then
			limb.Doors, limb.Shown = LimbDoors.new(host, id, scale), -1
		end
		local doors = limb.Doors
		if doors == nil then
			continue -- the shell is still arriving
		end
		limb.Open, limb.Speed = swing(limb.Open, limb.Speed, goal, dt)
		if goal <= 0 and limb.Open <= 0 then
			LimbDoors.Destroy(doors)
			life.Limbs[id] = nil
			continue
		end
		local open = math.clamp(limb.Open / 100, 0, 1)
		local looked = seated and renderer.LooksInto(host, id)
		if open ~= limb.Shown or scale ~= limb.ShownScale or looked ~= limb.Looked then
			limb.Shown, limb.ShownScale, limb.Looked = open, scale, looked
			LimbDoors.Set(doors, scale, open, looked)
		end
	end
end

-- 0..1 of a full run. The heart does not race when the body falls or is thrown.
local function effort(host: Model, scale: number): number
	local torso = host:FindFirstChild("UpperTorso")
	if torso == nil or not torso:IsA("BasePart") then
		return 0
	end
	local velocity = torso.AssemblyLinearVelocity
	local top = WorldConfig.RunSpeed * WorldConfig.StrollShare * (scale / 4) ^ BodyConfig.SpeedPower
	return math.clamp(Vector3.new(velocity.X, 0, velocity.Z).Magnitude / top, 0, 1)
end

local function fighterOf(townId: number): Types.Fighter?
	local state = (if battle then battle.State() else nil) :: Types.BattleState?
	for _, fighter in if state then state.Fighters else {} do
		if fighter.TownId == townId then
			return fighter
		end
	end
	return nil
end

-- One thump and a smaller one right after it
local function thump(at: number): number
	local first = math.max(0, 1 - at / 0.16)
	local second = if at > 0.24 then math.max(0, 1 - (at - 0.24) / 0.16) * 0.6 else 0
	return math.max(first, second)
end

local function beatHeart(life: Life, scale: number, run: number, joy: number, dt: number)
	local heart = life.Heart
	if heart == nil then
		return
	end
	life.Beat = (
		life.Beat + dt * (GolemConfig.BeatsAtRest + (GolemConfig.BeatsRunning - GolemConfig.BeatsAtRest) * run)
	) % 1
	local swell = thump(life.Beat)
	heart.Size = heartSize * scale * (1 + GolemConfig.BeatSize * swell)
	heart.Color = life.HeartColor:Lerp(Color3.new(0, 0, 0), (1 - joy) * 0.55)
	local light = life.Light
	if light then
		light.Range = GolemConfig.HeartRange * scale
		light.Brightness = GolemConfig.HeartLight * (0.25 + 0.75 * joy) * (0.8 + 0.4 * swell)
	end
end

local function blink(host: Model, life: Life, scale: number, down: boolean, now: number)
	local open = number(host, "Lids", 0)
	local share = open
	if down then
		share = 0.8
	elseif now >= life.BlinkAt then
		local age = (now - life.BlinkAt) / GolemConfig.BlinkSeconds
		if age >= 1 then
			life.BlinkAt = now + random:NextNumber(GolemConfig.BlinkEvery[1], GolemConfig.BlinkEvery[2])
		else
			share = math.max(open, math.min(1, 2 - math.abs(age * 2 - 1) * 2))
		end
	end
	-- Most of the time nothing moves, and then nothing is written
	local key = `{share}|{scale}`
	if key ~= life.Lids then
		life.Lids = key
		Golem.SetLids(life.Shell, scale, share, number(host, "Frown", 0))
	end
end

-- Limbs --------------------------------------------------------------------------------------------------------

local function jointOf(host: Model, part: string, name: string): Joint?
	local limb = host:FindFirstChild(part)
	local joint = limb and limb:FindFirstChild(name)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint :: any
	end
	return nil
end

local PARTS: { [string]: string } =
	{ Shoulder = "UpperArm", Elbow = "LowerArm", Wrist = "Hand", Hip = "UpperLeg", Ankle = "Foot" }

local function holdLimbs(host: Model, life: Life, dt: number)
	local seated = host:GetAttribute("Sitting") == true
	life.Sit = math.clamp(life.Sit + (if seated then dt else -dt) / BodyConfig.SitTweenSeconds, 0, 1)
	for side, sign in SIDES do
		local joints: { [string]: Joint } = {}
		for name, part in PARTS do
			local joint = jointOf(host, side .. part, side .. name)
			if joint then
				joints[name] = joint
				if life.Sit > 0 then
					joint.Transform = joint.Transform:Lerp(Golem.SitPose[side .. name], life.Sit)
				end
			end
		end
		local shoulder, elbow, hip = joints.Shoulder, joints.Elbow, joints.Hip
		if shoulder then
			shoulder.Transform = Golem.Limit("Shoulder", shoulder.Transform, sign)
			if elbow then
				elbow.Transform = Golem.LimitElbow(elbow.Transform, shoulder.Transform)
			end
		end
		if hip and life.Sit == 0 then
			hip.Transform = Golem.Limit("Hip", hip.Transform, sign)
		end
	end
end

-- Every frame --------------------------------------------------------------------------------------------------

local function step(dt: number)
	Heft.Undo()
	if feet then
		feet.PlantFeet()
	end
	local mine = Players.LocalPlayer.Character
	local building = view ~= nil and view.Focused() ~= nil -- the towns ride on the body: they hold still for that
	local camera = workspace.CurrentCamera
	local now = os.clock()
	for _, host in CollectionService:GetTagged(HOST_TAG) do
		if not host:IsA("Model") then
			continue
		end
		local torso = host:FindFirstChild("UpperTorso")
		if torso == nil or not torso:IsA("BasePart") or camera == nil then
			continue
		end
		local far = (torso.Position - camera.CFrame.Position).Magnitude
		showDetail(host, far, now)
		showWear(host, far)
		if far > GolemConfig.AnimateWithin then
			continue
		end
		local life = lifeOf(host)
		if life == nil then
			continue
		end
		local scale = Body.Scale(host)
		local townId = number(host, "TownId", 0)
		local town = (if store then store.Get(townId) else nil) :: KingdomTypes.KingdomState?
		local fighter = fighterOf(townId)
		local joy = if town then math.clamp(town.Mood, 0, 1) else 1
		if fighter and fighter.MaxCourage > 0 then
			joy = math.clamp(fighter.Courage / fighter.MaxCourage, 0, 1)
		end
		holdLimbs(host, life, dt)
		if far <= GolemConfig.DetailWithin * scale then
			Heft.Step(host, scale, life.Sit == 0 and not torso.Anchored and not (host == mine and building), dt)
		end
		moveDoors(host, life, scale, dt)
		moveLimbs(host, life, scale, dt)
		beatHeart(life, scale, effort(host, scale), joy, dt)
		blink(host, life, scale, fighter ~= nil and fighter.Status == "Down", now)
	end
	for host in lives do
		if not host:IsDescendantOf(workspace) then
			lives[host] = nil
		end
	end
	for host in looks do
		if not host:IsDescendantOf(workspace) then
			looks[host] = nil
		end
	end
end

function GolemController:Init(controllers: { [string]: any })
	store = controllers.TownStore
	battle = controllers.BattleController
	stage = controllers.StageController
	feet = controllers.BodyController
	view = controllers.CameraController
end

function GolemController:Start()
	RunService.PreSimulation:Connect(step) -- after the animations, before their poses are used
end

return GolemController
