--!strict
-- What stands at the deeds of the Weeping Fen, for everybody: the dry rain bowl, the brickyard, four frogs of stone and
-- the herb pickers at the bank. Named parts are moved by client/Deeds/Fen on the screen of the player who does the deed.
-- About 125 parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Config.Deeds.Types)
local Land = require(Shared.World.Land)
local Field = require(script.Parent.Parent.Field)
local Kit = require(script.Parent.Parent.Kit)

local rgb = Color3.fromRGB
local CLAY = rgb(196, 118, 84)
local CLAY_WET = rgb(150, 100, 84)
local BRICK = rgb(226, 104, 70)
local WOOD = rgb(150, 104, 68)
local CREAM = rgb(250, 236, 200)
local WATER = rgb(112, 190, 222)
local HERB = rgb(96, 190, 96)
local FROGS = { rgb(120, 200, 96), rgb(84, 190, 150), rgb(170, 206, 84), rgb(96, 160, 110) }
local HATS = { rgb(255, 128, 148), rgb(255, 214, 84), rgb(178, 136, 240), rgb(255, 160, 80), rgb(120, 200, 240) }
local SMOOTH: Kit.Props = { Material = Enum.Material.SmoothPlastic }

local function named(name: string, more: Kit.Props?): Kit.Props
	local props: Kit.Props = if more then table.clone(more) else {}
	props.Name = name
	return props
end

local function ringOf(count: number, radius: number, turn: number?): { Vector3 }
	local list = {}
	for index = 1, count do
		local angle = (index / count) * math.pi * 2 + (turn or 0)
		table.insert(list, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return list
end

-- A great clay bowl, empty: its water, three boats and the herbs around it wait for the rain. 31 parts.
local function bowl(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z) - Vector3.new(0, 1, 0)
	Kit.Drum(folder, foot, 19, 8, CLAY, SMOOTH)
	Kit.Drum(folder, foot + Vector3.new(0, 7.8, 0), 16, 0.5, Kit.Shade(CLAY_WET, -0.25), SMOOTH)
	for index, offset in ringOf(12, 17.5) do
		Kit.Ball(
			folder,
			foot + offset + Vector3.new(0, 8, 0),
			3.2,
			Kit.Shade(CLAY, if index % 2 == 0 then 0.12 else 0),
			SMOOTH
		)
	end
	local water =
		Kit.Drum(folder, foot + Vector3.new(0, 8.2, 0), 16.4, 1.6, WATER, named("Water", { Transparency = 1 }))
	water:SetAttribute("Home", water.CFrame.Position)
	for index, offset in ringOf(3, 8, 0.6) do
		local at = foot + offset + Vector3.new(0, 10.4, 0)
		local turn = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 6), 0)
		Kit.Box(folder, turn, Vector3.new(4.5, 1.2, 2.2), WOOD, named(`Boat{index}`, { Transparency = 1 }))
		Kit.Box(
			folder,
			turn * CFrame.new(0, 2.2, 0),
			Vector3.new(0.4, 3.2, 2.6),
			HATS[index],
			named(`Sail{index}`, { Transparency = 1 })
		)
	end
	-- the herb beds that the bowl waters: small and pale until it is full
	for index, offset in ringOf(8, 27, 0.3) do
		local at = Field.At(foot.X + offset.X, foot.Z + offset.Z)
		local herb = Kit.Ball(folder, at + Vector3.new(0, 0.6, 0), 1.6, Kit.Shade(HERB, 0.3), named(`Herb{index}`))
		herb:SetAttribute("Home", herb.CFrame.Position)
	end
end

-- The clay pit, and a drying floor with six lumps, the bricks they become, and a kiln. 34 parts.
local function bricks(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local pit, yard = deed.Steps[1], deed.Steps[2]
	local dug = Field.At(pit.X, pit.Z)
	Kit.Drum(folder, dug - Vector3.new(0, 0.4, 0), 13, 0.9, CLAY_WET, SMOOTH)
	for _, spot in { { -5, 2, 5.5 }, { 4, -3, 4.5 }, { 2, 5, 3.5 } } do
		Kit.Ball(folder, dug + Vector3.new(spot[1], spot[3] * 0.4, spot[2]), spot[3], CLAY, SMOOTH)
	end
	Kit.Beam(folder, dug + Vector3.new(-10, 0, -8), dug + Vector3.new(-10, 9, -8), 1, WOOD)
	Kit.Box(folder, CFrame.new(dug + Vector3.new(-10, 9, -8)), Vector3.new(5, 3.4, 0.8), CLAY, SMOOTH)

	-- the floor is thick, so that it lies level on ground that is not
	local floor = Field.At(yard.X, yard.Z) + Vector3.new(0, 1.8, 0)
	Kit.Drum(folder, floor - Vector3.new(0, 5, 0), 24, 5, CREAM, SMOOTH)
	for index, offset in ringOf(6, 13, 0.4) do
		local at = floor + offset
		local lump = Kit.Ball(folder, at + Vector3.new(0, 3, 0), 3.6, CLAY, named(`Lump{index}`))
		lump:SetAttribute("Home", lump.CFrame.Position)
		local turn = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0)
		Kit.Box(
			folder,
			turn * CFrame.new(0, 1.3, 0),
			Vector3.new(8, 1.6, 4),
			BRICK,
			named(`Brick{index}`, { Transparency = 1 })
		)
		Kit.Box(
			folder,
			turn * CFrame.new(0.6, 2.8, 0) * CFrame.Angles(0, 0.5, 0),
			Vector3.new(8, 1.6, 4),
			Kit.Shade(BRICK, 0.15),
			named(`Brick{index}b`, { Transparency = 1 })
		)
	end
	-- the kiln, north of the floor, round as a beehive
	local kiln = Field.At(yard.X, yard.Z - 36)
	Kit.Drum(folder, kiln - Vector3.new(0, 1, 0), 9, 8, BRICK, SMOOTH)
	Kit.Ball(folder, kiln + Vector3.new(0, 7, 0), 9, Kit.Shade(BRICK, 0.1), SMOOTH)
	Kit.Drum(folder, kiln + Vector3.new(0, 14, 0), 2.6, 6, Kit.Shade(BRICK, -0.2), SMOOTH)
	Kit.Ball(folder, kiln + Vector3.new(0, 3.5, 8), 3.2, rgb(62, 58, 70), named("Mouth"))
	for index = 1, 3 do
		local at = kiln + Vector3.new(index * 1.6, 20 + index * 5, 0)
		local puff =
			Kit.Ball(folder, at, 2 + index * 0.9, rgb(250, 252, 255), named(`Smoke{index}`, { Transparency = 1 }))
		puff:SetAttribute("Home", puff.CFrame.Position)
	end
