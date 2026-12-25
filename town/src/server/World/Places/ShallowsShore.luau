--!strict
-- What fills the water and the islands of the Coral Shallows between its big things: coral families of one colour,
-- seagrass beds, sandbars with driftwood, undergrowth for the palms, sea lilies that glow, buoys with tiny boats.
-- Nothing here collides. Every builder says how many parts it makes.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local rgb = Color3.fromRGB

-- Heart, light, dark: one family, one colour
local FAMILIES = {
	{ rgb(244, 110, 160), rgb(255, 170, 200), rgb(214, 72, 132) },
	{ rgb(255, 150, 70), rgb(255, 206, 96), rgb(244, 104, 84) },
	{ rgb(156, 110, 232), rgb(204, 166, 250), rgb(112, 96, 214) },
	{ rgb(255, 214, 92), rgb(255, 238, 160), rgb(246, 170, 60) },
	{ rgb(250, 96, 100), rgb(255, 156, 140), rgb(206, 62, 92) },
}
local GRASS_BED, GRASS = rgb(46, 150, 128), { rgb(74, 178, 116), rgb(112, 200, 108), rgb(60, 160, 124) }
local SAND, SAND_LIGHT = rgb(244, 226, 172), rgb(252, 238, 196)
local DRIFT, DRIFT_LIGHT = rgb(196, 178, 152), rgb(222, 208, 184)
local BUSH = { rgb(72, 170, 96), rgb(104, 196, 104), rgb(52, 146, 110) }
local MEADOW = rgb(120, 200, 96)
local BLOOM = { rgb(255, 92, 110), rgb(255, 206, 80), rgb(255, 150, 210) }
local PAD, PAD_DARK = rgb(96, 196, 132), rgb(66, 168, 136)
local PETAL, HEART = rgb(255, 224, 238), rgb(255, 240, 150)
local BUOY = { rgb(240, 92, 88), rgb(255, 206, 80), rgb(76, 160, 226) }
local HULL = { rgb(176, 112, 70), rgb(196, 134, 84) }
local SAIL = { rgb(255, 250, 236), rgb(240, 92, 88), rgb(76, 160, 226), rgb(255, 206, 80) }
local SHADE: Kit.Props = { Shadow = true }
local LEAVES: Kit.Props = { Name = "Leaves" }
local GLOW: Kit.Props = { Material = Enum.Material.Neon, Name = "Light" }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

