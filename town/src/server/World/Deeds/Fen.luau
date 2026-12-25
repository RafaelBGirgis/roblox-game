--!strict
-- What stands at the deeds of the Weeping Fen, for everybody: the dry rain bowl, the brickyard, four frogs of stone and
-- the herb pickers at the bank. Named parts are moved by client/Deeds/Fen on the screen of the player who does the deed.
-- Models of art/world/fen.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Config.Deeds.Types)
local Land = require(Shared.World.Land)
local Field = require(script.Parent.Parent.Field)
local Kit = require(script.Parent.Parent.Kit)

local Models = require(Shared.Models)

local rgb = Color3.fromRGB
local SET, NATURE = "WorldFen", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local CLAY = rgb(238, 140, 92)
local WATER = rgb(64, 204, 214)
local PALE = rgb(255, 244, 170)
local FROGS = { rgb(236, 255, 214), rgb(214, 255, 238), rgb(255, 255, 206), rgb(255, 255, 255) }
local LIDS = rgb(150, 200, 116)
local HATS = { rgb(255, 128, 148), rgb(255, 214, 84), rgb(178, 136, 240), rgb(255, 160, 80), rgb(120, 200, 240) }

local function ringOf(count: number, radius: number, turn: number?): { Vector3 }
	local list = {}
	for index = 1, count do
		local angle = (index / count) * math.pi * 2 + (turn or 0)
		table.insert(list, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return list
end

-- One of the set's round lumps, `radius` big, with its middle at `center`; it remembers where it rests
local function blob(
	parent: Instance,
	center: Vector3,
	radius: number,
	tint: Color3,
	name: string,
	unseen: boolean?
): BasePart
	local part = Models.Place(parent, SET, "Blob", CFrame.new(center), radius, {
		Name = name,
		Tint = tint,
		Transparency = if unseen then 1 else 0,
	})
	part:SetAttribute("Home", part.CFrame.Position)
	return part
end

-- A great clay bowl, empty: its water, three boats and the herbs around it wait for the rain.
local function bowl(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z) - Vector3.new(0, 1, 0)
	Models.Place(folder, SET, "Bowl", CFrame.new(foot), 1, { Shadow = true })
	local water = Kit.Drum(folder, foot + Vector3.new(0, 6.8, 0), 16.6, 1.4, WATER, {
		Name = "Water",
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
	})
	water:SetAttribute("Home", water.CFrame.Position)
	for index, offset in ringOf(3, 8, 0.6) do
		local turn = CFrame.new(foot + offset + Vector3.new(0, 7.8, 0)) * CFrame.Angles(0, dice.Range(0, 6), 0)
		Models.Place(folder, "WorldMarks", "Boat", turn, 1, {
			Name = `Boat{index}`,
			Tint = HATS[index]:Lerp(WHITE, 0.4),
			Transparency = 1,
		})
	end
	-- the herb beds that the bowl waters: small and pale until it is full
	for index, offset in ringOf(8, 27, 0.3) do
		local at = Field.At(foot.X + offset.X, foot.Z + offset.Z)
		local frame = CFrame.new(at) * CFrame.Angles(0, index * 1.7, 0)
		local herb = Models.Place(folder, NATURE, "Bush", frame, 0.55, { Name = `Herb{index}`, Tint = PALE })
		herb:SetAttribute("Home", herb.CFrame.Position)
		herb:SetAttribute("Small", herb.Size)
	end
end

-- The clay pit, and a drying floor with six lumps, the bricks they become, and a kiln.
local function bricks(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local pit, yard = deed.Steps[1], deed.Steps[2]
	local dug = Field.At(pit.X, pit.Z)
	Kit.Drum(folder, dug - Vector3.new(0, 0.7, 0), 13, 1, rgb(214, 132, 92), { Material = Enum.Material.Mud })
	Models.Place(folder, SET, "PoolRim", CFrame.new(dug), 1.25)
	for index, spot in { { -5, 2, 5.5 }, { 4, -3, 4.5 }, { 2, 5, 3.5 } } do
		blob(folder, dug + Vector3.new(spot[1], spot[3] * 0.4, spot[2]), spot[3], CLAY, `Clay{index}`)
	end
	Models.Place(folder, "WorldHome", "Signpost", CFrame.new(dug + Vector3.new(-11, 0, -9)), 0.9)

	-- the floor is thick, so that it lies level on ground that is not
	local floor = Field.At(yard.X, yard.Z) + Vector3.new(0, 1.8, 0)
	Models.Place(folder, SET, "YardFloor", CFrame.new(floor), 1)
	for index, offset in ringOf(6, 13, 0.4) do
		local at = floor + offset
		blob(folder, at + Vector3.new(0, 2.8, 0), 3.6, CLAY, `Lump{index}`)
		Models.Place(folder, SET, "Bricks", CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0), 1, {
			Name = `Brick{index}`,
			Transparency = 1,
		})
	end
	-- the kiln, north of the floor, round as a beehive; its mouth looks to the floor
	local kiln = Field.At(yard.X, yard.Z - 36) - Vector3.new(0, 0.5, 0)
	Models.Place(folder, SET, "Kiln", CFrame.new(kiln) * CFrame.Angles(0, math.pi, 0), 1, { Shadow = true })
	blob(folder, kiln + Vector3.new(0, 3.3, 7.8), 2.7, rgb(120, 66, 44), "Mouth")
	for index = 1, 3 do
		local at = kiln + Vector3.new(index * 1.6, 20 + index * 5, 0)
		blob(folder, at, 2 + index * 0.9, WHITE, `Smoke{index}`, true)
	end
end

-- One frog of stone, asleep, looking south over the water: body and head, the rest is what wakes. A folder of its own.
local function frog(parent: Folder, index: number, x: number, z: number, size: number)
	local folder = Kit.Folder(parent, `Frog{index}`)
	local foot = Field.At(x, z)
	local south = CFrame.new(foot) * CFrame.Angles(0, math.pi, 0)
	Models.Place(folder, SET, "FrogBody", south, size, { Name = "Body", Shadow = true, Tint = FROGS[index] })
	local head = Models.Place(folder, SET, "FrogHead", south, size, {
		Name = "Head",
		Shadow = true,
		Tint = FROGS[index],
	})
	head:SetAttribute("Home", head.CFrame.Position)
	blob(folder, foot + Vector3.new(0, 5, 5.6) * size, 2.6 * size, rgb(255, 246, 200), "Throat")
	-- the eyes are shut: the lids have the frog's colour until it wakes
	for _, side in { -1, 1 } do
		local at = foot + Vector3.new(side * 3, 11.8, 5) * size
		blob(folder, at, 1.55 * size, LIDS, if side < 0 then "EyeL" else "EyeR"):SetAttribute("Lid", LIDS)
	end
	Models.Place(folder, NATURE, "Lily", south * CFrame.new(0, 12.9 * size, 0), 0.8 * size, {
		Name = "Lily",
		Transparency = 1,
	})
end

local function frogs(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for index, step in deed.Steps do
		frog(folder, index, step.X, step.Z, 0.85 + index * 0.2)
	end
end

-- The two banks north of the step: the last land before the water, and a little way onto the land behind it.
local function banks(x: number, z: number): (Vector3, Vector3)
	local near: Vector3? = nil
	for out = 8, 240, 4 do
		local wet = Land.WaterAt(x, z - out) ~= nil
		if wet and near == nil then
			near = Field.At(x, z - out + 8)
		elseif not wet and near ~= nil then
			return near, Field.At(x, z - out - 8)
		end
	end
	return Field.At(x, z - 20), Field.At(x, z - 110)
end

-- Flags on both sides, five herb pickers who wait, and the planks they lay when somebody was their bridge.
local function ford(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local near, far = banks(step.X, step.Z)
	for _, bank in { near, far } do
		Models.Place(folder, "WorldHomeFolk", "Bunting", CFrame.new(bank), Vector3.new(0.75, 1.4, 1.4))
	end
	for index = 1, 5 do
		local home = Field.At(near.X + dice.Range(-5, 5), near.Z + 6 + index * 4.5)
		local away = Field.At(far.X + dice.Range(-5, 5), far.Z - 4 - index * 4.5)
		local body = Models.Place(folder, SET, "Picker", CFrame.new(home), 1, { Name = `Picker{index}` })
		local hat = Models.Place(folder, "WorldHomeFolk", "Hat", CFrame.new(home + Vector3.new(0, 2.9, 0)), 3.6, {
			Name = `Hat{index}`,
			Tint = HATS[index],
		})
		for _, item in { body, hat } do
			item:SetAttribute("Home", item.CFrame.Position)
			item:SetAttribute("Far", item.CFrame.Position + away - home)
		end
	end
	local level = math.max(near.Y, far.Y) + 1.5
	local long = (far - near).Magnitude / 3
	for index = 1, 3 do
		local at = near:Lerp(far, (index - 0.5) / 3)
		local frame = CFrame.new(at.X, level, at.Z)
		Models.Place(folder, SET, "Walkway", frame, Vector3.new(2.6, 1.6, long / 12), {
			Name = `Plank{index}`,
			Transparency = 1,
		})
	end
end

return {
	FenBowl = bowl,
	FenBricks = bricks,
	FenFrogs = frogs,
	FenFord = ford,
}
