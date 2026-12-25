--!strict
-- What stands at the deeds of the Red Steps (Config/Deeds/RedSteps), for everybody and always the same: as it is before
-- anybody did the deed. What the doer sees change is in client/Deeds/RedSteps, which finds these parts by their names.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

local rgb = Color3.fromRGB
local SET, FOLK, PEOPLE, NATURE = "WorldRedSteps", "WorldRedStepsFolk", "WorldHomeFolk", "WorldNature"
local COAL = { rgb(92, 84, 96), rgb(112, 102, 116) }
local HOLLOW = rgb(70, 38, 42)
local TRODDEN = rgb(236, 190, 146)
local CLOTHES = { rgb(172, 92, 66), rgb(98, 122, 136), rgb(198, 154, 82), rgb(150, 116, 88) }
local HEAD_CLOTH = { rgb(236, 217, 180), rgb(140, 72, 56), rgb(232, 220, 196) }
local SKINS = { rgb(214, 162, 122), rgb(152, 106, 78), rgb(182, 124, 86) }

local function shown(name: string?, tint: Color3?): Models.Options
	return { Name = name, Tint = tint, Shadow = true }
end

local function hidden(name: string, tint: Color3?): Models.Options
	return { Name = name, Tint = tint, Transparency = 1 }
end

local function footOf(step: Types.Step): Vector3
	return Field.At(step.X, step.Z)
end

local function puff(folder: Folder, at: Vector3, radius: number, options: Models.Options)
	Models.Place(folder, SET, "Puff", CFrame.new(at) * CFrame.Angles(0, at.X + at.Y, 0), radius / 2, options)
end

