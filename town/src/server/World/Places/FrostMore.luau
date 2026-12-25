--!strict
-- More of the Frostcrown: the crown of ice horns round the beacon, frozen waterfalls, the crystal ribs of an old giant,
-- the camps of a lost expedition and drifts of blown snow.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(script.Parent.FrostThings)
local Kit = require(World.Kit)

local C = FrostThings.Colors
local put, solid = FrostThings.Put, FrostThings.Solid

local FrostMore = {}

-- Seven horns of ice that lean out round the beacon and bend up again: the crown the mountain is named for.
-- Always loaded with the beacon.
function FrostMore.Crown(model: Instance, foot: Vector3)
	for index = 0, 6 do
		local size = if index % 2 == 0 then 1.35 else 1.02
		local turn = CFrame.new(foot) * CFrame.Angles(0, index * math.pi * 2 / 7 + 0.3, 0) * CFrame.new(0, -6, -17)
		put(model, "Horn", turn, size * 0.95)
		solid(model, turn * CFrame.Angles(-0.5, 0, 0) * CFrame.new(0, 17 * size, 0), Vector3.new(13, 34 * size, 11))
	end
end

-- A waterfall that froze on its way down a wall, with a round lip above and lumps of ice below.
function FrostMore.Fall(folder: Instance, top: Vector3, bottom: Vector3, wide: number)
	local long = (bottom - top).Magnitude
	put(
		folder,
		"Fall",
		CFrame.lookAt((top + bottom) / 2, bottom),
		Vector3.new(wide / 24, 1.1, (long + 8) / 54),
		{ Shadow = true, Name = "Ice" }
	)
end

-- The rib cage of a giant who lay down here long ago; the cold turned the bones to crystal. `base` is on the ground,
-- the spine along its Z; the cage leans with the slope. Not solid.
function FrostMore.Ribs(folder: Instance, base: CFrame)
	local function ground(x: number, z: number): Vector3
		local at = base * Vector3.new(x, 0, z)
		return Field.At(at.X, at.Z)
	end
	local right, back = (ground(26, 0) - ground(-26, 0)).Unit, ground(0, 40) - ground(0, -40)
	local up = back:Cross(right).Unit
	local middle = (ground(0, 0) + (ground(0, 40) + ground(0, -40)) / 2) / 2
	put(folder, "Ribs", CFrame.fromMatrix(middle, right, up), 1, { Shadow = true, Name = "Ice" })
end

-- Four tiny tents round a fire that somehow still burns, a flag, a sled. Ankle high.
function FrostMore.Camp(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local camp = put(folder, "Camp", Field.Frame(x, z, dice.Range(0, 6), 1))
	FrostThings.Shine(camp, C.Warm, 22, 1.5)
end

-- Snow that the wind heaped up: a round back and a tail that points where the wind went.
function FrostMore.Drift(folder: Instance, at: Vector3, size: number)
	local leaning = Field.Frame(at.X, at.Z, -math.pi / 2 + 0.34, 1)
	put(folder, "Drift", leaning, size / 11, { Name = "Snow" })
end

return table.freeze(FrostMore)
