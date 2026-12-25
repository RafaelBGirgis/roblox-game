--!strict
-- What stands at the deeds of the Red Steps (Config/Deeds/RedSteps), for everybody and always the same: as it is before
-- anybody did the deed. What the doer sees change is in client/Deeds/RedSteps, which finds these parts by their names.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local C = {
	Hollow = rgb(70, 38, 42),
	Coal = rgb(112, 100, 124),
	CoalShine = rgb(150, 136, 164),
	Ash = rgb(255, 214, 186),
	Warm = rgb(255, 190, 92),
	Bronze = rgb(255, 206, 110),
	Stone = rgb(255, 196, 150),
	Cloth = { rgb(66, 200, 196), rgb(255, 206, 84), rgb(255, 104, 92), rgb(255, 244, 222) },
}

local SET = "WorldRedSteps"
local FOLK = "WorldHomeFolk"

local function shown(name: string?, tint: Color3?): Models.Options
	return { Name = name, Tint = tint, Shadow = true }
end

local function hidden(name: string, tint: Color3?): Models.Options
	return { Name = name, Tint = tint, Transparency = 1 }
end

local function puff(folder: Folder, at: Vector3, radius: number, options: Models.Options)
	Models.Place(folder, SET, "Puff", CFrame.new(at) * CFrame.Angles(0, at.X + at.Y, 0), radius / 2, options)
end

local function footOf(step: Types.Step): Vector3
	return Field.At(step.X, step.Z)
end

