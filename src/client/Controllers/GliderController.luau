--!strict
-- GliderController: flies the local character's glider and handles updraft pads.
-- * Updraft pads (CollectionService tag "Updraft") launch you upward and away from the island/hub.
-- * After GlideDeployDelay seconds of free fall with nothing close below, the glider opens:
--   a slow, steady sink and steering with the normal movement controls (keyboard, thumbstick, touch).
-- * It closes when you land, climb, swim or sit. The server shows the wings to everyone (GliderState).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local GliderController = {}

local SoundController: any

local player = Players.LocalPlayer
local character: Model? = nil
local humanoid: Humanoid? = nil
local root: BasePart? = nil
local gliding = false
local fallTime = 0
local glideDirection = Vector3.zero
local lastLaunch = 0
local antiGravity: VectorForce? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local LANDED_STATES = {
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Dead] = true,
}

local function groundDistance(position: Vector3, maxDistance: number): number?
	local result = workspace:Raycast(position, Vector3.new(0, -maxDistance, 0), rayParams)
	return if result then (position - result.Position).Magnitude else nil
end

local function setGliding(value: boolean)
	if gliding == value then
		return
	end
	gliding = value
	fallTime = 0
	local force = antiGravity
	local currentRoot = root
	if force and currentRoot then
		-- Cancel gravity while gliding so the velocity we set each frame is exactly what you get.
		force.Force = Vector3.new(0, currentRoot.AssemblyMass * workspace.Gravity, 0)
		force.Enabled = value
	end
	Remotes.FireServer("GliderState", value)
	if value and SoundController then
		SoundController:Play("Whoosh")
	end
end

local function onCharacter(newCharacter: Model)
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid", 10) :: Humanoid?
	root = newCharacter:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	rayParams.FilterDescendantsInstances = { newCharacter }
	gliding = false
	fallTime = 0
	antiGravity = nil
	local currentRoot = root
	if currentRoot then
		local attachment = Instance.new("Attachment")
		attachment.Name = "GliderAttachment"
		attachment.Parent = currentRoot
		local force = Instance.new("VectorForce")
		force.Name = "GliderLift"
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Enabled = false
		force.Parent = currentRoot
		antiGravity = force
	end
end

local function launch(pad: BasePart)
	local now = os.clock()
	local currentRoot = root
	if currentRoot == nil or now - lastLaunch < 1 then
		return
	end
	lastLaunch = now
	-- Push outward from the centre of whatever the pad belongs to (hub or island).
	local owner = pad:FindFirstAncestorWhichIsA("Model")
	local outward = Vector3.zero
	if owner then
		local offset = pad.Position - owner:GetPivot().Position
		outward = Vector3.new(offset.X, 0, offset.Z)
		outward = if outward.Magnitude > 0.1 then outward.Unit else Vector3.zero
	end
	currentRoot.AssemblyLinearVelocity = outward * 30 + Vector3.new(0, GameConfig.UpdraftVelocity, 0)
	glideDirection = outward
	if SoundController then
		SoundController:Play("Whoosh")
	end
end

local function watchPad(pad: Instance)
	if not pad:IsA("BasePart") then
		return
	end
	pad.Touched:Connect(function(hit: BasePart)
		local currentCharacter = character
		if currentCharacter and hit:IsDescendantOf(currentCharacter) then
			launch(pad)
		end
	end)
end

local function step(dt: number)
	local currentHumanoid = humanoid
	local currentRoot = root
	if currentHumanoid == nil or currentRoot == nil or currentHumanoid.Health <= 0 then
		if gliding then
			setGliding(false)
		end
		return
	end
	local state = currentHumanoid:GetState()
	local velocity = currentRoot.AssemblyLinearVelocity

	if not gliding then
		if state == Enum.HumanoidStateType.Freefall and velocity.Y < -4 then
			fallTime += dt
			if
				fallTime >= GameConfig.GlideDeployDelay
				and groundDistance(currentRoot.Position, GameConfig.GlideGroundClearance) == nil
			then
				local flat = Vector3.new(velocity.X, 0, velocity.Z)
				if flat.Magnitude > 1 then
					glideDirection = flat.Unit
				end
				setGliding(true)
			end
		else
			fallTime = 0
		end
		return
	end

	if LANDED_STATES[state] or groundDistance(currentRoot.Position, 3.6) ~= nil then
		setGliding(false)
		return
	end

	local move = currentHumanoid.MoveDirection
	if glideDirection.Magnitude < 0.5 then
		local look = currentRoot.CFrame.LookVector
		glideDirection = Vector3.new(look.X, 0, look.Z).Unit
	end
	if move.Magnitude > 0.1 then
		-- Turn smoothly toward the stick/keys.
		glideDirection = glideDirection:Lerp(Vector3.new(move.X, 0, move.Z).Unit, math.clamp(dt * 4, 0, 1))
		if glideDirection.Magnitude > 0.01 then
			glideDirection = glideDirection.Unit
		end
	end
	local carrying = player:GetAttribute("Carrying") == true
	local speed = if carrying then GameConfig.GlideCarrySpeed else GameConfig.GlideSpeed
	local forward = if move.Magnitude > 0.1 then speed else speed * 0.6
	-- Gravity is cancelled while gliding: keep any upward momentum from an updraft (bleeding it off),
	-- otherwise sink at a steady rate.
	local sink = if velocity.Y > 0 then velocity.Y - workspace.Gravity * dt else -GameConfig.GlideSinkSpeed
	currentRoot.AssemblyLinearVelocity = glideDirection * forward + Vector3.new(0, sink, 0)
	if glideDirection.Magnitude > 0.01 then
		currentRoot.CFrame = CFrame.lookAt(currentRoot.Position, currentRoot.Position + glideDirection)
	end
end

function GliderController.Init(_self: any, controllers: any)
	SoundController = controllers.SoundController
end

function GliderController.Start(_self: any)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	for _, pad in CollectionService:GetTagged("Updraft") do
		watchPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("Updraft"):Connect(watchPad)
	RunService.Heartbeat:Connect(step)
end

return GliderController
