--!strict
-- The camera. In play it is Roblox's own, set to a distance that suits the size of the body. While building it
-- glides to a district, fits it into the free part of the screen, and turns and zooms by finger, mouse or stick.
-- Whatever goes wrong, the camera is handed back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Feel = require(Ui.Feel)
local Settings = require(Ui.Settings)
local ViewMath = require(Ui.ViewMath)

type DistrictId = Types.DistrictId

local CameraController = { Priority = 35 }

local STEP_NAME = "TownCamera"
local player = Players.LocalPlayer :: Player
local townStore: any = nil

type Aim = { Yaw: number, Pitch: number, Zoom: number }

local district: DistrictId? = nil
local aim: Aim = { Yaw = 0, Pitch = 45, Zoom = 1 } -- where it wants to be
local now: Aim = { Yaw = 0, Pitch = 45, Zoom = 1 }
local nowTarget: Vector3? = nil -- relative to the body, so that a moving body does not smear the view
local nowDistance = 1 -- body units, before zoom
local nowOffset = Vector2.zero
local freeCenter: Vector2? = nil -- viewport pixels
local freeSize = Vector2.zero

local from: CFrame? = nil -- the glide in or out starts here
local glide = 1 -- 0..1
local leaving = false

local shakeStrength, shakeUntil = 0, 0
local touches: { [InputObject]: Vector2 } = {}
local mouseDrag: Vector2? = nil
local walkScale: number? = nil -- body scale the walking distance was last set for
local calmDistance: number? = nil -- body units; the player's own zoom from before a fight
local walkSet = 0 -- the latest change of the distance wins
local fightUnits: number? = nil -- body units; set during a fight
local lastRoot: Vector3? = nil

local function hostRoot(host: Model): BasePart?
	local root = host:FindFirstChild("HumanoidRootPart") or host.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function handBack()
	district, from, nowTarget, mouseDrag = nil, nil, nil, nil
	leaving = false
	glide = 1
	table.clear(touches)
	local camera = workspace.CurrentCamera
	if camera then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function flatFacing(root: BasePart): CFrame
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, flat.Unit) else CFrame.identity
end

-- Where Roblox's camera will pick up again.
local function walkingView(root: BasePart, camera: Camera, scale: number): CFrame
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	local direction = (flat - Vector3.new(0, 0.35, 0)).Unit
	local head = root.Position + Vector3.new(0, 1.5 * scale, 0)
	return CFrame.lookAt(head - direction * UiConfig.WalkDistance * scale, head)
end

local function readSticks(dt: number)
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local push = Vector2.new(input.Position.X, input.Position.Y)
			if push.Magnitude > 0.2 then
				CameraController.Orbit(push.X * UiConfig.StickOrbitSpeed * dt, -push.Y * UiConfig.StickOrbitSpeed * dt)
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 and input.Position.Z > 0.15 then
			CameraController.Zoom(1 - input.Position.Z * UiConfig.StickZoomSpeed * dt)
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 and input.Position.Z > 0.15 then
			CameraController.Zoom(1 + input.Position.Z * UiConfig.StickZoomSpeed * dt)
		end
	end
end

