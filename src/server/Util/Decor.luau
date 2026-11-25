--!strict
-- Decorative world art built from primitives (islands, hub). Everything here is purely visual: no
-- collisions on small details, no queries/touches, and no shadows on tiny parts. Randomness takes an
-- explicit Random so each island looks different but is the same every time the server starts.
local Build = require(script.Parent.Build)

local Decor = {}

local GRASS = Color3.fromRGB(116, 196, 96)
local GRASS_DARK = Color3.fromRGB(86, 160, 74)
local DIRT = Color3.fromRGB(132, 94, 64)
local ROCK = Color3.fromRGB(122, 112, 104)
local WOOD = Color3.fromRGB(150, 104, 70)
local STONE = Color3.fromRGB(196, 190, 178)

local FLOWER_COLORS = {
	Color3.fromRGB(255, 120, 160),
	Color3.fromRGB(255, 210, 90),
	Color3.fromRGB(170, 140, 255),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 150, 90),
	Color3.fromRGB(120, 200, 255),
}

-- A non-colliding decorative part.
local function deco(props: Build.PartProps): Part
	props.CanCollide = if props.CanCollide == nil then false else props.CanCollide
	props.CanQuery = false
	props.CanTouch = false
	return Build.Part(props)
end

local function ballPart(
	name: string,
	diameter: number,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shadow: boolean?
): Part
	return deco({
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * diameter,
		CFrame = cframe,
		Color = color,
		Material = material,
		CastShadow = shadow == true,
		Parent = parent,
	})
end

-- Grass top with a soft lip, a dirt band underneath and a thin trim ring in the owner colour.
-- Returns the walkable top part. `top` is the surface centre.
function Decor.IslandTop(top: CFrame, diameter: number, trimColor: Color3, parent: Instance): BasePart
	local ground =
		Build.Disc("Ground", top * CFrame.new(0, -1.25, 0), diameter, 2.5, GRASS, Enum.Material.Grass, parent)
	local lip = Build.Disc(
		"GrassLip",
		top * CFrame.new(0, -1.6, 0),
		diameter + 1.6,
		2.2,
		GRASS_DARK,
		Enum.Material.Grass,
		parent
	)
	lip.CanQuery = false
	local dirt =
		Build.Disc("Dirt", top * CFrame.new(0, -4.2, 0), diameter * 0.97, 3.4, DIRT, Enum.Material.Ground, parent)
	dirt.CanQuery = false
	local trim = Build.Disc(
		"Rim",
		top * CFrame.new(0, -2.9, 0),
		diameter + 2.2,
		0.6,
		trimColor,
		Enum.Material.SmoothPlastic,
		parent
	)
	trim.CanQuery = false
	return ground
end

