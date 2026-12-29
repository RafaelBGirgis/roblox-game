--!strict
-- What stands at the deeds of the Weeping Fen, for everybody: the giants' bowl among dry herb beds, the old clay pit and the
-- pressing floor of the yard, four stones that listen, and the pickers at the river. Beside each stands a dark rune. Named
-- parts are moved and lit by client/Deeds/Fen on the screen of the player who does the deed. Models of art/world/fen.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local World = script.Parent.Parent
local FenThings = require(World.Places.FenThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(Shared.World.Land)
local Models = require(Shared.Models)
local Types = require(Shared.Config.Deeds.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local SET, NATURE, FOLK = "WorldFen", "WorldNature", "WorldHomeFolk"
local SURFACE = WorldConfig.WaterLevel
local CLAY = rgb(150, 98, 72)
local WATER = rgb(96, 158, 160)
local PALE = rgb(226, 204, 140)
local CLOTHES = { rgb(122, 79, 56), rgb(93, 107, 72), rgb(86, 104, 122), rgb(140, 112, 72), rgb(104, 92, 84) }

local function ringOf(count: number, radius: number, turn: number?): { Vector3 }
	local list = {}
	for index = 1, count do
		local angle = (index / count) * math.pi * 2 + (turn or 0)
		table.insert(list, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return list
end

-- Where a part rests, for the client that moves it
local function remember(part: BasePart): BasePart
	part:SetAttribute("Home", part.CFrame.Position)
	return part
end

-- The giants' bowl: dry until somebody stands at it dripping. The herbs round it are waiting too.
local function bowl(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z) - Vector3.new(0, 0.4, 0)
	Models.Place(folder, SET, "Bowl", CFrame.new(foot), 1, { Shadow = true })
	remember(Kit.Drum(folder, foot + Vector3.new(0, 4.5, 0), 13.8, 0.7, WATER, {
		Name = "Water",
		Material = Enum.Material.Glass,
		Transparency = 1,
	}))
	for index, offset in ringOf(8, 25, 0.3) do
		local at = Field.At(foot.X + offset.X, foot.Z + offset.Z)
		local frame = CFrame.new(at) * CFrame.Angles(0, index * 1.7, 0)
		local kind = if index % 2 == 0 then "Fern" else "Lavender"
		local herb =
			Models.Place(folder, NATURE, kind, frame, dice.Range(1.4, 1.8), { Name = `Herb{index}`, Tint = PALE })
		remember(herb)
		herb:SetAttribute("Small", herb.Size)
	end
	FenThings.Listener(folder, FenThings.Facing(foot.X + 25, foot.Z - 13, foot.X, foot.Z - 60, -0.4), 0.85)
end

-- The pit they gave up, and the pressing floor at the pool: six lumps on boards, and the bricks they become
local function bricks(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local pit, yard = deed.Steps[1], deed.Steps[2]
	local dug = Field.At(pit.X, pit.Z)
	Kit.Drum(folder, dug - Vector3.new(0, 1.4, 0), 15, 1.7, CLAY, { Name = "Pit", Material = Enum.Material.Mud })
	for index, spot in { { -6, 2, 5 }, { 5, -4, 4 }, { 3, 6, 3 }, { -2, -8, 2.4 } } do
		local frame = CFrame.new(dug + Vector3.new(spot[1], 0, spot[2])) * CFrame.Angles(0, index * 2, 0)
		Models.Place(folder, SET, "ClayLump", frame, spot[3], { Shadow = true })
	end
	for index, offset in ringOf(7, 17, 0.5) do
		local at = Field.At(dug.X + offset.X, dug.Z + offset.Z) - Vector3.new(0, 0.7, 0)
		local frame = CFrame.new(at) * CFrame.Angles(0, index * 1.9, 0)
		Models.Place(
			folder,
			NATURE,
			if index % 3 == 0 then "Boulder" else "Rock",
			frame,
			if index % 3 == 0 then 0.35 else 1.5
		)
	end
	FenThings.Listener(folder, FenThings.Facing(dug.X + 14, dug.Z - 20, dug.X, dug.Z + 30, -0.4), 0.8, "PitRune")

	local middle = Field.At(yard.X, yard.Z)
	for index, offset in ringOf(6, 9.5, 0.4) do
		local at = Field.At(middle.X + offset.X, middle.Z + offset.Z)
		local frame = CFrame.new(at.X, math.max(at.Y, SURFACE + 0.6), at.Z) * CFrame.Angles(0, index * 1.05, 0)
		remember(Models.Place(folder, SET, "ClayLump", frame, 2.7, { Name = `Lump{index}`, Shadow = true }))
		Models.Place(folder, SET, "Bricks", frame, 1.25, { Name = `Brick{index}`, Transparency = 1 })
	end
	FenThings.Listener(folder, FenThings.Facing(yard.X + 10, yard.Z + 31, yard.X - 40, yard.Z + 20, -0.4), 0.7)
end

-- One of the four: each taller than the last, all looking over the river to the south
local function listeners(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for index, step in deed.Steps do
		local stone = Kit.Folder(folder, `Stone{index}`)
		local size = 0.9 + index * 0.2
		FenThings.Listener(stone, FenThings.Facing(step.X, step.Z, step.X, step.Z + 60, -0.6), size)
		for _, offset in ringOf(3, 9 + index * 1.6, index) do
			local at = Field.At(step.X + offset.X, step.Z + offset.Z) - Vector3.new(0, 0.5, 0)
			Models.Place(stone, NATURE, "Rock", CFrame.new(at) * CFrame.Angles(0, offset.X, 0), 1.5)
		end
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

-- What the flood left of a crossing, five herb pickers who wait, and the planks they lay when somebody was their bridge.
local function ford(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local near, far = banks(step.X, step.Z)
	local level = SURFACE + 3
	for _, bank in { { near, far }, { far, near } } do
		local at = Vector3.new(bank[1].X, level, bank[1].Z)
		local frame = CFrame.lookAt(at, Vector3.new(bank[2].X, level, bank[2].Z))
		Models.Place(folder, SET, "Walk", frame, 1.2)
	end
	for index = 1, 5 do
		local home = Field.At(near.X + dice.Range(-5, 5), near.Z + 6 + index * 4)
		local away = Field.At(far.X + dice.Range(-5, 5), far.Z - 4 - index * 4)
		local frame = CFrame.lookAt(home, Vector3.new(far.X, home.Y, far.Z))
		local body = Models.Place(folder, FOLK, if index % 2 == 0 then "FolkA" else "FolkB", frame, 2, {
			Name = `Picker{index}`,
			Tint = CLOTHES[index],
		})
		local head = Models.Place(folder, "WorldFenFolk", "Hood", frame * CFrame.new(0, 2.5, 0), 2, {
			Name = `Hood{index}`,
			Tint = CLOTHES[index]:Lerp(Color3.new(1, 1, 1), 0.12),
		})
		for _, item in { body, head } do
			remember(item):SetAttribute("Far", item.CFrame.Position + away - home)
		end
	end
	for _, spot in { { 7, 5 }, { -8, 8 } } do
		local at = Field.At(near.X + spot[1], near.Z + spot[2] + 4)
		Models.Place(folder, "WorldHome", "Basket", CFrame.new(at), 0.6)
	end
	local start = near:Lerp(far, 0.06)
	local count = math.max(1, math.round((far - near).Magnitude * 0.88 / 14))
	local way = Vector3.new(far.X - near.X, 0, far.Z - near.Z).Unit
	for index = 1, 6 do
		local at = Vector3.new(start.X, level, start.Z) + way * (math.min(index, count) - 1) * 14
		Models.Place(folder, SET, "Walk", CFrame.lookAt(at, at + way), Vector3.new(1.2, 1.2, 14 / 12), {
			Name = `Plank{index}`,
			Transparency = 1,
		})
	end
	FenThings.Listener(folder, FenThings.Facing(near.X + 26, near.Z + 6, near.X + 26, near.Z - 40, -0.4), 0.85)
end

return {
	FenBowl = bowl,
	FenBricks = bricks,
	FenFrogs = listeners,
	FenFord = ford,
}
