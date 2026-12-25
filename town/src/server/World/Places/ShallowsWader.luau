--!strict
-- The Wader, who walked into the sea and stopped (art/world/shallows.py): his body in three pieces, the runes on it, and what
-- stops a golem who walks up to him. Everybody has him, however far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Field = require(World.Field)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET = "WorldShallows"
local SOLID: Kit.Props = { Transparency = 1, Collide = true }
local DULL_RUNE = Color3.fromRGB(110, 101, 84)
local BEARING = 152 -- he looks south-east, out to sea
-- His foot is his water line
local AT = CFrame.new(1122, WorldConfig.WaterLevel, 2802) * CFrame.Angles(0, -math.rad(BEARING), 0)

-- What is solid of him: middle and size, X to his right hand, -Z ahead
local BLOCKS: { { Vector3 } } = {
	{ Vector3.new(0, 0, 4), Vector3.new(128, 90, 80) },
	{ Vector3.new(0, 66, 6), Vector3.new(164, 50, 52) },
	{ Vector3.new(2, 112, -14), Vector3.new(44, 62, 46) },
	{ Vector3.new(-76, 10, -14), Vector3.new(34, 80, 40) },
	{ Vector3.new(73, 2, -124), Vector3.new(38, 16, 60) }, -- the hand
}
-- The bones of his right arm, from the shoulder to the hand
local ARM = { Vector3.new(72, 50, -14), Vector3.new(79, 36, -52), Vector3.new(77, 20, -78), Vector3.new(74, 6, -104) }

-- What has grown on him since: set, model, where its foot is, size
local GROWN: { { any } } = {
	{ SET, "SeaPine", Vector3.new(52, 85, 6), 0.95 },
	{ SET, "SeaPine", Vector3.new(-62, 85, 5), 0.75 },
	{ "WorldNature", "Bush", Vector3.new(60, 86, 0), 1.6 },
	{ "WorldNature", "Grass", Vector3.new(66, 87.2, 9), 2.4 },
	{ "WorldNature", "Grass", Vector3.new(44, 82, 8), 2.4 },
	{ "WorldNature", "Grass", Vector3.new(-56, 86, -2), 2.4 },
	{ "WorldNature", "Grass", Vector3.new(0, 141, -10), 2.2 },
	{ "WorldNature", "Grass", Vector3.new(12, 139.6, -15), 2 },
}

local Wader = {}

-- `runes` are named Rune1 to Rune3: dark, until client/Hamlets/Shallows lights them for whoever has helped his village
function Wader.Build(folder: Folder)
	local him = Field.Landmark(folder, "The Wader")
	for _, name in { "WaderBody", "WaderArm", "WaderHead" } do
		Models.Place(him, SET, name, AT, 1, { Shadow = true })
	end
	for index = 1, 3 do
		Models.Place(him, SET, `WaderRune{index}`, AT, 1, { Name = `Rune{index}`, Tint = DULL_RUNE })
	end
	for index, plant in GROWN do
		local frame = AT * CFrame.new(plant[3]) * CFrame.Angles(0, index * 1.9, 0)
		Models.Place(him, plant[1], plant[2], frame, plant[4], { Shadow = false })
	end
	for _, block in BLOCKS do
		Kit.Box(him, AT * CFrame.new(block[1]), block[2], Palette.Rock, SOLID)
	end
	for index = 1, #ARM - 1 do
		Kit.Beam(him, AT * ARM[index], AT * ARM[index + 1], 26 - index * 3, Palette.Rock, SOLID)
	end
end

-- A point of him in the world: X to his right hand, Y above the water, Z behind him
function Wader.Point(x: number, y: number, z: number): CFrame
	return AT * CFrame.new(x, y, z)
end

return table.freeze(Wader)