-- Craggy rock underside: a tapering core plus rings of irregular boulders, and hanging vines.
function Decor.RockyUnderside(top: CFrame, diameter: number, rng: Random, parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "Underside"
	local radius = diameter / 2
	local layers = { { 0.9, -6 }, { 0.72, -11 }, { 0.5, -16 }, { 0.28, -21 }, { 0.12, -25 } }
	for i, layer in layers do
		local layerRadius = radius * layer[1]
		local y = layer[2]
		local shade = ROCK:Lerp(Color3.fromRGB(70, 62, 60), i / #layers)
		-- Core disc keeps the silhouette solid.
		Build.Disc(`Core{i}`, top * CFrame.new(0, y, 0), layerRadius * 1.7, 5, shade, Enum.Material.Rock, folder).CanQuery =
			false
		-- Boulders around the edge break up the perfect circle.
		local count = math.max(5, math.floor(layerRadius / 2.6))
		for j = 1, count do
			local angle = (j + rng:NextNumber() * 0.6) / count * math.pi * 2
			-- Never let a boulder poke up through the grass: its radius must stay below the layer depth.
			local size = math.min(layerRadius * (0.38 + rng:NextNumber() * 0.25), (math.abs(y) - 3.5) * 2)
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle))
				* layerRadius
				* (0.72 + rng:NextNumber() * 0.12)
			ballPart(
				"Boulder",
				size,
				top * CFrame.new(offset + Vector3.new(0, y + rng:NextNumber() * 2 - 1, 0)),
				shade:Lerp(Color3.new(0, 0, 0), rng:NextNumber() * 0.15),
				Enum.Material.Rock,
				folder,
				false
			)
		end
	end
	-- Tip
	ballPart("Tip", radius * 0.18, top * CFrame.new(0, -28, 0), Color3.fromRGB(70, 62, 60), Enum.Material.Rock, folder)

	-- Hanging vines from the dirt band
	for _ = 1, 9 do
		local angle = rng:NextNumber() * math.pi * 2
		local length = 4 + rng:NextNumber() * 7
		local anchor = top * CFrame.new(math.cos(angle) * radius * 0.95, -5, math.sin(angle) * radius * 0.95)
		deco({
			Name = "Vine",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(length, 0.35, 0.35),
			CFrame = anchor * CFrame.new(0, -length / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(70, 140, 60),
			Material = Enum.Material.Grass,
			CastShadow = false,
			Parent = folder,
		})
		ballPart(
			"VineLeaf",
			0.9,
			anchor * CFrame.new(0, -length, 0),
			Color3.fromRGB(90, 170, 70),
			Enum.Material.Grass,
			folder
		)
	end
	folder.Parent = parent
end

-- Small rocks drifting beside the island and soft cloud puffs underneath.
function Decor.SkyBits(top: CFrame, diameter: number, rng: Random, parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "SkyBits"
	local radius = diameter / 2
	for _ = 1, 3 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = radius + 8 + rng:NextNumber() * 8
		local at = top * CFrame.new(math.cos(angle) * distance, -8 - rng:NextNumber() * 10, math.sin(angle) * distance)
		local size = 2 + rng:NextNumber() * 2.5
		ballPart("FloatingRock", size, at, ROCK, Enum.Material.Rock, folder, true)
		Build.Disc(
			"FloatingGrass",
			at * CFrame.new(0, size * 0.42, 0),
			size * 0.8,
			0.4,
			GRASS,
			Enum.Material.Grass,
			folder
		).CanQuery =
			false
	end
	for _ = 1, 4 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = rng:NextNumber() * radius * 0.8
		local cloud = ballPart(
			"CloudPuff",
			10 + rng:NextNumber() * 8,
			top * CFrame.new(math.cos(angle) * distance, -30 - rng:NextNumber() * 8, math.sin(angle) * distance),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			folder
		)
		cloud.Transparency = 0.55
	end
	folder.Parent = parent
end

-- A flower: stem + bloom + centre.
function Decor.Flower(at: CFrame, color: Color3, parent: Instance)
	deco({
		Name = "FlowerStem",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 0.18, 0.18),
		CFrame = at * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(80, 150, 70),
		CastShadow = false,
		Parent = parent,
	})
	ballPart("Bloom", 0.7, at * CFrame.new(0, 1.25, 0), color, Enum.Material.SmoothPlastic, parent)
end

-- Scatters flowers on the island while staying clear of the play areas (`blocked` returns true there).
function Decor.Flowers(
	top: CFrame,
	radius: number,
	count: number,
	rng: Random,
	blocked: (Vector3) -> boolean,
	parent: Instance
)
	local folder = Instance.new("Model")
	folder.Name = "Flowers"
	local placed, attempts = 0, 0
	while placed < count and attempts < count * 12 do
		attempts += 1
		local angle = rng:NextNumber() * math.pi * 2
		local r = radius * math.sqrt(0.15 + rng:NextNumber() * 0.85)
		local localPos = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		if not blocked(localPos) then
			placed += 1
			Decor.Flower(top * CFrame.new(localPos), FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)], folder)
		end
	end
	folder.Parent = parent
end

