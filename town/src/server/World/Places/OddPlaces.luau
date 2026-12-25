--!strict
-- Discoveries that stand, sing, ring or glow. Every builder gets a frame on the ground whose front (-Z) looks
-- towards the meadow. Parts that change with the night are handed to `lights`.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

-- What Discoveries.Animate looks after
export type Lights = {
	Fireflies: { BasePart }, -- seen at night only
	Swarm: { ParticleEmitter },
	Lamps: { BasePart }, -- the lighthouse; the lamp blinks
	Beacon: PointLight?,
}

local FUZZ: Kit.Props = { Material = Enum.Material.Grass }

local OddPlaces = {}

local MARKS = "WorldMarks"

-- A plant or rock of the shared set; `spare` stands in while the set does not have it yet
local function nature(
	folder: Instance,
	name: string,
	spare: string,
	frame: CFrame,
	scale: number,
	tint: Color3?
): BasePart
	local known = pcall(Models.Data, "WorldNature", name)
	return Models.Place(folder, "WorldNature", if known then name else spare, frame, scale, { Tint = tint })
end

-- A choir of standing stones around a small conductor.
function OddPlaces.SingingStones(folder: Instance, base: CFrame)
	Models.Place(folder, "WorldRest", "Soil", base, 0.6, { Name = "Stage", Tint = Color3.fromRGB(240, 214, 164) })
	local heights = { 9, 12, 15.5, 19, 16.5, 13, 10 }
	for index, height in heights do
		-- Half a ring, open towards the meadow, every singer looking at the conductor
		local angle = math.rad(-108 + (index - 1) * 36)
		local foot = base * CFrame.new(math.sin(angle) * 18, 0, math.cos(angle) * 18)
		local turn = CFrame.lookAt(foot.Position, base.Position) * CFrame.Angles(0, 0, math.sin(index * 2.3) * 0.09)
		local wide = (5 + height * 0.1) / 6
		local singer =
			Models.Place(folder, "WorldRest", "Singer", turn, Vector3.new(wide, height / 15, wide), { Shadow = true })
		-- The band of its note
		local band = singer:FindFirstChild("Glow")
		if band and band:IsA("BasePart") then
			band.Color = Palette.Crystals[index % 2 + 1]
		end
		Kit.Box(
			folder,
			turn * CFrame.new(0, height / 2 - 1, 0),
			Vector3.new(wide * 5.6, height + 2, 3.8),
			Palette.Ruin,
			{ Collide = true, Transparency = 1 }
		)
	end
	local stand = base * CFrame.new(0, 0.6, -2) * CFrame.Angles(0, math.pi, 0)
	Models.Place(folder, "WorldRest", "Conductor", stand, 1.1, { Shadow = true })
end

