--!strict
-- DecorModels: builds each decoration piece from Parts (no assets). A model is built at the origin with
-- its base on y = 0 and its front toward -Z; the pivot is the origin, so PivotTo + ScaleTo place it.
-- `accent` is the paintable colour. Used by the server (placed pieces) and the client (previews, ghost).
local DecorModels = {}

local WOOD = Color3.fromRGB(150, 108, 70)
local DARK_WOOD = Color3.fromRGB(110, 78, 52)
local STONE = Color3.fromRGB(190, 188, 182)
local LEAF = Color3.fromRGB(86, 160, 84)
local STRAW = Color3.fromRGB(226, 196, 110)
local WHITE = Color3.fromRGB(245, 242, 235)

type Props = {
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Shape: Enum.PartType?,
	Material: Enum.Material?,
	Transparency: number?,
}

local function add(model: Model, props: Props): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Parent = model
	return part
end

-- An upright cylinder (Roblox cylinders lie along X).
local function post(model: Model, radius: number, height: number, at: Vector3, color: Color3, material: Enum.Material?)
	return add(model, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = CFrame.new(at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
	})
end

local function ball(model: Model, radius: number, at: Vector3, color: Color3, material: Enum.Material?)
	return add(model, {
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * radius * 2,
		CFrame = CFrame.new(at),
		Color = color,
		Material = material,
	})
end

local builders: { [string]: (model: Model, accent: Color3) -> () } = {}

function builders.Rock(model, accent)
	ball(model, 1.4, Vector3.new(0, 0.9, 0), STONE, Enum.Material.Slate)
	ball(model, 0.9, Vector3.new(1.1, 0.5, 0.5), STONE:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Slate)
	ball(model, 0.7, Vector3.new(-0.3, 1.9, 0.1), accent:Lerp(LEAF, 0.6), Enum.Material.Grass)
end

function builders.Stones(model, accent)
	for i, offset in
		{ Vector3.new(0, 0, -2.4), Vector3.new(0.6, 0, -0.8), Vector3.new(-0.5, 0, 0.9), Vector3.new(0.3, 0, 2.5) }
	do
		post(model, 0.95, 0.25, offset, if i % 2 == 0 then STONE else STONE:Lerp(accent, 0.25), Enum.Material.Slate)
	end
end

function builders.Mushrooms(model, accent)
	for _, m in { { 0, 0, 1 }, { 1.1, 0.4, 0.7 }, { -0.9, 0.7, 0.55 } } do
		local x, z, s = m[1], m[2], m[3]
		post(model, 0.25 * s, 1.1 * s, Vector3.new(x, 0, z), WHITE)
		local cap = ball(model, 0.85 * s, Vector3.new(x, 1.1 * s, z), accent)
		cap.Size = Vector3.new(1.7 * s, 1 * s, 1.7 * s)
		ball(model, 0.16 * s, Vector3.new(x + 0.3 * s, 1.45 * s, z - 0.3 * s), WHITE)
	end
end

function builders.FlowerBed(model, accent)
	add(model, {
		Size = Vector3.new(5, 0.7, 2.4),
		CFrame = CFrame.new(0, 0.35, 0),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
	})
	add(model, {
		Size = Vector3.new(4.6, 0.3, 2),
		CFrame = CFrame.new(0, 0.7, 0),
		Color = Color3.fromRGB(88, 62, 44),
		Material = Enum.Material.Ground,
	})
	for i = -2, 2 do
		local x = i * 0.95
		local z = if i % 2 == 0 then -0.35 else 0.4
		post(model, 0.08, 0.9, Vector3.new(x, 0.8, z), LEAF)
		ball(model, 0.34, Vector3.new(x, 1.85, z), if i % 2 == 0 then accent else accent:Lerp(WHITE, 0.45))
	end
end

function builders.Fence(model, accent)
	for _, y in { 0.9, 1.9 } do
		add(model, {
			Size = Vector3.new(6, 0.25, 0.2),
			CFrame = CFrame.new(0, y, 0),
			Color = accent,
			Material = Enum.Material.Wood,
		})
	end
	for i = -3, 3 do
		add(model, {
			Size = Vector3.new(0.5, 2.6, 0.25),
			CFrame = CFrame.new(i * 0.95, 1.3, -0.05),
			Color = accent,
			Material = Enum.Material.Wood,
		})
	end
