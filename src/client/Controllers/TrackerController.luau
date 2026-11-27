--!strict
-- TrackerController: on-screen pointers to things worth chasing.
-- * A red marker on whoever is carrying one of YOUR Sprouts (server sets Character.CarryingFrom).
-- * A blue marker on the active comet.
-- When the target is on screen the marker sits above it; off screen it sticks to the screen edge and
-- rotates to point the way. Shows the distance in studs.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UI = require(script.Parent.Parent:WaitForChild("UI"))

local TrackerController = {}

local HudController: any
local player = Players.LocalPlayer

type Marker = { Frame: Frame, Arrow: TextLabel, Label: TextLabel }

local function makeMarker(color: Color3, name: string): Marker
	local frame = UI.new("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(150, 64),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		ZIndex = 4,
		Parent = HudController:GetGui(),
	}) :: Frame
	local arrow = UI.new("TextLabel", {
		Name = "Arrow",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.fromScale(0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "▲",
		TextColor3 = color,
		TextStrokeTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		ZIndex = 4,
		Parent = frame,
	}) :: TextLabel
	local label = UI.new("TextLabel", {
		Name = "Label",
		BackgroundColor3 = color,
		BackgroundTransparency = 0.15,
		Size = UDim2.fromOffset(150, 24),
		Position = UDim2.new(0.5, 0, 0, 40),
		AnchorPoint = Vector2.new(0.5, 0),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		ZIndex = 4,
		Parent = frame,
	}, { UI.Corner(8) }) :: TextLabel
	return { Frame = frame, Arrow = arrow, Label = label }
end

-- Positions a marker for a world point (screen-space, clamped to the edge when off screen).
local function place(marker: Marker, worldPos: Vector3?, text: string)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if worldPos == nil or camera == nil or root == nil then
		marker.Frame.Visible = false
		return
	end
	local gui = HudController:GetGui()
	local scale = HudController:GetScale()
	local screen = gui.AbsoluteSize
	local point, onScreen = camera:WorldToViewportPoint(worldPos + Vector3.new(0, 6, 0))
	local distance = (worldPos - root.Position).Magnitude
	marker.Label.Text = `{text} {math.floor(distance)}m`
	local margin = 60
	local x, y = point.X, point.Y
	if onScreen and point.Z > 0 then
		marker.Arrow.Rotation = 180 -- pointing down at the target
	else
		-- Behind the camera: flip so the arrow points the right way.
		local center = screen / 2
		local dir = Vector2.new(x, y) - center
		if point.Z < 0 then
			dir = -dir
		end
		if dir.Magnitude < 1 then
			dir = Vector2.new(0, -1)
		end
		dir = dir.Unit
		local edge = math.min(
			(screen.X / 2 - margin) / math.max(math.abs(dir.X), 1e-3),
			(screen.Y / 2 - margin) / math.max(math.abs(dir.Y), 1e-3)
		)
		x, y = center.X + dir.X * edge, center.Y + dir.Y * edge
		marker.Arrow.Rotation = math.deg(math.atan2(dir.Y, dir.X)) + 90
	end
	-- The HUD is under a UIScale, so convert pixels to its units.
	marker.Frame.Position = UDim2.fromOffset(x / scale, y / scale)
	marker.Frame.Visible = true
end

function TrackerController.Init(_self: any, controllers: any)
	HudController = controllers.HudController
end

function TrackerController.Start(_self: any)
	local thiefMarker = makeMarker(Color3.fromRGB(230, 70, 70), "ThiefMarker")
	local cometMarker = makeMarker(Color3.fromRGB(90, 170, 255), "CometMarker")

	RunService.RenderStepped:Connect(function()
		-- Thief carrying my Sprout
		local thiefPos: Vector3? = nil
		local thiefName = ""
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if other ~= player and character and character:GetAttribute("CarryingFrom") == player.UserId then
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					thiefPos = root.Position
					thiefName = other.DisplayName
				end
			end
		end
		-- Bots raid too: their characters live in workspace.Bots.
		local botFolder = workspace:FindFirstChild("Bots")
		if thiefPos == nil and botFolder then
			for _, character in botFolder:GetChildren() do
				if character:GetAttribute("CarryingFrom") == player.UserId then
					local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root then
						thiefPos = root.Position
						thiefName = (character:GetAttribute("BotName") :: string?) or "Bot"
					end
				end
			end
		end
		place(thiefMarker, thiefPos, `Thief {thiefName}`)

		-- Comet
		local world = workspace:FindFirstChild("World")
		local comet = world and world:FindFirstChild("Comet")
		local core = comet and comet:FindFirstChild("Core") :: BasePart?
		place(cometMarker, if core then core.Position else nil, "Comet")
	end)
end

return TrackerController