-- Lies on the bed of the lake. A buoy above it shows where to dive.
function OddPlaces.SunkenBell(folder: Instance, base: CFrame, waterLevel: number)
	Models.Place(folder, MARKS, "Bell", base, 1, { Shadow = true, Name = "Bell" })
	-- What a diver stands on: the body of the bell, which lies on its side
	local bell = base * CFrame.new(0, -1.2, 0) * CFrame.Angles(0.3, 0.5, 0.12)
	Kit.Disc(folder, bell, 7.6, 12, Palette.Bronze, { Collide = true, Transparency = 1 })
	-- Weeds and coral around it, shining a little so that the place can be seen from the shallows
	for index = 1, 9 do
		local angle = index * 0.72
		local foot = base * CFrame.new(math.cos(angle) * 14, 0, math.sin(angle) * 14) * CFrame.Angles(0, index * 1.9, 0)
		if index % 3 == 0 then
			nature(folder, "Coral", "Bush", foot, 1 + index % 2 * 0.3, Palette.Elders[index // 3])
		else
			nature(folder, "Seaweed", "Tuft", foot, 1 + index % 4 * 0.25, nil)
		end
	end
	-- A fish who has been waiting for somebody to ring
	Models.Place(folder, MARKS, "Fish", base * CFrame.new(-13, 13, -8) * CFrame.Angles(0, 0.6, 0), 1, { Name = "Fish" })

	local top = CFrame.new(base.Position.X, waterLevel, base.Position.Z)
	Models.Place(folder, MARKS, "Buoy", top * CFrame.Angles(0.06, 0, 0.08), 1, { Name = "Buoy" })
	Kit.Beam(folder, (top * CFrame.new(0, -1, 0)).Position, (base * CFrame.new(3, 15, 2)).Position, 0.3, Palette.Lace)
end

function OddPlaces.Lighthouse(folder: Instance, base: CFrame, lights: Lights)
	-- On a knoll of rock, so that a tower a giant could trip over can still be seen from the road
	Models.Place(folder, "WorldShallows", "Lighthouse", base, 1, { Shadow = true, Name = "Tower" })
	local solid: Kit.Props = { Transparency = 1, Collide = true }
	Kit.Disc(folder, base * CFrame.new(0, -1, 0), 10, 2, Palette.Rock, solid)
	Kit.Disc(folder, base * CFrame.new(0.5, 1, 0.3), 7.6, 1.2, Palette.Rock, solid)
	Kit.Disc(folder, base * CFrame.new(1.4, 2.2, 1), 2.4, 10.5, Palette.Rock, solid)
	-- The flame inside the lantern: it blinks
	local lamp = Kit.Ball(folder, (base * CFrame.new(1.9, 14.4, 1)).Position, 1.25, Palette.Glow, {
		Name = "Lamp",
		Material = Enum.Material.Neon,
	})
	table.insert(lights.Lamps, lamp)
	local light = Instance.new("PointLight")
	light.Color = Palette.Glow
	light.Range = 60
	light.Brightness = 2
	light.Parent = lamp
	lights.Beacon = light
end

-- He lies on his back where he fell, still looking at his feet, which stayed on the pedestal.
function OddPlaces.FallenGiant(folder: Instance, base: CFrame, dice: Kit.Dice)
	local function put(name: string, frame: CFrame, scale: number | Vector3, set: string?): BasePart
		return Models.Place(folder, set or "WorldRest", name, frame, scale, { Shadow = true })
	end
	local function solid(frame: CFrame, size: Vector3)
		Kit.Box(folder, frame, size, Palette.Marble, { Collide = true, Transparency = 1 })
	end
	-- Along +Z lies his head; the feet stand near the front
	local pedestal = base * CFrame.new(10, 0, -17) * CFrame.Angles(0, 0.25, 0)
	put("Slab", pedestal * CFrame.new(0, 1, 0), Vector3.new(1.9, 1.6, 1.5))
	put("Slab", pedestal * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, math.pi, 0), Vector3.new(1.6, 1.3, 1.25))
	solid(pedestal * CFrame.new(0, 2, 0), Vector3.new(16, 5, 12))
	for _, side in { -1, 1 } do
		put("Foot", pedestal * CFrame.new(side * 3.7, 7, 1) * CFrame.Angles(0, side * -0.1, 0), 0.36)
	end
	-- Chest and shoulders, sunk to the armpits
	local chest = base * CFrame.new(-3, 0, 7) * CFrame.Angles(0, -0.2, 0) * CFrame.Angles(-0.2, 0, 0.1)
	put("Chest", chest * CFrame.new(0, -4.4, 0), 0.44)
	solid(chest * CFrame.new(0, 1, -1), Vector3.new(28, 7, 14))
	-- Head, propped up on the ground behind him, so that the face can be seen from the front
	local head = base * CFrame.new(-5, 10, 18) * CFrame.Angles(0, -0.2, 0) * CFrame.Angles(0.24, 0, 0.12)
	put("Head", head, 0.62)
	solid(head, Vector3.new(16, 18, 14))
	-- What is left of the town on his chest
	for index, spot in { Vector2.new(-5, 0.6), Vector2.new(-1.4, -2.6), Vector2.new(4, -1) } do
		put(
			"Hut",
			chest * CFrame.new(spot.X, 3.9, spot.Y) * CFrame.Angles(0.2, index, -0.1),
			dice.Range(0.8, 1.1),
			MARKS
		)
	end
	-- One hand still reaches up out of the grass, as if he had a question
	local hand = base * CFrame.new(-18, 0, -5) * CFrame.Angles(0, -0.35, 0) * CFrame.Angles(0.08, 0, 0.14)
	put("Forearm", hand * CFrame.new(0, -4, 0), Vector3.new(0.38, 0.4, 0.38))
	put("Hand", CFrame.fromMatrix((hand * CFrame.new(0, 5.5, 0)).Position, -hand.RightVector, hand.LookVector), 0.38)
	solid(hand * CFrame.new(0, 6, 0), Vector3.new(7, 14, 4))
	-- Flowers at its wrist
	Models.Place(folder, "WorldNature", "Daisy", hand * CFrame.new(3.6, 0, -2.4), 1.3)
	Models.Place(folder, "WorldNature", "Poppy", hand * CFrame.new(-3.4, 0, -2.6), 1.1)
end

function OddPlaces.FireflyHollow(folder: Instance, base: CFrame, dice: Kit.Dice, lights: Lights)
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 25, 2, Kit.Shade(Palette.Litter, -0.3), {
		Material = Enum.Material.LeafyGrass,
	})
	Kit.Disc(folder, base * CFrame.new(0, -1.55, 0), 12, 2, Kit.Shade(Palette.Valley, -0.35), FUZZ)
	-- Old trees lean in from all sides, except from the meadow's
	local dusk = Color3.fromRGB(150, 176, 150)
	for tree = 1, 5 do
		local turn = base * CFrame.Angles(0, math.pi + (tree - 3) * 0.95, 0)
		local tall = 19 + (tree % 2) * 4
		local foot = turn * CFrame.new(0, -0.5, -22)
		-- The crown hangs over the hollow
		nature(
			folder,
			if tree % 2 == 0 then "Willow" else "Oak",
			"Oak",
			foot * CFrame.Angles(-0.2, tree * 1.3, 0),
			tall / 17,
			dusk
		).CastShadow =
			true
		Kit.Disc(folder, foot, 1.6, tall * 0.5, Palette.DeadWood, { Collide = true, Transparency = 1 })
		-- A glowing bud on a strand
		local strand = (turn * CFrame.new(-1, tall, -11.4)).Position
		local length = dice.Range(5, 8)
		Kit.Beam(folder, strand, strand - Vector3.new(0, length, 0), 0.3, Palette.Leaves[3])
		table.insert(
			lights.Fireflies,
			Kit.Ball(
				folder,
				strand - Vector3.new(0, length, 0),
				0.9,
				Palette.Firefly,
				{ Name = "Firefly", Material = Enum.Material.Neon }
			)
		)
	end
	-- The jar on a slice of trunk. A tiny ladder leans on it.
	local jar = base * CFrame.new(0, 0.4, 0)
	Models.Place(folder, MARKS, "JarStand", jar, 1, { Shadow = true, Name = "JarStand" })
	Models.Place(folder, MARKS, "JarGlass", jar, 1, { Name = "Jar", Transparency = 0.6 })
	Kit.Disc(folder, jar * CFrame.new(0, -0.6, 0), 4.6, 9, Palette.Trunk, { Collide = true, Transparency = 1 })
	local mayor = Kit.Ball(folder, (jar * CFrame.new(0.4, 4.6, 0)).Position, 1.2, Palette.Firefly, {
		Name = "Mayor",
		Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = Palette.Firefly
	light.Range = 34
	light.Brightness = 1.6
	light.Parent = mayor
	for index = 1, 7 do
		local angle = index * 0.9
		local foot = base
			* CFrame.new(math.cos(angle) * (13 + index % 3 * 2), 0.3, math.sin(angle) * (13 + index % 3 * 2))
		local height = dice.Range(2, 4.5)
		Models.Place(folder, MARKS, "GlowCap", foot * CFrame.Angles(0, index * 2.3, 0), height / 3.5, {
			Name = "GlowCap",
		})
	end
	for _ = 1, 12 do
		local angle, distance = dice.Range(0, math.pi * 2), dice.Range(7, 20)
		table.insert(
			lights.Fireflies,
			Kit.Ball(
				folder,
				(base * CFrame.new(math.cos(angle) * distance, dice.Range(3, 13), math.sin(angle) * distance)).Position,
				dice.Range(0.35, 0.6),
				Palette.Firefly,
				{ Name = "Firefly", Material = Enum.Material.Neon }
			)
		)
	end
	local source =
		Kit.Box(folder, base * CFrame.new(0, 7, 0), Vector3.new(40, 10, 40), Palette.Firefly, { Transparency = 1 })
	local swarm = Instance.new("ParticleEmitter")
	swarm.Name = "Swarm"
	swarm.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
	swarm.Rate = 14
	swarm.Lifetime = NumberRange.new(3, 6)
	swarm.Speed = NumberRange.new(1, 3)
	swarm.SpreadAngle = Vector2.new(180, 180)
	swarm.Size = NumberSequence.new(0.8)
	swarm.LightEmission = 1
	swarm.LightInfluence = 0
	swarm.Color = ColorSequence.new(Palette.Firefly, Palette.Firefly)
	swarm.Enabled = false
	swarm.Parent = source
	table.insert(lights.Swarm, swarm)
end

return table.freeze(OddPlaces)
