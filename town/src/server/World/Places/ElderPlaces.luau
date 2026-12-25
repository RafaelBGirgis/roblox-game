--!strict
-- Places in Elderwood: a library in a hollow tree, mushrooms that wake at night, tree houses with rope bridges.
local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)
local OddPlaces = require(World.Places.OddPlaces)

local rgb = Color3.fromRGB
local COLORS = ElderTrees.Colors
local BARK = rgb(132, 98, 76)
local PLANK = rgb(206, 164, 112)
local ROPE = rgb(236, 214, 170)
local ROOF = { rgb(214, 102, 78), rgb(88, 140, 150), rgb(222, 158, 74), rgb(140, 112, 170) }
local BOOKS = {
	rgb(206, 78, 74),
	rgb(74, 128, 176),
	rgb(238, 184, 78),
	rgb(96, 158, 104),
	rgb(150, 106, 176),
	rgb(244, 232, 206),
}
local MOON = { rgb(226, 232, 250), rgb(214, 218, 244), rgb(238, 234, 250) }
local MOONLIGHT = rgb(150, 224, 255)

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local SOLID: Kit.Props = { Name = "Trunk", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local LEAF: Kit.Props = { Name = "Leaves", Material = Enum.Material.LeafyGrass, Shadow = true }
local LIT: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }

local limb = ElderTrees.Limb

local ElderPlaces = {}