-- Wooden frame around a rectangular garden bed (island-local min/max corners on the surface).
function Decor.GardenFrame(top: CFrame, minCorner: Vector2, maxCorner: Vector2, parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "GardenFrame"
	local width = maxCorner.X - minCorner.X
	local depth = maxCorner.Y - minCorner.Y
	local midX = (minCorner.X + maxCorner.X) / 2
	local midZ = (minCorner.Y + maxCorner.Y) / 2
	local sides = {
		{ Vector3.new(midX, 0.45, minCorner.Y), Vector3.new(width + 1, 0.9, 0.7) },
		{ Vector3.new(midX, 0.45, maxCorner.Y), Vector3.new(width + 1, 0.9, 0.7) },
		{ Vector3.new(minCorner.X, 0.45, midZ), Vector3.new(0.7, 0.9, depth) },
		{ Vector3.new(maxCorner.X, 0.45, midZ), Vector3.new(0.7, 0.9, depth) },
	}
	for _, side in sides do
		deco({
			Name = "Plank",
			Size = side[2],
			CFrame = top * CFrame.new(side[1]),
			Color = WOOD,
			Material = Enum.Material.WoodPlanks,
			Parent = folder,
		})
	end
	for _, corner in
		{ minCorner, maxCorner, Vector2.new(minCorner.X, maxCorner.Y), Vector2.new(maxCorner.X, minCorner.Y) }
	do
		deco({
			Name = "Post",
			Size = Vector3.new(1, 1.6, 1),
			CFrame = top * CFrame.new(corner.X, 0.8, corner.Y),
			Color = WOOD:Lerp(Color3.new(0, 0, 0), 0.15),
			Material = Enum.Material.Wood,
			Parent = folder,
		})
	end
	folder.Parent = parent
end

-- Stepping stones along island-local points.
function Decor.Path(top: CFrame, points: { Vector3 }, rng: Random, parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "Path"
	for _, point in points do
		local stone = Build.Disc(
			"PathStone",
			top * CFrame.new(point + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, rng:NextNumber() * math.pi, 0),
			1.7 + rng:NextNumber() * 0.5,
			0.12,
			STONE:Lerp(Color3.fromRGB(150, 145, 135), rng:NextNumber() * 0.5),
			Enum.Material.Slate,
			folder
		)
		stone.CanCollide = false
		stone.CanQuery = false
		stone.CastShadow = false
	end
	folder.Parent = parent
end

-- Extra trim for a pedestal column: a wide base step and a gold ring under the plate.
function Decor.PedestalTrim(column: BasePart, top: CFrame, localPos: Vector3, parent: Instance)
	local step =
		Build.Disc("Step", top * CFrame.new(localPos.X, 0.2, localPos.Z), 4.4, 0.4, STONE, Enum.Material.Slate, parent)
	step.CanQuery = false
	local ring = Build.Disc(
		"Trim",
		top * CFrame.new(localPos.X, 2.3, localPos.Z),
		3.7,
		0.25,
		Color3.fromRGB(240, 200, 90),
		Enum.Material.Foil,
		parent
	)
	ring.CanQuery = false
	ring.CanCollide = false
	local _ = column
end

-- A rounder tree: trunk with a root flare, layered canopy in two greens, a few fruit.
function Decor.Tree(base: CFrame, height: number, rng: Random, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Tree"
	Build.Disc(
		"Trunk",
		base * CFrame.new(0, height / 2, 0),
		1.5,
		height,
		Color3.fromRGB(125, 88, 62),
		Enum.Material.Wood,
		model
	)
	Build.Disc("Roots", base * CFrame.new(0, 0.35, 0), 2.6, 0.7, Color3.fromRGB(110, 78, 55), Enum.Material.Wood, model).CanQuery =
		false
	local greens = { Color3.fromRGB(96, 176, 90), Color3.fromRGB(122, 196, 104), Color3.fromRGB(80, 150, 80) }
	local offsets = {
		Vector3.new(0, height + 1.8, 0),
		Vector3.new(1.9, height + 0.8, 0.6),
		Vector3.new(-1.7, height + 1.0, -0.8),
		Vector3.new(0.3, height + 0.6, -1.9),
		Vector3.new(-0.4, height + 3.2, 0.3),
	}
	for i, offset in offsets do
		ballPart(
			"Leaves",
			if i == 1 then 6.5 elseif i == 5 then 4.2 else 4.8,
			base * CFrame.new(offset),
			greens[(i - 1) % #greens + 1],
			Enum.Material.Grass,
			model,
			true
		)
	end
	local fruitColor = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
	for _ = 1, 3 do
		local angle = rng:NextNumber() * math.pi * 2
		ballPart(
			"Fruit",
			0.7,
			base * CFrame.new(math.cos(angle) * 3, height + 0.6 + rng:NextNumber() * 1.5, math.sin(angle) * 3),
			fruitColor,
			Enum.Material.SmoothPlastic,
			model
		)
	end
	model.Parent = parent
end

-- A lantern post that glows warmly; brighter at night (the light is toggled by WorldService).
function Decor.Lantern(at: CFrame, parent: Instance): PointLight
	local model = Instance.new("Model")
	model.Name = "Lantern"
	deco({
		Name = "Post",
		Size = Vector3.new(0.4, 6, 0.4),
		CFrame = at * CFrame.new(0, 3, 0),
		Color = Color3.fromRGB(70, 60, 55),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	deco({
		Name = "Arm",
		Size = Vector3.new(1.4, 0.3, 0.3),
		CFrame = at * CFrame.new(0.5, 6, 0),
		Color = Color3.fromRGB(70, 60, 55),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	local bulb =
		ballPart("Bulb", 1.1, at * CFrame.new(1.1, 5.4, 0), Color3.fromRGB(255, 210, 130), Enum.Material.Neon, model)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Range = 18
	light.Brightness = 0.4
	light.Shadows = false
	light.Parent = bulb
	model.Parent = parent
	return light
end

return table.freeze(Decor)
