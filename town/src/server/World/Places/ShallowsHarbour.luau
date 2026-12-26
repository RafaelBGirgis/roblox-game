--!strict
-- The harbour of Waderslee, which is always there: the quay on the edge that Config/Areas/Shallows makes, the mole with
-- the fire tower at its end, and the giants' old causeway that leads on towards the Wader.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET = "WorldShallows"
local SOLID: Kit.Props = { Transparency = 1, Collide = true }
local LEVEL = WorldConfig.WaterLevel
local WALL = 24 -- studs that one piece of wall is long
local TOP = 3.5 -- of the quay; the mole is a little lower

-- x, z of the middle line of the wall
local QUAY = { 937, 2794, 2890 }
local BROAD = 2.4 -- times as deep as the wall was modelled (5 studs)
local MOLE = { { 940, 2867 }, { 951, 2864 }, { 972, 2847 } }
-- x, z, turn, size, how far over the water: from the tower to him, the last ones under water
local CAUSEWAY = {
	{ 992, 2838, 0.4, 1.1, 1.3 },
	{ 1010, 2832, 1.2, 1.2, 1.0 },
	{ 1029, 2829, 0.2, 1.05, 0.6 },
	{ 1047, 2823, 0.9, 1.15, 0.3 },
}

local Harbour = {}

-- One stretch of wall between two points, its weedy side to the right of the way
local function wall(folder: Instance, from: Vector3, to: Vector3, thick: number)
	local long = (to - from).Magnitude
	-- The model lies along X and looks to the water with its front
	local frame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, -math.pi / 2, 0)
	Models.Place(
		folder,
		SET,
		"Quay",
		frame,
		Vector3.new((long + 1.5) / WALL, 1, thick),
		{ Name = "Quay", Shadow = true }
	)
end

function Harbour.Build(folder: Folder)
	local pieces = math.round((QUAY[3] - QUAY[2]) / WALL)
	for index = 1, pieces do
		-- From south to north, so that the water is on its right
		local from = Vector3.new(QUAY[1], TOP, QUAY[3] - (index - 1) * WALL)
		wall(folder, from, from - Vector3.new(0, 0, WALL), BROAD)
	end
	local core = CFrame.new(QUAY[1], TOP - 8, (QUAY[2] + QUAY[3]) / 2)
	Kit.Box(folder, core, Vector3.new(5 * BROAD, 16, QUAY[3] - QUAY[2]), Palette.Rock, SOLID)
	for index = 1, #MOLE - 1 do
		local from = Vector3.new(MOLE[index][1], TOP - 0.8, MOLE[index][2])
		local to = Vector3.new(MOLE[index + 1][1], TOP - 0.8, MOLE[index + 1][2])
		wall(folder, from, to, 1.7)
		local middle = CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, -8, 0)
		Kit.Box(folder, middle, Vector3.new(8.4, 16, (to - from).Magnitude), Palette.Rock, SOLID)
	end
	for _, slab in CAUSEWAY do
		local frame = CFrame.new(slab[1], LEVEL + slab[5], slab[2]) * CFrame.Angles(0, slab[3], 0)
		Models.Place(folder, SET, "Flagstone", frame, Vector3.new(slab[4], 2.2, slab[4]), { Shadow = true })
	end
end

-- The tower at the end of the mole; its door looks along the mole to the land
function Harbour.FireTower(folder: Folder, x: number, z: number)
	local foot = Vector3.new(x, TOP - 0.8, z)
	local base = CFrame.lookAt(foot, Vector3.new(MOLE[2][1], foot.Y, MOLE[2][2]))
	Models.Place(folder, SET, "FireTower", base, 1, { Name = "Tower", Shadow = true })
	Kit.Disc(folder, base * CFrame.new(0, -14, 0), 6.6, 36, Palette.Rock, SOLID)
	local fire = Models.Place(folder, SET, "Fire_glow", base * CFrame.new(0, 24.4, 0), 1.15, { Name = "Fire" })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 176, 92)
	light.Range = 60
	light.Brightness = 1.6
	light.Parent = fire
end

return table.freeze(Harbour)
