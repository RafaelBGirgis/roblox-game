--!strict
-- Shared builders for the hamlets (client/Hamlets/<Region>): everything anchored, nothing collides, is hit by rays,
-- touches or throws a shadow. Frames stand on the ground with the front to -Z. Names "Spin", "Bob" and "Light" are
-- moved and lit by HamletController; they may be given through `Name` in the props.
-- Parts of each: Box/Ball/Drum/Beam 1, House 2 to 6, Lamp 2, Fence 1 + posts, Flag 2, Sign 2, Folk 2 or 3.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local HamletConfig = require(Shared.Config.HamletConfig)
local Land = require(Shared.World.Land)

local HamletKit = {}

export type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

export type Props = {
	Name: string?,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
}

export type RoofKind = "Gable" | "Flat" | "Cone" | "Dome" | "Lean"

export type HouseOptions = {
	Roof: RoofKind?, -- "Gable" when not said
	RoofHeight: number?, -- studs above the walls, half the width when not said
	Overhang: number?, -- how far the roof stands out, 0.4 when not said
	Door: Color3?, -- a door in the front (-Z)
	Window: Color3?, -- one window band in the front, named "Light": glows at night
	Chimney: Color3?,
	Material: Enum.Material?, -- of the walls
	RoofMaterial: Enum.Material?,
	Round: boolean?, -- a round hut: size.X is its diameter, the roof a cone or dome
}

export type FolkOptions = {
	Height: number?, -- 1.6 studs when not said
	Skin: Color3?,
	Hat: Color3?, -- a third part
	Name: string?, -- "Bob" makes the figure hop
}

local SKIN = Color3.fromRGB(240, 200, 160)
local WOOD = Color3.fromRGB(120, 86, 58)
local GLOW = Color3.fromRGB(255, 214, 130)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X