local function lightIn(part: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Parent = part
end

function ElderPlaces.Lantern(parent: Instance, at: Vector3, way: Vector3, height: number)
	local post = CFrame.lookAt(at, at + way)
	Kit.Box(parent, post * CFrame.new(0, height / 2, 0), Vector3.new(0.9, height, 0.9), PLANK, WOOD)
	Kit.Box(
		parent,
		post * CFrame.new(0, height * 0.96, -height * 0.13),
		Vector3.new(0.7, 0.7, height * 0.3),
		PLANK,
		WOOD
	)
	Kit.Box(
		parent,
		post * CFrame.new(0, height * 0.82, -height * 0.24),
		Vector3.new(1.7, 2.4, 1.7),
		COLORS.Glow,
		{ Name = "Lantern", Material = Enum.Material.Neon }
	)
end

-- A house on a deck around a trunk. `door` is the side it looks to.
function ElderPlaces.TreeHouse(parent: Instance, trunk: Vector3, radius: number, door: Vector3, pick: number)
	local deck = CFrame.lookAt(trunk, trunk + door)
	Kit.Disc(
		parent,
		deck * CFrame.new(0, -1.4, 0),
		radius,
		1.6,
		PLANK,
		{ Material = Enum.Material.WoodPlanks, Shadow = true }
	)
	Kit.Disc(parent, deck * CFrame.new(0, -4.6, 0), radius * 0.72, 3.2, Kit.Shade(PLANK, -0.25), WOOD)
	-- The house leans on the side of the trunk
	local house = deck * CFrame.Angles(0, 0.9, 0) * CFrame.new(0, 0, -radius * 0.62) * CFrame.Angles(0, -0.5, 0)
	Kit.Box(parent, house * CFrame.new(0, 4, 0), Vector3.new(9, 8, 8), rgb(250, 236, 208), { Shadow = true })
	for _, side in { -1, 1 } do
		Kit.Box(
			parent,
			house * CFrame.new(0, 9.4, side * 2.6) * CFrame.Angles(side * 0.75, 0, 0),
			Vector3.new(11, 1, 7.6),
			ROOF[pick % #ROOF + 1],
			{ Shadow = true }
		)
	end
	Kit.Box(parent, house * CFrame.new(-2, 2.6, -4.05), Vector3.new(2.6, 5, 0.4), BARK, WOOD)
	Kit.Box(parent, house * CFrame.new(2, 4.4, -4.05), Vector3.new(2.6, 2.8, 0.4), COLORS.Glow, LIT)
	Kit.Box(parent, house * CFrame.new(4.55, 4.4, 0), Vector3.new(0.4, 2.8, 2.8), COLORS.Glow, LIT)
end

-- Hangs a little lower in the middle. `from` and `to` are on the decks.
function ElderPlaces.RopeBridge(parent: Instance, from: Vector3, to: Vector3, sag: number)
	local pieces = 6
	local function on(share: number): Vector3
		return from:Lerp(to, share) - Vector3.new(0, sag * 4 * share * (1 - share), 0)
	end
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Unit
	local side = Vector3.new(-flat.Z, 0, flat.X)
	for piece = 0, pieces - 1 do
		local a, b = on(piece / pieces), on((piece + 1) / pieces)
		Kit.Box(
			parent,
			CFrame.lookAt((a + b) / 2, b),
			Vector3.new(4.6, 0.6, (b - a).Magnitude - 0.8),
			PLANK,
			{ Material = Enum.Material.WoodPlanks }
		)
		if piece % 2 == 0 then
			local far = on((piece + 2) / pieces)
			for _, sign in { -1, 1 } do
				local lift = side * sign * 2.4 + Vector3.new(0, 3.4, 0)
				Kit.Beam(parent, a + lift, far + lift, 0.4, ROPE)
			end
		end
	end
	-- Lamps hang under it
	for _, share in { 0.3, 0.7 } do
		local at = on(share)
		Kit.Beam(parent, at, at - Vector3.new(0, 5, 0), 0.3, ROPE)
		Kit.Ball(
			parent,
			at - Vector3.new(0, 6, 0),
			1.3,
			COLORS.Glow,
			{ Name = "Lantern", Material = Enum.Material.Neon }
		)
	end
end

-- Sunlight that found a gap between the crowns: a pale shaft, and the bright place where it ends.
function ElderPlaces.LightSpot(parent: Instance, at: Vector3, ground: CFrame, radius: number)
	limb(parent, at, at + Vector3.new(-0.42, 0.82, 0.3) * 110, radius, rgb(255, 240, 178), {
		Name = "LightShaft",
		Material = Enum.Material.Neon,
		Transparency = 0.92,
	})
	Kit.Disc(parent, ground * CFrame.new(0, -1.6, 0), radius * 1.15, 2, rgb(186, 208, 96), FUZZ)
end

-- The Hollow Tree: about 100 studs up to its broken rim, a front door, and a library behind the big window.
function ElderPlaces.HollowTree(folder: Instance, ground: CFrame, dice: Kit.Dice)
	local base = ground * CFrame.Angles(0, 0.75, 0) -- looks down to the waystone
	local radius, sides = 25, 10
	local wide = 2 * radius * math.tan(math.pi / sides) + 1.4
	local function slot(index: number): CFrame
		return base * CFrame.Angles(0, index * math.pi * 2 / sides, 0) * CFrame.new(0, 0, -radius)
	end
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 42, 2, rgb(116, 158, 78), FUZZ)
	-- The bark, stave by stave; the three in front have a hole for the window
	for index = 2, sides - 2 do
		local high = 88 + (index * 7 % 5) * 5
		Kit.Box(
			folder,
			slot(index) * CFrame.new(0, high / 2 - 3, 0) * CFrame.Angles(dice.Range(-0.02, 0.03), 0, 0),
			Vector3.new(wide, high + 6, 6),
			Kit.Shade(BARK, (index % 3) * 0.05 - 0.05),
			SOLID
		)
	end
	local front = slot(0)
	for side = -1, 1 do
		local bay = slot(side)
		local low, high = if side == 0 then 27 else 33, 97 + side * 6
		Kit.Box(folder, bay * CFrame.new(0, (low - 3) / 2, 0), Vector3.new(wide, low + 3, 6), BARK, SOLID)
		Kit.Box(folder, bay * CFrame.new(0, (high + 73) / 2, 0), Vector3.new(wide, high - 73, 6), BARK, SOLID)
		for _, y in { low + 0.4, 53, 73 } do
			Kit.Box(folder, bay * CFrame.new(0, y, -2.6), Vector3.new(wide, 1.3, 2), ROPE, WOOD)
		end
	end
	for _, edge in { { -1, 1 }, { 0, -1 }, { 0, 1 }, { 1, -1 } } do
		Kit.Box(folder, slot(edge[1]) * CFrame.new(edge[2] * wide / 2, 51, -1.6), Vector3.new(1.7, 46, 3.4), ROPE, WOOD)
	end
	for index = 0, 6 do
		local angle = index * math.pi * 2 / 7 + 0.45
		local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		limb(
			folder,
			(base * CFrame.new(out * 23 + Vector3.new(0, dice.Range(15, 24), 0))).Position,
			(base * CFrame.new(out * dice.Range(40, 47) - Vector3.new(0, 4, 0))).Position,
			5.4,
			BARK,
			SOLID
		)
	end

	-- Door with a round top, step, knob, a roof over it and a lamp on both sides
	local door = front * CFrame.new(0, 0, -3.4)
	Kit.Box(folder, door * CFrame.new(0, 7.5, 0.4), Vector3.new(13, 16, 1), ROPE, WOOD)
	Kit.Disc(folder, door * CFrame.new(0, 15.5, 0.9) * CFrame.Angles(-math.pi / 2, 0, 0), 6.5, 1, ROPE, WOOD)
	Kit.Box(folder, door * CFrame.new(0, 7.5, 0), Vector3.new(10.4, 15.4, 1), ROOF[1], WOOD)
	Kit.Disc(folder, door * CFrame.new(0, 15.2, 0.4) * CFrame.Angles(-math.pi / 2, 0, 0), 5.2, 0.9, ROOF[1], WOOD)
	Kit.Disc(folder, door * CFrame.new(0, 13.6, 0.2) * CFrame.Angles(-math.pi / 2, 0, 0), 2.2, 1, COLORS.Glow, LIT)
	Kit.Ball(folder, (door * CFrame.new(3.6, 7, -0.9)).Position, 0.9, COLORS.Glow)
	Kit.Box(
		folder,
		door * CFrame.new(0, 0.4, -3),
		Vector3.new(16, 1.6, 7),
		COLORS.Stone[1],
		{ Material = Enum.Material.Slate }
	)
	for _, side in { -1, 1 } do
		Kit.Box(folder, door * CFrame.new(side * 9.6, 13, -2), Vector3.new(0.7, 0.7, 4), BARK, WOOD)
		Kit.Box(
			folder,
			door * CFrame.new(side * 9.6, 10.6, -3.4),
			Vector3.new(2.2, 3.4, 2.2),
			COLORS.Glow,
			{ Name = "Lantern", Material = Enum.Material.Neon }
		)
	end

	-- The library: five shelves around the back, seen through the big window
	Kit.Disc(folder, base * CFrame.new(0, 24.6, 0), 23, 1.6, PLANK, WOOD)
	Kit.Disc(folder, base * CFrame.new(0, 75, 0), 23, 1.6, Kit.Shade(BARK, -0.2), WOOD)
	local wall = base * CFrame.new(0, 0, 12)
	Kit.Box(folder, wall * CFrame.new(0, 50, 2.4), Vector3.new(41, 49, 1), rgb(244, 206, 140), WOOD)
	for level = 0, 4 do
		local y = 27 + level * 9.4
		Kit.Box(folder, wall * CFrame.new(0, y, 0), Vector3.new(41, 0.9, 4.4), BARK, WOOD)
		local x = -15 + dice.Range(-1.5, 0.5)
		for block = 1, 5 do
			local long = dice.Range(4.6, 7.4)
			local tall = dice.Range(5.2, 7.6)
			Kit.Box(
				folder,
				wall
					* CFrame.new(x + long / 2, y + 0.45 + tall / 2, 0)
					* CFrame.Angles(0, 0, if block == 5 then 0.16 else 0),
				Vector3.new(long - 0.3, tall, 3.2),
				BOOKS[(level * 2 + block) % #BOOKS + 1]
			)
			x += long
		end
	end
	local lamp = Kit.Ball(
		folder,
		(base * CFrame.new(0, 66, -4)).Position,
		3,
		COLORS.Glow,
		{ Name = "Lamp", Material = Enum.Material.Neon }
	)
	lightIn(lamp, COLORS.Glow, 56, 2.2)
	Kit.Box(folder, base * CFrame.new(0, 72, -4), Vector3.new(0.5, 8, 0.5), ROPE)
	-- An armchair with an open book on it
	local chair = base * CFrame.new(4, 25.4, -9) * CFrame.Angles(0, 0.5, 0)
	Kit.Box(folder, chair * CFrame.new(0, 2, 0), Vector3.new(7, 4, 6), ROOF[2])
	Kit.Box(folder, chair * CFrame.new(0, 5, 2.8), Vector3.new(7, 9, 1.8), ROOF[2])
	Kit.Box(folder, chair * CFrame.new(0, 4.4, -0.6) * CFrame.Angles(0.2, 0.3, 0), Vector3.new(3.6, 0.6, 2.8), BOOKS[6])
	for _, side in { -1, 1 } do
		Kit.Beam(
			folder,
			(base * CFrame.new(-6 + side * 1.6, 25, -1)).Position,
			(base * CFrame.new(-6 + side * 1.6, 64, 10)).Position,
			0.7,
			ROPE
		)
	end
	-- A balcony in front of it
	Kit.Box(
		folder,
		front * CFrame.new(0, 25, -6.5),
		Vector3.new(22, 1.4, 10),
		PLANK,
		{ Material = Enum.Material.WoodPlanks }
	)
	Kit.Box(folder, front * CFrame.new(0, 30.4, -11), Vector3.new(22, 0.8, 0.8), ROPE, WOOD)
	for _, x in { -10.5, 0, 10.5 } do
		Kit.Box(folder, front * CFrame.new(x, 28, -11), Vector3.new(0.8, 5, 0.8), ROPE, WOOD)
	end

	-- Somebody is up on every floor: windows all the way round and all the way up
	for index = 0, 13 do
		local face = 2 + index * 3 % 7
		local y = 16 + index * 5.2
		local at = slot(face) * CFrame.new(((index * 5) % 3 - 1) * 2.6, y, -3.1)
		if index % 3 == 0 then
			Kit.Disc(folder, at * CFrame.new(0, 0, 0.5) * CFrame.Angles(-math.pi / 2, 0, 0), 2.7, 0.9, COLORS.Glow, LIT)
		else
			Kit.Box(folder, at, Vector3.new(4, 5.6, 0.7), COLORS.Glow, LIT)
			Kit.Box(folder, at * CFrame.new(0, -3.4, -0.6), Vector3.new(5.4, 0.9, 2.2), ROPE, WOOD)
		end
	end
	-- Still alive: three arms with leaves, moss on the rim, and a chimney
	for index, arm in { { 0.7, 17 }, { 2.7, 15 }, { 4.5, 19 } } do
		local out = Vector3.new(math.sin(arm[1]), 0, -math.cos(arm[1]))
		local at = (base * CFrame.new(out * 40 + Vector3.new(0, 108 + index * 4, 0))).Position
		limb(folder, (base * CFrame.new(out * 22 + Vector3.new(0, 80, 0))).Position, at, 3.6, BARK, SOLID)
		Kit.Disc(folder, CFrame.new(at) * CFrame.Angles(0.08, 0, 0.06), arm[2], 7, COLORS.Leaves[index], LEAF)
		Kit.Disc(
			folder,
			CFrame.new(at + Vector3.new(2, 6.4, 1)) * CFrame.Angles(0.08, 0, 0.06),
			arm[2] * 0.68,
			6,
			Kit.Shade(COLORS.Leaves[index], 0.12),
			LEAF
		)
	end
	Kit.Box(folder, base * CFrame.new(8, 100, 6) * CFrame.Angles(0, 0, 0.1), Vector3.new(6, 30, 6), COLORS.Stone[1], {
		Material = Enum.Material.Cobblestone,
	})
	Kit.Box(
		folder,
		base * CFrame.new(6.6, 115.6, 6) * CFrame.Angles(0, 0, 0.1),
		Vector3.new(8, 2, 8),
		COLORS.Stone[2],
		{
			Material = Enum.Material.Cobblestone,
		}
	)
end

-- A ring of huge pale mushrooms. What glows is in `lights.Fireflies`, so it is seen at night only.
function ElderPlaces.MoonMushrooms(folder: Instance, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
	local function glow(part: BasePart)
		part.Name = "Moonlight"
		part.Material = Enum.Material.Neon
		table.insert(lights.Fireflies, part)
	end
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 41, 2, rgb(66, 104, 88), FUZZ)
	Kit.Disc(folder, base * CFrame.new(0, -1.5, 0), 15, 2, rgb(88, 136, 120), FUZZ)
	local heights = { 27, 41, 31, 48, 36, 44, 24 }
	for index, height in heights do
		-- Open towards the front
		local angle = math.rad(-138 + (index - 1) * 46)
		local out = 29 + (index % 2) * 3
		local foot = base * CFrame.new(math.sin(angle) * out, 0, math.cos(angle) * out)
		local inward = CFrame.lookAt(foot.Position, base.Position)
		local neck = inward * CFrame.new(0, height * 0.42, height * 0.05)
		local cap = inward
			* CFrame.new(0, height * 0.78, -height * 0.05)
			* CFrame.Angles(-0.14, 0, dice.Range(-0.08, 0.08))
		local stem: Kit.Props = { Collide = true, Shadow = true }
		limb(folder, foot.Position - Vector3.new(0, 1, 0), neck.Position, height * 0.1, MOON[3], stem)
		Kit.Ball(folder, neck.Position, height * 0.104, MOON[3])
		limb(folder, neck.Position, cap.Position, height * 0.088, MOON[3], stem)
		local wide = height * dice.Range(0.36, 0.42)
		local color = MOON[index % #MOON + 1]
		glow(Kit.Disc(folder, cap * CFrame.new(0, -height * 0.035, 0), wide * 0.86, height * 0.05, MOONLIGHT))
		Kit.Disc(folder, cap, wide, height * 0.1, color, { Shadow = true })
		Kit.Disc(folder, cap * CFrame.new(0, height * 0.1, 0), wide * 0.8, height * 0.075, Kit.Shade(color, 0.2))
		Kit.Disc(folder, cap * CFrame.new(0, height * 0.17, 0), wide * 0.48, height * 0.06, Kit.Shade(color, 0.4))
		for spot = 1, 3 do
			local around = cap * CFrame.Angles(0, spot * 2.1 + index, 0) * CFrame.new(0, height * 0.045, -wide * 0.97)
			glow(Kit.Ball(folder, around.Position, height * dice.Range(0.035, 0.055), MOONLIGHT))
		end
	end
	for index = 1, 5 do
		local angle, out = index * 2.4, dice.Range(14, 24)
		local foot = base * CFrame.new(math.cos(angle) * out, 0, math.sin(angle) * out)
		local height = dice.Range(4, 9)
		Kit.Disc(folder, foot, height * 0.12, height, MOON[3])
		Kit.Disc(folder, foot * CFrame.new(0, height * 0.9, 0), height * 0.42, height * 0.22, MOON[index % 3 + 1])
		glow(Kit.Disc(folder, foot * CFrame.new(0, height * 0.82, 0), height * 0.44, height * 0.1, MOONLIGHT))
	end
	-- A stone in the middle with the moon on it. It is polite to sit down here.
	Kit.Disc(
		folder,
		base * CFrame.new(0, -0.6, 0),
		7.5,
		3,
		COLORS.Stone[2],
		{ Material = Enum.Material.Slate, Collide = true }
	)
	Kit.Disc(folder, base * CFrame.new(0, 2.4, 0), 5, 0.25, MOON[1])
	Kit.Disc(folder, base * CFrame.new(1.8, 2.5, -1), 4, 0.25, COLORS.Stone[2], { Material = Enum.Material.Slate })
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
