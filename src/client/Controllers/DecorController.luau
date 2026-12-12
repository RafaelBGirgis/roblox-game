--!strict
-- DecorController: the island decorating UI (see DecorService / DecorConfig).
-- * The "Decor" panel lists every piece with a 3D preview; "Place" starts build mode with that piece.
-- * Build mode: a see-through ghost follows your pointer over your island (the screen centre on touch),
--   tinted green where it may go and red where it may not. A toolbar turns, resizes and paints it.
--   Click / tap Place to put it down; you keep placing the same piece until you press Done.
-- * Edit mode: click a placed piece on your island to pick it up; it becomes the ghost. Put it down
--   somewhere else (free), or Remove it for a partial refund.
-- The server validates everything; this controller only sends what the player asked for.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DecorConfig = require(Shared.Config.DecorConfig)
local DecorModels = require(Shared.DecorModels)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme
local player = Players.LocalPlayer

local DecorController = {}

local PanelController: any
local HudController: any
local StateController: any

type Mode = "place" | "edit" | "move"

local mode: Mode? = nil
local pieceId = ""
local editingId: string? = nil -- the placed piece being moved (move mode)
local rotation = 0
local scale = 1
local colorIndex = 1
local ghost: Model? = nil
local ghostKey = ""
local highlight: Highlight? = nil
local toolbar: Frame? = nil
local hint: TextLabel? = nil
local localX, localZ = 0, 0
local valid = false
-- Touch: the island-local spot the player last tapped (nil = just ahead of the character).
local touchAim: Vector2? = nil

local function myIsland(): Model?
	local index = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local islands = world and world:FindFirstChild("Islands")
	local island = islands and islands:FindFirstChild(`Island{index}`)
	return if island and island:IsA("Model") then island else nil
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	ghostKey = ""
end

-- Rebuilds the ghost when the piece or colour changes (scale and rotation are applied each frame).
local function ensureGhost()
	local key = `{pieceId}|{colorIndex}`
	if ghost and ghostKey == key then
		return
	end
	clearGhost()
	local model = DecorModels.Build(pieceId, DecorConfig.Palette[colorIndex])
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanQuery = false
			descendant.CastShadow = false
			descendant.Transparency = math.max(descendant.Transparency, 0.35)
		elseif descendant:IsA("Light") then
			descendant:Destroy()
		end
	end
	local glow = Instance.new("Highlight")
	glow.FillTransparency = 0.6
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = model
	highlight = glow
	model.Name = "DecorGhost"
	model.Parent = workspace
	ghost = model
	ghostKey = key
end

-- Where a camera ray meets the island's ground plane, in island-local coordinates.
local function rayOnIsland(island: Model, ray: Ray): (number?, number?)
	local center = island.WorldPivot
	if ray.Direction.Y > -0.02 then
		return nil, nil
	end
	local t = (center.Position.Y - ray.Origin.Y) / ray.Direction.Y
	if t < 0 or t > 400 then
		return nil, nil
	end
	local hitPoint = ray.Origin + ray.Direction * t
	local offset = center:PointToObjectSpace(hitPoint)
	return offset.X, offset.Z
end

-- Where the piece being placed should go: under the mouse, or on touch the tapped spot (until the
-- first tap, a few studs ahead of the character so it is never hidden behind them).
local function pointerOnIsland(island: Model): (number?, number?)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil, nil
	end
	if not UI.Touch then
		local screenPoint = UserInputService:GetMouseLocation()
		return rayOnIsland(island, camera:ViewportPointToRay(screenPoint.X, screenPoint.Y))
	end
	if touchAim then
		return touchAim.X, touchAim.Y
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		look = root.CFrame.LookVector
	end
	local offset = island.WorldPivot:PointToObjectSpace(root.Position + look.Unit * DecorConfig.TouchAheadStuds)
	return offset.X, offset.Z
end

local function setHint(text: string)
	if hint then
		hint.Text = text
	end
end

local function stop()
	mode = nil
	editingId = nil
	clearGhost()
	if toolbar then
		toolbar.Visible = false
	end
	HudController:SetMenusVisible(true)
end

local function refreshToolbar()
	local bar = toolbar
	if bar == nil then
		return
	end
	bar.Visible = mode ~= nil
	-- Build mode takes over the bottom of the screen: the dock and action buttons step aside.
	HudController:SetMenusVisible(mode == nil)
	local editing = mode == "edit"
	local row = bar:FindFirstChild("Buttons")
	if row then
		for _, child in row:GetChildren() do
			if child:IsA("TextButton") then
				if child.Name == "Done" then
					child.Visible = true
				elseif child.Name == "Place" then
					-- While choosing a piece to edit, this button picks one up (needed on touch).
					child.Visible = not (editing and UI.Touch)
					child.Text = if editing then "Pick up" else "Place"
				elseif child.Name == "Remove" then
					child.Visible = mode == "move"
				else
					child.Visible = not editing
				end
			end
		end
	end
	local piece = DecorConfig.ById[pieceId]
	if mode == "place" and piece then
		setHint(
			`Placing {piece.Name} ({Format.Number(piece.Price)} coins each) - {if UI.Touch
				then "tap where it should go, then tap Place"
				else "click your island or press Place"}`
		)
	elseif mode == "move" and piece then
		setHint(
			if UI.Touch
				then `Moving {piece.Name} - tap where it should go, then tap Place`
				else `Moving {piece.Name} - put it down anywhere free`
		)
	elseif mode == "edit" then
		setHint(if UI.Touch then "Tap one of your pieces to pick it up" else "Click one of your pieces to pick it up")
	end