end

function builders.HayBale(model, accent)
	local bale = post(model, 1.3, 2.2, Vector3.new(0, 0, 0), STRAW, Enum.Material.Grass)
	bale.CFrame = CFrame.new(0, 1.3, 0)
	for _, x in { -0.6, 0.6 } do
		local band = post(model, 1.34, 0.18, Vector3.new(0, 0, 0), accent)
		band.CFrame = CFrame.new(x, 1.3, 0)
	end
end

function builders.Signpost(model, accent)
	post(model, 0.2, 3.6, Vector3.new(0, 0, 0), WOOD, Enum.Material.Wood)
	add(model, {
		Size = Vector3.new(2.6, 0.8, 0.2),
		CFrame = CFrame.new(0.9, 3, -0.2),
		Color = accent,
		Material = Enum.Material.Wood,
	})
	add(model, {
		Size = Vector3.new(2.2, 0.7, 0.2),
		CFrame = CFrame.new(-0.7, 2.1, -0.2) * CFrame.Angles(0, 0, math.rad(6)),
		Color = accent:Lerp(WHITE, 0.4),
		Material = Enum.Material.Wood,
	})
end

function builders.Lantern(model, accent)
	post(model, 0.5, 0.3, Vector3.new(0, 0, 0), STONE, Enum.Material.Slate)
	post(model, 0.16, 3.4, Vector3.new(0, 0.3, 0), DARK_WOOD, Enum.Material.Wood)
	local glow = add(model, {
		Size = Vector3.new(1, 1.2, 1),
		CFrame = CFrame.new(0, 4.3, 0),
		Color = accent:Lerp(WHITE, 0.35),
		Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = accent:Lerp(WHITE, 0.3)
	light.Range = 14
	light.Brightness = 1.2
	light.Parent = glow
	add(model, {
		Size = Vector3.new(1.4, 0.2, 1.4),
		CFrame = CFrame.new(0, 5, 0),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
	})
	add(model, {
		Size = Vector3.new(1.4, 0.2, 1.4),
		CFrame = CFrame.new(0, 3.65, 0),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
	})
end

function builders.Bench(model, accent)
	add(model, {
		Size = Vector3.new(4.4, 0.3, 1.4),
		CFrame = CFrame.new(0, 1.3, 0),
		Color = accent,
		Material = Enum.Material.Wood,
	})
	add(model, {
		Size = Vector3.new(4.4, 1.3, 0.3),
		CFrame = CFrame.new(0, 2.2, 0.65) * CFrame.Angles(math.rad(-8), 0, 0),
		Color = accent,
		Material = Enum.Material.Wood,
	})
	for _, x in { -1.9, 1.9 } do
		add(model, {
			Size = Vector3.new(0.3, 1.3, 1.3),
			CFrame = CFrame.new(x, 0.65, 0),
			Color = DARK_WOOD,
			Material = Enum.Material.Wood,
		})
	end
end

function builders.Topiary(model, accent)
	post(model, 0.9, 1, Vector3.new(0, 0, 0), accent, Enum.Material.SmoothPlastic)
	post(model, 0.2, 2.4, Vector3.new(0, 1, 0), DARK_WOOD, Enum.Material.Wood)
	ball(model, 1.5, Vector3.new(0, 3.4, 0), LEAF, Enum.Material.Grass)
	ball(model, 1.05, Vector3.new(0, 5.4, 0), LEAF:Lerp(Color3.new(1, 1, 1), 0.08), Enum.Material.Grass)
end

function builders.Scarecrow(model, accent)
	post(model, 0.18, 4.6, Vector3.new(0, 0, 0), WOOD, Enum.Material.Wood)
	add(
		model,
		{ Size = Vector3.new(4, 0.3, 0.3), CFrame = CFrame.new(0, 3.5, 0), Color = WOOD, Material = Enum.Material.Wood }
	)
	add(model, {
		Size = Vector3.new(1.8, 2, 0.9),
		CFrame = CFrame.new(0, 3.1, 0),
		Color = accent,
		Material = Enum.Material.Fabric,
	})
	ball(model, 0.75, Vector3.new(0, 4.9, 0), STRAW, Enum.Material.Fabric)
	local brim = post(model, 1.2, 0.15, Vector3.new(0, 5.45, 0), DARK_WOOD, Enum.Material.Fabric)
	brim.Name = "HatBrim"
	post(model, 0.6, 0.6, Vector3.new(0, 5.55, 0), DARK_WOOD, Enum.Material.Fabric)
	for _, x in { -0.25, 0.25 } do
		ball(model, 0.1, Vector3.new(x, 5, -0.7), Color3.fromRGB(40, 36, 52))
	end
end

function builders.BirdBath(model, accent)
	post(model, 0.8, 0.3, Vector3.new(0, 0, 0), STONE, Enum.Material.Marble)
	post(model, 0.3, 2.2, Vector3.new(0, 0.3, 0), STONE, Enum.Material.Marble)
	post(model, 1.5, 0.4, Vector3.new(0, 2.5, 0), STONE, Enum.Material.Marble)
	post(
		model,
		1.25,
		0.12,
		Vector3.new(0, 2.85, 0),
		accent:Lerp(Color3.fromRGB(150, 220, 255), 0.6),
		Enum.Material.Glass
	)
	ball(model, 0.28, Vector3.new(0.7, 3.2, 0.2), accent)
end

function builders.Banner(model, accent)
	post(model, 0.2, 7, Vector3.new(0, 0, 0), WHITE)
	ball(model, 0.32, Vector3.new(0, 7.2, 0), Color3.fromRGB(250, 214, 90))
	add(model, {
		Size = Vector3.new(0.12, 3.2, 2),
		CFrame = CFrame.new(0, 5.2, -1.2),
		Color = accent,
		Material = Enum.Material.Fabric,
	})
	local tip = Instance.new("WedgePart")
	tip.Anchored = true
	tip.CanCollide = false
	tip.CanTouch = false
	tip.Size = Vector3.new(0.12, 1, 2)
	tip.CFrame = CFrame.new(0, 3.1, -1.2) * CFrame.Angles(math.rad(180), 0, 0)
	tip.Color = accent
	tip.Material = Enum.Material.Fabric
	tip.Parent = model
end

function builders.Arch(model, accent)
	for _, x in { -2.2, 2.2 } do
		add(model, {
			Size = Vector3.new(0.5, 6, 0.5),
			CFrame = CFrame.new(x, 3, 0),
			Color = WHITE,
			Material = Enum.Material.Wood,
		})
	end
	add(model, {
		Size = Vector3.new(5.4, 0.5, 0.7),
		CFrame = CFrame.new(0, 6.2, 0),
		Color = WHITE,
		Material = Enum.Material.Wood,
	})
	for i = -2, 2 do
		ball(
			model,
			0.55,
			Vector3.new(i * 1.05, 6.6 + (2 - math.abs(i)) * 0.25, 0),
			if i % 2 == 0 then accent else LEAF,
			Enum.Material.Grass
		)
	end
	for _, x in { -2.2, 2.2 } do
		ball(model, 0.5, Vector3.new(x, 4.2, 0.1), LEAF, Enum.Material.Grass)
		ball(model, 0.32, Vector3.new(x, 2.6, -0.2), accent)
	end
end

function builders.Crystal(model, accent)
	post(model, 1.2, 0.4, Vector3.new(0, 0, 0), STONE, Enum.Material.Slate)
	for _, c in { { 0, 0, 3.6, 0 }, { 0.8, 0.3, 2.2, 18 }, { -0.7, -0.2, 1.8, -20 }, { 0.1, -0.8, 1.4, 12 } } do
		local shard = add(model, {
			Size = Vector3.new(0.8, c[3], 0.8),
			CFrame = CFrame.new(c[1], 0.4 + c[3] / 2, c[2]) * CFrame.Angles(math.rad(c[4]), math.rad(45), 0),
			Color = accent,
			Material = Enum.Material.Glass,
			Transparency = 0.25,
		})
		shard.Reflectance = 0.2
	end
	local core = ball(model, 0.45, Vector3.new(0, 1.6, 0), accent:Lerp(WHITE, 0.5), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = accent
	light.Range = 12
	light.Parent = core
end

function builders.Fountain(model, accent)
	post(model, 3.2, 0.9, Vector3.new(0, 0, 0), STONE, Enum.Material.Marble)
	post(model, 2.8, 0.2, Vector3.new(0, 0.8, 0), Color3.fromRGB(140, 210, 250), Enum.Material.Glass)
	post(model, 0.5, 2.4, Vector3.new(0, 0.9, 0), STONE, Enum.Material.Marble)
	post(model, 1.5, 0.35, Vector3.new(0, 3.3, 0), accent, Enum.Material.Marble)
	post(model, 1.25, 0.12, Vector3.new(0, 3.6, 0), Color3.fromRGB(140, 210, 250), Enum.Material.Glass)
	ball(model, 0.5, Vector3.new(0, 4.2, 0), Color3.fromRGB(200, 240, 255), Enum.Material.Glass)
end

function builders.Windmill(model, accent)
	local tower = add(
		model,
		{
			Size = Vector3.new(3.2, 9, 3.2),
			CFrame = CFrame.new(0, 4.5, 0),
			Color = WHITE,
			Material = Enum.Material.Wood,
		}
	)
	tower.Name = "Tower"
	local roof = Instance.new("WedgePart")
	roof.Anchored = true
	roof.CanCollide = false
	roof.CanTouch = false
	roof.Size = Vector3.new(3.6, 1.6, 1.8)
	roof.CFrame = CFrame.new(0, 9.8, 0.9)
	roof.Color = accent
	roof.Material = Enum.Material.Wood
	roof.Parent = model
	local roofBack = roof:Clone()
	roofBack.CFrame = CFrame.new(0, 9.8, -0.9) * CFrame.Angles(0, math.rad(180), 0)
	roofBack.Parent = model
	add(model, {
		Size = Vector3.new(1.1, 2, 0.2),
		CFrame = CFrame.new(0, 1, -1.65),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
	})
	ball(model, 0.45, Vector3.new(0, 7.6, -1.9), DARK_WOOD)
	for i = 0, 3 do
		add(model, {
			Size = Vector3.new(1.1, 4.4, 0.15),
			CFrame = CFrame.new(0, 7.6, -2.1) * CFrame.Angles(0, 0, math.rad(i * 90 + 20)) * CFrame.new(0, 2.4, 0),
			Color = accent:Lerp(WHITE, 0.25),
			Material = Enum.Material.Fabric,
		})
	end
end

function builders.Gazebo(model, accent)
	post(model, 5, 0.5, Vector3.new(0, 0, 0), WOOD, Enum.Material.WoodPlanks)
	for i = 0, 5 do
		local angle = math.rad(i * 60)
		post(model, 0.3, 6, Vector3.new(math.cos(angle) * 4.4, 0.5, math.sin(angle) * 4.4), WHITE, Enum.Material.Wood)
	end
	local roof = post(model, 5.6, 0.5, Vector3.new(0, 6.5, 0), accent, Enum.Material.Wood)
	roof.Name = "RoofBase"
	post(model, 3.8, 0.9, Vector3.new(0, 7, 0), accent:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Wood)
	post(model, 2, 0.9, Vector3.new(0, 7.9, 0), accent, Enum.Material.Wood)
	ball(model, 0.5, Vector3.new(0, 9.2, 0), Color3.fromRGB(250, 214, 90))
end

-- Builds a piece at the origin. Unknown ids give a plain marker so a bad save can't error.
function DecorModels.Build(pieceId: string, accent: Color3): Model
	local model = Instance.new("Model")
	model.Name = pieceId
	local builder = builders[pieceId]
	if builder then
		builder(model, accent)
	else
		ball(model, 1, Vector3.new(0, 1, 0), accent)
	end
	model.WorldPivot = CFrame.new()
	return model
end

return DecorModels
