--!strict
-- The camera of the mine: above and behind the hero, always as far as the player likes it. Walls and pillars that come
-- between are cut away instead of pushing the camera into the hero's back. It leans towards a fight and shows a guardian.
--
-- Roblox's own camera goes on underneath and takes the fingers, the mouse and the stick. Only how far it turned is used,
-- so it gets its own picture back before its turn every frame.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Feel = require(ReplicatedStorage:WaitForChild("Shared").Config.Deep.Feel)
local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

local CAMERA = Feel.Camera
local STEP_NAME = "TownDeepCameraBack"
local NEAREST = 20 -- for Roblox's camera: so near it would go into the hero's head
local TELEPORT = 60 -- studs in one frame: the hero is somewhere else

-- What the camera should mind besides the hero
export type Watch = { Lean: Vector3?, Guardian: Vector3? }

local DeepCamera = {}

local on = false
local theirs: CFrame? = nil -- the picture of Roblox's camera
local yaw, pitch = 0, CAMERA.First
local zoom = 1
local focus: Vector3? = nil
local lean = Vector3.zero
local further = 1
local shown: { At: Vector3, Until: number }? = nil
local showing = 0 -- 0..1
local shake, shakeUntil = 0, 0
local usual = { Least = 0, Most = 0 }

-- Degrees round and down that a picture looks
local function anglesOf(frame: CFrame): (number, number)
	local look = frame.LookVector
	return math.deg(math.atan2(-look.X, -look.Z)), math.deg(math.asin(math.clamp(-look.Y, -1, 1)))
end

local function turnBetween(from: number, to: number): number
	return (to - from + 180) % 360 - 180
end

-- Where it stands to look at `at`.
function DeepCamera.Frame(at: Vector3, around: number, down: number, far: number): CFrame
	local turn = CFrame.Angles(0, math.rad(around), 0) * CFrame.Angles(math.rad(-down), 0, 0)
	return CFrame.new(at) * turn * CFrame.new(0, 0, far)
end

function DeepCamera.Enter()
	focus, lean, shown, showing, further = nil, Vector3.zero, nil, 0, 1
	if on then
		return
	end
	on = true
	local player = Players.LocalPlayer :: Player
	usual = { Least = player.CameraMinZoomDistance, Most = player.CameraMaxZoomDistance }
	player.CameraMinZoomDistance = math.min(usual.Least, NEAREST)
	player.CameraMaxZoomDistance = CAMERA.Far
	player.CameraMinZoomDistance = NEAREST
	local camera = workspace.CurrentCamera
	if camera then
		theirs = camera.CFrame
		yaw = anglesOf(camera.CFrame)
	end
	pitch, zoom = CAMERA.First, 1
end

function DeepCamera.Leave()
	if not on then
		return
	end
	on, theirs, focus = false, nil, nil
	local player = Players.LocalPlayer :: Player
	player.CameraMinZoomDistance = math.min(usual.Least, player.CameraMaxZoomDistance)
	player.CameraMaxZoomDistance = usual.Most
	player.CameraMinZoomDistance = usual.Least
end

-- 0..1; the stronger of two that meet counts
function DeepCamera.Shake(strength: number)
	if not Settings.Get("Shake") or GuiService.ReducedMotionEnabled then
		return
	end
	local left = math.max(0, (shakeUntil - os.clock()) / CAMERA.ShakeSeconds)
	if strength >= shake * left * left then
		shake, shakeUntil = math.clamp(strength, 0, 1), os.clock() + CAMERA.ShakeSeconds
	end
end

-- Looks over at a place for a moment. The player goes on steering meanwhile.
function DeepCamera.Show(at: Vector3)
	if not GuiService.ReducedMotionEnabled then
		shown = { At = at + Vector3.yAxis * CAMERA.ShowHigher, Until = os.clock() + CAMERA.ShowSeconds }
	end
end

-- Behind the hero, for a place where they have just arrived.
function DeepCamera.Behind(way: Vector3)
	yaw = math.deg(math.atan2(-way.X, -way.Z))
end

-- After Roblox's camera. `feet`: where the hero stands.
function DeepCamera.Step(dt: number, feet: Vector3?, watch: Watch)
	local camera = workspace.CurrentCamera
	if not on or camera == nil or feet == nil then
		return
	end
	-- What the player turned since the last frame
	local seen = camera.CFrame
	local before = theirs
	theirs = seen
	if before then
		local wasYaw, wasPitch = anglesOf(before)
		local nowYaw, nowPitch = anglesOf(seen)
		yaw += turnBetween(wasYaw, nowYaw)
		pitch = math.clamp(pitch + nowPitch - wasPitch, CAMERA.Pitch[1], CAMERA.Pitch[2])
	end

	local goal = feet + Vector3.yAxis * CAMERA.High
	local last = focus
	local at = if last and (last - goal).Magnitude < TELEPORT
		then last:Lerp(goal, 1 - math.exp(-dt * CAMERA.Follow))
		else goal
	focus = at

	local soft = 1 - math.exp(-dt * CAMERA.Drift)
	local wanted, back = Vector3.zero, 1
	local guardian = watch.Guardian
	local way = if guardian then (guardian - feet) * Vector3.new(1, 0, 1) else Vector3.zero
	if guardian and way.Magnitude < CAMERA.Guardian.Within and way.Magnitude > 0.1 then
		wanted = way.Unit * math.min(way.Magnitude * 0.4, CAMERA.Guardian.Most)
		back = CAMERA.Guardian.Further
		wanted += Vector3.yAxis * CAMERA.Guardian.Higher
	elseif watch.Lean then
		local flat = watch.Lean * Vector3.new(1, 0, 1)
		wanted = if flat.Magnitude > 0.1 then flat.Unit * math.min(flat.Magnitude * 0.35, CAMERA.Fight.Most) else flat
	end
	lean = lean:Lerp(wanted, soft)
	further += (back - further) * soft

	local look = shown
	showing += ((if look and os.clock() < look.Until then 1 else 0) - showing) * (1 - math.exp(-dt * 6))
	local middle = at + lean
	if look and showing > 0.01 then
		middle = middle:Lerp(look.At, showing * CAMERA.ShowShare)
	end

	local size = camera.ViewportSize
	local upright = if size and size.Y > size.X then CAMERA.Upright else 1
	-- Under the roof
	local far = math.min(CAMERA.Far * zoom * further * upright, CAMERA.Top / math.sin(math.rad(pitch)))
	local frame = DeepCamera.Frame(middle, yaw, pitch, far)
	local left = (shakeUntil - os.clock()) / CAMERA.ShakeSeconds
	if left > 0 then
		local much, time = shake * left * left * CAMERA.ShakeStuds, os.clock() * 26
		frame *= CFrame.new(math.noise(time, 0.5) * 2 * much, math.noise(0.5, time) * 2 * much, 0)
	end
	camera.CFrame = frame
	camera.Focus = CFrame.new(at)
end

local function zoomBy(factor: number)
	zoom = math.clamp(zoom * factor, CAMERA.Zoom[1], CAMERA.Zoom[2])
end

function DeepCamera.Start()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		if on and theirs and camera then
			camera.CFrame = theirs
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if on and not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomBy(1 - input.Position.Z * 0.1)
		end
	end)
	local pinched = 1
	UserInputService.TouchPinch:Connect(
		function(_: { Vector2 }, scale: number, _: number, state: Enum.UserInputState, processed: boolean)
			if state == Enum.UserInputState.Begin then
				pinched = 1
			elseif on and not processed and scale > 0 then
				zoomBy(pinched / scale)
				pinched = scale
			end
		end
	)
end

return DeepCamera