-- The same numbers for the same seed, as Kit.Dice of the server
function HamletKit.Dice(seed: number): Dice
	local state = (seed * 7919 + 104729) % 2147483647
	local function nextNumber(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
	for _ = 1, 4 do
		nextNumber()
	end
	return {
		Range = function(from: number, to: number): number
			return from + (to - from) * nextNumber()
		end,
		Pick = function<T>(list: { T }): T
			return list[math.min(#list, 1 + math.floor(nextNumber() * #list))]
		end,
	}
end

local function finish(part: BasePart, parent: Instance, frame: CFrame, color: Color3, props: Props?)
	local given: Props = props or {}
	part.Name = given.Name or "Part"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Material = given.Material or Enum.Material.SmoothPlastic
	part.Transparency = given.Transparency or 0
	part.Color = color
	part.CFrame = frame
	part.Parent = parent
end

-- A block with its middle at `frame`
function HamletKit.Box(parent: Instance, frame: CFrame, size: Vector3, color: Color3, props: Props?): Part
	local part = Instance.new("Part")
	part.Shape = if props and props.Shape then props.Shape else Enum.PartType.Block
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	finish(part, parent, frame, color, props)
	return part
end

-- A ball with its middle at `frame`
function HamletKit.Ball(parent: Instance, frame: CFrame, diameter: number, color: Color3, props: Props?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(diameter, diameter, diameter)
	finish(part, parent, frame, color, props)
	return part
end

-- An upright cylinder with its middle at `frame`
function HamletKit.Drum(
	parent: Instance,
	frame: CFrame,
	height: number,
	diameter: number,
	color: Color3,
	props: Props?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, diameter, diameter)
	finish(part, parent, frame * UPRIGHT, color, props)
	return part
end

-- A straight bar from one point to another
function HamletKit.Beam(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	thickness: number,
	color: Color3,
	props: Props?
): Part
	local length = (to - from).Magnitude
	local middle = (from + to) / 2
	local frame = if length > 0.001 then CFrame.lookAt(middle, to) else CFrame.new(middle)
	return HamletKit.Box(parent, frame, Vector3.new(thickness, thickness, math.max(length, 0.05)), color, props)
end

-- A wedge with its middle at `frame`: the slope rises towards +Z
function HamletKit.Wedge(parent: Instance, frame: CFrame, size: Vector3, color: Color3, props: Props?): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	finish(part, parent, frame, color, props)
	return part
end

-- A house on the ground at `frame`, its door to -Z. `size` is that of the walls (X wide, Y high, Z deep).
-- Returns the walls. 2 parts with a flat, dome or lean roof, 3 with a gable or cone, and one each for door, window, chimney.
function HamletKit.House(
	parent: Instance,
	frame: CFrame,
	size: Vector3,
	wall: Color3,
	roof: Color3,
	options: HouseOptions?
): Part
	local given: HouseOptions = options or {}
	local kind: RoofKind = given.Roof or (if given.Round then "Cone" else "Gable")
	local over = given.Overhang or 0.4
	local rise = given.RoofHeight or size.X / 2
	local wallProps: Props = { Material = given.Material, Name = "Wall" }
	local roofProps: Props = { Material = given.RoofMaterial, Name = "Roof" }
	local top = frame * CFrame.new(0, size.Y, 0)
	local walls: Part
	if given.Round then
		walls = HamletKit.Drum(parent, frame * CFrame.new(0, size.Y / 2, 0), size.Y, size.X, wall, wallProps)
	else
		walls = HamletKit.Box(parent, frame * CFrame.new(0, size.Y / 2, 0), size, wall, wallProps)
	end
	local wide, deep = size.X + over * 2, (if given.Round then size.X else size.Z) + over * 2
	if kind == "Flat" then
		if given.Round then
			HamletKit.Drum(parent, top * CFrame.new(0, 0.2, 0), 0.4, wide, roof, roofProps)
		else
			HamletKit.Box(parent, top * CFrame.new(0, 0.2, 0), Vector3.new(wide, 0.4, deep), roof, roofProps)
		end
	elseif kind == "Dome" then
		-- A ball, sunk so far that it stands `rise` above the walls
		local across = math.min(wide, deep)
		HamletKit.Ball(parent, top * CFrame.new(0, math.min(rise, across / 2) - across / 2, 0), across, roof, roofProps)
	elseif kind == "Cone" then
		-- Two drums, the upper one smaller: a stepped cone without a mesh
		local across = math.min(wide, deep)
		HamletKit.Drum(parent, top * CFrame.new(0, rise * 0.25, 0), rise * 0.5, across, roof, roofProps)
		HamletKit.Drum(parent, top * CFrame.new(0, rise * 0.75, 0), rise * 0.5, across * 0.55, roof, roofProps)
	elseif kind == "Lean" then
		HamletKit.Wedge(parent, top * CFrame.new(0, rise / 2, 0), Vector3.new(wide, rise, deep), roof, roofProps)
	else
		-- Gable: the ridge runs front to back
		local half = Vector3.new(deep, rise, wide / 2)
		HamletKit.Wedge(
			parent,
			top * CFrame.new(-wide / 4, rise / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0),
			half,
			roof,
			roofProps
		)
		HamletKit.Wedge(
			parent,
			top * CFrame.new(wide / 4, rise / 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
			half,
			roof,
			roofProps
		)
	end
	local front = -(if given.Round then size.X else size.Z) / 2
	if given.Door then
		local tall = math.min(size.Y * 0.62, 2.2)
		HamletKit.Box(
			parent,
			frame * CFrame.new(0, tall / 2, front - 0.02),
			Vector3.new(math.min(size.X * 0.3, 1.2), tall, 0.16),
			given.Door,
			{ Name = "Door" }
		)
	end
	if given.Window then
		local side = if given.Door then size.X * 0.28 else 0
		HamletKit.Box(
			parent,
			frame * CFrame.new(side, size.Y * 0.68, front - 0.02),
			Vector3.new(math.min(size.X * 0.24, 1), math.min(size.Y * 0.24, 0.9), 0.14),
			given.Window,
			{ Name = "Light" }
		)
	end
	if given.Chimney then
		HamletKit.Box(
			parent,
			top * CFrame.new(size.X * 0.27, rise * 0.55, size.Z * 0.2),
			Vector3.new(0.7, rise * 0.9 + 0.6, 0.7),
			given.Chimney,
			{ Name = "Chimney" }
		)
	end
	return walls
end

-- A lamp post on the ground at `frame`; its head is named "Light" and has a small PointLight. Returns the head.
function HamletKit.Lamp(parent: Instance, frame: CFrame, height: number, glow: Color3?, post: Color3?): Part
	HamletKit.Drum(parent, frame * CFrame.new(0, height / 2, 0), height, 0.22, post or WOOD, { Name = "Post" })
	local color = glow or GLOW
	local head = HamletKit.Ball(parent, frame * CFrame.new(0, height + 0.3, 0), 0.8, color, { Name = "Light" })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 0.9
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	return head
end

-- A fence between two points on the ground: one rail and a post about every `apart` studs (4 when not said, at most 8 posts)
function HamletKit.Fence(parent: Instance, from: Vector3, to: Vector3, height: number, color: Color3, apart: number?)
	local length = (to - from).Magnitude
	local up = Vector3.new(0, height * 0.7, 0)
	HamletKit.Beam(parent, from + up, to + up, 0.14, color, { Name = "Rail" })
	local posts = math.clamp(math.floor(length / (apart or 4) + 0.5) + 1, 2, 8)
	for index = 0, posts - 1 do
		local at = from:Lerp(to, index / (posts - 1))
		HamletKit.Box(
			parent,
			CFrame.new(at + Vector3.new(0, height / 2, 0)),
			Vector3.new(0.2, height, 0.2),
			color,
			{ Name = "Post" }
		)
	end
end

-- A flag on a pole on the ground at `frame`; the cloth flies to +X. Returns the cloth.
function HamletKit.Flag(parent: Instance, frame: CFrame, height: number, color: Color3, pole: Color3?): Part
	HamletKit.Drum(parent, frame * CFrame.new(0, height / 2, 0), height, 0.16, pole or WOOD, { Name = "Pole" })
	local wide = math.max(height * 0.32, 0.8)
	return HamletKit.Box(
		parent,
		frame * CFrame.new(wide / 2 + 0.08, height - wide * 0.35, 0),
		Vector3.new(wide, wide * 0.6, 0.08),
		color,
		{ Name = "Flag" }
	)
end

-- A name sign on a post, on the ground at `frame`, readable from front (-Z) and back. Returns the board.
function HamletKit.Sign(
	parent: Instance,
	frame: CFrame,
	text: string,
	board: Color3?,
	ink: Color3?,
	width: number?
): Part
	local wide = width or 5
	local high = wide * 0.36
	HamletKit.Box(parent, frame * CFrame.new(0, 1, 0), Vector3.new(0.3, 2, 0.3), WOOD, { Name = "Post" })
	local plank = HamletKit.Box(
		parent,
		frame * CFrame.new(0, 2 + high / 2, 0),
		Vector3.new(wide, high, 0.24),
		board or Color3.fromRGB(226, 196, 140),
		{ Name = "Sign", Material = Enum.Material.Wood }
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Name"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.Parent = plank
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = ink or Color3.fromRGB(70, 46, 30)
		label.Parent = gui
	end
	return plank
end

-- A tiny figure standing on the ground at `frame`, looking to -Z: body and head, and a hat when asked. Returns the Model;
-- name it "Bob" (options.Name) and it hops.
function HamletKit.Folk(parent: Instance, frame: CFrame, clothes: Color3, options: FolkOptions?): Model
	local given: FolkOptions = options or {}
	local height = given.Height or 1.6
	local model = Instance.new("Model")
	model.Name = given.Name or "Folk"
	local body = HamletKit.Box(
		model,
		frame * CFrame.new(0, height * 0.3, 0),
		Vector3.new(height * 0.42, height * 0.6, height * 0.32),
		clothes,
		{ Name = "Body" }
	)
	local head = height * 0.44
	HamletKit.Ball(
		model,
		frame * CFrame.new(0, height * 0.6 + head * 0.42, 0),
		head,
		given.Skin or SKIN,
		{ Name = "Head" }
	)
	if given.Hat then
		HamletKit.Drum(
			model,
			frame * CFrame.new(0, height * 0.6 + head * 0.9, 0),
			head * 0.36,
			head * 0.95,
			given.Hat,
			{ Name = "Hat" }
		)
	end
	model.PrimaryPart = body
	model.Parent = parent
	return model
end

-- Where the hamlet of `region` stands: on the ground, its front (-Z) to the region's waystone. nil for an unknown region.
function HamletKit.Base(region: string): CFrame?
	local hamlet = (HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet })[region]
	if hamlet == nil then
		return nil
	end
	local at = Vector3.new(hamlet.X, Land.HeightAt(hamlet.X, hamlet.Z), hamlet.Z)
	local stone: any = (DiscoveryConfig :: { [string]: any })[`Way{region}`]
	local to: Vector3? = if stone then stone.Position else nil
	if to and (math.abs(to.X - at.X) > 1 or math.abs(to.Z - at.Z) > 1) then
		return CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z))
	end
	return CFrame.new(at)
end

-- The dice of one stage of one hamlet: always the same, so a hamlet looks the same each time it is built
function HamletKit.DiceFor(region: string, stage: number): Dice
	local seed = 17
	for index = 1, #region do
		seed = (seed * 31 + string.byte(region, index)) % 100003
	end
	return HamletKit.Dice(seed * 4 + stage)
end

-- How many parts stand under `root`
function HamletKit.Count(root: Instance): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

return HamletKit
