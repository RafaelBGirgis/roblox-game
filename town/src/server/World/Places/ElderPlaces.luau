--!strict
-- Places in Elderwood: a library in a hollow tree, mushrooms that wake at night, tree houses with rope bridges.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local OddPlaces = require(World.Places.OddPlaces)

local rgb = Color3.fromRGB
local SET, NATURE = "WorldElderwood", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local MOONLIGHT = rgb(150, 224, 255)
local MOON = { WHITE, rgb(236, 240, 255), rgb(255, 244, 255) }
local HOUSES = { WHITE, rgb(255, 248, 214), rgb(255, 232, 240), rgb(236, 250, 255) }

local solid, lightIn = ElderTrees.Solid, ElderTrees.Light

local ElderPlaces = {}

function ElderPlaces.Lantern(parent: Instance, at: Vector3, way: Vector3, height: number)
	Models.Place(parent, SET, "Lantern", CFrame.lookAt(at, at + way), height / 14, { Name = "Lantern" })
end

-- A house on a deck around a trunk. `door` is the side it looks to.
function ElderPlaces.TreeHouse(parent: Instance, trunk: Vector3, radius: number, door: Vector3, pick: number)
	local house = Models.Place(
		parent,
		SET,
		"TreeHouse",
		CFrame.lookAt(trunk, trunk + door),
		radius / 14,
		{ Name = "TreeHouse", Shadow = true, Tint = HOUSES[pick % #HOUSES + 1] }
	)
	lightIn(house, 40, 1)
end

-- Hangs a little lower in the middle. `from` and `to` are on the decks.
function ElderPlaces.RopeBridge(parent: Instance, from: Vector3, to: Vector3)
	Models.Place(
		parent,
		SET,
		"RopeBridge",
		CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude / 100, 1, 1.15),
		{ Name = "RopeBridge" }
	)
end

-- Where the sun found a gap between the crowns: flowers, and a warm light on them.
function ElderPlaces.LightSpot(parent: Instance, ground: CFrame, radius: number)
	local flowers = Models.Place(parent, NATURE, "Carpet", ground, radius / 5, { Tint = rgb(255, 232, 130) })
	lightIn(flowers, 40, 1, rgb(255, 236, 170))
end

-- The Hollow Tree: about 100 studs up to its broken rim, a front door, and a library behind the big window.
function ElderPlaces.HollowTree(folder: Instance, ground: CFrame, _dice: Kit.Dice)
	local base = ground * CFrame.Angles(0, 0.75, 0) -- looks down to the waystone
	local tree = Models.Place(folder, SET, "HollowTree", base, 1, { Shadow = true })
	lightIn(tree, 60, 2)
	solid(folder, base * Vector3.new(0, -4, 0), base * Vector3.new(0, 82, 0), 24.5)
	for index = 0, 6 do
		local angle = index * math.pi * 2 / 7 + 0.45
		local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		solid(folder, base * (out * 23 + Vector3.new(0, 15, 0)), base * (out * 41 - Vector3.new(0, 3, 0)), 4)
	end
	-- Its garden: ferns, a bed of moss and flowers by the door
	for index, plant in { "FernBed", "MossMound", "FernBed", "BrookLeaves" } do
		local angle = 1.1 + index * 1.05
		local foot = base * CFrame.new(math.sin(angle) * 44, 0, -math.cos(angle) * 44)
		Models.Place(folder, SET, plant, foot * CFrame.Angles(0, index, 0), 0.8)
	end
	for _, side in { -1, 1 } do
		Models.Place(
			folder,
			NATURE,
			"Flowers",
			base * CFrame.new(side * 13, 0, -33),
			2.6,
			{ Tint = rgb(255, 214, 110) }
		)
	end
end

-- A ring of huge pale mushrooms. What glows is in `lights.Fireflies`, so it is seen at night only.
function ElderPlaces.MoonMushrooms(folder: Instance, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
	local function glow(part: BasePart)
		part.Name = "Moonlight"
		part.Material = Enum.Material.Neon
		table.insert(lights.Fireflies, part)
	end
	local function moonCap(foot: CFrame, height: number, tint: Color3)
		local scale = height / 40
		Models.Place(folder, SET, "MoonCap", foot, scale, { Shadow = height > 20, Tint = tint })
		-- What shines under its cap, all but hidden by it
		local under = foot * CFrame.new(0, 28.9 * scale, -2 * scale) * CFrame.Angles(-0.14, 0, 0)
		glow(Kit.Disc(folder, under, 13.6 * scale, 1.2 * scale, MOONLIGHT))
	end
	for index, height in { 27, 41, 31, 48, 36, 44, 24 } do
		-- Open towards the front
		local angle = math.rad(-138 + (index - 1) * 46)
		local out = 29 + (index % 2) * 3
		local foot = base * CFrame.new(math.sin(angle) * out, 0, math.cos(angle) * out)
		local inward = CFrame.lookAt(foot.Position, base.Position)
		moonCap(inward, height, MOON[index % #MOON + 1])
		solid(folder, inward * Vector3.new(0, -1, 0), inward * Vector3.new(0, height * 0.75, 0), height * 0.09, "Stem")
	end
	for index = 1, 5 do
		local angle, out = index * 2.4, dice.Range(14, 24)
		moonCap(
			base * CFrame.new(math.cos(angle) * out, 0, math.sin(angle) * out) * CFrame.Angles(0, index, 0),
			dice.Range(5, 10),
			MOON[index % #MOON + 1]
		)
	end
	for index = 1, 6 do
		local angle = index * 1.05 + 0.3
		local foot = base * CFrame.new(math.cos(angle) * 40, 0, math.sin(angle) * 40) * CFrame.Angles(0, index, 0)
		local name = if index % 2 == 0 then "FernBed" else "MossMound"
		Models.Place(folder, SET, name, foot, 0.75, { Tint = rgb(206, 250, 236) })
	end
	-- A stone in the middle. It is polite to sit down here.
	Models.Place(folder, "WorldMarks", "MossSeat", base * CFrame.new(0, 0.6, 0), Vector3.new(3.6, 3, 4.6))
	Kit.Disc(folder, base * CFrame.new(0, -0.6, 0), 6.5, 3, WHITE, { Name = "Seat", Collide = true, Transparency = 1 })
	for _ = 1, 7 do
		local angle, out = dice.Range(0, 7), dice.Range(5, 30)
		local at = base * CFrame.new(math.cos(angle) * out, dice.Range(6, 40), math.sin(angle) * out)
		glow(Kit.Ball(folder, at.Position, dice.Range(0.5, 1), MOONLIGHT))
	end
	local source =
		Kit.Box(folder, base * CFrame.new(0, 16, 0), Vector3.new(60, 26, 60), MOONLIGHT, { Transparency = 1 })
	local spores = Instance.new("ParticleEmitter")
	spores.Name = "Swarm"
	spores.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
	spores.Rate = 16
	spores.Lifetime = NumberRange.new(4, 7)
	spores.Speed = NumberRange.new(1, 3)
	spores.SpreadAngle = Vector2.new(180, 180)
	spores.Size = NumberSequence.new(1.2)
	spores.LightEmission = 1
	spores.LightInfluence = 0
	spores.Color = ColorSequence.new(MOONLIGHT, MOONLIGHT)
	spores.Enabled = false
	spores.Parent = source
	table.insert(lights.Swarm, spores)
end

return table.freeze(ElderPlaces)
