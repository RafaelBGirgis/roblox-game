--!strict
-- The sleepers of Giants' Rest and the stones between them: four giants on their backs (one figure of art/world/rest.py,
-- turned and scaled), the avenue, and the singing circle. All of it is seen from afar, so `parent` is a landmark and always
-- loaded; what is solid of it goes into `solids`, a plain folder, because only who is near needs it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Sleepers = require(ReplicatedStorage.Shared.Config.Areas.RestSleepers)

local SET = "WorldRest"
local v3, turn = Vector3.new, CFrame.Angles
local STONE = Color3.fromRGB(179, 167, 143)

-- What is solid of a sleeper: middle and size, in his own frame
local SOLID: { { Vector3 } } = {
	{ v3(33, 36, 0), v3(58, 66, 50) }, -- head
	{ v3(93, 27, 0), v3(74, 54, 100) }, -- chest and shoulders
	{ v3(116, 62, 0), v3(32, 22, 46) }, -- hands
	{ v3(158, 22, 0), v3(58, 50, 92) }, -- belly and elbows
	{ v3(226, 20, 0), v3(84, 42, 72) }, -- legs
	{ v3(277, 23, 0), v3(22, 50, 68) }, -- feet
}

local RestSleepers = {}

-- A rune that sleeps until the village has reached `stage`
local function rune(part: Instance?, stage: number)
	if part and part:IsA("BasePart") then
		part.Color, part.Material = Sleepers.Asleep, Enum.Material.Plaster
		part:SetAttribute("Tint", Sleepers.Asleep)
		part:SetAttribute(Sleepers.Wakes, stage)
	end
end

function RestSleepers.Lie(parent: Instance, solids: Instance, one: Sleepers.Sleeper)
	local frame = Sleepers.Frame(one)
	for _, piece in { "SleeperBody", "SleeperHead", "SleeperHands" } do
		Models.Place(parent, SET, piece, frame, one.Scale, {
			Name = piece,
			-- Shadows are dear on a phone (tests/detail_run): of the smaller three only the body throws one
			Shadow = piece == "SleeperBody" or (piece == "SleeperHead" and one.Id == "Eldest"),
			Tint = one.Tint,
		})
	end
	rune(
		Models.Place(parent, SET, "SleeperRunes_glow", frame, one.Scale, { Name = "Runes" }),
		if one.Id == "Eldest" then 1 else 2
	)
	for _, box in SOLID do
		Kit.Box(
			solids,
			frame * CFrame.new(box[1] * one.Scale),
			box[2] * one.Scale,
			STONE,
			{ Name = "Solid", Collide = true, Transparency = 1 }
		)
	end
end

-- A standing stone at (x, z) whose runes look along `way`. `kind` 1 to 3.
function RestSleepers.Stone(
	parent: Instance,
	solids: Instance,
	kind: number,
	x: number,
	z: number,
	way: Vector3,
	scale: number,
	stage: number
): BasePart
	local at = Field.At(x, z) - v3(0, 0.9 * scale, 0)
	local frame = CFrame.lookAt(at, at + v3(way.X, 0, way.Z))
	local stone = Models.Place(parent, SET, `Menhir{kind}`, frame, scale, { Name = "Stone", Shadow = true })
	rune(stone:FindFirstChild("Glow"), stage)
	Kit.Box(
		solids,
		frame * CFrame.new(0, 11 * scale, 0),
		v3(6, 24, 4.4) * scale,
		STONE,
		{ Name = "Solid", Collide = true, Transparency = 1 }
	)
	return stone
end

-- Eight places round the circle, of which the two on the road stay open: a golem of any size walks through
function RestSleepers.Circle(parent: Instance, solids: Instance)
	local middle = Field.At(Sleepers.Circle.X, Sleepers.Circle.Z)
	local floor = Models.Place(parent, SET, "RingFloor", CFrame.new(middle) * turn(0, 0.2, 0), 1, { Name = "Floor" })
	rune(floor:FindFirstChild("Glow"), 0)
	for index = 1, 8 do
		if index % 4 == 0 then
			continue
		end
		local angle = index * math.pi / 4 -- 0 is south
		local out = v3(math.sin(angle), 0, math.cos(angle))
		local at = middle + out * 34
		-- Runes to whoever comes down the avenue on the far side, to the middle on the near one
		local way = v3(-out.X * 0.55, 0, -1)
		RestSleepers.Stone(parent, solids, index % 3 + 1, at.X, at.Z, way, 0.95 + (index * 5 % 4) * 0.06, index % 4)
	end
end

-- Pairs of stones from the mouth of the valley down to the circle and on to the Eldest
function RestSleepers.Avenue(parent: Instance, solids: Instance)
	local pairs_: { { number } } = {
		-- x, z of the road, the way it goes there
		{ 296, 1091, 0.92, -0.4 },
		{ 381, 1086, 0.35, 0.94 },
		{ 392, 1132, 0.1, 1 },
		{ 394, 1262, -0.06, 1 },
	}
	for index, spot in pairs_ do
		local way = v3(spot[3], 0, spot[4]).Unit
		local side = v3(-way.Z, 0, way.X)
		for _, hand in { -1, 1 } do
			local at = v3(spot[1], 0, spot[2]) + side * hand * 20
			-- The runes look to whoever comes down the road
			local kind = (index * 2 + (hand + 1) // 2) % 3 + 1
			RestSleepers.Stone(
				parent,
				solids,
				kind,
				at.X,
				at.Z,
				-way - side * hand * 0.3,
				1 + (index % 2) * 0.1,
				index - 1
			)
		end
	end
end

return table.freeze(RestSleepers)
