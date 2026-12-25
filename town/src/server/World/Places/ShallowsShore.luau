--!strict
-- What fills the water and the islands of the Coral Shallows between its big things: coral families of one colour,
-- seagrass beds, sandbars with driftwood, undergrowth for the palms, sea lilies that glow, buoys with tiny boats.
-- Nothing here collides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local ShallowsReef = require(World.Places.ShallowsReef)
local rgb = Color3.fromRGB

local SET, NATURE = "WorldShallows", "WorldNature"
-- Heart, light, deep, and one guest of another colour
local FAMILIES = {
	{ rgb(255, 122, 170), rgb(255, 182, 210), rgb(240, 92, 150), rgb(84, 220, 210) },
	{ rgb(255, 160, 80), rgb(255, 214, 110), rgb(255, 122, 96), rgb(182, 138, 250) },
	{ rgb(174, 128, 246), rgb(214, 180, 255), rgb(136, 118, 236), rgb(255, 156, 186) },
	{ rgb(70, 214, 204), rgb(150, 240, 226), rgb(64, 180, 226), rgb(255, 164, 84) },
	{ rgb(255, 112, 116), rgb(255, 172, 156), rgb(236, 84, 116), rgb(255, 220, 104) },
}
local BLOOM = { rgb(255, 122, 140), rgb(255, 216, 96), rgb(255, 166, 216) }
local PETAL = { rgb(255, 255, 255), rgb(255, 226, 240), rgb(236, 226, 255) }
local HEART = rgb(255, 240, 150)
local BOAT = { rgb(255, 255, 255), rgb(255, 220, 206), rgb(214, 238, 255) }

local ShallowsShore = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

local function turned(at: Vector3, dice: Kit.Dice): CFrame
	return CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
end

-- A coral garden of one colour, 40 studs across: a great dome, a table coral that stands out of the water, pipes and
-- antlers around them, and a guest of another colour. 5 models.
function ShallowsShore.CoralFamily(parent: Instance, foot: Vector3, surface: number, family: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "CoralFamily")
	local colors = FAMILIES[(family - 1) % #FAMILIES + 1]
	local turn = dice.Range(0, math.pi * 2)
	local function grow(shape: string, angle: number, out: number, above: number, wide: number, color: Color3)
		local at = foot + around(angle, out, 0)
		at = Field.At(at.X, at.Z) - Vector3.yAxis * 0.5
		ShallowsReef.Reaching(folder, shape, at, surface, above, wide, dice.Range(0, 6), color)
	end
	grow("CoralDome", 0, 0, dice.Range(4, 7), dice.Range(1.7, 2.1), colors[1])
	grow("CoralTable", turn, 19, dice.Range(5, 9), dice.Range(1.7, 2.2), colors[2])
	grow("CoralAntler", turn + 1.9, 16, dice.Range(9, 14), dice.Range(1.6, 2.1), colors[3])
	grow("CoralPipes", turn + 3.4, 15, dice.Range(6, 11), dice.Range(1.5, 1.9), colors[4])
	grow("CoralDome", turn + 4.6, 17, dice.Range(1, 3), dice.Range(0.9, 1.2), colors[2])
end

-- Blades that sway up to the surface. 4 models.
function ShallowsShore.SeagrassBed(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "SeagrassBed")
	local turn, wide = dice.Range(0, math.pi * 2), dice.Range(8, 11)
	for index = 1, 4 do
		local out = if index == 1 then 0 else wide
		local at = Field.At(foot.X + math.cos(turn + index * 2.1) * out, foot.Z + math.sin(turn + index * 2.1) * out)
		ShallowsReef.SeaGrass(folder, at, math.clamp(surface - at.Y + dice.Range(1, 5), 8, 20), dice)
	end
end

-- Sand the tide heaped up, just out of the water, and what the sea left on it. 4 models.
function ShallowsShore.Sandbar(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Sandbar")
	local bar = turned(Vector3.new(foot.X, surface + 0.8, foot.Z), dice)
	Models.Place(folder, SET, "Sandbar", bar, dice.Range(0.85, 1.05))
	Models.Place(
		folder,
		SET,
		"Driftwood",
		bar * CFrame.new(1, 0.2, -2) * CFrame.Angles(0, dice.Range(-0.6, 0.6), 0),
		dice.Range(0.9, 1.15),
		{ Shadow = true }
	)
	Models.Place(folder, NATURE, "Tuft", bar * CFrame.new(11, 0.2, 3), 1.9, { Name = "Leaves" })
	ShallowsReef.Shell(folder, bar * CFrame.new(-10, 0.3, 4) * CFrame.Angles(0, dice.Range(-1, 1), 0), 5, dice)
end

-- What grows under the palms: round bushes, a fern and flowers. 4 models.
function ShallowsShore.Undergrowth(parent: Instance, foot: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Undergrowth")
	local turn = dice.Range(0, math.pi * 2)
	local function plant(name: string, angle: number, out: number, scale: number, tint: Color3?)
		local at = Field.At(foot.X + math.cos(angle) * out, foot.Z + math.sin(angle) * out)
		Models.Place(folder, NATURE, name, turned(at, dice), scale, { Name = "Leaves", Tint = tint, Shadow = out == 0 })
	end
	plant("Bush", 0, 0, dice.Range(2.3, 2.9))
	plant("Bush", turn + 2.3, dice.Range(9, 12), dice.Range(1.4, 1.9))
	plant("Fern", turn + 0.9, 11, dice.Range(1.9, 2.4))
	plant("Flowers", turn + 4, dice.Range(8, 10), dice.Range(2, 2.6), dice.Pick(BLOOM))
end

-- Flowers of the sea: round leaves that lie on the water and pale blooms whose hearts glow at night. 3 models.
function ShallowsShore.Lilies(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "SeaLilies")
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 3 do
		local out = if index == 1 then 0 else dice.Range(8.5, 10.5)
		local at = Vector3.new(foot.X, surface + 0.05 * index, foot.Z) + around(turn + index * 2.6, out, 0)
		local scale = if index == 1 then dice.Range(1.15, 1.4) else dice.Range(0.7, 0.95)
		local lily = Models.Place(folder, SET, "SeaLily", turned(at, dice), scale, { Tint = PETAL[index] })
		if index == 1 then
			local light = Instance.new("PointLight")
			light.Color = HEART
			light.Range = 18
			light.Brightness = 0.7
			light.Parent = lily
		end
	end
end

-- A buoy with a lamp, and the tiny people's boats that came out to it; `boats` of them
function ShallowsShore.Mooring(parent: Instance, at: Vector3, surface: number, boats: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Mooring")
	local float = Vector3.new(at.X, surface, at.Z)
	local lean = turned(float, dice) * CFrame.Angles(dice.Range(-0.12, 0.12), 0, dice.Range(-0.12, 0.12))
	Models.Place(folder, "WorldMarks", "Buoy", lean, 1.35, { Shadow = true })
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, boats do
		local spot = float + around(turn + index * 2.2 + dice.Range(-0.3, 0.3), dice.Range(10, 16), -0.1)
		Models.Place(
			folder,
			"WorldHome",
			"Boat",
			turned(spot, dice),
			dice.Range(1.15, 1.45),
			{ Tint = dice.Pick(BOAT), Shadow = true }
		)
	end
end

return table.freeze(ShallowsShore)
