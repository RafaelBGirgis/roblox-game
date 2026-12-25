--!strict
-- What stands on the Red Steps: pillars of layered rock, arches, doorways in the cliffs, cacti, cooking places, a bridge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RedCraft = require(script.Parent.RedCraft)

local rgb = Color3.fromRGB

local RedThings = {}

local Colors = {
	-- From the ground up, as the layers lie in every rock here
	Layers = {
		rgb(176, 88, 62),
		rgb(206, 116, 76),
		rgb(228, 150, 100),
		rgb(190, 98, 70),
		rgb(222, 134, 86),
		rgb(240, 178, 126),
		rgb(198, 106, 72),
	},
	Dark = rgb(116, 58, 50),
	Carved = rgb(236, 176, 126),
	Hollow = rgb(70, 38, 42),
	Warm = rgb(255, 190, 92),
	Ember = rgb(255, 112, 48),
	Cactus = { rgb(84, 150, 92), rgb(104, 168, 96), rgb(72, 136, 100) },
	Flowers = { rgb(255, 104, 150), rgb(255, 210, 82), rgb(255, 240, 232), rgb(246, 96, 84) },
	Dead = rgb(150, 122, 104),
	Wood = rgb(140, 92, 60),
	Rope = rgb(226, 204, 160),
	Pot = rgb(92, 74, 82),
	Clay = rgb(204, 112, 74),
	Cloth = { rgb(66, 168, 170), rgb(248, 196, 84), rgb(236, 92, 84), rgb(250, 238, 216), rgb(140, 104, 184) },
	Smoke = rgb(244, 236, 230),
}
RedThings.Colors = table.freeze(Colors)

local SET = "WorldRedSteps"
local SHADOW: Models.Options = { Shadow = true }

