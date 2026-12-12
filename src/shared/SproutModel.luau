--!strict
-- Builds a Sprout (living creature-fruit) out of primitive Parts.
-- SproutModel.Build(seedId, mutation?) returns an anchored, non-colliding Model whose pivot is the
-- bottom-centre of the Sprout, facing -Z (its face looks along the pivot's LookVector).
-- Scale it with Model:ScaleTo(); it grows from the pivot so it stays on the ground.
--
-- Every Sprout = a shaped body + a shared face (eyes with pupils and shine, smile, blush, belly patch,
-- feet) + shape-specific details. Rarity adds glow / sparkles / a halo; mutations restyle the whole thing.
local Config = script.Parent.Config
local SeedConfig = require(Config.SeedConfig)
local RarityConfig = require(Config.RarityConfig)
local MutationConfig = require(Config.MutationConfig)

local SproutModel = {}

local GOLD = Color3.fromRGB(255, 200, 60)
local STARLIT = Color3.fromRGB(70, 50, 150)
local INK = Color3.fromRGB(35, 28, 40)
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local BLUSH = Color3.fromRGB(255, 125, 155)
local STEM = Color3.fromRGB(95, 150, 70)

-- Face/feature part names that mutations must not recolour.
local FACE_PARTS = { Sclera = true, Pupil = true, Shine = true, Mouth = true, Cheek = true }

local function newPart(
	model: Model,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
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

local function ball(
	model: Model,
	name: string,
	diameter: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return newPart(model, name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(position), color, material)
end

-- Flat round disc whose face points along `normal`.
local function disc(
	model: Model,
	name: string,
	diameter: number,
	thickness: number,
	position: Vector3,
	normal: Vector3,
	color: Color3
): Part
	-- Cylinders run along their X axis; aim X along the normal.
	local cf = CFrame.lookAt(position, position + normal) * CFrame.Angles(0, math.rad(90), 0)
	return newPart(model, name, Enum.PartType.Cylinder, Vector3.new(thickness, diameter, diameter), cf, color)
end

-- A point on the body's surface in the front hemisphere (x, y as fractions of the radius).
local function surface(center: Vector3, radius: number, x: number, y: number, push: number?): Vector3
	local z = math.sqrt(math.max(0, 1 - x * x - y * y))
	return center + Vector3.new(x, y, -z) * radius * (push or 1)
end

local function addFace(model: Model, center: Vector3, radius: number, bodyColor: Color3)
	-- Belly patch: a lighter ball sunk into the lower front so only a soft oval shows.
	ball(
		model,
		"Belly",
		radius * 1.45,
		center + Vector3.new(0, -radius * 0.22, -radius * 0.34),
		bodyColor:Lerp(WHITE, 0.38)
	)

	for _, side in { -1, 1 } do
		local eyeCenter = surface(center, radius, side * 0.34, 0.16, 0.93)
		ball(model, "Sclera", radius * 0.42, eyeCenter, WHITE)
		local pupil = eyeCenter + Vector3.new(side * -radius * 0.02, -radius * 0.02, -radius * 0.13)
		ball(model, "Pupil", radius * 0.25, pupil, INK)
		ball(model, "Shine", radius * 0.09, pupil + Vector3.new(-radius * 0.05, radius * 0.06, -radius * 0.08), WHITE)

		local cheek = ball(model, "Cheek", radius * 0.24, surface(center, radius, side * 0.6, -0.1, 0.97), BLUSH)
		cheek.Transparency = 0.3
	end

	-- Smile: small dark beads along a curve.
	for i = -2, 2 do
		local x = i * 0.075
		local y = -0.2 - (1 - (i / 2) ^ 2) * 0.07
		ball(model, "Mouth", radius * 0.075, surface(center, radius, x, y, 1.0), INK)
	end
end

local function addFeet(model: Model, center: Vector3, radius: number, bodyColor: Color3)
	for _, side in { -1, 1 } do
		ball(
			model,
			"Foot",
			radius * 0.42,
			Vector3.new(side * radius * 0.42, radius * 0.17, center.Z - radius * 0.32),
			bodyColor:Lerp(INK, 0.2)
		)
	end
end

local function addLeaves(model: Model, top: Vector3, color: Color3, size: number, count: number?)
	newPart(
		model,
		"Stem",
		Enum.PartType.Cylinder,
		Vector3.new(size * 0.45, size * 0.13, size * 0.13),
		CFrame.new(top + Vector3.new(0, size * 0.18, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		STEM
	)
	local n = count or 2
	for i = 1, n do
		local yaw = (i - 1) / n * math.pi * 2 + math.rad(30)
		local base = CFrame.new(top + Vector3.new(0, size * 0.38, 0)) * CFrame.Angles(0, yaw, 0)
		-- A leaf = a tilted slab with a rounded tip.
		local leafCf = base * CFrame.new(size * 0.38, 0.06 * size, 0) * CFrame.Angles(0, 0, math.rad(28))
		newPart(model, "Leaf", Enum.PartType.Block, Vector3.new(size * 0.62, size * 0.07, size * 0.34), leafCf, color)
		ball(model, "LeafTip", size * 0.34, (leafCf * CFrame.new(size * 0.3, 0, 0)).Position, color)
	end
end

-- Cone made of shrinking beads from `from` along `dir`.
local function addSpike(
	model: Model,
	from: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	color: Color3,
	material: Enum.Material?
)
	for i = 0, 2 do
		local t = i / 3
		ball(model, "Spike", width * (1 - t * 0.7), from + dir * length * t, color, material)
	end
end

-- Returns body part, face centre, face radius.
local function buildBody(
	model: Model,
	shape: string,
	color: Color3,
	accent: Color3,
	fancy: boolean
): (Part, Vector3, number)
	if shape == "Tall" then
		-- Capsule with a mossy tuft on top.
		local radius = 1.15
		local center = Vector3.new(0, 2.0, 0)
		local body = newPart(
			model,
			"Body",
			Enum.PartType.Cylinder,
			Vector3.new(2.4, radius * 2, radius * 2),
			CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
			color
		)
		ball(model, "Cap", radius * 2, center + Vector3.new(0, 1.2, 0), color)
		ball(model, "Base", radius * 2, center - Vector3.new(0, 0.85, 0), color)
		for i = 0, 5 do
			local angle = i / 6 * math.pi * 2
			local offset = if i == 0 then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.55
			ball(
				model,
				"Moss",
				if i == 0 then 0.95 else 0.7,
				center + Vector3.new(0, 2.25, 0) + offset,
				accent,
				Enum.Material.Grass
			)
		end
		return body, center + Vector3.new(0, 0.55, 0), radius
	end

	local radius = if shape == "Crystal" then 1.35 elseif shape == "Melon" then 1.75 else 1.5
	local center = Vector3.new(0, radius + 0.15, 0)
	local body = ball(model, "Body", radius * 2, center, color)

	if shape == "Round" then
		addLeaves(model, center + Vector3.new(0, radius * 0.88, 0), accent, 1.4, 2)
	elseif shape == "Spiky" then
		local material = if fancy then Enum.Material.Neon else Enum.Material.SmoothPlastic
		for i = 0, 7 do
			local angle = i / 8 * math.pi * 2
			local dir = Vector3.new(math.cos(angle), 0.45 + (i % 2) * 0.35, math.sin(angle)).Unit
			addSpike(model, center + dir * radius * 0.82, dir, 1.0, 0.5, accent, material)
		end
		addSpike(model, center + Vector3.new(0, radius * 0.85, 0), Vector3.yAxis, 1.1, 0.55, accent, material)
	elseif shape == "Star" then
		-- Sunflower: a ring of petals framing the face.
		for i = 0, 9 do
			local angle = i / 10 * math.pi * 2
			local position = center
				+ Vector3.new(math.cos(angle), math.sin(angle), 0) * radius * 1.05
				+ Vector3.new(0, 0, radius * 0.25)
			local petal = disc(model, "Petal", radius * 0.85, 0.22, position, Vector3.new(0, 0, -1), accent)
			if fancy then
				petal.Material = Enum.Material.Neon
				petal.Transparency = 0.15
			end
		end
		ball(model, "Bud", 0.6, center + Vector3.new(0, radius + 0.85, radius * 0.25), accent)
	elseif shape == "Melon" then
		for i = 0, 3 do
			local stripe = newPart(
				model,
				"Stripe",
				Enum.PartType.Cylinder,
				Vector3.new(0.22, radius * 2.03, radius * 2.03),
				CFrame.new(center) * CFrame.Angles(0, math.rad(i * 45), 0),
				accent
			)
			stripe.Transparency = 0.05
		end
		-- Curly vine stem
		local top = center + Vector3.new(0, radius * 0.92, 0)
		ball(model, "Vine", 0.35, top + Vector3.new(0, 0.2, 0), STEM)
		ball(model, "Vine", 0.3, top + Vector3.new(0.25, 0.45, 0), STEM)
		ball(model, "Vine", 0.25, top + Vector3.new(0.45, 0.6, -0.1), STEM)
		addLeaves(model, top + Vector3.new(-0.1, -0.1, 0), Color3.fromRGB(105, 175, 85), 1.2, 1)
	elseif shape == "Crystal" then
		-- A gem cluster growing out of the back of the head: one tall centre shard, smaller ones around it.
		-- Tinted glass reads as crystal; flat Neon/near-white blocks read as paper, so glow only the core.
		local shardColor = color:Lerp(accent, 0.2):Lerp(Color3.fromRGB(80, 160, 255), 0.15)
		local clusterBase = center + Vector3.new(0, radius * 0.6, radius * 0.45)
		for i = 0, 5 do
			local isCentre = i == 0
			local angle = (i - 1) / 5 * math.pi * 2
			local spread = if isCentre then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle))
			local lean = (Vector3.yAxis + spread * 0.55).Unit
			local height = if isCentre then 2.3 else 1.1 + (i % 2) * 0.4
			local width = if isCentre then 0.75 else 0.5
			local base = clusterBase + spread * 0.45
			local tilt = if isCentre
				then CFrame.identity
				else CFrame.fromAxisAngle(UP:Cross(lean).Unit, math.acos(UP:Dot(lean)))
			local shard = newPart(
				model,
				"Shard",
				Enum.PartType.Block,
				Vector3.new(width, height, width),
				CFrame.new(base) * tilt * CFrame.Angles(0, math.rad(45), 0) * CFrame.new(0, height / 2, 0),
				shardColor,
				Enum.Material.Glass
			)
			shard.Transparency = 0.2
			shard.Reflectance = 0.15
			if fancy and isCentre then
				newPart(
					model,
					"ShardCore",
					Enum.PartType.Block,
					Vector3.new(width * 0.35, height * 0.8, width * 0.35),
					shard.CFrame,
					accent,
					Enum.Material.Neon
				)
			end
		end
	end
	return body, center, radius
end

function SproutModel.Build(seedId: string, mutation: string?): Model
	local seed = SeedConfig.ById[seedId]
	assert(seed, `SproutModel: unknown seed {seedId}`)
	local rarity = RarityConfig[seed.Rarity]
	local fancy = rarity ~= nil and rarity.Order >= RarityConfig.Epic.Order

	local model = Instance.new("Model")
	model.Name = seed.DisplayName

	local color = seed.Color
	local accent = seed.AccentColor
	if mutation == "Gilded" then
		color = GOLD
		accent = GOLD:Lerp(WHITE, 0.3)
	elseif mutation == "Starlit" then
		color = STARLIT
	elseif mutation == "Rainy" then
		color = color:Lerp(MutationConfig.Rainy.Color, 0.35)
	end

	local body, center, radius = buildBody(model, seed.Shape, color, accent, fancy)
	addFace(model, center, radius, color)
	addFeet(model, center, radius, color)

	if mutation == "Gilded" then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and not FACE_PARTS[part.Name] then
				part.Material = Enum.Material.Foil
				part.Reflectance = 0.2
			end
		end
	elseif mutation == "Frostbitten" then
		local shell =
			ball(model, "IceShell", radius * 2.35, center, MutationConfig.Frostbitten.Color, Enum.Material.Ice)
		shell.Transparency = 0.6
		for i = 0, 3 do
			local angle = i / 4 * math.pi * 2
			local icicle = center
				+ Vector3.new(math.cos(angle) * radius * 0.9, -radius * 0.2, math.sin(angle) * radius * 0.9)
			addSpike(model, icicle, -Vector3.yAxis, 0.6, 0.3, MutationConfig.Frostbitten.Color, Enum.Material.Ice)
		end
	elseif mutation == "Rainy" then
		-- A little rain cloud overhead.
		local cloudY = center.Y + radius + 1.6
		for i = -1, 1 do
			ball(
				model,
				"Cloud",
				if i == 0 then 1.1 else 0.85,
				Vector3.new(i * 0.55, cloudY, 0),
				Color3.fromRGB(220, 230, 245)
			)
		end
		for i = -1, 1 do
			local drop = ball(
				model,
				"Droplet",
				0.28,
				Vector3.new(i * 0.5, cloudY - 0.9 - math.abs(i) * 0.25, 0),
				MutationConfig.Rainy.Color,
				Enum.Material.Glass
			)
			drop.Transparency = 0.2
		end
	elseif mutation == "Starlit" then
		body.Material = Enum.Material.Neon
		body.Transparency = 0.1
		local stars = Instance.new("Sparkles")
		stars.SparkleColor = MutationConfig.Starlit.Color
		stars.Parent = body
	end

	-- Mythic halo
	if rarity and rarity.Order >= RarityConfig.Mythic.Order then
		local haloY = center.Y + radius + (if seed.Shape == "Crystal" then 2.6 else 1.5)
		newPart(
			model,
			"Halo",
			Enum.PartType.Cylinder,
			Vector3.new(0.18, 1.9, 1.9),
			CFrame.new(0, haloY, 0) * CFrame.Angles(0, 0, math.rad(90)),
			rarity.Color,
			Enum.Material.Neon
		).Transparency =
			0.25
	end

	if rarity and rarity.Glow or mutation ~= nil then
		local light = Instance.new("PointLight")
		light.Color = if mutation then MutationConfig[mutation].Color else rarity.Color
		light.Range = 10
		light.Brightness = 1.4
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
