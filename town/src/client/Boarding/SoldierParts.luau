--!strict
-- What soldiers are made of, as lists of pieces 1 tall, standing on the origin and looking towards -Z. Each kind has an
-- outline of its own, so that they can be told apart when they are a few pixels high.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoardingFxConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.BoardingFxConfig)
local PartStore = require(script.Parent.PartStore)

export type Piece = {
	Shape: PartStore.Shape,
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Arm: boolean?, -- goes forward with a blow
	Neon: boolean?,
}

local COLORS = BoardingFxConfig.Colors
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local SoldierParts = {}

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local function piece(
	shape: PartStore.Shape,
	x: number,
	y: number,
	z: number,
	place: CFrame,
	color: Color3,
	arm: boolean?
): Piece
	return { Shape = shape, Size = Vector3.new(x, y, z), At = place, Color = color, Arm = arm }
end

-- The coat comes first, the head second: from far away only these two are drawn.
function SoldierParts.List(kind: string, team: Color3, seed: number, full: boolean): { Piece }
	local skin = COLORS.Skins[seed % #COLORS.Skins + 1]
	local bright = team:Lerp(WHITE, 0.35)
	local deep = team:Lerp(BLACK, 0.3)
	local coat = piece("Cylinder", 0.56, 0.48, 0.48, at(0, 0.28, 0, 0, 0, 90), team)
	if not full then
		return { coat, piece("Ball", 0.46, 0.46, 0.46, at(0, 0.74, 0), if kind == "Archers" then deep else skin) }
	end
	local head = piece("Ball", 0.44, 0.44, 0.44, at(0, 0.74, 0), skin)
	if kind == "Archers" then
		return {
			coat,
			head,
			-- A hood that ends in a point behind
			piece("Ellipsoid", 0.52, 0.74, 0.52, at(0, 0.88, 0.09, 24), deep),
			-- The bow, held upright in front: two limbs that meet at the hand
			piece("Block", 0.08, 0.52, 0.09, at(0.3, 0.72, -0.34, 34), COLORS.Wood, true),
			piece("Block", 0.08, 0.52, 0.09, at(0.3, 0.27, -0.34, -34), COLORS.Wood, true),
		}
	elseif kind == "Climbers" then
		return {
			coat,
			head,
			-- A coil of rope as wide as they are
			piece("Cylinder", 0.24, 0.66, 0.66, at(0, 0.46, 0.33, 0, 90, 0), COLORS.Rope),
			piece("Block", 0.08, 0.74, 0.08, at(0.36, 0.62, -0.2, -18), COLORS.Wood, true),
			piece("Block", 0.1, 0.13, 0.62, at(0.36, 0.98, -0.31, -18), COLORS.Steel, true),
		}
	elseif kind == "Militia" then
		return {
			coat,
			head,
			piece("Block", 0.3, 0.4, 0.06, at(0, 0.26, -0.22), COLORS.Cloth), -- apron
			piece("Block", 0.09, 0.34, 0.09, at(0.36, 0.56, -0.24, -14), COLORS.Wood, true),
			piece("Cylinder", 0.09, 0.5, 0.5, at(0.36, 0.96, -0.34, 0, 78, 0), COLORS.Iron, true), -- pan
		}
	end
	return {
		coat,
		head,
		piece("Ellipsoid", 0.5, 0.36, 0.5, at(0, 0.88, 0.01), COLORS.Steel), -- helmet
		piece("Cylinder", 0.1, 0.52, 0.52, at(-0.22, 0.38, -0.27, 0, 78, 0), bright), -- shield
		piece("Block", 0.08, 1.7, 0.08, at(0.33, 0.8, -0.1, -10), COLORS.Wood, true), -- spear
		piece("Block", 0.07, 0.24, 0.24, at(0.33, 1.68, -0.255, 35), COLORS.Steel, true),
	}
end

return SoldierParts