-- A hoodoo: a thin neck and a head like a mushroom. `radius` is its foot's. Returns its top.
function RedThings.Pillar(folder: Instance, foot: Vector3, height: number, radius: number, dice: Kit.Dice): Vector3
	-- Down to the lowest ground under it, so that its foot never shows over a slope; the model reaches 10 below its foot
	local low = foot.Y
	for step = 0, 5 do
		local angle = step * math.pi / 3
		low = math.min(low, Field.At(foot.X + math.cos(angle) * radius, foot.Z + math.sin(angle) * radius).Y)
	end
	local sink = math.max(0, math.min(foot.Y - low + 1, height * 0.5) - height / 6)
	local wide = math.min(radius / 11, height / 32)
	Models.Place(
		folder,
		SET,
		dice.Pick({ "HoodooA", "HoodooB", "HoodooC" }),
		CFrame.new(foot - Vector3.new(0, sink, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0),
		Vector3.new(wide, (height + sink) / 60, wide),
		SHADOW
	)
	local solid = Kit.Drum(folder, foot - Vector3.new(0, 4, 0), radius * 0.78, height + 2, Colors.Dark, {
		Name = "Rock",
		Collide = true,
		Transparency = 1,
	})
	solid:SetAttribute("Solid", true)
	return foot + Vector3.new(0, height, 0)
end

-- A boulder that only just stays up there
function RedThings.Balanced(folder: Instance, top: Vector3, size: number, dice: Kit.Dice)
	local frame = CFrame.new(top - Vector3.new(0, size * 0.04, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(folder, SET, "Balanced", frame, size / 10, SHADOW)
end

-- An arch along the frame's X. The opening is `wide` across and `high` up to its crown. `leaning`: the one with the fat tower
function RedThings.Arch(folder: Instance, base: CFrame, wide: number, high: number, thick: number, leaning: boolean?)
	local spring = high - wide / 2
	local lowest = 0
	for _, side in { -1, 1 } do
		-- Each leg goes down to the lowest ground under it, so that none hangs over a slope
		local reach = wide / 2 + thick * 0.72
		local low = 0
		for _, step in { { 0, 0 }, { thick, 0 }, { -thick, 0 }, { 0, thick }, { 0, -thick } } do
			local under = (base * CFrame.new(side * reach + step[1], 0, step[2])).Position
			low = math.min(low, Field.At(under.X, under.Z).Y - base.Position.Y)
		end
		lowest = math.min(lowest, low)
		local deep = 6 - low
		RedCraft.Solid(
			folder,
			base * CFrame.new(side * reach, (spring - deep) / 2, 0),
			Vector3.new(thick * 1.3, spring + deep, thick * 1.3),
			"Rock"
		)
		RedCraft.Solid(
			folder,
			base
				* CFrame.new(side * (wide * 0.36 + thick * 0.3), spring + wide * 0.32 + thick * 0.3, 0)
				* CFrame.Angles(0, 0, side * -0.8),
			Vector3.new(wide * 0.5, thick, thick),
			"Rock"
		)
	end
	RedCraft.Solid(folder, base * CFrame.new(0, high + thick * 0.5, 0), Vector3.new(wide * 0.5, thick, thick), "Rock")
	-- The model's legs reach 12 below its foot
	local sink = math.max(0, -lowest + 1 - high * 0.24)
	Models.Place(
		folder,
		SET,
		if leaning then "ArchB" else "ArchA",
		base * CFrame.new(0, -sink, 0),
		Vector3.new(wide / 40, (high + sink) / 50, thick / 11),
		SHADOW
	)
end

function RedThings.Cactus(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local base = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.05, 0.05), dice.Range(0, 6), dice.Range(-0.05, 0.05))
	Models.Place(folder, SET, "Cactus", base, height / 24, SHADOW)
end

function RedThings.DeadTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local frame = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0)
	Models.Place(folder, "WorldNature", "Dead", frame, height / 18, { Tint = rgb(255, 226, 190), Shadow = true })
end

-- A doorway carved in a cliff. `frame` stands at the cliff's foot and its -Z looks away from the rock.
function RedThings.Doorway(folder: Instance, frame: CFrame, height: number)
	Models.Place(folder, SET, "Doorway", frame, height / 17, SHADOW)
	RedCraft.Solid(
		folder,
		frame * CFrame.new(0, height * 0.42, height * 0.4),
		Vector3.new(0.9, 1.24, 0.9) * height,
		"Rock"
	)
end

-- Steps that go up a cliff in one flight, with a rail of lamps. Tiny people only.
function RedThings.Stairs(folder: Instance, foot: Vector3, head: Vector3)
	local flat = Vector3.new(head.X - foot.X, 0, head.Z - foot.Z)
	Models.Place(
		folder,
		SET,
		"Stairs",
		CFrame.lookAt(foot, foot + flat),
		Vector3.new(1, (head.Y - foot.Y) / 20, flat.Magnitude / 27),
		SHADOW
	)
end

-- A place where the tiny people cook: a pot over a fire, an awning, jars and a flag.
function RedThings.Camp(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	RedCraft.Shine(Models.Place(folder, SET, "Camp", frame, 1, SHADOW), Colors.Warm, 36, 1.4)
end

-- A bridge a golem can cross, over an arch of rock that a golem can wade under. The road goes along the frame's X.
function RedThings.Bridge(folder: Instance, west: Vector3, east: Vector3)
	local long = (east - west).Magnitude
	local mid = CFrame.lookAt((west + east) / 2, east) * CFrame.Angles(0, math.pi / 2, 0)
	Models.Place(folder, SET, "Bridge", mid, Vector3.new(long / 157.3, 1, 1), SHADOW)
	local pieces = 9
	for index = 1, pieces do
		local share = (index - 0.5) / pieces * 2 - 1
		local rise = 3.4 * (1 - share * share)
		-- Thin in the middle, thick where it grows out of the rock
		local thick = 11 + 30 * math.abs(share) ^ 2.4
		local piece = RedCraft.Solid(
			folder,
			mid * CFrame.new(share * long / 2, rise - thick / 2, 0) * CFrame.Angles(0, 0, -share * 0.09),
			Vector3.new(long / pieces + 3, thick, 38),
			"Rock"
		)
		if index == 1 or index == pieces then
			RedCraft.Light(piece, Colors.Warm, 50, 1.4)
		end
	end
end

return table.freeze(RedThings)
