--!strict
-- What stands at the deeds of the Red Steps (Config/Deeds/RedSteps), for everybody and always the same: as it is before
-- anybody did the deed. What the doer sees change is in client/Deeds/RedSteps, which finds these parts by their names.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	Rock = rgb(206, 116, 76),
	RockLight = rgb(240, 178, 126),
	RockDark = rgb(176, 88, 62),
	Hollow = rgb(70, 38, 42),
	Iron = rgb(92, 74, 82),
	IronLight = rgb(132, 112, 120),
	Coal = rgb(58, 54, 64),
	Ash = rgb(150, 122, 118),
	CoalShine = rgb(92, 88, 104),
	Steam = rgb(255, 250, 244),
	Ember = rgb(255, 112, 48),
	Warm = rgb(255, 190, 92),
	Wood = rgb(140, 92, 60),
	Leather = rgb(196, 110, 76),
	Rope = rgb(226, 204, 160),
	Chalk = rgb(255, 246, 232),
	Bronze = rgb(236, 172, 72),
	Brick = rgb(222, 134, 86),
	Skin = rgb(250, 214, 170),
	Cloth = { rgb(66, 168, 170), rgb(248, 196, 84), rgb(236, 92, 84), rgb(250, 238, 216) },
}

local STONE: Kit.Props = { Material = Enum.Material.Sandstone }
local SOLID: Kit.Props = { Name = "Rock", Material = Enum.Material.Sandstone, Collide = true, Shadow = true }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local METAL: Kit.Props = { Material = Enum.Material.Metal }

local function named(name: string, more: Kit.Props?): Kit.Props
	local props: Kit.Props = if more then table.clone(more) else {}
	props.Name = name
	return props
end

local function hidden(name: string, more: Kit.Props?): Kit.Props
	local props = named(name, more)
	props.Transparency = 1
	return props
end

local function footOf(step: Types.Step): Vector3
	return Field.At(step.X, step.Z)
end