local ShallowsShore = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- A coral garden of one colour, 40 studs across: a great dome, a table coral that stands out of the water,
-- small heads around them and fingers that point at the sky. 10 parts.
function ShallowsShore.CoralFamily(parent: Instance, foot: Vector3, surface: number, family: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "CoralFamily")
	local colors = FAMILIES[(family - 1) % #FAMILIES + 1]
	local turn = dice.Range(0, math.pi * 2)
	local big = dice.Range(9, 12)
	Kit.Ball(folder, Vector3.new(foot.X, math.max(foot.Y, surface - big * 0.5), foot.Z), big, colors[1], SHADE)
	-- The table: a stem, a wide plate, a smaller one above it
	local stand = foot + around(turn, big + 7, 0)
	local top = surface + dice.Range(2.5, 5)
	local wide = dice.Range(8, 11)
	Kit.Drum(folder, Vector3.new(stand.X, foot.Y - 2, stand.Z), 1.8, top - foot.Y + 2, colors[3])
	Kit.Drum(folder, Vector3.new(stand.X, top, stand.Z), wide, 1.3, colors[2], SHADE)
	Kit.Drum(
		folder,
		Vector3.new(stand.X + wide * 0.45, top + 2.6, stand.Z - wide * 0.3),
		wide * 0.55,
		1,
		colors[1],
		SHADE
	)
	for index = 1, 3 do
		local radius = dice.Range(4, 6.5)
		local at = foot + around(turn + 1.3 + index * 1.25, big + dice.Range(2, 9), 0)
		local center = Vector3.new(at.X, math.max(foot.Y, surface - radius * dice.Range(0.35, 0.9)), at.Z)
		Kit.Ball(folder, center, radius, colors[index % 3 + 1], SHADE)
	end
	-- Fingers on the far side of the dome
	for index = 1, 3 do
		local root = foot + around(turn + math.pi + (index - 2) * 0.5, big * 0.75, 0)
		local frame = CFrame.new(root.X, foot.Y - 1, root.Z)
			* CFrame.Angles(dice.Range(-0.22, 0.22), 0, dice.Range(-0.22, 0.22))
		local tall = surface - foot.Y + dice.Range(3, 9)
		Kit.Disc(folder, frame, dice.Range(1.2, 1.9), tall, colors[(index + 1) % 3 + 1])
	end
end

-- A dark bed on the sea floor with blades that sway up to the surface. 6 parts.
function ShallowsShore.SeagrassBed(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "SeagrassBed")
	local wide = dice.Range(14, 19)
	Kit.Disc(folder, Field.Frame(foot.X, foot.Z, 0) * CFrame.new(0, -0.6, 0), wide, 1, GRASS_BED)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 5 do
		local at = Field.At(
			foot.X + math.cos(turn + index * 1.9) * wide * 0.5,
			foot.Z + math.sin(turn + index * 1.9) * wide * 0.5
		)
		local tall = math.clamp(surface - at.Y + dice.Range(0, 4), 6, 18)
		Kit.Box(
			folder,
			CFrame.new(at + Vector3.yAxis * (tall * 0.46 - 0.5))
				* CFrame.Angles(dice.Range(-0.2, 0.2), index * 1.1, dice.Range(-0.28, 0.28)),
			Vector3.new(dice.Range(2, 2.8), tall, 0.6),
			GRASS[index % 3 + 1],
			LEAVES
		)
	end
end

-- Sand the tide heaped up, just out of the water, and what the sea left on it: a bleached trunk with two
-- stumps of branches, a tuft of grass, a shell. 8 parts.
function ShallowsShore.Sandbar(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Sandbar")
	local turn = dice.Range(0, math.pi * 2)
	local along = around(turn, 1, 0)
	local top = surface + 0.5
	local low = math.min(foot.Y, surface - 3) - 2
	local second = foot + along * 17
	Kit.Drum(folder, Vector3.new(foot.X, low, foot.Z), dice.Range(14, 17), top - low, SAND)
	Kit.Drum(folder, Vector3.new(second.X, low, second.Z), dice.Range(9, 12), top - low - 0.3, SAND_LIGHT)
	-- The trunk lies across the bar, one end a little in the air
	local middle = Vector3.new(foot.X, top + 1.2, foot.Z) + along * 4
	local lie = CFrame.lookAt(middle, middle + around(turn + 1.1, 1, 0.07)) * CFrame.Angles(math.pi / 2, 0, 0)
	local long = dice.Range(17, 23)
	Kit.Disc(folder, lie * CFrame.new(0, -long / 2, 0), 1.4, long, DRIFT, WOOD)
	Kit.Disc(folder, lie * CFrame.new(0, long * 0.2, 0) * CFrame.Angles(0.9, 0, 0.3), 0.75, 7, DRIFT_LIGHT, WOOD)
	Kit.Disc(folder, lie * CFrame.new(0, -long * 0.18, 0) * CFrame.Angles(-0.7, 0, -0.5), 0.6, 5, DRIFT_LIGHT, WOOD)
	local tuft = Vector3.new(second.X, top, second.Z)
	for index = 1, 2 do
		Kit.Box(
			folder,
			CFrame.new(tuft + Vector3.yAxis * 2.2) * CFrame.Angles(0.25 * index, index * 1.5, 0.3),
			Vector3.new(1.3, 5.5, 0.4),
			GRASS[index + 1],
			LEAVES
		)
	end
	local shell = foot - along * 8
	Kit.Ball(folder, Vector3.new(shell.X, top + 0.5, shell.Z), 1.3, rgb(255, 190, 180))
end

-- What grows under the palms: a patch of long grass, round bushes with flowers on the biggest, and a fern. 9 parts.
function ShallowsShore.Undergrowth(parent: Instance, foot: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Undergrowth")
	local turn = dice.Range(0, math.pi * 2)
	local crown = foot
	Kit.Disc(folder, Field.Frame(foot.X, foot.Z, 0) * CFrame.new(3, -0.5, 2), dice.Range(15, 19), 0.9, MEADOW)
	for index = 1, 3 do
		local radius = if index == 1 then dice.Range(6.5, 8.5) else dice.Range(3.8, 5.5)
		local out = if index == 1 then 0 else dice.Range(8, 12)
		local at = Field.At(foot.X + math.cos(turn + index * 2.3) * out, foot.Z + math.sin(turn + index * 2.3) * out)
		Kit.Ball(folder, at + Vector3.yAxis * radius * 0.15, radius, BUSH[index], SHADE)
		if index == 1 then
			crown = at + Vector3.yAxis * radius * 0.15
			local bloom = dice.Pick(BLOOM)
			Kit.Ball(folder, crown + around(turn, radius * 0.6, radius * 0.72), 1.3, bloom)
			Kit.Ball(folder, crown + around(turn + 2.4, radius * 0.75, radius * 0.5), 1.1, bloom)
		end
	end
	-- A fern: three fronds that fall outwards
	local fern = Field.At(foot.X + math.cos(turn + 0.9) * 11, foot.Z + math.sin(turn + 0.9) * 11)
	for index = 1, 3 do
		Kit.Box(
			folder,
			CFrame.new(fern + Vector3.yAxis * 1.6) * CFrame.Angles(0, turn + index * 2.1, 0) * CFrame.Angles(0, 0, 0.42),
			Vector3.new(11, 0.4, 3),
			GRASS[index],
			LEAVES
		)
	end
end

-- Flowers of the sea: round leaves that lie on the water and pale blooms whose hearts glow at night. 7 parts.
function ShallowsShore.Lilies(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "SeaLilies")
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 3 do
		local radius = if index == 1 then dice.Range(5, 6.5) else dice.Range(3.2, 4.4)
		local out = if index == 1 then 0 else dice.Range(7.5, 10)
		local at = Vector3.new(foot.X, surface + 0.05 * index, foot.Z) + around(turn + index * 2.6, out, 0)
		Kit.Drum(folder, at, radius, 0.3, if index == 2 then PAD_DARK else PAD)
		if index < 3 then
			local bloom = at + around(turn + index, radius * 0.35, 0.3)
			Kit.Drum(folder, bloom, radius * 0.42, 0.7, PETAL)
			local heart = Kit.Ball(folder, bloom + Vector3.yAxis * 1.1, radius * 0.24, HEART, GLOW)
			if index == 1 then
				local light = Instance.new("PointLight")
				light.Color = HEART
				light.Range = 18
				light.Brightness = 0.7
				light.Parent = heart
			end
		end
	end
end

-- One of the tiny people's rowing boats with a sail the size of a hand. 4 parts.
local function boat(folder: Instance, frame: CFrame, long: number, dice: Kit.Dice)
	local hull = dice.Pick(HULL)
	Kit.Box(folder, frame * CFrame.new(0, 0.5, 0), Vector3.new(long * 0.4, 1.4, long * 0.7), hull, WOOD)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0.5, -long * 0.35) * CFrame.Angles(0, math.pi / 4, 0),
		Vector3.new(long * 0.283, 1.4, long * 0.283),
		hull,
		WOOD
	)
	Kit.Box(folder, frame * CFrame.new(0, long * 0.42, -long * 0.08), Vector3.new(0.35, long * 0.8, 0.35), hull, WOOD)
	Kit.Box(
		folder,
		frame * CFrame.new(0, long * 0.52, long * 0.14) * CFrame.Angles(0, 0.25, 0),
		Vector3.new(0.25, long * 0.5, long * 0.42),
		dice.Pick(SAIL)
	)
end

-- A buoy with a lamp on its pole, and the boats that came out to it; `boats` of them. 4 parts and 4 for each boat.
function ShallowsShore.Mooring(parent: Instance, at: Vector3, surface: number, boats: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Mooring")
	local float = Vector3.new(at.X, surface, at.Z)
	local lean = CFrame.new(float) * CFrame.Angles(dice.Range(-0.14, 0.14), 0, dice.Range(-0.14, 0.14))
	Kit.Ball(folder, float + Vector3.yAxis * 0.6, 3.4, dice.Pick(BUOY), SHADE)
	Kit.Disc(folder, lean * CFrame.new(0, -0.3, 0), 3.7, 1.1, rgb(255, 250, 236))
	Kit.Disc(folder, lean * CFrame.new(0, 3, 0), 0.5, 7, rgb(120, 96, 80))
	Kit.Ball(folder, (lean * CFrame.new(0, 10.6, 0)).Position, 1.1, HEART, GLOW)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, boats do
		local angle = turn + index * 2.2 + dice.Range(-0.3, 0.3)
		local spot = float + around(angle, dice.Range(10, 16), -0.2)
		boat(folder, CFrame.new(spot) * CFrame.Angles(0, dice.Range(0, 6), 0), dice.Range(7, 9.5), dice)
	end
end

return table.freeze(ShallowsShore)
