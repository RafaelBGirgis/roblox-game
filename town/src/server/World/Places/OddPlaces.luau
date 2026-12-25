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

-- The Giants' Table: a slab on two boulders, four worn seats, and what the village brings. Regions/Home makes it half as big again.
function OddPlaces.GiantsTable(folder: Instance, base: CFrame)
	Models.Place(folder, MARKS, "GiantsTable", base, 1, { Shadow = true, Name = "GiantsTable" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Box(folder, base * CFrame.new(0, 7.3, 0), Vector3.new(25, 3.4, 15.4), Palette.Rock, solid)
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(side * 7.6, 2.6, -side * 0.4), Vector3.new(7.6, 7, 11), Palette.Rock, solid)
	end
	for _, at in { Vector2.new(-7.4, -14.6), Vector2.new(7.2, -15.2), Vector2.new(7.8, 14.8), Vector2.new(-7, 15.4) } do
		Kit.Disc(folder, base * CFrame.new(at.X, -0.8, at.Y), 3.9, 3.7, Palette.Rock, solid)
	end
end

-- The Stone Hand: it reaches out of the hill, palm to the front, with a nest on it. Regions/Home makes it half as big again.
function OddPlaces.StoneHand(folder: Instance, base: CFrame)
	Models.Place(folder, MARKS, "StoneHand", base, 1, { Shadow = true, Name = "StoneHand" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Disc(folder, base * CFrame.new(0, -1, 0.8), 5.6, 9, Palette.Rock, solid)
	-- Palm and fingers lean back
	local palm = base * CFrame.new(0, 14, 7) * CFrame.Angles(math.rad(34), 0, 0)
	Kit.Box(folder, palm, Vector3.new(14, 22, 5), Palette.Rock, solid)
	-- Ferns and white flowers at its wrist
	for index, at in { Vector2.new(-7, -4), Vector2.new(6.5, -5), Vector2.new(9, 3) } do
		local frame = base * CFrame.new(at.X, 0, at.Y) * CFrame.Angles(0, index * 2, 0)
		Models.Place(folder, "WorldNature", if index == 2 then "Flowers" else "Fern", frame, 1.2)
	end
end

-- The Face in the Lake: it sleeps on the bed, looking up, brow and nose nearly at the surface. Light shows under its lids.
-- Regions/Home makes it half as big again.
function OddPlaces.LakeFace(folder: Instance, base: CFrame)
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
