--!strict
-- Small scenes of the Windy Downs: what old giants left to the wind, and what the tiny people do with it.
local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local SET = "WorldDowns"
local STRING = Color3.fromRGB(255, 250, 236)
local WOOL = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 244, 224) }

local DownsScenes = {}

-- A giant's wind harp, 62 studs tall: two posts 46 apart that a golem walks between, and strings that the wind plays.
-- It stands across the wind.
function DownsScenes.Harp(parent: Instance, at: Vector3, dice: Kit.Dice)
	local frame = DownsThings.Downwind(at) * CFrame.Angles(0, dice.Range(-0.15, 0.15), 0)
	local function point(x: number, y: number, z: number?): Vector3
		return (frame * CFrame.new(x, y, z or 0)).Position
	end
	Models.Place(parent, SET, "Harp", frame, 1, { Shadow = true })
	DownsThings.SolidLimb(parent, point(-27, -6), point(-23, 50), 3.6)
	DownsThings.SolidLimb(parent, point(27, -6), point(23, 38), 3.6)
	-- Somebody small listens
	local seat = point(-6, 0, -16)
	DownsThings.Folk(parent, Field.At(seat.X, seat.Z), dice)
end

-- A scarecrow that a giant made, 46 studs tall. The birds like it.
function DownsScenes.Scarecrow(parent: Instance, at: Vector3)
	local frame = DownsThings.Downwind(at) * CFrame.Angles(0, math.pi + 0.5, 0)
	Models.Place(parent, SET, "Scarecrow", frame, 1, { Shadow = true })
	DownsThings.SolidLimb(parent, at - Vector3.yAxis * 2, at + Vector3.yAxis * 36, 1.3)
end

-- The tiny people's kite day: each holds a string, the kites stand downwind and high.
function DownsScenes.KiteDay(parent: Instance, x: number, z: number, dice: Kit.Dice)
	local wind = DownsThings.Wind
	for index = 1, 6 do
		local angle = index * 2.4
		local fx, fz = x + math.cos(angle) * (5 + index * 2.2), z + math.sin(angle) * (5 + index * 2.2)
		if not Field.IsFree(fx, fz, 3) then
			continue
		end
		local feet = Field.At(fx, fz)
		DownsThings.Folk(parent, feet, dice)
		local out, high = dice.Range(16, 30), dice.Range(20, 38)
		local kite = feet + wind * out + Vector3.new(dice.Range(-5, 5), high, dice.Range(-5, 5))
		Kit.Beam(parent, feet + Vector3.new(0, 1.8, 0), kite, 0.2, STRING, { Name = "String" })
		DownsThings.Kite(
			parent,
			CFrame.lookAt(kite, kite - wind + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, dice.Range(-0.4, 0.4)),
			dice.Range(5, 8),
			index
		)
	end
	-- A picnic blanket for those who only watch
	Models.Place(parent, SET, "Blanket", Field.Frame(x, z, 0.5), 1)
end

-- Shearing day: a round pen, one sheep already shorn and not pleased, and sacks of wool as big as houses.
function DownsScenes.ShearingPen(parent: Instance, x: number, z: number, dice: Kit.Dice)
	local radius = 13
	Models.Place(parent, SET, "Pen", Field.Frame(x, z, -math.pi / 2), 1, { Shadow = true })
	for index = 1, 3 do
		local angle = index * 2.1
		DownsThings.Sheep(
			parent,
			Field.Frame(x + math.cos(angle) * 6, z + math.sin(angle) * 6, angle + 1.2),
			dice.Range(1.1, 1.4),
			dice
		)
	end
	local bare = Field.Frame(x + radius + 7, z + 3, 0.4)
	Models.Place(parent, SET, "Shorn", bare, 1.1)
	DownsThings.Folk(parent, (bare * CFrame.new(2.6, 0, 0.5)).Position, dice)
	DownsThings.Folk(parent, (bare * CFrame.new(-2.4, 0, -1)).Position, dice)
	for index = 1, 4 do
		local sx, sz = x - radius - 5 - (index % 2) * 5, z - 8 + index * 4.4
		Models.Place(
			parent,
			SET,
			"WoolSack",
			Field.Frame(sx, sz, dice.Range(0, 6), 0),
			dice.Range(0.85, 1.15),
			{ Shadow = true, Tint = WOOL[index % 2 + 1] }
		)
	end
end

return table.freeze(DownsScenes)
