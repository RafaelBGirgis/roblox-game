--!strict
-- The Breathing One: he lies on his side along the ridge, his head on his arm, and the wind of the Downs is his breath.
-- Two mills stand on his hip and his knee. The models are art/world/downs.py; what is solid are round beams of my own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local LIES = CFrame.new(-1378, 65.5, 1282) -- 2.5 lower than the bank under him
local UNIT = 0.86 -- studs of one unit he was drawn in
local SOLID: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }
local GREY = Color3.fromRGB(190, 176, 146)

-- Limbs as he was drawn, x to his head, y to his back, z up: from, to, radius
local LIMBS: { { number } } = {
	{ 12, 4, 40, 58, 4, 42, 35 }, -- chest
	{ -66, 4, 38, 6, 3, 28, 31 }, -- hip and waist
	{ -64, -6, 52, -122, -48, 33, 22 }, -- the upper leg
	{ -122, -48, 32, -186, -8, 12, 15 },
	{ -66, 0, 14, -128, -24, 8, 22 }, -- the lower one
	{ -128, -24, 8, -196, 10, 3, 15 },
	{ 54, 4, 58, 92, -2, 48, 21 }, -- neck
	{ 70, -14, 6, 132, -34, 8, 17 }, -- the arm under his head
	{ 132, -34, 8, 150, -4, 28, 13 },
	{ 42, -14, 76, 6, -48, 46, 15 }, -- the arm over his chest
	{ 6, -50, 42, 44, -77, 2, 11 },
	{ 46, -80, -2, 74, -100, -9, 9 }, -- his hand
}
local ROUND: { { number } } = {
	{ 46, -8, 78, 23 }, -- shoulder
	{ 108, -18, 50, 29 }, -- head
	{ -197, -16, 14, 13 }, -- feet
}

-- On him: along, across and up in studs, and where the sails look
local MILLS: { { number } } = {
	{ -57, -7, 72.4, 0.62, 0.78 },
	{ -110, 38, 46.6, 0.45, 0.89 },
}

local DownsSleeper = {}

local function point(x: number, y: number, z: number): Vector3
	return LIES * (Vector3.new(x, z, -y) * UNIT)
end

function DownsSleeper.Build(folder: Folder)
	local him = Field.Landmark(folder, "BreathingOne")
	for _, piece in { "BreathingBody", "BreathingHand", "BreathingHead" } do
		Models.Place(him, DownsThings.Set, piece, LIES, 1, { Shadow = true })
	end
	for _, limb in LIMBS do
		local from, to = point(limb[1], limb[2], limb[3]), point(limb[4], limb[5], limb[6])
		local radius = limb[7] * UNIT
		local part = Kit.Box(
			him,
			CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new((to - from).Magnitude + radius * 0.8, radius * 2, radius * 2),
			GREY,
			SOLID
		)
		part.Shape = Enum.PartType.Cylinder
	end
	for _, ball in ROUND do
		Kit.Ball(him, point(ball[1], ball[2], ball[3]), ball[4] * UNIT, GREY, SOLID)
	end
	for _, mill in MILLS do
		local foot = LIES * Vector3.new(mill[1], mill[3], mill[2])
		DownsThings.Mill(him, foot, Vector3.new(mill[4], 0, mill[5]))
	end
end

return table.freeze(DownsSleeper)