-- A hole in the rock with a collar of stones, its iron lid leaning beside it and steam standing over it.
local function vent(folder: Folder, foot: Vector3, index: number, size: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	Models.Place(
		folder,
		SET,
		"Vent",
		CFrame.new(foot) * CFrame.Angles(0, turn, 0),
		Vector3.new(2.6, 1.2, 2.6) * size,
		shown()
	)
	-- Open: leaning on the collar's far side. Shut: flat on the hole
	local side = Vector3.new(math.cos(turn), 0, math.sin(turn))
	Models.Place(
		folder,
		SET,
		"Lid",
		CFrame.lookAt(foot + side * 15 * size + Vector3.new(0, 6.5 * size, 0), foot + Vector3.new(0, 30, 0))
			* CFrame.Angles(-math.pi / 2, 0, 0),
		size,
		shown(`LidOpen{index}`)
	)
	Models.Place(folder, SET, "Lid", CFrame.new(foot + Vector3.new(0, 3.4 * size, 0)), size, hidden(`LidShut{index}`))
	for cloud = 1, 3 do
		local lean = Vector3.new(dice.Range(-2, 2), 0, dice.Range(-2, 2)) * cloud
		puff(
			folder,
			foot + lean + Vector3.new(0, (3 + cloud * 10) * size, 0),
			(3 + cloud * 2.2) * size,
			{ Name = `Steam{index}_{cloud}`, Transparency = 0.25 + cloud * 0.08 }
		)
	end
end

-- The tiny people's washing next to the first vent: blown flat by the steam, hanging straight once it is quiet.
local function washing(folder: Folder, foot: Vector3)
	local from, to = foot + Vector3.new(-7, 0, 0), foot + Vector3.new(7, 0, 0)
	local high = Vector3.new(0, 6, 0)
	for _, post in { from, to } do
		Models.Place(folder, FOLK, "Pole", CFrame.new(post), Vector3.new(2, 0.78, 2), shown())
	end
	local rope = CFrame.new(from + high) * CFrame.Angles(0, 0, -math.pi / 2)
	Models.Place(folder, FOLK, "Pole", rope, Vector3.new(0.7, 14 / 8.2, 0.7))
	for cloth = 1, 2 do
		local at = CFrame.new(from:Lerp(to, cloth / 3) + high)
		local color = C.Cloth[cloth * 2 - 1]
		local size = Vector3.new(1.5, 3.2, 1)
		Models.Place(
			folder,
			FOLK,
			"Cloth",
			at * CFrame.Angles(1.05, 0, 0) * CFrame.new(0, -2.5, 0),
			size,
			shown(`WashBlown{cloth}`, color)
		)
		Models.Place(folder, FOLK, "Cloth", at * CFrame.new(0, -2.5, 0), size, hidden(`WashHang{cloth}`, color))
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
		Models.Place(
			folder,
			"WorldNature",
			"Rock",
			CFrame.new(heap + Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out))
				* CFrame.Angles(0, lump * 1.7, 0),
			Vector3.new(radius / 1.4, radius / 1.2, radius / 1.4),
			shown(nil, if lump % 2 == 0 then C.Coal else C.CoalShine)
		)
	end
	local top = CFrame.new(heap + Vector3.new(0, 7.5, 0))
	Models.Place(folder, "WorldNature", "Boulder", top, 0.62, shown("Lump", C.Coal))
	-- The cart that gave up under it
	local cart = Field.At(heap.X + 15, heap.Z + 8)
	local tipped = CFrame.new(cart + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0.5, 0.25)
	Models.Place(folder, "WorldHome", "Cart", tipped, 0.8, shown())

	local seat = footOf(deed.Steps[2])
	local way = Vector3.new(0.9, 0, 0.44).Unit -- from the bellows to the kiln
	local at = Field.At(seat.X + way.X * 38, seat.Z + way.Z * 38)
	local kilnFrame = CFrame.lookAt(at, at - way)
	Kit.Drum(folder, at - Vector3.new(0, 1, 0), 15, 13, C.Stone, { Name = "Solid", Collide = true, Transparency = 1 })
	Models.Place(folder, SET, "Kiln", kilnFrame, Vector3.new(2.5, 3, 2.5), shown())
	local mouth = kilnFrame * CFrame.new(0, 1, -18.2)
	Models.Place(folder, SET, "Embers_glow", mouth, 2.6, hidden("Fire"))
	-- Flames out of the chimney when it is lit
	Models.Place(folder, SET, "Embers_glow", kilnFrame * CFrame.new(0, 31, 0), 1.8, hidden("Glow"))
	for cloud = 1, 3 do
		local up = at + Vector3.new(cloud * 2.5 - 2, 32 + cloud * 9, cloud * 1.5)
		puff(folder, up, 3 + cloud * 1.8, hidden(`Smoke{cloud}`))
	end
	Models.Place(folder, "WorldNature", "Boulder", CFrame.new(at - way * 24), 0.62, hidden("KilnLump", C.Coal))

	-- The bellows: a board, a leather bag and a lid as wide as a golem's seat, the nozzle towards the kiln's door
	Models.Place(folder, SET, "Bellows", CFrame.new(seat - Vector3.new(0, 0.4, 0)), 1, shown())
	Models.Place(folder, SET, "Bag", CFrame.new(seat + Vector3.new(0, 1.2, 0)), 1, shown("BellowsBag"))
	Models.Place(folder, SET, "Bellows", CFrame.new(seat + Vector3.new(0, 7.2, 0)), 1, shown("BellowsTop"))
	local nozzle = CFrame.lookAt(seat + way * 16 + Vector3.new(0, 0.6, 0), at + Vector3.new(0, 0.6, 0))
	Models.Place(
		folder,
		"WorldNature",
		"Log",
		nozzle * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(1.3, 1.1, 1.1),
		shown(nil, C.Stone)
	)
end