end

local function startPlacing(id: string)
	touchAim = nil
	pieceId = id
	local piece = DecorConfig.ById[id]
	mode = "place"
	editingId = nil
	rotation = 0
	scale = math.clamp(1, piece.MinScale, piece.MaxScale)
	refreshToolbar()
end

local function startEditing()
	touchAim = nil
	mode = "edit"
	editingId = nil
	clearGhost()
	refreshToolbar()
end

-- The placed piece under the pointer (edit mode), if any.
local function pieceUnderPointer(island: Model, tapRay: Ray?): Model?
	local camera = workspace.CurrentCamera
	local folder = island:FindFirstChild("Decor")
	if camera == nil or folder == nil then
		return nil
	end
	local ray = tapRay
	if ray == nil then
		local screenPoint = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(screenPoint.X, screenPoint.Y)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local result = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	local hit: Instance? = result and result.Instance
	while hit and hit.Parent ~= folder do
		hit = hit.Parent
	end
	return if hit and hit:IsA("Model") then hit else nil
end

local function pickUp(model: Model)
	local id = model:GetAttribute("DecorId")
	local piece = model:GetAttribute("Piece")
	if typeof(id) ~= "string" or typeof(piece) ~= "string" or DecorConfig.ById[piece] == nil then
		return
	end
	editingId = id
	pieceId = piece
	rotation = (model:GetAttribute("Rot") :: number?) or 0
	scale = (model:GetAttribute("Scale") :: number?) or 1
	colorIndex = (model:GetAttribute("Color") :: number?) or 1
	mode = "move"
	-- Hide the real piece while its ghost is being moved.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = 1
		end
	end
	refreshToolbar()
end

local function confirm()
	local island = myIsland()
	if island == nil then
		return
	end
	if mode == "edit" then
		local model = pieceUnderPointer(island)
		if model then
			pickUp(model)
		end
		return
	end
	if not valid then
		HudController:Toast("That piece can't go there.", "Bad")
		return
	end
	if mode == "place" then
		Remotes.FireServer("DecorPlace", pieceId, localX, localZ, rotation, scale, colorIndex)
	elseif mode == "move" and editingId then
		Remotes.FireServer("DecorUpdate", editingId, localX, localZ, rotation, scale, colorIndex)
		startEditing() -- back to picking the next piece
	end
end

local function removeCurrent()
	if mode == "move" and editingId then
		Remotes.FireServer("DecorRemove", editingId)
		startEditing()
	end
end

local function cancelMove()
	-- Leaving a move without placing: show the real piece again.
	local island = myIsland()
	local folder = island and island:FindFirstChild("Decor")
	local model = folder and editingId and folder:FindFirstChild(editingId)
	if model then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.LocalTransparencyModifier = 0
			end
		end
	end
end

-- Touch: a tap on the world aims the piece there; in edit mode it picks up the tapped piece.
local function onTap(screenPosition: Vector2)
	local camera = workspace.CurrentCamera
	local island = myIsland()
	if camera == nil or island == nil or mode == nil then
		return
	end
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	if mode == "edit" then
		local model = pieceUnderPointer(island, ray)
		if model then
			-- The ghost starts where the piece already stands.
			local offset = island.WorldPivot:PointToObjectSpace(model:GetPivot().Position)
			pickUp(model)
			touchAim = Vector2.new(offset.X, offset.Z)
		end
		return
	end
	local x, z = rayOnIsland(island, ray)
	if x and z then
		touchAim = Vector2.new(x, z)
	end
end

local function step()
	if mode == nil then
		return
	end
	local island = myIsland()
	if island == nil then
		stop()
		return
	end
	if mode == "edit" then
		return
	end
	ensureGhost()
	local x, z = pointerOnIsland(island)
	local model = ghost
	if model == nil then
		return
	end
	if x == nil or z == nil then
		valid = false
	else
		localX = math.round(x * 2) / 2 -- half-stud grid
		localZ = math.round(z * 2) / 2
		valid = DecorConfig.CanPlace(localX, localZ, island:GetAttribute("Land") :: number?)
		if math.abs(model:GetScale() - scale) > 0.001 then
			model:ScaleTo(scale)
		end
		model:PivotTo(island.WorldPivot * CFrame.new(localX, 0, localZ) * CFrame.Angles(0, math.rad(rotation), 0))
	end
	local glow = highlight
	if glow then
		glow.FillColor = if valid then Color3.fromRGB(110, 230, 130) else Color3.fromRGB(240, 90, 90)
		glow.OutlineColor = glow.FillColor
	end
end

