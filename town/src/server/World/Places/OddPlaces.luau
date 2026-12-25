--!strict
-- Discoveries that stand, sing, ring or glow. Every builder gets a frame on the ground whose front (-Z) looks
-- towards the meadow. Parts that change with the night are handed to `lights`.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Shared = game:GetService("ReplicatedStorage").Shared
local Land = require(Shared.World.Land)
local Models = require(Shared.Models)

-- What Discoveries.Animate looks after
export type Lights = {
	Fireflies: { BasePart }, -- seen at night only
	Swarm: { ParticleEmitter },
	Lamps: { BasePart }, -- the lighthouse; the lamp blinks
	Beacon: PointLight?,
}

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

-- The Face in the Lake: it sleeps on the bed, looking up, brow and nose nearly at the surface. Light shows under its lids.
-- Regions/Home makes it half as big again.
function OddPlaces.SunkenBell(folder: Instance, base: CFrame, _waterLevel: number)
	Models.Place(folder, MARKS, "LakeFace", base, 1, { Shadow = true, Name = "LakeFace" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Ball(folder, (base * CFrame.new(0, 2.6, 0)).Position, 14.6, Palette.Rock, solid)
	Kit.Box(folder, base * CFrame.new(0, 17, 0.6), Vector3.new(7, 7, 14), Palette.Rock, solid)
	local light = Instance.new("PointLight")
	light.Color = Palette.Crystals[1]
	light.Range = 26
	light.Brightness = 1.2
	light.Parent = Kit.Box(folder, base * CFrame.new(0, 21, -5), Vector3.one, Palette.Crystals[1], {
		Name = "EyeLight",
		Transparency = 1,
	})
	-- Weeds have grown up round it, more at the back
	for index = 1, 11 do
		local angle = index * 0.571
		local far = 20 + index % 3 * 2.2
		local foot = base
			* CFrame.new(math.cos(angle) * far, 0, math.sin(angle) * far)
			* CFrame.Angles(0, index * 1.9, 0)
		nature(folder, "Seaweed", "Tuft", foot, (if math.sin(angle) > 0 then 1.5 else 1) + index % 4 * 0.2, nil)
	end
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

-- A ring of old trees round mossy stones and ferns. By day it is only quiet; at night the fireflies come. The road north goes
-- through it: nothing stands on that. Regions/Home makes it half as big again.
function OddPlaces.FireflyHollow(folder: Instance, base: CFrame, dice: Kit.Dice, lights: Lights)
	local function onRoad(frame: CFrame, room: number): boolean
		local at = base.Position + (frame.Position - base.Position) * 1.5
		local road = Land.RoadAt(at.X, at.Z)
		return road ~= nil and road < room
	end
	-- The trees lean in from all sides, except from the meadow's
	local dusk = Color3.fromRGB(176, 200, 164)
	for tree = 1, 5 do
		local turn = base * CFrame.Angles(0, math.pi + (tree - 3) * 0.95, 0)
		local tall = 19 + (tree % 2) * 4
		local foot = turn * CFrame.new(0, -0.5, -23)
		if onRoad(foot, 9) then
			continue
		end
		local lean = foot * CFrame.Angles(-0.16, tree * 1.3, 0)
		nature(folder, if tree % 2 == 0 then "Oak2" else "Oak", "Oak", lean, tall / 22, dusk).CastShadow = true
		Kit.Disc(folder, foot, 1.6, tall * 0.5, Palette.DeadWood, { Collide = true, Transparency = 1 })
	end
	-- One great stone beside the road and some that sank in round it
	local middle = base * CFrame.new(11, -0.6, 3)
	nature(folder, "BigRock", "Rock", middle, 0.85).CastShadow = true
	Kit.Box(folder, middle * CFrame.new(0, 2, 0), Vector3.new(7, 5, 5.6), Palette.Rock, {
		Collide = true,
		Transparency = 1,
	})
	for index = 1, 7 do
		local angle = index * 0.86 + 0.5
		local far = 10 + index % 3 * 2.6
		local foot = base * CFrame.new(math.cos(angle) * far, -0.4, math.sin(angle) * far)
		local size = dice.Range(0.7, 1.3)
		if not onRoad(foot, 7) then
			nature(folder, "Rock", "Rock", foot * CFrame.Angles(0, index * 1.7, 0), size)
		end
	end
	for index = 1, 16 do
		local angle = index * 2.39996
		local far = 5.5 + 15 * math.sqrt(index / 16)
		local foot = base * CFrame.new(math.cos(angle) * far, 0, math.sin(angle) * far)
		local size = dice.Range(0.9, 1.7)
		if not onRoad(foot, 7) then
			nature(folder, "Fern", "Tuft", foot * CFrame.Angles(0, index * 1.1, 0), size)
		end
	end
	for _ = 1, 16 do
		local angle, distance = dice.Range(0, math.pi * 2), dice.Range(4, 19)
		local at = base * CFrame.new(math.cos(angle) * distance, dice.Range(2.5, 13), math.sin(angle) * distance)
		local firefly = Kit.Ball(folder, at.Position, dice.Range(0.28, 0.5), Palette.Firefly, {
			Name = "Firefly",
			Material = Enum.Material.Neon,
		})
		table.insert(lights.Fireflies, firefly)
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
