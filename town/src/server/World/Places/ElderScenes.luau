--!strict
-- Small scenes of Elderwood that tell of tiny people, of squirrels and of the giants who were here before.
local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local COLORS = ElderTrees.Colors
local limb = ElderTrees.Limb

local PLANK = rgb(206, 164, 112)
local HEARTWOOD = rgb(232, 196, 142)
local RING = rgb(204, 160, 110)
local IRON = rgb(168, 176, 190)
local GLOW = { rgb(96, 226, 206), rgb(150, 236, 140), rgb(170, 200, 255) }
local FLAGS = { rgb(236, 92, 78), rgb(255, 214, 84), rgb(88, 160, 220), rgb(250, 250, 244) }
local ACORN = rgb(196, 140, 72)
local CUP = rgb(124, 86, 60)

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local SOLID: Kit.Props = { Name = "Stump", Material = Enum.Material.Wood, Collide = true, Shadow = true }
local NEON: Kit.Props = { Name = "Glow", Material = Enum.Material.Neon }

local ElderScenes = {}

local function around(angle: number, out: number, y: number): Vector3
	return Vector3.new(math.cos(angle) * out, y, math.sin(angle) * out)
end

-- The one tree a giant ever cut here. The axe is still in it, and the tiny people dance on the rings. 27 parts.
function ElderScenes.DanceStump(parent: Instance, at: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "DanceStump")
	local turn = dice.Range(0, 7)
	local top = at + Vector3.new(0, 9, 0)
	Kit.Drum(folder, at - Vector3.new(0, 6, 0), 27, 15, COLORS.Bark[2], SOLID)
	Kit.Drum(folder, top - Vector3.new(0, 0.4, 0), 25, 1, HEARTWOOD)
	Kit.Drum(folder, top - Vector3.new(0, 0.3, 0), 16, 1.1, RING)
	Kit.Drum(folder, top - Vector3.new(0, 0.2, 0), 11.5, 1.2, HEARTWOOD)
	Kit.Drum(folder, top - Vector3.new(0, 0.1, 0), 4.5, 1.3, RING)
	for index = 1, 3 do
		local angle = turn + index * 2.1
		limb(folder, at + around(angle, 22, 5), at + around(angle, 36, -3), 4.2, COLORS.Bark[2], WOOD)
	end
	-- The axe of a giant: its handle is as long as a big golem is tall
	local bite = top + around(turn + 0.4, 17, 2)
	local grip = bite + around(turn + 0.4, 34, 44)
	limb(folder, bite, grip, 2.3, PLANK, { Name = "Handle", Material = Enum.Material.Wood, Shadow = true })
	Kit.Box(
		folder,
		CFrame.lookAt(bite + Vector3.new(0, 2, 0), grip + Vector3.new(0, 2, 0)) * CFrame.new(0, -4, -6),
		Vector3.new(3, 17, 12),
		IRON,
		{ Name = "AxeHead", Material = Enum.Material.Metal, Shadow = true }
	)
	Kit.Box(
		folder,
		CFrame.lookAt(bite + Vector3.new(0, 2, 0), grip + Vector3.new(0, 2, 0)) * CFrame.new(0, 4.6, -6),
		Vector3.new(3.4, 1.6, 9),
		COLORS.Moss,
		{ Material = Enum.Material.Grass }
	)
	-- Poles with flags and lamps round the dance floor, and the band's little stage in the middle
	local posts: { Vector3 } = {}
	for index = 1, 5 do
		local foot = top + around(turn + 1.6 + index * 0.95, 21, 0)
		posts[index] = foot + Vector3.new(0, 6, 0)
		Kit.Box(folder, CFrame.new(foot + Vector3.new(0, 3, 0)), Vector3.new(0.6, 6, 0.6), PLANK, WOOD)
		Kit.Ball(folder, posts[index], 1.1, COLORS.Glow, NEON)
	end
	for index = 1, 4 do
		local from, to = posts[index], posts[index + 1]
		Kit.Box(
			folder,
			CFrame.lookAt((from + to) / 2 - Vector3.new(0, 1.4, 0), to - Vector3.new(0, 1.4, 0)),
			Vector3.new(0.25, 1.8, (to - from).Magnitude * 0.8),
			FLAGS[index],
			{ Name = "Flags" }
		)
	end
	Kit.Drum(folder, top, 3.2, 1.6, FLAGS[1], { Name = "Stage" })
end

