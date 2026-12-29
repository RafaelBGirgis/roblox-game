--!strict
-- The giants wake (WAR.md): who stands where on the battlefield when he gets up. Pure.
local Shared = script.Parent.Parent.Parent
local GiantsConfig = require(Shared.Config.Modes.Giants)

-- What this mode needs of World/Battlefield
export type Field = {
	IsInside: (x: number, z: number) -> boolean,
	X: number,
	Z: number,
	HeightAt: (x: number, z: number) -> number,
	Castle: { X: number, Z: number, Radius: number, GateX: number, GateZ: number }?,
}

local FIELD, START = GiantsConfig.Field, GiantsConfig.Start

local GiantsField = {}

function GiantsField.WakeOf(field: Field): (number, number)
	return field.X + FIELD.WakeX, field.Z + FIELD.WakeZ
end

local function isNear(x: number, z: number, toX: number, toZ: number, radius: number): boolean
	return (x - toX) ^ 2 + (z - toZ) ^ 2 < radius * radius
end

-- The ground for one more player, where `others` ({ x, z }) stand already: x, z
function GiantsField.StartOf(field: Field, others: { { number } }): (number, number)
	local wakeX, wakeZ = GiantsField.WakeOf(field)
	local castle = field.Castle
	local ahead = if castle then math.atan2(castle.Z - wakeZ, castle.X - wakeX) else 0
	local reach = FIELD.Flat - START.Edge
	-- Straight ahead of him first, then to both sides by turns, and behind that the next row
	for row = 0, 5 do
		local away = START.Away + row * START.Apart
		local step = START.Step / away
		for try = 0, math.floor(math.pi / step) do
			local aside = math.ceil(try / 2) * step * (if try % 2 == 0 then 1 else -1)
			local x, z = wakeX + math.cos(ahead + aside) * away, wakeZ + math.sin(ahead + aside) * away
			if not isNear(x, z, field.X, field.Z, reach) then
				continue
			end
			if castle and isNear(x, z, castle.X, castle.Z, castle.Radius + START.Apart / 2) then
				continue
			end
			local isFree = true
			for _, other in others do
				if isNear(x, z, other[1], other[2], START.Apart) then
					isFree = false
					break
				end
			end
			if isFree then
				return x, z
			end
		end
	end
	return wakeX + math.cos(ahead) * START.Away, wakeZ + math.sin(ahead) * START.Away
end

return table.freeze(GiantsField)