-- One of the small people, 2.5 tall: body, head and head cloth. The body is what comes back.
local function person(folder: Instance, frame: CFrame, index: number, name: string?): BasePart
	local scale = 2.5 / 1.6
	local kinds = { "FolkA", "FolkB", "FolkC", "FolkD" }
	local body = Models.Place(folder, PEOPLE, kinds[index % 4 + 1], frame, scale, {
		Name = name,
		Tint = CLOTHES[index % #CLOTHES + 1],
	})
	local head = frame * CFrame.new(0, 1.25 * scale, 0)
	Models.Place(folder, PEOPLE, "Head", head, scale, { Tint = SKINS[index % #SKINS + 1] })
	Models.Place(folder, FOLK, "HeadScarf", head, scale, { Tint = HEAD_CLOTH[index % #HEAD_CLOTH + 1] })
	return body
end

local function facing(x: number, z: number, to: Vector3): CFrame
	local at = Field.At(x, z)
	return CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z))
end

-- A collar of cracked rock round a shaft, closed by a fallen slab; the pieces and the smoke are there unseen.
local function vents(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index, step in deed.Steps do
		local foot = footOf(step)
		local size = if index == #deed.Steps then 1.35 else 1.05
		local turn = CFrame.Angles(0, dice.Range(0, 6), 0)
		Models.Place(folder, SET, "SmokeHole", CFrame.new(foot) * turn, size, shown())
		local over = CFrame.new(foot + Vector3.new(0, 3.2 * size, 0)) * turn * CFrame.Angles(0.06, 0, 0.05)
		Models.Place(folder, SET, "Slab", over, size, shown(`Slab{index}`))
		for piece = 1, 3 do
			local way = turn * CFrame.Angles(0, piece * 2.1, 0)
			local lies = CFrame.new(foot) * way * CFrame.new(0, 0.2, -17 * size) * CFrame.Angles(0.15, piece, 0)
			Models.Place(folder, SET, "Shard", lies, size, hidden(`Shard{index}_{piece}`))
		end
		for cloud = 1, 3 do
			local lean = Vector3.new(cloud * 2.2, 0, -cloud * 1.2)
			local at = foot + lean + Vector3.new(0, (1 + cloud * 9) * size, 0)
			puff(folder, at, (2.6 + cloud * 2) * size, hidden(`Smoke{index}_{cloud}`))
		end
	end
	local first = deed.Steps[1]
	person(folder, facing(first.X + 30, first.Z + 12, footOf(first)), 1)
end

-- The great block at the foot of the cliff, with the cart that broke under it; at the smelter the bellows a golem sits on.
local function kiln(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local heap = footOf(deed.Steps[1])
	for lump = 1, 6 do
		local angle = lump * 1.05 + dice.Range(-0.2, 0.2)
		local out = dice.Range(8, 13)
		local at = Field.At(heap.X + math.cos(angle) * out, heap.Z + math.sin(angle) * out)
		local frame = CFrame.new(at) * CFrame.Angles(0, lump * 1.7, 0)
		Models.Place(folder, NATURE, "Rock", frame, dice.Range(1, 2), shown(nil, COAL[lump % 2 + 1]))
	end
	Models.Place(folder, NATURE, "Boulder", CFrame.new(heap - Vector3.new(0, 0.6, 0)), 0.62, shown("Lump", COAL[1]))
	local cart = Field.At(heap.X + 20, heap.Z + 6)
	Models.Place(folder, "WorldHome", "Cart", CFrame.new(cart) * CFrame.Angles(0, 0.5, 0.25), 0.8, shown())
	person(folder, facing(heap.X + 22, heap.Z - 5, heap), 2)

	local seat = footOf(deed.Steps[2])
	local mouth = Vector3.new(-1007, seat.Y, 2541)
	local way = (mouth - seat).Unit
	Models.Place(folder, SET, "Bellows", CFrame.new(seat - Vector3.new(0, 0.4, 0)), 1, shown())
	Models.Place(folder, SET, "Bag", CFrame.new(seat + Vector3.new(0, 1.2, 0)), 1, shown("BellowsBag"))
	Models.Place(folder, SET, "Bellows", CFrame.new(seat + Vector3.new(0, 7.2, 0)), 1, shown("BellowsTop"))
	local pipe = CFrame.lookAt(seat + way * 15 + Vector3.new(0, 1, 0), mouth + Vector3.new(0, 1, 0))
	Models.Place(folder, NATURE, "Log", pipe * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(1.1, 0.7, 0.8), shown())
	Models.Place(folder, NATURE, "Boulder", CFrame.new(-990, seat.Y - 0.4, 2545), 0.62, hidden("SmelterLump", COAL[1]))
	Models.Place(folder, SET, "Flame_glow", CFrame.new(-1012, seat.Y + 25, 2532), 1.1, hidden("Fire"))
	for cloud = 1, 3 do
		local at = Vector3.new(-1012 + cloud * 3, seat.Y + 28 + cloud * 9, 2532 - cloud * 2)
		puff(folder, at, 2.6 + cloud * 1.8, hidden(`Smoke{cloud}`))
	end
end

-- A small fire that never goes out at the Ember's feet; three stone bowls up the road, dark, each on its own rock.
local function climb(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local start = footOf(deed.Steps[1])
	Models.Place(folder, SET, "FireBowl", CFrame.new(start), 0.8, shown())
	Models.Place(folder, SET, "Flame_glow", CFrame.new(start + Vector3.new(0, 5.8, 0)), 0.7, { Name = "Source" })
	person(folder, facing(start.X + 9, start.Z + 6, start), 3)
	for bowl = 1, 3 do
		local step = deed.Steps[bowl + 1]
		local foot = Field.At(step.X, step.Z)
		local size = if bowl == 3 then 2 else 1.6
		Models.Place(folder, SET, "FireBowl", CFrame.new(foot) * CFrame.Angles(0, bowl, 0), size, shown())
		Models.Place(
			folder,
			SET,
			"Flame_glow",
			CFrame.new(foot + Vector3.new(0, 7.4 * size, 0)) * CFrame.Angles(0, bowl, 0),
			size * 1.15,
			hidden(`Flame{bowl}`)
		)
	end
end

-- The brickyard: rows of fresh bricks on trodden ground, the clay heap, pots of water and the four who work there.
local function shade(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local foot = footOf(deed.Steps[1])
	Models.Place(folder, SET, "Patch", CFrame.new(foot), Vector3.new(2.1, 0.35, 1.9), { Name = "Yard", Tint = TRODDEN })
	Kit.Drum(folder, foot - Vector3.new(0, 0.15, 0), 21, 0.5, HOLLOW, { Name = "Shadow", Transparency = 1 })
	for row = -1, 1 do
		for pile = -1, 1 do
			local at = CFrame.new(foot + Vector3.new(pile * 10.5, 0.2, row * 7)) * CFrame.Angles(0, 0.04 * pile, 0)
			Models.Place(folder, FOLK, "Bricks", at, Vector3.new(1.1, 1, 1), shown())
		end
	end
	local heap = Field.At(foot.X - 27, foot.Z - 12)
	Models.Place(
		folder,
		NATURE,
		"BigRock",
		CFrame.new(heap),
		Vector3.new(0.8, 0.6, 0.9),
		shown(nil, rgb(236, 142, 100))
	)
	Models.Place(folder, SET, "Pots", facing(foot.X - 20, foot.Z + 20, foot), 0.7, shown())
	-- They wait at the edge, and walk in under the golem's shadow to turn the bricks
	for worker = 1, 4 do
		local home = Field.At(foot.X - 26 + worker * 2.4, foot.Z + 2 + worker * 3)
		local goal = foot + Vector3.new(-13 + worker * 5.4, 0.2, if worker % 2 == 0 then 3.5 else -3.5)
		local frame = CFrame.lookAt(home, Vector3.new(foot.X, home.Y, foot.Z))
		local who = Kit.Folder(folder, `Worker{worker}`)
		person(who, frame, worker)
		who:SetAttribute("Go", goal - home)
	end
end

local builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {
	RedStepsVents = vents,
	RedStepsKiln = kiln,
	RedStepsClimb = climb,
	RedStepsShade = shade,
}

return builders
