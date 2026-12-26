--!strict
-- The little things that fly in a fight, as lists of pieces: shots, tiny people and their parachutes.
-- Sizes are shares of the thing's own size; it flies towards -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleFxConfig = require(Shared.Config.BattleFxConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local PartPool = require(script.Parent.PartPool)

export type Piece = {
	Shape: PartPool.Shape,
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Transparency: number?,
	Neon: boolean?,
}

local Figures = {}

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local function size(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function piece(shape: PartPool.Shape, dimensions: Vector3, place: CFrame, color: Color3): Piece
	return { Shape = shape, Size = dimensions, At = place, Color = color }
end

local function shot(look: string): { Piece }
	local paint = BattleFxConfig.Shots[look]
	local main, second = paint.Main, paint.Second
	if look == "Pumpkin" then
		return {
			piece("Ellipsoid", size(1.15, 0.9, 1.15), at(0, 0, 0), main),
			piece("Ellipsoid", size(0.6, 0.98, 1.2), at(0, 0, 0), main:Lerp(Color3.new(1, 1, 1), 0.14)),
			piece("Block", size(0.16, 0.34, 0.16), at(0, 0.55, 0, 0, 0, 14), second),
			piece("Ellipsoid", size(0.5, 0.1, 0.3), at(0.24, 0.5, 0, 0, 20, 0), second),
		}
	elseif look == "Water" then
		return {
			piece("Ball", size(1, 1, 1), at(0, 0, 0), main),
			piece("Ball", size(0.66, 0.66, 0.66), at(0.1, 0.12, 0.75), main),
			piece("Ball", size(0.4, 0.4, 0.4), at(-0.08, -0.08, 1.25), second),
		}
	elseif look == "Ice" then
		return {
			piece("Block", size(0.8, 0.8, 0.8), at(0, 0, 0, 45, 35, 0), main),
			piece("Block", size(0.62, 0.62, 0.62), at(0.12, 0.2, 0.1, 10, 60, 40), second),
		}
	elseif look == "Firework" then
		return {
			piece("Cylinder", size(1.3, 0.52, 0.52), at(0, 0, 0, 0, 90, 0), main),
			piece("Cylinder", size(0.24, 0.56, 0.56), at(0, 0, 0.1, 0, 90, 0), second),
			piece("Ellipsoid", size(0.5, 0.5, 0.9), at(0, 0, -0.65), second),
			piece("Block", size(0.08, 0.08, 1.4), at(0.2, -0.2, 0.8), BattleFxConfig.Colors.Plank),
		}
	elseif look == "Fish" then
		return {
			piece("Ellipsoid", size(0.55, 0.8, 1.5), at(0, 0, 0), main),
			piece("Ellipsoid", size(0.45, 0.5, 1.2), at(0, -0.16, -0.06), second),
			piece("Block", size(0.1, 0.6, 0.6), at(0, 0, 0.82, 45, 0, 0), main),
			piece("Ball", size(0.17, 0.17, 0.17), at(0.22, 0.16, -0.46), StyleConfig.Dark),
			piece("Ball", size(0.17, 0.17, 0.17), at(-0.22, 0.16, -0.46), StyleConfig.Dark),
		}
	elseif look == "Crate" then
		return {
			piece("Block", size(1, 1, 1), at(0, 0, 0), main),
			piece("Block", size(1.06, 0.2, 1.06), at(0, 0.36, 0), second),
			piece("Block", size(1.06, 0.2, 1.06), at(0, -0.36, 0), second),
		}
	elseif look == "Star" then
		local list = {
			piece("Block", size(0.9, 0.9, 0.34), at(0, 0, 0), main),
			piece("Block", size(0.9, 0.9, 0.34), at(0, 0, 0, 0, 0, 45), main),
			piece("Ball", size(0.62, 0.62, 0.62), at(0, 0, 0), second),
		}
		for _, one in list do
			one.Neon = true
		end
		return list
	elseif look == "Kite" then
		return {
			piece("Block", size(1.1, 1.1, 0.1), at(0, 0, 0, 0, 0, 45), main),
			piece("Block", size(1.5, 0.08, 0.14), at(0, 0, 0), second),
			piece("Block", size(0.3, 0.16, 0.06), at(0, -1, 0.2, 0, 0, 20), second),
			piece("Block", size(0.3, 0.16, 0.06), at(0, -1.35, 0.4, 0, 0, -20), second),
		}
	end
	return {
		piece("Ball", size(0.6, 0.6, 0.6), at(0, 0, 0), main),
		piece("Ball", size(0.44, 0.44, 0.44), at(0.3, 0.1, 0.5), second),
	}
end

local shots: { [string]: { Piece } } = {}
for look in BattleFxConfig.Shots do
	shots[look] = shot(look)
end

-- An unknown look is a handful of pebbles.
function Figures.Shot(look: string?): { Piece }
	return shots[look or "Pebble"] or shots.Pebble
end

local STYLE = StyleConfig.People

-- Head, coat and arms, 1 tall, standing on the origin.
function Figures.Person(random: Random): { Piece }
	local function pick(list: { Color3 }): Color3
		return list[random:NextInteger(1, #list)]
	end
	local shirt = pick(STYLE.Shirts)
	return {
		piece("Cylinder", size(0.56, 0.42, 0.42), at(0, 0.28, 0, 0, 0, 90), shirt),
		piece("Ball", size(0.46, 0.46, 0.46), at(0, 0.76, 0), pick(STYLE.Skins)),
		piece("Block", size(0.9, 0.14, 0.14), at(0, 0.5, 0), shirt:Lerp(Color3.new(1, 1, 1), 0.25)),
	}
end

-- Opens over a person's head.
function Figures.Chute(random: Random): Piece
	local colors = BattleFxConfig.Colors.Chute
	return piece("Ellipsoid", size(1.7, 0.8, 1.7), at(0, 1.9, 0), colors[random:NextInteger(1, #colors)])
end

return Figures
