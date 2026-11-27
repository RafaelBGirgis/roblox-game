--!strict
-- Helpers for building world geometry procedurally.
local Build = {}

export type PartProps = {
	Name: string?,
	Shape: Enum.PartType?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CanTouch: boolean?,
	CastShadow: boolean?,
	Reflectance: number?,
	Parent: Instance?,
}

-- Anchored part with smooth surfaces.
function Build.Part(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(200, 200, 200)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	part.CanQuery = if props.CanQuery == nil then true else props.CanQuery
	part.CanTouch = if props.CanTouch == nil then true else props.CanTouch
	part.CastShadow = if props.CastShadow == nil then true else props.CastShadow
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = props.Parent
	return part
end

-- A vertical cylinder (Roblox cylinders point along X, so rotate onto Y). `center` is the middle of the cylinder.
function Build.Disc(
	name: string,
	center: CFrame,
	diameter: number,
	height: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return Build.Part({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = center * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

export type PromptProps = {
	ActionText: string,
	ObjectText: string?,
	HoldDuration: number?,
	MaxActivationDistance: number?,
	KeyCode: Enum.KeyCode?,
	Audience: string?, -- "Owner" | "Others" | nil (everyone); read by the client PromptController
	Name: string?,
}

function Build.Prompt(parent: Instance, props: PromptProps): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = props.Name or "Prompt"
	prompt.ActionText = props.ActionText
	prompt.ObjectText = props.ObjectText or ""
	prompt.HoldDuration = props.HoldDuration or 0
	prompt.MaxActivationDistance = props.MaxActivationDistance or 10
	prompt.KeyboardKeyCode = props.KeyCode or Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	-- The client draws these itself (PromptUiController) in the game's own style.
	prompt.Style = Enum.ProximityPromptStyle.Custom
	if props.Audience then
		prompt:SetAttribute("Audience", props.Audience)
		prompt:SetAttribute("Active", false)
	end
	prompt.Parent = parent
	return prompt
end

-- Billboard with one auto-sized text label. Returns the label.
function Build.Billboard(
	parent: Instance,
	text: string,
	studsOffset: Vector3,
	size: UDim2,
	color: Color3?,
	maxDistance: number?
): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = size
	gui.StudsOffset = studsOffset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance or 120
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
	return label
end

-- A simple round-canopy tree.
function Build.Tree(base: CFrame, height: number, leafColor: Color3, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Tree"
	Build.Disc(
		"Trunk",
		base * CFrame.new(0, height / 2, 0),
		1.6,
		height,
		Color3.fromRGB(120, 85, 60),
		Enum.Material.Wood,
		model
	)
	for i, offset in { Vector3.new(0, 0, 0), Vector3.new(1.8, -1, 0.8), Vector3.new(-1.6, -0.6, -1) } do
		Build.Part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (if i == 1 then 7 else 5),
			CFrame = base * CFrame.new(Vector3.new(0, height + 1.5, 0) + offset),
			Color = leafColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = model,
		})
	end
	model.Parent = parent
end

-- Stacked shrinking rock discs under a floating platform.
function Build.Underside(top: CFrame, diameter: number, parent: Instance)
	local layers = { { 0.92, 6 }, { 0.74, 6 }, { 0.52, 6 }, { 0.3, 6 }, { 0.12, 5 } }
	local y = 0
	for i, layer in layers do
		local height = layer[2]
		y -= height
		Build.Disc(
			`Rock{i}`,
			top * CFrame.new(0, y + height / 2, 0),
			diameter * layer[1],
			height,
			Color3.fromRGB(125 - i * 8, 105 - i * 6, 90 - i * 5),
			Enum.Material.Rock,
			parent
		)
	end
end

return table.freeze(Build)