-- A chalk line on the beach, a flag on each step above it (down until somebody comes by in time), a gong on top.
local function climb(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local start = footOf(deed.Steps[1])
	Models.Place(folder, SET, "Patch", CFrame.new(start), Vector3.new(0.19, 0.8, 2.2), shown("Chalk"))
	for _, side in { -1, 1 } do
		local post = CFrame.new(Field.At(start.X, start.Z + side * 28))
		Models.Place(folder, FOLK, "PinPole", post, Vector3.new(3, 0.7, 3), shown())
	end
	for flag = 1, 3 do
		local step = deed.Steps[flag + 1]
		local foot = Field.At(step.X + 15, step.Z - 11)
		Models.Place(folder, "WorldNature", "Rock", CFrame.new(foot), Vector3.new(3, 1.6, 3), shown(nil, C.Stone))
		Models.Place(folder, FOLK, "PinPole", CFrame.new(foot), Vector3.new(2.6, 2.9, 2.6), shown())
		local cloth = Models.Place(
			folder,
			SET,
			"Flag",
			CFrame.new(foot + Vector3.new(0, 8, 0.8)) * CFrame.Angles(0, math.pi, 0),
			1,
			shown(`Flag{flag}`, C.Cloth[flag])
		)
		cloth:SetAttribute("Rise", 21)
	end
	local top = footOf(deed.Steps[#deed.Steps])
	Models.Place(folder, SET, "Gong", CFrame.new(top), 1, shown("Gong"))
	local heart = CFrame.new(top + Vector3.new(0, 1.2, 0))
	Models.Place(folder, SET, "Lid", heart, Vector3.new(0.45, 0.4, 0.45), shown("GongHeart", C.Bronze))
	-- Light round its rim once it rang
	Kit.Drum(folder, top - Vector3.new(0, 0.3, 0), 14.5, 1.5, C.Warm, {
		Name = "GongRing",
		Material = Enum.Material.Neon,
		Transparency = 1,
	})
end

-- The charcoal rakers under their awning, the clamps that smoke beside it, the yard they cannot rake in this heat, and
-- a sun on a tall post that says why: all of it seen from the next step up.
local function shade(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = footOf(step)
	-- The raking yard: a round of ash in the red land, the golem's shadow on it when it stands there
	Models.Place(folder, SET, "Patch", CFrame.new(foot), Vector3.new(2.42, 0.4, 2.42), { Name = "Yard", Tint = C.Ash })
	Kit.Drum(folder, foot - Vector3.new(0, 0.15, 0), 24, 0.5, C.Hollow, { Name = "Shadow", Transparency = 1 })

	-- The awning, big enough to see and far too small for all of them
	local camp = Field.At(step.X + 25, step.Z + 14)
	Models.Place(folder, SET, "Camp", CFrame.lookAt(camp, foot), 1.15, shown())

	local pile = Field.At(step.X + 20, step.Z - 16)
	for lump = 1, 3 do
		local out = Vector3.new(math.cos(lump * 2.1), 0, math.sin(lump * 2.1)) * 2.4
		local frame = CFrame.new(pile + out) * CFrame.Angles(0, lump, 0)
		Models.Place(folder, "WorldNature", "Rock", frame, dice.Range(1.6, 2.1), shown(`Pile{lump}`, C.Coal))
	end

	-- Charcoal clamps behind the camp: mounds with glowing holes, each under its own thread of smoke
	for clamp, spot in { { 44, 22, 7 }, { 54, 6, 9 }, { 40, 38, 5.5 } } do
		local at = Field.At(step.X + spot[1], step.Z + spot[2])
		local size = spot[3]
		Models.Place(folder, SET, "Charcoal", CFrame.new(at) * CFrame.Angles(0, clamp * 2, 0), size / 6, shown())
		for cloud = 1, 2 do
			puff(
				folder,
				at + Vector3.new(cloud * 1.5 + clamp, size + cloud * size * 1.2, cloud),
				size * (0.24 + cloud * 0.16),
				{ Transparency = 0.2 + cloud * 0.15 }
			)
		end
	end

	-- The rows they rake once they have shade, in the golem's shadow; each raker walks from the awning to a row's end
	local folk = { "FolkA", "FolkB", "FolkC", "FolkD" }
	for row = 1, 4 do
		local middle = foot + Vector3.new(-13 + row * 5.2, 0, -9)
		Models.Place(folder, SET, "Patch", CFrame.new(middle), Vector3.new(0.12, 1.5, 0.84), hidden(`Row{row}`, C.Coal))
		local home = camp + Vector3.new(-6.5 + row * 2.6, 0, dice.Range(-2.5, 2.5))
		local go = (middle + Vector3.new(0, 0, 11.5)) - home
		local face = CFrame.lookAt(home, Vector3.new(foot.X, home.Y, foot.Z))
		Models.Place(folder, FOLK, folk[row], face, 3, shown(`Raker{row}`)):SetAttribute("Go", go)
	end

	-- The sun on its post, with rays: the start of the deed, seen from afar
	local post = Field.At(step.X + 36, step.Z - 6)
	Models.Place(folder, SET, "SunPost", CFrame.lookAt(post, Vector3.new(foot.X, post.Y, foot.Z)), 1, shown("Sun"))
end

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {
	RedStepsVents = vents,
	RedStepsKiln = kiln,
	RedStepsClimb = climb,
	RedStepsShade = shade,
}

return builders
