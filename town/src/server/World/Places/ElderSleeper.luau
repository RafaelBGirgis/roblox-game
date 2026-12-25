--!strict
-- The Rooted One (THEME.md): he sat down in a niche of the hill, his right hand on his knee and the left one open in the
-- grass, and the forest grew through him. His runes are dark here; client/Hamlets/Elderwood wakes them one after the
-- other as the village between his feet grows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldElderwood"
local AT = Vector3.new(1564, 1.2, 1692)
local LOOKS = Vector3.new(-0.99, 0, -0.139) -- to the bridge and the road that comes down the hill
local DARK = Color3.fromRGB(70, 82, 66) -- a rune that sleeps
local RUNES = { "RuneShin", "RuneGrow", "RuneSleep", "RuneBrow" } -- in the order in which they wake
local WHITE = Color3.new(1, 1, 1)

-- What is solid of him: from, to, thick. X to his right, Y up, Z behind him
local LIMBS = {
	{ Vector3.new(26, 22, -8), Vector3.new(42, 38, -66), 36 }, -- thighs
	{ Vector3.new(-28, 20, -8), Vector3.new(-46, 32, -62), 36 },
	{ Vector3.new(42, 46, -66), Vector3.new(46, 0, -100), 32 }, -- shins
	{ Vector3.new(-46, 38, -62), Vector3.new(-52, 0, -102), 32 },
	{ Vector3.new(60, 80, 2), Vector3.new(82, 48, -22), 30 }, -- arms
	{ Vector3.new(-60, 80, 2), Vector3.new(-86, 40, -12), 30 },
	{ Vector3.new(-86, 36, -12), Vector3.new(-95, 16, -50), 26 },
}
local BLOCKS = {
	{ Vector3.new(0, 24, 0), Vector3.new(92, 52, 58) },
	{ Vector3.new(0, 74, 4), Vector3.new(120, 56, 52) },
	{ Vector3.new(2, 122, -12), Vector3.new(52, 66, 48) },
	{ Vector3.new(46, 5, -118), Vector3.new(38, 16, 52) }, -- feet
	{ Vector3.new(-53, 5, -117), Vector3.new(38, 16, 50) },
}
-- The trees that grow on him: where they took root, how tall they are
local TREES: { { any } } = {
	{ Vector3.new(-54, 98, 6), 128, "Tall" },
	{ Vector3.new(58, 98, 8), 142, "Wide" },
	{ Vector3.new(6, 84, 34), 176, "Wide" },
	{ Vector3.new(44, 57, -58), 50, "Tall" },
	{ Vector3.new(-88, 50, -8), 58, "Tall" },
}

local ElderSleeper = {}

function ElderSleeper.Build(parent: Instance)
	local him = Field.Landmark(parent, "RootedOne")
	local frame = CFrame.lookAt(AT, AT + LOOKS)
	for _, name in { "RootedBody", "RootedHead", "RootedHand", "RootedRoots" } do
		Models.Place(him, SET, name, frame, 1, { Name = name, Shadow = true })
	end
	for index, name in RUNES do
		local rune = Models.Place(him, SET, `{name}_glow`, frame, 1, { Name = `Rune{index}`, Tint = DARK })
		rune.Material = Enum.Material.SmoothPlastic
	end
	for _, row in TREES do
		ElderTrees.Great(him, frame * CFrame.new(row[1] :: Vector3), row[2], row[3], 1.05, false)
	end
	-- The glade in his hand: a young tree, a stone, ferns and a few mushrooms
	local hand = frame * CFrame.new(-101, 32, -69)
	ElderTrees.Great(him, hand * CFrame.new(5, 1, 6), 34, "Tall", 0.8, false)
	Models.Place(him, "WorldNature", "Fern", hand * CFrame.new(-8, 1, 3), 1.6)
	Models.Place(him, "WorldNature", "Fern", hand * CFrame.new(3, 1.5, -9) * CFrame.Angles(0, 2, 0), 1.9)
	Models.Place(him, "WorldNature", "Bush", hand * CFrame.new(-3, 1, 11), 1.1)

	local solid: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }
	for _, limb in LIMBS do
		Kit.Beam(him, frame * (limb[1] :: Vector3), frame * (limb[2] :: Vector3), limb[3] :: number, WHITE, solid)
	end
	for _, block in BLOCKS do
		Kit.Box(him, frame * CFrame.new(block[1]), block[2], WHITE, solid)
	end
	local palm = frame * CFrame.new(-100, 0, -69)
	Kit.Disc(him, palm * CFrame.new(0, 12, 0), 24, 17, WHITE, solid)
	return him
end

return table.freeze(ElderSleeper)