-- What a squirrel family put aside for the winter: acorns as big as barrels, in a heap. 2 parts each.
function ElderScenes.Hoard(parent: Instance, at: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Hoard")
	local turn = dice.Range(0, 7)
	local places = { { 0, 0, 0 }, { 8.5, 0, 1 }, { -4, 0, 7.5 }, { -6, 0, -6 }, { 1.5, 6.5, 1 }, { 5, 0, -8 } }
	for index, place in places do
		local size = dice.Range(4.2, 5.4)
		local center = at
			+ around(
				turn + math.atan2(place[3], place[1]),
				math.sqrt(place[1] ^ 2 + place[3] ^ 2),
				place[2] + size * 0.8
			)
		local tilt = CFrame.new(center) * CFrame.Angles(dice.Range(-0.7, 0.7), 0, dice.Range(-0.7, 0.7))
		Kit.Ball(folder, center, size, Kit.Shade(ACORN, (index % 3) * 0.06 - 0.06), { Name = "Acorn" })
		Kit.Disc(folder, tilt * CFrame.new(0, size * 0.25, 0), size * 0.94, size * 0.8, CUP, { Name = "Cup" })
	end
end

-- A ring of mushrooms that glow, wide enough for a golem to stand in. 2 parts each, and a soft floor.
function ElderScenes.GlowRing(parent: Instance, ground: (x: number, z: number) -> Vector3, at: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "GlowRing")
	local color = dice.Pick(GLOW)
	local turn = dice.Range(0, 7)
	local count = 7
	for index = 1, count do
		local angle = turn + index * math.pi * 2 / count
		local out = 27 + (index % 2) * 3
		local foot = ground(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
		if foot.Y < -3 then
			continue
		end
		local height = dice.Range(7, 11) + (index % 3) * 3.5
		local tilt = CFrame.new(foot) * CFrame.Angles(math.sin(angle) * 0.12, 0, -math.cos(angle) * 0.12)
		Kit.Disc(folder, tilt * CFrame.new(0, -1, 0), height * 0.12, height * 0.8 + 1, COLORS.Cream)
		local cap = Kit.Disc(folder, tilt * CFrame.new(0, height * 0.72, 0), height * 0.42, height * 0.2, color, NEON)
		if index % 3 == 0 then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 34
			light.Brightness = 0.7
			light.Parent = cap
		end
	end
end

-- Where the tiny woodcutters work: they fell twigs, which is plenty. 16 parts.
function ElderScenes.TwigCamp(parent: Instance, base: CFrame)
	local folder = Kit.Folder(parent, "TwigCamp")
	local function at(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	-- Two stacks of twigs, each "log" as thick as a tiny person is tall
	for stack = 0, 1 do
		local x = -9 + stack * 15
		for index = 1, 3 do
			local side = if index == 3 then 0 else index * 2.4 - 3.6
			local high = if index == 3 then 3.1 else 1.1
			limb(folder, at(x + side, high, -6), at(x + side, high, 6), 1.2, COLORS.Bark[stack + 2], WOOD)
		end
		Kit.Box(folder, CFrame.new(at(x, 1.2, 6.9)), Vector3.new(4.6, 0.5, 0.5), HEARTWOOD)
	end
	-- Their hut with a bark roof, a saw as long as the hut, and the fire they cook on
	Kit.Box(folder, base * CFrame.new(-1.5, 2, -15), Vector3.new(7, 4, 5.5), PLANK, WOOD)
	Kit.Box(
		folder,
		base * CFrame.new(-1.5, 4.9, -15) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(5.4, 5.4, 6.6),
		rgb(214, 102, 78),
		{ Name = "Roof" }
	)
	Kit.Box(folder, base * CFrame.new(-1.5, 1.2, -12.1), Vector3.new(1.4, 2.4, 0.3), rgb(96, 70, 56), { Name = "Door" })
	Kit.Box(
		folder,
		base * CFrame.new(7, 2.2, -14) * CFrame.Angles(0, 0.4, 0.5),
		Vector3.new(7.5, 1.1, 0.2),
		IRON,
		{ Name = "Saw", Material = Enum.Material.Metal }
	)
	Kit.Drum(folder, at(-1, -0.4, 13), 1.8, 0.9, rgb(138, 140, 134))
	local fire = Kit.Ball(folder, at(-1, 1.1, 13), 0.9, rgb(255, 170, 70), NEON)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 190, 110)
	light.Range = 26
	light.Brightness = 0.8
	light.Parent = fire
	Kit.Box(folder, CFrame.new(at(-1, 5, 13)), Vector3.new(1.6, 1.6, 1.6), rgb(244, 244, 240), {
		Name = "Smoke",
		Transparency = 0.5,
		Shape = Enum.PartType.Ball,
	})
end

return table.freeze(ElderScenes)