-- A hole in the rock with a collar of stones, its iron lid leaning beside it and steam standing over it.
local function vent(folder: Folder, foot: Vector3, index: number, size: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	Kit.Drum(folder, foot - Vector3.new(0, 1.2, 0), 13 * size, 3.4, C.RockLight, STONE)
	Kit.Drum(folder, foot - Vector3.new(0, 1.2, 0), 8.5 * size, 3.8, C.Hollow)
	for stone = 1, 3 do
		local angle = turn + stone * 2.1 + dice.Range(-0.3, 0.3)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 13.5 * size
		Kit.Ball(folder, foot + out + Vector3.new(0, 0.6, 0), dice.Range(2.6, 3.8) * size, C.Rock, STONE)
	end
	-- Open: leaning on the collar's far side. Shut: flat on the hole, with a knob
	local side = Vector3.new(math.cos(turn), 0, math.sin(turn))
	Kit.Disc(
		folder,
		CFrame.lookAt(foot + side * 15 * size + Vector3.new(0, 6.5 * size, 0), foot + Vector3.new(0, 30, 0))
			* CFrame.Angles(-math.pi / 2, 0, 0),
		10 * size,
		1.8,
		C.Iron,
		named(`LidOpen{index}`, METAL)
	)
	Kit.Drum(folder, foot + Vector3.new(0, 2.2, 0), 10 * size, 1.8, C.Iron, hidden(`LidShut{index}`, METAL))
	Kit.Ball(folder, foot + Vector3.new(0, 4.6, 0), 2.4 * size, C.IronLight, hidden(`LidKnob{index}`, METAL))
	for puff = 1, 3 do
		local lean = Vector3.new(dice.Range(-2, 2), 0, dice.Range(-2, 2)) * puff
		Kit.Ball(
			folder,
			foot + lean + Vector3.new(0, (3 + puff * 10) * size, 0),
			(3 + puff * 2.2) * size,
			C.Steam,
			{ Name = `Steam{index}_{puff}`, Transparency = 0.25 + puff * 0.08 }
		)
	end
end

-- The tiny people's washing next to the first vent: blown flat by the steam, hanging straight once it is quiet.
local function washing(folder: Folder, foot: Vector3)
	local from, to = foot + Vector3.new(-7, 0, 0), foot + Vector3.new(7, 0, 0)
	local high = Vector3.new(0, 6, 0)
	Kit.Beam(folder, from, from + high, 0.7, C.Wood, WOOD)
	Kit.Beam(folder, to, to + high, 0.7, C.Wood, WOOD)
	Kit.Beam(folder, from + high, to + high, 0.3, C.Rope)
	for cloth = 1, 2 do
		local at = from:Lerp(to, cloth / 3) + high
		local color = C.Cloth[cloth * 2 - 1]
		Kit.Box(
			folder,
			CFrame.new(at) * CFrame.Angles(1.05, 0, 0) * CFrame.new(0, -2.6, 0),
			Vector3.new(4, 5.2, 0.4),
			color,
			named(`WashBlown{cloth}`)
		)
		Kit.Box(
			folder,
			CFrame.new(at + Vector3.new(0, -2, 0)),
			Vector3.new(3.4, 4, 0.3),
			color,
			hidden(`WashHang{cloth}`)
		)
	end
end

local function vents(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index, step in deed.Steps do
		vent(folder, footOf(step), index, if index == #deed.Steps then 1.25 else 1, dice)
	end
	local first = deed.Steps[1]
	washing(folder, Field.At(first.X - 6, first.Z + 27))
end

-- The heap with the one lump too big for the cart; then the kiln, cold, and the bellows a golem sits on.
local function kiln(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local heap = footOf(deed.Steps[1])
	for lump = 1, 6 do
		local angle = lump * 1.05 + dice.Range(-0.2, 0.2)
		local out = if lump == 6 then 0 else dice.Range(7, 10)
		local radius = if lump == 6 then 6 else dice.Range(3.6, 5.2)
		Kit.Ball(
			folder,
			heap + Vector3.new(math.cos(angle) * out, radius * 0.6, math.sin(angle) * out),
			radius,
			if lump % 2 == 0 then C.Coal else C.CoalShine
		)
	end
	Kit.Ball(folder, heap + Vector3.new(0, 12.5, 0), 6.5, C.Coal, named("Lump", { Shadow = true }))
	-- The cart that gave up under it
	local cart = Field.At(heap.X + 15, heap.Z + 8)
	Kit.Box(
		folder,
		CFrame.new(cart + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0.5, 0.25),
		Vector3.new(5, 1.6, 3.2),
		C.Wood,
		WOOD
	)
	Kit.Disc(folder, CFrame.new(cart + Vector3.new(1, 0.4, 2.2)) * CFrame.Angles(0.2, 0, 0), 1.4, 0.5, C.Rope)
	Kit.Disc(folder, CFrame.new(cart + Vector3.new(-3.4, 0.2, -1.8)), 1.4, 0.5, C.Rope)

	local seat = footOf(deed.Steps[2])
	local way = Vector3.new(0.9, 0, 0.44).Unit -- from the bellows to the kiln
	local at = Field.At(seat.X + way.X * 38, seat.Z + way.Z * 38)
	Kit.Drum(folder, at - Vector3.new(0, 1, 0), 15, 13, C.Brick, SOLID)
	Kit.Ball(folder, at + Vector3.new(0, 11, 0), 15, C.RockLight, named("Dome", STONE))
	Kit.Drum(folder, at + Vector3.new(0, 5, 0), 15.5, 2, C.RockDark, STONE)
	Kit.Drum(folder, at + Vector3.new(0, 22, 0), 4.5, 10, C.RockDark, STONE)
	Kit.Drum(folder, at + Vector3.new(0, 31, 0), 5.5, 2, C.Rock, STONE)
	local door = at - way * 13.5 + Vector3.new(0, 4, 0)
	Kit.Ball(folder, door, 5.5, C.Hollow)
	Kit.Ball(folder, door - way * 0.6, 4.4, C.Ember, hidden("Fire", { Material = Enum.Material.Neon }))
	Kit.Drum(folder, at + Vector3.new(0, 11.5, 0), 15.3, 1.2, C.Warm, hidden("Glow", { Material = Enum.Material.Neon }))
	for puff = 1, 3 do
		Kit.Ball(
			folder,
			at + Vector3.new(puff * 2.5 - 2, 30 + puff * 9, puff * 1.5),
			3 + puff * 1.8,
			C.Steam,
			hidden(`Smoke{puff}`)
		)
	end
	Kit.Ball(folder, at - way * 22 + Vector3.new(0, 5.5, 0), 6.5, C.Coal, hidden("KilnLump"))

	-- The bellows: a board, a leather bag and a lid as wide as a golem's seat, the nozzle towards the kiln's door
	Kit.Drum(folder, seat - Vector3.new(0, 0.4, 0), 12, 1.6, C.Wood, WOOD)
	Kit.Drum(folder, seat + Vector3.new(0, 1.2, 0), 10.5, 6, C.Leather, named("BellowsBag"))
	Kit.Drum(folder, seat + Vector3.new(0, 7.2, 0), 12, 1.6, C.Wood, named("BellowsTop", WOOD))
	Kit.Beam(folder, seat + way * 10 + Vector3.new(0, 2.4, 0), at - way * 15 + Vector3.new(0, 3, 0), 2.4, C.Iron, METAL)
end

-- A chalk line on the beach, a flag on each step above it (down until somebody comes by in time), a gong on top.
local function climb(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local start = footOf(deed.Steps[1])
	Kit.Box(folder, CFrame.new(start + Vector3.new(0, 0.25, 0)), Vector3.new(4, 0.5, 52), C.Chalk)
	for _, side in { -1, 1 } do
		local post = Field.At(start.X, start.Z + side * 28)
		Kit.Drum(folder, post, 1.6, 6, C.Cloth[3])
		Kit.Ball(folder, post + Vector3.new(0, 7, 0), 2.2, C.Chalk)
	end
	for flag = 1, 3 do
		local step = deed.Steps[flag + 1]
		local foot = Field.At(step.X + 15, step.Z - 11)
		Kit.Drum(folder, foot - Vector3.new(0, 1, 0), 5, 3, C.RockLight, STONE)
		Kit.Beam(folder, foot, foot + Vector3.new(0, 34, 0), 1.8, C.Chalk)
		Kit.Ball(folder, foot + Vector3.new(0, 35, 0), 2.4, C.Bronze, METAL)
		local cloth = Kit.Box(
			folder,
			CFrame.new(foot + Vector3.new(0, 8, 8.4)),
			Vector3.new(0.7, 9, 15),
			C.Cloth[flag],
			named(`Flag{flag}`)
		)
		cloth:SetAttribute("Rise", 21)
	end
	local top = footOf(deed.Steps[#deed.Steps])
	Kit.Drum(folder, top - Vector3.new(0, 0.6, 0), 16, 1.4, C.RockDark, STONE)
	Kit.Drum(folder, top - Vector3.new(0, 0.4, 0), 13.5, 1.8, C.Bronze, named("Gong", METAL))
	Kit.Drum(folder, top - Vector3.new(0, 0.2, 0), 5, 2, C.Warm, named("GongHeart", METAL))
	Kit.Drum(
		folder,
		top - Vector3.new(0, 0.3, 0),
		14.5,
		1.75,
		C.Warm,
		hidden("GongRing", { Material = Enum.Material.Neon })
	)
end

-- The charcoal rakers under their awning, the clamps that smoke beside it, the yard they cannot rake in this heat, and
-- a sun on a tall post that says why: all of it seen from the next step up.
local function shade(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = footOf(step)
	-- The raking yard: a round of ash in the red land, the golem's shadow on it when it stands there
	Kit.Drum(folder, foot - Vector3.new(0, 0.5, 0), 29, 0.6, C.Ash, STONE)
	Kit.Drum(folder, foot - Vector3.new(0, 0.2, 0), 24, 0.5, C.Hollow, hidden("Shadow"))

	-- The awning: three stripes on four poles, big enough to see and far too small for all of them
	local camp = Field.At(step.X + 25, step.Z + 14)
	for _, corner in { { -8, -5 }, { 8, -5 }, { -8, 5 }, { 8, 5 } } do
		local post = camp + Vector3.new(corner[1], 0, corner[2])
		Kit.Beam(folder, post, post + Vector3.new(0, 8.4, 0), 0.8, C.Wood, WOOD)
	end
	for stripe = -1, 1 do
		Kit.Box(
			folder,
			CFrame.new(camp + Vector3.new(stripe * 6, 8.8, 0)) * CFrame.Angles(0, 0, stripe * 0.12),
			Vector3.new(6.2, 0.7, 13),
			C.Cloth[stripe + 2]
		)
	end
	Kit.Ball(folder, camp + Vector3.new(11, 1.6, 3), 1.8, C.Cloth[1]) -- the water jar

	local pile = Field.At(step.X + 20, step.Z - 16)
	for lump = 1, 3 do
		local out = Vector3.new(math.cos(lump * 2.1), 0, math.sin(lump * 2.1)) * 2.4
		Kit.Ball(folder, pile + out + Vector3.new(0, 1.4, 0), dice.Range(2.4, 3.2), C.Coal, named(`Pile{lump}`))
	end

	-- Charcoal clamps behind the camp: dark mounds with a glowing hole, each under its own thread of smoke
	for clamp, spot in { { 44, 22, 7 }, { 54, 6, 9 }, { 40, 38, 5.5 } } do
		local at = Field.At(step.X + spot[1], step.Z + spot[2])
		local size = spot[3]
		Kit.Ball(folder, at - Vector3.new(0, size * 0.25, 0), size, C.Coal)
		Kit.Drum(folder, at - Vector3.new(0, 0.4, 0), size * 1.25, 1, C.RockDark, STONE)
		Kit.Ball(folder, at + Vector3.new(0, size * 0.72, 0), size * 0.22, C.Ember, { Material = Enum.Material.Neon })
		for puff = 1, 2 do
			Kit.Ball(
				folder,
				at + Vector3.new(puff * 1.5 + clamp, size + puff * size * 1.3, puff),
				size * (0.2 + puff * 0.16),
				C.Steam,
				{ Transparency = 0.2 + puff * 0.15 }
			)
		end
	end

	-- The rows they rake once they have shade, in the golem's shadow; each raker walks from the awning to a row's end
	for row = 1, 4 do
		local middle = foot + Vector3.new(-13 + row * 5.2, 0.35, -9)
		Kit.Box(folder, CFrame.new(middle), Vector3.new(2.6, 0.7, 20), C.Coal, hidden(`Row{row}`))
		local home = camp + Vector3.new(-6.5 + row * 2.6, 0, dice.Range(-2.5, 2.5))
		local go = (middle + Vector3.new(0, -0.35, 11.5)) - home
		local body = Kit.Drum(folder, home, 0.75, 1.7, C.Cloth[(row - 1) % 3 + 1], named(`Raker{row}`))
		local head = Kit.Ball(folder, home + Vector3.new(0, 2.3, 0), 0.75, C.Skin, named(`RakerHead{row}`))
		body:SetAttribute("Go", go)
		head:SetAttribute("Go", go)
	end

	-- The sun on its post, with rays: the start of the deed, seen from afar
	local post = Field.At(step.X + 36, step.Z - 6)
	local sun = post + Vector3.new(0, 46, 0)
	Kit.Drum(folder, post - Vector3.new(0, 1, 0), 5, 3, C.RockLight, STONE)
	Kit.Beam(folder, post, post + Vector3.new(0, 40, 0), 2, C.Wood, WOOD)
	Kit.Ball(folder, sun, 7, C.Warm, named("Sun", { Material = Enum.Material.Neon }))
	for ray = 0, 3 do
		local way = Vector3.new(math.cos(ray * math.pi / 4), math.sin(ray * math.pi / 4), 0) * 12.5
		Kit.Beam(folder, sun - way, sun + way, 1.3, C.Bronze, { Material = Enum.Material.Neon })
	end
end

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {
	RedStepsVents = vents,
	RedStepsKiln = kiln,
	RedStepsClimb = climb,
	RedStepsShade = shade,
}

return builders