local function buildToolbar()
	local gui = HudController:GetGui()
	local bar = UI.new("Frame", {
		Name = "DecorToolbar",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(if UI.Touch then 600 else 640, if UI.Touch then 132 else 112),
		-- Sits where the dock normally is (the dock hides during build mode).
		Position = UDim2.new(0.5, 0, 1, if UI.Touch then -8 else -10),
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		ZIndex = 6,
		Parent = gui,
	}, { UI.Corner(20), UI.Stroke(Theme.Ink, 3) }) :: Frame
	hint = UI.Label({
		Name = "Hint",
		Text = "",
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(12, 8),
		Color = Theme.SubText,
		Font = Theme.BodyFont,
		Parent = bar,
	})
	local row = UI.new("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -20, 1, -44),
		Position = UDim2.fromOffset(10, 38),
		Parent = bar,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function tool(name: string, text: string, color: Color3, order: number, onClick: () -> ())
		local button = UI.Button({
			Name = name,
			Text = text,
			Size = UDim2.new(0, if UI.Touch then 78 else 82, 1, 0),
			Color = color,
			LayoutOrder = order,
			OnClick = onClick,
			Parent = row,
		})
		-- refreshToolbar looks for buttons directly under the toolbar frame by name.
		button:SetAttribute("Tool", name)
	end
	local function piece(): DecorConfig.Piece?
		return DecorConfig.ById[pieceId]
	end
	tool("Turn", "Turn", Theme.Blue, 1, function()
		rotation = (rotation + DecorConfig.RotationStep * 3) % 360
	end)
	tool("Smaller", "Size -", Theme.Blue, 2, function()
		local p = piece()
		if p then
			scale = math.max(p.MinScale, math.round((scale - DecorConfig.ScaleStep) * 10) / 10)
		end
	end)
	tool("Bigger", "Size +", Theme.Blue, 3, function()
		local p = piece()
		if p then
			scale = math.min(p.MaxScale, math.round((scale + DecorConfig.ScaleStep) * 10) / 10)
		end
	end)
	tool("Paint", "Paint", Theme.Pink, 4, function()
		colorIndex = colorIndex % #DecorConfig.Palette + 1
	end)
	tool("Place", "Place", Theme.Good, 5, confirm)
	tool("Remove", "Remove", Theme.Bad, 6, removeCurrent)
	tool("Done", "Done", Theme.Disabled, 7, function()
		cancelMove()
		stop()
	end)
	toolbar = bar
end

function DecorController.Init(_self: any, controllers: any)
	PanelController = controllers.PanelController
	HudController = controllers.HudController
	StateController = controllers.StateController
end

function DecorController.Start(_self: any)
	buildToolbar()

	PanelController:RegisterPanel("Decor", {
		Title = "Decorate",
		Build = function(ctx: any)
			local island = myIsland()
			local folder = island and island:FindFirstChild("Decor")
			local placed = if folder then #folder:GetChildren() else 0
			ctx.Header.Text =
				`{placed}/{DecorConfig.MaxPiecesFor(island and island:GetAttribute("Land") :: number?)} pieces placed - move, turn, resize and paint them freely`
			UI.Row({
				Title = "Edit placed pieces",
				Subtitle = "Pick up any piece to move, change or remove it",
				SwatchColor = Theme.Purple,
				ButtonText = "Edit",
				ButtonColor = Theme.Purple,
				ButtonEnabled = placed > 0,
				LayoutOrder = 0,
				OnClick = function()
					ctx.Close()
					startEditing()
				end,
				Parent = ctx.List,
			})
			for i, piece in DecorConfig.List do
				local id = piece.Id
				local affordable = ctx.State.Coins >= piece.Price
				UI.Row({
					Title = piece.Name,
					Subtitle = `{Format.Number(piece.Price)} coins each`,
					SwatchColor = Theme.Accent,
					Preview = {
						Key = `decor|{id}`,
						Build = function()
							return DecorModels.Build(id, DecorConfig.Palette[5])
						end,
					},
					ButtonText = "Place",
					ButtonColor = if affordable then Theme.Good else Theme.Bad,
					LayoutOrder = i,
					OnClick = function()
						ctx.Close()
						startPlacing(id)
					end,
					Parent = ctx.List,
				})
			end
		end,
	})

	-- Clicking the island confirms (desktop). Toolbar clicks are processed by the UI and ignored here.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or mode == nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			confirm()
		elseif input.KeyCode == Enum.KeyCode.R then
			rotation = (rotation + DecorConfig.RotationStep) % 360
		end
	end)

	UserInputService.TouchTap:Connect(function(positions: { Vector2 }, processed: boolean)
		if processed or mode == nil or positions[1] == nil then
			return
		end
		onTap(positions[1])
	end)

	RunService.RenderStepped:Connect(step)

	-- Keep the toolbar's button states in step with the mode; leave build mode if the player dies or
	-- loses their island.
	local lastMode: Mode? = nil
	local _ = StateController
	while true do
		task.wait(0.2)
		if mode ~= lastMode then
			lastMode = mode
			refreshToolbar()
		end
		if mode ~= nil and PanelController:IsOpen() then
			cancelMove()
			stop()
		end
	end
end

return DecorController
