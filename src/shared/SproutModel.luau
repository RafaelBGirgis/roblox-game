--!strict
-- Builds a Sprout (living creature-fruit) out of primitive Parts.
-- SproutModel.Build(seedId, mutation?) returns an anchored, non-colliding Model whose pivot is the
-- bottom-centre of the Sprout, facing -Z (its eyes look along the pivot's LookVector).
-- Scale it with Model:ScaleTo(); it grows from the pivot so it stays on the ground.
local Config = script.Parent.Config
local SeedConfig = require(Config.SeedConfig)
local RarityConfig = require(Config.RarityConfig)
local MutationConfig = require(Config.MutationConfig)

local SproutModel = {}

local GOLD = Color3.fromRGB(255, 200, 60)
local STARLIT = Color3.fromRGB(70, 50, 150)

local function newPart(
	model: Model,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Parent = model
	return part
end

local function addEyes(model: Model, center: Vector3, radius: number)
	local eyeSize = radius * 0.32
	for _, side in { -1, 1 } do
		local eyePos = center + Vector3.new(side * radius * 0.38, radius * 0.18, -radius * 0.86)
		newPart(model, "Eye", Enum.PartType.Ball, Vector3.one * eyeSize, CFrame.new(eyePos), Color3.fromRGB(30, 25, 35))
		newPart(
			model,
			"EyeShine",
			Enum.PartType.Ball,
			Vector3.one * eyeSize * 0.35,
			CFrame.new(eyePos + Vector3.new(side * eyeSize * 0.1, eyeSize * 0.18, -eyeSize * 0.4)),
			Color3.new(1, 1, 1)
		)
	end
	-- Little blush cheeks
	for _, side in { -1, 1 } do
		local cheekPos = center + Vector3.new(side * radius * 0.62, -radius * 0.12, -radius * 0.72)
		local cheek = newPart(
			model,
			"Cheek",
			Enum.PartType.Ball,
			Vector3.one * radius * 0.22,
			CFrame.new(cheekPos),
			Color3.fromRGB(255, 120, 150)
		)
		cheek.Transparency = 0.35
	end
end

local function addLeaf(model: Model, top: Vector3, color: Color3, size: number)
	newPart(
		model,
		"Stem",
		Enum.PartType.Cylinder,
		Vector3.new(size * 0.5, size * 0.12, size * 0.12),
		CFrame.new(top + Vector3.new(0, size * 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(90, 140, 60)
	)
	for _, side in { -1, 1 } do
		newPart(
			model,
			"Leaf",
			Enum.PartType.Block,
			Vector3.new(size * 0.7, size * 0.08, size * 0.35),
			CFrame.new(top + Vector3.new(side * size * 0.3, size * 0.42, 0)) * CFrame.Angles(0, 0, math.rad(side * 25)),
			color
		)
	end
end

-- Returns body part, body center, body radius.
local function buildBody(model: Model, shape: string, color: Color3, accent: Color3): (Part, Vector3, number)
	if shape == "Tall" then
		local radius = 1.1
		local center = Vector3.new(0, 1.9, 0)
		local body = newPart(
			model,
			"Body",
			Enum.PartType.Cylinder,
			Vector3.new(2.6, radius * 2, radius * 2),
			CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
			color
		)
		newPart(
			model,
			"Cap",
			Enum.PartType.Ball,
			Vector3.one * radius * 2,
			CFrame.new(center + Vector3.new(0, 1.3, 0)),
			color
		)
		newPart(
			model,
			"Base",
			Enum.PartType.Ball,
			Vector3.one * radius * 2,
			CFrame.new(center - Vector3.new(0, 1.0, 0)),
			color
		)
		addLeaf(model, center + Vector3.new(0, 2.2, 0), accent, 1.6)
		return body, center + Vector3.new(0, 0.6, 0), radius
	end

	local radius = if shape == "Crystal" then 1.3 else if shape == "Melon" then 1.75 else 1.5
	local center = Vector3.new(0, radius, 0)
	local body = newPart(model, "Body", Enum.PartType.Ball, Vector3.one * radius * 2, CFrame.new(center), color)

	if shape == "Round" then
		addLeaf(model, center + Vector3.new(0, radius * 0.85, 0), accent, 1.4)
	elseif shape == "Spiky" then
		for i = 0, 5 do
			local angle = i / 6 * math.pi * 2
			local dir = Vector3.new(math.cos(angle), 0.35, math.sin(angle)).Unit
			local spikeCf = CFrame.lookAt(center + dir * radius * 0.95, center + dir * radius * 3)
			newPart(model, "Spike", Enum.PartType.Block, Vector3.new(0.35, 0.35, 1.1), spikeCf, accent)
		end
		addLeaf(model, center + Vector3.new(0, radius * 0.85, 0), accent, 1.2)
	elseif shape == "Star" then
		for i = 0, 4 do
			local angle = i / 5 * math.pi * 2
			local pos = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * 1.05
			newPart(model, "Petal", Enum.PartType.Ball, Vector3.one * radius * 0.9, CFrame.new(pos), accent)
		end
		newPart(
			model,
			"Crown",
			Enum.PartType.Ball,
			Vector3.one * 0.6,
			CFrame.new(center + Vector3.new(0, radius + 0.3, 0)),
			accent
		)
	elseif shape == "Melon" then
		for i = 0, 2 do
			local ring = newPart(
				model,
				"Stripe",
				Enum.PartType.Cylinder,
				Vector3.new(0.25, radius * 2.04, radius * 2.04),
				CFrame.new(center) * CFrame.Angles(0, math.rad(i * 60), 0),
				accent
			)
			ring.Transparency = 0.1
		end
		addLeaf(model, center + Vector3.new(0, radius * 0.9, 0), Color3.fromRGB(100, 170, 80), 1.3)
	elseif shape == "Crystal" then
		for i = 0, 2 do
			local angle = i / 3 * math.pi * 2 + 0.4
			local shard = newPart(
				model,
				"Shard",
				Enum.PartType.Block,
				Vector3.new(0.6, 1.8, 0.6),
				CFrame.new(center + Vector3.new(math.cos(angle) * 0.6, radius + 0.5, math.sin(angle) * 0.6))
					* CFrame.Angles(math.cos(angle) * 0.4, 0, math.sin(angle) * 0.4),
				accent
			)
			shard.Material = Enum.Material.Glass
			shard.Transparency = 0.2
		end
	end
	return body, center, radius
end

function SproutModel.Build(seedId: string, mutation: string?): Model
	local seed = SeedConfig.ById[seedId]
	assert(seed, `SproutModel: unknown seed {seedId}`)
	local rarity = RarityConfig[seed.Rarity]

	local model = Instance.new("Model")
	model.Name = seed.DisplayName

	local color = seed.Color
	local accent = seed.AccentColor
	if mutation == "Golden" then
		color = GOLD
		accent = GOLD:Lerp(Color3.new(1, 1, 1), 0.3)
	elseif mutation == "Starlit" then
		color = STARLIT
	elseif mutation == "Rainy" then
		color = color:Lerp(MutationConfig.Rainy.Color, 0.35)
	end

	local body, center, radius = buildBody(model, seed.Shape, color, accent)
	addEyes(model, center, radius)

	if mutation == "Golden" then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "Eye" and part.Name ~= "EyeShine" and part.Name ~= "Cheek" then
				part.Material = Enum.Material.Foil
				part.Reflectance = 0.15
			end
		end
	elseif mutation == "Frozen" then
		local shell = newPart(
			model,
			"IceShell",
			Enum.PartType.Ball,
			Vector3.one * radius * 2.3,
			CFrame.new(center),
			MutationConfig.Frozen.Color
		)
		shell.Material = Enum.Material.Ice
		shell.Transparency = 0.55
	elseif mutation == "Rainy" then
		for i = 0, 2 do
			local angle = i / 3 * math.pi * 2
			local drop = newPart(
				model,
				"Droplet",
				Enum.PartType.Ball,
				Vector3.one * 0.45,
				CFrame.new(
					center + Vector3.new(math.cos(angle) * radius * 0.8, radius * 1.15, math.sin(angle) * radius * 0.8)
				),
				MutationConfig.Rainy.Color
			)
			drop.Material = Enum.Material.Glass
			drop.Transparency = 0.3
		end
	elseif mutation == "Starlit" then
		body.Material = Enum.Material.Neon
		body.Transparency = 0.15
		local stars = Instance.new("Sparkles")
		stars.SparkleColor = MutationConfig.Starlit.Color
		stars.Parent = body
	end

	if rarity and rarity.Glow or mutation ~= nil then
		local light = Instance.new("PointLight")
		light.Color = if mutation then MutationConfig[mutation].Color else rarity.Color
		light.Range = 9
		light.Brightness = 1.2
		light.Parent = body
	end
	if rarity and rarity.Sparkles and mutation ~= "Starlit" then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = rarity.Color
		sparkles.Parent = body
	end

	-- Pivot at the bottom-centre (origin) so PivotTo/ScaleTo keep the Sprout standing on the ground.
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new())
	model.PrimaryPart = body
	return model
end

return table.freeze(SproutModel)
