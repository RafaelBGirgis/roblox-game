--!strict
-- JuiceController: purely cosmetic, client-side life.
-- * Sprouts on pedestals bob and sway (local CFrame changes only; the server never moves them).
-- * Every few seconds "+coins" numbers float up from your own occupied pedestals.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)

local JuiceController = {}

local StateController: any
local player = Players.LocalPlayer

type Bobber = { Model: Model, Base: CFrame, Phase: number }
local bobbers: { [Model]: Bobber } = {}

local ANIMATE_DISTANCE = 120
local POPUP_SECONDS = 3

local function track(instance: Instance)
	if not instance:IsA("Model") or instance:GetAttribute("SproutId") == nil then
		return
	end
	local model = instance :: Model
	model.Destroying:Connect(function()
		bobbers[model] = nil
	end)
	-- The model can replicate before its parts; wait for the body so the cached base pivot is real.
	task.spawn(function()
		if model:WaitForChild("Body", 5) == nil or model.Parent == nil then
			return
		end
		task.wait()
		bobbers[model] = { Model = model, Base = model:GetPivot(), Phase = math.random() * math.pi * 2 }
	end)
end

local function popup(column: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "IncomePopup"
	gui.Size = UDim2.fromOffset(120, 34)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 220, 90)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = column
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 7.5, 0) }):Play()
	local fade = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade:Play()
	fade.Completed:Once(function()
		gui:Destroy()
	end)
end

local function showIncomePopups()
	local state: Types.PlayerState? = StateController.State
	if state and state.Settings.ReduceMotion then
		return
	end
	local index = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local islands = world and world:FindFirstChild("Islands")
	local island = islands and index and islands:FindFirstChild(`Island{index}`)
	local pedestals = island and island:FindFirstChild("Pedestals")
	if state == nil or pedestals == nil then
		return
	end
	for key, record in state.Pedestals do
		local column = pedestals:FindFirstChild(`Pedestal{key}`) :: BasePart?
		-- Only when the Sprout is actually there (not being stolen / not locked).
		if column and column:FindFirstChildWhichIsA("Model") then
			local amount = Economy.SproutIncome(record) * state.Multiplier * POPUP_SECONDS
			popup(column, `+{Format.Number(amount)}`)
		end
	end
end

-- A quick burst of leafy confetti where something was planted / harvested / placed.
local function burst(position: Vector3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(8, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Size = NumberSequence.new(0.45, 0)
	emitter.Color = ColorSequence.new(Color3.fromRGB(140, 230, 120), Color3.fromRGB(255, 230, 120))
	emitter.LightEmission = 0.4
	emitter.Parent = anchor
	anchor.Parent = workspace.CurrentCamera
	emitter:Emit(22)
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

function JuiceController.Init(_self: any, controllers: any)
	StateController = controllers.StateController
end

function JuiceController.Start(_self: any)
	local world = workspace:WaitForChild("World")
	local islands = world:WaitForChild("Islands")
	for _, descendant in islands:GetDescendants() do
		track(descendant)
	end
	islands.DescendantAdded:Connect(track)

	local accumulator = 0
	RunService.RenderStepped:Connect(function(dt: number)
		accumulator += dt
		if accumulator < 1 / 30 then
			return
		end
		accumulator = 0
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local cameraPosition = camera.CFrame.Position
		local state = StateController.State
		if state and state.Settings.ReduceMotion then
			return
		end
		local t = os.clock()
		for model, bobber in bobbers do
			if model.Parent and (bobber.Base.Position - cameraPosition).Magnitude < ANIMATE_DISTANCE then
				local bob = (math.sin(t * 2.2 + bobber.Phase) + 1) * 0.18
				local sway = math.sin(t * 1.3 + bobber.Phase) * 0.18
				model:PivotTo(bobber.Base * CFrame.new(0, bob, 0) * CFrame.Angles(0, sway, 0))
			end
		end
	end)

	Remotes.OnClientEvent("Effect", function(name: string, position: Vector3?)
		if name == "Pop" and typeof(position) == "Vector3" then
			burst(position)
		end
	end)

	while true do
		task.wait(POPUP_SECONDS)
		showIncomePopups()
	end
end

return JuiceController