local function ease(share: number): number
	return TweenService:GetValue(share, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- The ground and the roof of every plot, from the point the camera looks at, in body units.
local function plotPoints(id: DistrictId): { Vector3 }
	local lift = UiConfig.DistrictViews[id].Lift
	local points = {}
	local config = DistrictConfig[id]
	if config.Inside then
		-- The whole opening of the room, floor to ceiling
		local top = 0
		for _, at in config.Plots do
			top = math.max(top, at.Y + UiConfig.BuildingHeight)
		end
		for _, x in { -0.5, 0.5 } do
			for _, y in { 0, top } do
				table.insert(points, Vector3.new(x * config.Size.X, y - lift, -config.Size.Y / 2))
			end
		end
	end
	for _, at in DistrictConfig[id].Plots do
		table.insert(points, at - Vector3.new(0, lift, 0))
		table.insert(points, at + Vector3.new(0, UiConfig.BuildingHeight * 0.6 - lift, 0))
	end
	return points
end

local function stepDistrict(camera: Camera, dt: number)
	local id = district
	if id == nil and not leaving then
		return
	end
	local character = player.Character
	local host = townStore and townStore.MyHost() or character
	local root = host and hostRoot(host)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if host == nil or root == nil or (humanoid and humanoid.Health <= 0) then
		handBack()
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local scale = Body.Scale(host)

	if leaving then
		glide = math.min(1, glide + dt / UiConfig.LeaveSeconds)
		local start = from or camera.CFrame
		camera.CFrame = start:Lerp(walkingView(root, camera, scale), ease(glide))
		if glide >= 1 then
			handBack()
		end
		return
	end

	local view = UiConfig.DistrictViews[id :: DistrictId]
	local deck = Body.DeckCFrame(host, id :: DistrictId)
	if deck == nil then
		return
	end
	readSticks(dt)

	-- Everything drifts to its goal; travelling far lifts the camera away a little so it passes around the head.
	local alpha = 1 - math.exp(-dt * UiConfig.CameraSpeed)
	local goalTarget = deck.Position + Vector3.new(0, view.Lift * scale, 0) - root.Position
	local viewport = camera.ViewportSize
	local center = freeCenter or viewport / 2
	local free = if freeCenter then freeSize else viewport * 0.7
	local goalOffset = center - viewport / 2
	local edge = math.min(UiConfig.FitMargin, free.Y * UiConfig.FitMarginShare)
	local margin = Vector2.new(edge, edge) * 2
	local inside = DistrictConfig[id :: DistrictId].Inside
	local fit = ViewMath.FitDistance(
		plotPoints(id :: DistrictId),
		if inside then view.Yaw - ViewMath.Sideways(goalOffset.X, camera.FieldOfView, viewport.Y) else view.Yaw,
		view.Pitch,
		camera.FieldOfView,
		viewport.Y,
		free - margin,
		UiConfig.NearestView
	)
	if nowTarget == nil then
		nowTarget, nowDistance, nowOffset = goalTarget, fit, goalOffset
		now = table.clone(aim)
	end
	local target = (nowTarget :: Vector3):Lerp(goalTarget, alpha)
	nowTarget = target
	nowDistance += (fit - nowDistance) * alpha
	nowOffset = nowOffset:Lerp(goalOffset, alpha)
	now.Yaw += ((aim.Yaw - now.Yaw + 180) % 360 - 180) * alpha
	now.Pitch += (aim.Pitch - now.Pitch) * alpha
	now.Zoom += (aim.Zoom - now.Zoom) * alpha

	local travel = (goalTarget - target).Magnitude
	local distance = nowDistance * scale * now.Zoom + travel * 0.6
	local goal = ViewMath.Orbit(
		root.Position + target,
		flatFacing(root),
		if inside then now.Yaw - ViewMath.Sideways(nowOffset.X, camera.FieldOfView, viewport.Y) else now.Yaw,
		now.Pitch,
		distance,
		camera.FieldOfView,
		viewport.Y,
		nowOffset
	)
	local start = from
	if start and glide < 1 then
		glide = math.min(1, glide + dt / UiConfig.EnterSeconds)
		goal = start:Lerp(goal, ease(glide))
	end
	camera.CFrame = goal
	camera.Focus = CFrame.new(root.Position + target)
end

local function stepShake(camera: Camera)
	local left = shakeUntil - os.clock()
	if left <= 0 then
		return
	end
	local fade = left / UiConfig.ShakeSeconds
	local character = player.Character
	local scale = if character then Body.Scale(character) else 1
	local size = UiConfig.ShakeStuds * scale * shakeStrength * fade * fade
	local time = os.clock() * UiConfig.ShakeFrequency
	-- Moves only, never turns: Roblox's camera reads its own direction back every frame.
	camera.CFrame *= CFrame.new(math.noise(time, 0.5) * 2 * size, math.noise(0.5, time) * 2 * size, 0)
end

-- After a teleport the camera would still look the old way, on Battle Isle often out to sea. It gets behind the body.
-- Roblox's camera reads its own direction back every frame, so once is enough.
local function stepArrival(camera: Camera)
	local character = player.Character
	local root = character and hostRoot(character)
	if character == nil or root == nil or district ~= nil or leaving then
		lastRoot = nil
		return
	end
	local before = lastRoot
	lastRoot = root.Position
	if before == nil or (root.Position - before).Magnitude < UiConfig.TeleportStuds then
		return
	end
	local scale = Body.Scale(character)
	local distance = (fightUnits or calmDistance or UiConfig.WalkDistance) * scale
	local head = root.Position + Vector3.new(0, 1.5 * scale, 0)
	local direction = (flatFacing(root).LookVector - Vector3.new(0, 0.35, 0)).Unit
	camera.CFrame = CFrame.lookAt(head - direction * distance, head)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ok, problem = pcall(stepDistrict, camera, dt)
	if not ok then
		warn("[CameraController] " .. tostring(problem))
		handBack()
	end
	stepArrival(camera)
	stepShake(camera)
end

-- Glides to a district; nil gives the camera back.
function CameraController.FocusDistrict(id: DistrictId?)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	if id == nil then
		if district then
			from = camera.CFrame
			glide = 0
			leaving = true
			district = nil
			mouseDrag = nil
			table.clear(touches)
		end
		return
	end
	if DistrictConfig[id] == nil then
		return
	end
	if district == nil then
		from = camera.CFrame
		glide = 0
		nowTarget = nil
	end
	leaving = false
	district = id
	local view = UiConfig.DistrictViews[id]
	aim = { Yaw = view.Yaw, Pitch = view.Pitch, Zoom = 1 }
end

function CameraController.Focused(): DistrictId?
	return district
end

-- The part of the screen the UI leaves free, in viewport pixels.
function CameraController.SetFree(center: Vector2?, size: Vector2?)
	freeCenter = center
	freeSize = size or Vector2.zero
end

function CameraController.Orbit(yaw: number, pitch: number)
	if district == nil then
		return
	end
	local view = UiConfig.DistrictViews[district :: DistrictId]
	local home, limit = view.Yaw, view.YawLimit or UiConfig.OrbitYawLimit
	aim.Yaw = math.clamp(aim.Yaw + yaw, home - limit, home + limit)
	aim.Pitch = math.clamp(aim.Pitch + pitch, view.PitchMin or UiConfig.PitchMin, view.PitchMax or UiConfig.PitchMax)
end

function CameraController.Zoom(factor: number)
	aim.Zoom = math.clamp(aim.Zoom * factor, UiConfig.ZoomMin, UiConfig.ZoomMax)
end

-- A tiny shake, 0..1.
function CameraController.Shake(strength: number)
	if not Settings.Get("Shake") or GuiService.ReducedMotionEnabled then
		return
	end
	shakeStrength = math.clamp(strength, 0, 1)
	shakeUntil = os.clock() + UiConfig.ShakeSeconds
end

-- Input ------------------------------------------------------------------------------------------

local function drag(delta: Vector2)
	CameraController.Orbit(delta.X * UiConfig.OrbitDegreesPerPixel, delta.Y * UiConfig.OrbitDegreesPerPixel)
end

local function flat(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function onBegan(input: InputObject, processed: boolean)
	if district == nil or processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		touches[input] = flat(input)
	elseif
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
	then
		mouseDrag = flat(input)
	end
end

local function onChanged(input: InputObject, processed: boolean)
	if district == nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		local before = touches[input]
		if before == nil then
			return
		end
		local position = flat(input)
		local other: Vector2? = nil
		for touch, place in touches do
			if touch ~= input then
				other = place
			end
		end
		touches[input] = position
		if other then
			local was, is = (before - other).Magnitude, (position - other).Magnitude
			if was > 10 and is > 10 then
				CameraController.Zoom(was / is)
			end
		else
			drag(position - before)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		local before = mouseDrag
		if before then
			local position = flat(input)
			mouseDrag = position
			drag(position - before)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		CameraController.Zoom(if input.Position.Z > 0 then UiConfig.WheelZoom else 1 / UiConfig.WheelZoom)
	end
end

local function onEnded(input: InputObject)
	touches[input] = nil
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
	then
		mouseDrag = nil
	end
end

-- Walking distance -------------------------------------------------------------------------------

local function setWalking(distance: number, scale: number)
	local least, most = UiConfig.WalkDistanceMin * scale, UiConfig.WalkDistanceMax * scale
	distance = math.clamp(distance, least, most)
	walkSet += 1
	local mine = walkSet
	-- Roblox's camera has no "set distance", but it obeys the limits at once. Widen them first: least must stay
	-- below most at every moment.
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = distance
	player.CameraMinZoomDistance = distance
	task.wait(0.2)
	if walkSet == mine then
		player.CameraMaxZoomDistance = most
		player.CameraMinZoomDistance = least
	end
end

-- Bigger body, further camera. The player's own zoom is kept, in proportion.
local function fitWalking(character: Model)
	local scale = Body.Scale(character)
	local camera = workspace.CurrentCamera
	if scale == walkScale or camera == nil then
		return
	end
	local distance = (fightUnits or UiConfig.WalkDistance) * scale
	local before = walkScale
	if before and district == nil and not leaving then
		distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude * scale / before
	end
	walkScale = scale
	setWalking(distance, scale)
end

-- A wider view during a fight, `units` body units away; nil gives the player's own zoom back.
function CameraController.SetFight(units: number?)
	if units == fightUnits then
		return
	end
	local camera, character = workspace.CurrentCamera, player.Character
	local scale = if character then Body.Scale(character) else 1
	if camera and units and fightUnits == nil then
		calmDistance = (camera.CFrame.Position - camera.Focus.Position).Magnitude / scale
	end
	fightUnits = units
	if character then
		setWalking((units or calmDistance or UiConfig.WalkDistance) * scale, scale)
	end
end

local function onCharacter(character: Model)
	handBack()
	walkScale = nil
	character:GetAttributeChangedSignal("BodyScale"):Connect(function()
		if player.Character == character then
			fitWalking(character)
		end
	end)
	if character:GetAttribute("BodyScale") ~= nil then
		fitWalking(character)
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(handBack)
	end
end

function CameraController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
end

function CameraController:Start()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.WindowFocusReleased:Connect(function()
		mouseDrag = nil
		table.clear(touches)
	end)
	if townStore then
		townStore.Event:Connect(function(townId: number, event: Types.TownEvent)
			if townId == player.UserId and event.Kind == "Quake" then
				CameraController.Shake(event.Amount or 0.5)
				Feel.Buzz("Quake")
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	player.CharacterRemoving:Connect(handBack)
	if player.Character then
		onCharacter(player.Character)
	end
end

return CameraController
