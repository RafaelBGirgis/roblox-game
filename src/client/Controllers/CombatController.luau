--!strict
-- CombatController: the client side of the Gust (see CombatService). Asks the server to gust on Q,
-- gamepad R2 or the Gust button; draws the wind for every Gust in the world; and applies the knockback
-- the server sends when this player is hit (a character is simulated by its own client).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Knockback = require(Shared.Util.Knockback)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme
local player = Players.LocalPlayer

local CombatController = {}

local HudController: any
local GliderController: any
local SoundController: any
local StateController: any

local readyAt = 0
local button: TextButton? = nil

local function gust()
	local clock = os.clock()
	if clock < readyAt then
		return
	end
	readyAt = clock + GameConfig.GustCooldownSeconds
	Remotes.FireServer("Gust")
	local current = button
	if current then
		-- Grey while it recharges.
		current.BackgroundColor3 = Theme.Disabled
		task.delay(GameConfig.GustCooldownSeconds, function()
			if current.Parent and os.clock() >= readyAt - 0.05 then
				current.BackgroundColor3 = Theme.Accent
			end
		end)
	end
end

-- Expanding rings of wind travelling along `direction`.
local function drawGust(origin: Vector3, direction: Vector3)
	local state = StateController and StateController.State
	local rings = if state and state.Settings.ReduceMotion then 2 else 5
	for i = 1, rings do
		local ring = Instance.new("Part")
		ring.Name = "GustRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(220, 250, 255)
		ring.Transparency = 0.55
		ring.Size = Vector3.new(0.25, 2, 2)
		local at = origin + direction * (1.5 + i * 0.6) + Vector3.new(0, 0.5, 0)
		-- A cylinder's axis is its X axis: point that along the gust.
		ring.CFrame = CFrame.lookAt(at, at + direction) * CFrame.Angles(0, math.rad(90), 0)
		ring.Parent = workspace
		local reach = GameConfig.GustRange * (i / rings)
		local finalSize = 3 + i * 1.6
		local goal = origin + direction * reach + Vector3.new(0, 0.5, 0)
		local tween = TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.25, finalSize, finalSize),
			CFrame = CFrame.lookAt(goal, goal + direction) * CFrame.Angles(0, math.rad(90), 0),
			Transparency = 1,
		})
		tween:Play()
		tween.Completed:Once(function()
			ring:Destroy()
		end)
	end
	if SoundController then
		SoundController:PlayPitched("Whoosh", 1.35)
	end
end

function CombatController.Init(_self: any, controllers: any)
	HudController = controllers.HudController
	GliderController = controllers.GliderController
	SoundController = controllers.SoundController
	StateController = controllers.StateController
end

function CombatController.Start(_self: any)
	ContextActionService:BindAction("SkyOrchardGust", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			gust()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonR2)

	Remotes.OnClientEvent("GustFx", function(origin: Vector3, direction: Vector3)
		drawGust(origin, direction)
	end)
	Remotes.OnClientEvent("Knockback", function(velocity: Vector3)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			-- Gliding would overwrite the push every frame, so the glider closes for a moment.
			if GliderController then
				GliderController:Interrupt(GameConfig.GustWindedSeconds)
			end
			Knockback.Apply(root, velocity, GameConfig.GustPushSeconds)
		end
	end)

	-- Gust button: with the action cards on desktop / console, a thumb button beside Jump on touch.
	local gui = HudController:GetGui()
	if UI.Touch then
		button = UI.IconButton({
			Name = "Gust",
			Icon = "💨",
			Label = "Gust",
			Size = UDim2.fromOffset(104, 104),
			Position = UDim2.new(1, -196, 1, -34),
			AnchorPoint = Vector2.new(1, 1),
			Color = Theme.Accent,
			OnClick = gust,
			Parent = gui,
		})
	else
		local actions = gui:WaitForChild("Actions", 15)
		if actions then
			button = UI.Button({
				Name = "Gust",
				Text = "💨 Gust  [Q]",
				Size = UDim2.fromOffset(176, 56),
				Color = Theme.Accent,
				LayoutOrder = 5,
				OnClick = gust,
				Parent = actions,
			})
		end
	end
end

return CombatController
