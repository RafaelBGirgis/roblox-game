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
	local function at(y: number): CFrame
		return top * CFrame.new(localPos.X, y, localPos.Z)
	end
	local function extra(part: BasePart): BasePart
		part.CanQuery = false
		part.CanCollide = false
		part.CanTouch = false
		return part
	end
	local marble = Color3.fromRGB(240, 236, 228)
	-- Two-step base.
	extra(Build.Disc("Step", at(0.2), 4.7, 0.4, STONE, Enum.Material.Slate, parent))
	extra(Build.Disc("Step2", at(0.55), 3.95, 0.3, STONE:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Slate, parent))
	-- Flutes around the shaft (the column itself is a 3.4-stud drum, 2.4 tall).
	local radius = column.Size.Y / 2
	for i = 1, 6 do
		local angle = (i - 1) / 6 * math.pi * 2
		extra(Build.Part({
			Name = "Flute",
			Size = Vector3.new(0.34, 1.25, 0.2),
			CFrame = at(1.3) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -(radius + 0.02)),
			Color = Color3.fromRGB(214, 206, 194),
			Material = Enum.Material.Marble,
			Parent = parent,
		}))
	end
	-- Gold band and a wider capital under the display plate.
	extra(Build.Disc("Trim", at(1.98), 3.62, 0.14, Color3.fromRGB(240, 200, 90), Enum.Material.Foil, parent))
	extra(Build.Disc("Capital", at(2.22), 3.95, 0.34, marble, Enum.Material.Marble, parent))
	-- Display ring: PedestalService colours it by what stands on the pedestal (hidden when empty/locked).
	local glow = extra(Build.Disc("Glow", at(2.83), 4.6, 0.1, marble, Enum.Material.Neon, parent))
	glow.Transparency = 1
	glow.CastShadow = false
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Range = 9
	light.Brightness = 0
	light.Enabled = false
	light.Parent = glow
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Enabled = false
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(1.2, 1.8)
	sparkle.Speed = NumberRange.new(1.5, 2.5)
	sparkle.SpreadAngle = Vector2.new(25, 25)
	sparkle.EmissionDirection = Enum.NormalId.Right -- the disc's axis points along +X (up after rotation)
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.LightEmission = 0.8
	sparkle.Parent = glow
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