end

-- One frog of stone, asleep, looking south over the water. 8 parts in a folder of its own.
local function frog(parent: Folder, index: number, x: number, z: number, size: number)
	local folder = Kit.Folder(parent, `Frog{index}`)
	local color = FROGS[index]
	local foot = Field.At(x, z)
	local function ball(name: string, offset: Vector3, radius: number, tint: Color3, more: Kit.Props?): Part
		local part = Kit.Ball(folder, foot + offset * size, radius * size, tint, named(name, more or SMOOTH))
		part:SetAttribute("Home", part.CFrame.Position)
		return part
	end
	ball("Body", Vector3.new(0, 4.5, -2), 6.5, color)
	ball("Head", Vector3.new(0, 8.5, 3.5), 4.8, Kit.Shade(color, 0.08))
	ball("LegL", Vector3.new(-6, 2.5, -1), 3.6, Kit.Shade(color, -0.12))
	ball("LegR", Vector3.new(6, 2.5, -1), 3.6, Kit.Shade(color, -0.12))
	ball("Throat", Vector3.new(0, 5.5, 6), 2.6, CREAM)
	-- the eyes are shut: the lids have the frog's colour until it wakes
	ball("EyeL", Vector3.new(-2.8, 12.4, 4.5), 1.9, Kit.Shade(color, -0.2)):SetAttribute("Lid", Kit.Shade(color, -0.2))
	ball("EyeR", Vector3.new(2.8, 12.4, 4.5), 1.9, Kit.Shade(color, -0.2)):SetAttribute("Lid", Kit.Shade(color, -0.2))
	ball("Lily", Vector3.new(0, 14.2, 0.5), 1.3, CREAM, { Transparency = 1 })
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

-- Two posts with a flag on this side, two on the other, five herb pickers who wait, and the planks they lay when
-- somebody was their bridge. 26 parts.
local function ford(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local near, far = banks(step.X, step.Z)
	for _, bank in { near, far } do
		for side = -1, 1, 2 do
			local foot = Field.At(bank.X + side * 7, bank.Z)
			Kit.Drum(folder, foot - Vector3.new(0, 1, 0), 1.1, 11, WOOD)
			Kit.Ball(folder, foot + Vector3.new(0, 10.5, 0), 1.9, HATS[2], SMOOTH)
		end
	end
	Kit.Box(folder, CFrame.new(near + Vector3.new(0, 8, 0)), Vector3.new(14, 3, 0.5), HATS[1], SMOOTH)
	for index = 1, 5 do
		local home = Field.At(near.X + dice.Range(-5, 5), near.Z + 6 + index * 4.5)
		local away = Field.At(far.X + dice.Range(-5, 5), far.Z - 4 - index * 4.5)
		local body = Kit.Drum(folder, home, 1.1, 2.6, CREAM, named(`Picker{index}`))
		body:SetAttribute("Home", body.CFrame.Position)
		body:SetAttribute("Far", away + Vector3.new(0, 1.3, 0))
		local hat = Kit.Ball(folder, home + Vector3.new(0, 3.5, 0), 1.5, HATS[index], named(`Hat{index}`))
		hat:SetAttribute("Home", hat.CFrame.Position)
		hat:SetAttribute("Far", away + Vector3.new(0, 3.5, 0))
	end
	local level = math.max(near.Y, far.Y) + 1.5
	for index = 1, 6 do
		local share = (index - 0.5) / 6
		local at = near:Lerp(far, share)
		local sag = math.sin(share * math.pi) * 2
		Kit.Box(
			folder,
			CFrame.new(at.X, level - sag, at.Z),
			Vector3.new(7, 0.8, (far - near).Magnitude / 6 - 1),
			WOOD,
			named(`Plank{index}`, { Transparency = 1 })
		)
	end
end

return {
	FenBowl = bowl,
	FenBricks = bricks,
	FenFrogs = frogs,
	FenFord = ford,
}
