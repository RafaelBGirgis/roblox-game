--!strict
-- A golem is heavy to move: between the player's stick and their Humanoid this puts a body that gets going, turns and stops
-- over a while, loses a little of its pace with every step and bends its knees before it jumps. Not in a fight, and not for a
-- hero. How the body itself gives is in Juice/Heft; the numbers of both are in Config/HeftConfig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local HeftConfig = require(Shared.Config.HeftConfig)

local Juice = script.Parent.Parent:WaitForChild("Juice")
local Heft = require(Juice.Heft)
local HeftRules = require(Juice.HeftRules)

local HeftController = { Priority = 76 }

local MOVE = HeftConfig.Move
local LAUNCH_SECONDS = 0.3 -- after a jump, before the next one can begin

local player = Players.LocalPlayer :: Player
local controls: any = nil
local drive: HeftRules.Drive? = nil
local crouchedAt: number? = nil
local jumpedAt = -math.huge
local steered: Vector3? = nil
local led = false -- the player's hand is on something else: only Steer moves the golem

local function findControls(): any
	if controls == nil then
		local scripts = player:FindFirstChildOfClass("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local ok, found = pcall(function()
				local loaded: any = (require :: any)(module)
				return loaded:GetControls()
			end)
			controls = if ok then found else nil
		end
	end
	return controls
end

-- Whether a push of these controls is meant as the camera sees it. Tapping to walk is not.
type Active = { IsMoveVectorCameraRelative: ((Active) -> boolean)? }
local function isRelative(active: Active?): boolean
	local ask = active and active.IsMoveVectorCameraRelative
	return active == nil or ask == nil or ask(active)
end

-- Where the player wants to go, along the ground of the world, length 0..1
local function wish(from: any): Vector3
	local push = from:GetMoveVector() :: Vector3
	local camera = workspace.CurrentCamera
	if push.Magnitude < 0.01 or camera == nil then
		return Vector3.zero
	end
	if not isRelative(from.activeController) then
		return Vector3.new(push.X, 0, push.Z)
	end
	-- The camera's right side is level also when it looks straight down
	local right = camera.CFrame.RightVector
	right = Vector3.new(right.X, 0, right.Z).Unit
	local way = right * push.X + right:Cross(Vector3.yAxis) * push.Z
	return if way.Magnitude > 1 then way.Unit else way
end

local function letGo(character: Model?)
	if crouchedAt and character then
		Heft.Crouch(character, 0)
	end
	drive, crouchedAt = nil, nil
end

local function stepJump(character: Model, humanoid: Humanoid, scale: number)
	local now = os.clock()
	local state = humanoid:GetState()
	local grounded = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
	local since = crouchedAt
	if since then
		if not grounded then
			crouchedAt = nil
			Heft.Crouch(character, 0)
		elseif now - since >= Heft.Mix(MOVE.JumpSeconds, scale) then
			crouchedAt, jumpedAt = nil, now
			Heft.Crouch(character, 0)
			humanoid.Jump = true
		else
			humanoid.Jump = false
		end
	elseif humanoid.Jump and grounded and now - jumpedAt > LAUNCH_SECONDS then
		crouchedAt = now
		Heft.Crouch(character, 1)
		humanoid.Jump = false
	end
end

-- After Roblox's own controls have moved the character in this frame
local function step(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	local from = findControls()
	if
		character == nil
		or humanoid == nil
		or root == nil
		or from == nil
		or humanoid.Health <= 0
		or root.Anchored
		or character:GetAttribute("Hunched") ~= true -- a hero
		or character:GetAttribute("Fighting") == true
		or character:GetAttribute("Sitting") == true
	then
		letGo(character)
		return
	end
	local scale = Body.Scale(character)
	if led then
		humanoid.Jump = false
	end
	stepJump(character, humanoid, scale)

	local way = if led then Vector3.zero else wish(from)
	if steered and way.Magnitude < 0.05 then
		way = steered
	end
	local now = drive
	if now == nil then
		if way.Magnitude < 0.05 then
			if led then
				player:Move(Vector3.zero, false) -- not where Roblox's own controls send it
			end
			return
		end
		local look = root.CFrame.LookVector
		local level = math.max(1e-3, math.sqrt(look.X * look.X + look.Z * look.Z))
		local made: HeftRules.Drive = { X = look.X / level, Z = look.Z / level, Share = 0 }
		drive, now = made, made
	end
	local going = now :: HeftRules.Drive
	HeftRules.Drive(going, way.X, way.Z, {
		StartSeconds = Heft.Mix(MOVE.StartSeconds, scale),
		StopSeconds = Heft.Mix(MOVE.StopSeconds, scale),
		Turn = math.rad(Heft.Mix(MOVE.Turn, scale)),
		Pivot = MOVE.Pivot,
		Breakaway = MOVE.Breakaway,
	}, dt)
	local share = going.Share * (1 - MOVE.StepDip * Heft.Dip(character))
	player:Move(Vector3.new(going.X, 0, going.Z) * share, false)
	if going.Share <= 0 then
		drive = nil
	end
end

-- For whoever walks the golem without the player's hand on the stick: the way to go, level, length 0..1, until it is changed
-- or nil. It starts, turns and stops by it as heavily as by the stick, and the stick goes before it. Not heard in a fight,
-- or by a hero.
function HeftController.Steer(way: Vector3?)
	steered = if way then Vector3.new(way.X, 0, way.Z) else nil
end

-- In a battle seen from above the keys push the picture, and the golem goes only where Steer says
function HeftController.Lead(on: boolean)
	led = on
end

-- Whether the player's own hand moves the golem now
function HeftController.IsHeld(): boolean
	local from = findControls()
	return from ~= nil and wish(from).Magnitude >= 0.05
end

function HeftController:Start()
	RunService:BindToRenderStep("TownHeft", Enum.RenderPriority.Input.Value + 1, step)
end

return HeftController