-- The Sky Merchant's airship: a plump striped balloon, a wooden gondola with a stall awning, a propeller
-- and a name banner. Returns an anchored model pivoted at the gondola, facing -Z (its nose).
function Decor.Airship(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "SkyMerchant"
	local origin = CFrame.new()
	local balloonColor = Color3.fromRGB(110, 200, 140)
	local stripeColor = Color3.fromRGB(255, 240, 200)
	for i, z in { -7, 0, 7 } do
		local size = if i == 2 then 15 else 12
		ballPart(
			"Balloon",
			size,
			origin * CFrame.new(0, 12, z),
			if i == 2 then stripeColor else balloonColor,
			Enum.Material.Fabric,
			model,
			true
		)
	end
	ballPart("Nose", 7, origin * CFrame.new(0, 12, -11.5), balloonColor, Enum.Material.Fabric, model, true)
	-- Tail fins
	for _, angle in { 0, 90 } do
		deco({
			Name = "Fin",
			Size = Vector3.new(0.4, 6, 4),
			CFrame = origin * CFrame.new(0, 12, 12.5) * CFrame.Angles(0, 0, math.rad(angle)),
			Color = Color3.fromRGB(240, 150, 90),
			Material = Enum.Material.Fabric,
			Parent = model,
		})
	end
	-- Gondola + awning
	deco({
		Name = "Gondola",
		Size = Vector3.new(6, 2.6, 10),
		CFrame = origin * CFrame.new(0, 1.3, 0),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	for i = 0, 4 do
		deco({
			Name = "Awning",
			Size = Vector3.new(6.4, 0.3, 2.1),
			CFrame = origin * CFrame.new(0, 4.4, -4 + i * 2),
			Color = if i % 2 == 0 then Color3.fromRGB(110, 200, 110) else Color3.new(1, 1, 1),
			Parent = model,
		})
	end
	for _, x in { -2.6, 2.6 } do
		for _, z in { -4.5, 4.5 } do
			deco({
				Name = "Rope",
				Size = Vector3.new(0.15, 5, 0.15),
				CFrame = origin * CFrame.new(x, 5.2, z),
				Color = Color3.fromRGB(90, 70, 55),
				Parent = model,
			})
		end
	end
	-- Crates of seeds
	for _, offset in { Vector3.new(-1.5, 3, 2.5), Vector3.new(1.4, 3, -2), Vector3.new(1.2, 3.3, 2.8) } do
		deco({
			Name = "Crate",
			Size = Vector3.new(1.4, 1.4, 1.4),
			CFrame = origin * CFrame.new(offset),
			Color = Color3.fromRGB(190, 140, 90),
			Material = Enum.Material.WoodPlanks,
			Parent = model,
		})
	end
	-- Propeller at the back
	deco({
		Name = "Hub",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.2,
		CFrame = origin * CFrame.new(0, 1.6, 5.6),
		Color = Color3.fromRGB(80, 80, 90),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	for _, angle in { 0, 90 } do
		deco({
			Name = "Blade",
			Size = Vector3.new(0.3, 4, 0.6),
			CFrame = origin * CFrame.new(0, 1.6, 6) * CFrame.Angles(0, 0, math.rad(angle + 45)),
			Color = Color3.fromRGB(200, 200, 210),
			Material = Enum.Material.Metal,
			Parent = model,
		})
	end
	local anchor = deco({
		Name = "BannerAnchor",
		Size = Vector3.one,
		CFrame = origin * CFrame.new(0, 21, 0),
		Transparency = 1,
		Parent = model,
	})
	Build.Billboard(anchor, "Sky Merchant", Vector3.zero, UDim2.fromOffset(200, 40), Color3.fromRGB(140, 235, 160), 300)
	model.WorldPivot = origin
	model.Parent = parent
	return model
end

-- A glowing hoop facing along `normal`, tagged "WindRing" so gliders can fly through it.
function Decor.WindRing(center: Vector3, normal: Vector3, radius: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "WindRing"
	local frame = CFrame.lookAt(center, center + normal)
	local segments = 12
	for i = 0, segments - 1 do
		local a0 = i / segments * math.pi * 2
		local a1 = (i + 1) / segments * math.pi * 2
		local p0 = frame * Vector3.new(math.cos(a0) * radius, math.sin(a0) * radius, 0)
		local p1 = frame * Vector3.new(math.cos(a1) * radius, math.sin(a1) * radius, 0)
		local mid = (p0 + p1) / 2
		deco({
			Name = "Segment",
			Size = Vector3.new(0.7, 0.7, (p1 - p0).Magnitude + 0.3),
			CFrame = CFrame.lookAt(mid, p1),
			Color = Color3.fromRGB(150, 245, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.15,
			Parent = model,
		})
	end
	local core = deco({ Name = "Core", Size = Vector3.one, CFrame = frame, Transparency = 1, Parent = model })
	local swirl = Instance.new("ParticleEmitter")
	swirl.Rate = 8
	swirl.Lifetime = NumberRange.new(1, 1.5)
	swirl.Speed = NumberRange.new(2, 4)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Size = NumberSequence.new(0.4, 0)
	swirl.Color = ColorSequence.new(Color3.fromRGB(200, 250, 255))
	swirl.LightEmission = 0.7
	swirl.Parent = core
	model:SetAttribute("Radius", radius)
	model.PrimaryPart = core
	game:GetService("CollectionService"):AddTag(model, "WindRing")
	model.Parent = parent
	return model
end

return table.freeze(Decor)
