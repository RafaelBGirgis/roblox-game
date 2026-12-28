--!strict
-- The giants wake (WAR.md): where the players stand when he gets up. Pure: only the shape of the land.
local Shared = script.Parent.Parent.Parent
local GiantsConfig = require(Shared.Config.Modes.Giants)
local HamletConfig = require(Shared.Config.HamletConfig)
local Land = require(Shared.World.Land)
local RealmConfig = require(Shared.Config.RealmConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local START = GiantsConfig.Start
local TRIES = 110

local GiantsField = {}

local function isClear(x: number, z: number): boolean
	for _, realm in RealmConfig.Realms do
		if (realm.X - x) ^ 2 + (realm.Z - z) ^ 2 < START.Clear.Realm ^ 2 then
			return false
		end
	end
	for _, hamlet in HamletConfig.Hamlets do
		if (hamlet.X - x) ^ 2 + (hamlet.Z - z) ^ 2 < START.Clear.Hamlet ^ 2 then
			return false
		end
	end
	return Land.HeightAt(x, z) > WorldConfig.WaterLevel + 1 and Land.SlopeAt(x, z) <= START.Slope
end

-- The ground for player number `index` (1 is the first): x, z. `isBlocked` says no to a place for reasons of its own.
function GiantsField.StartOf(
	id: string,
	index: number,
	isBlocked: ((x: number, z: number) -> boolean)?
): (number, number)
	local giant = GiantsConfig.Giants[id]
	local wake, first = giant.Wake, giant.Path[1].Way[1]
	local ahead = math.atan2(first[2] - wake[2], first[1] - wake[1])
	local step = START.Step / START.Away
	local taken: { { number } } = {}
	for try = 0, TRIES - 1 do
		-- Straight ahead first, then to both sides by turns; once round, and further away the next time
		local round = math.floor(try * step / (2 * math.pi))
		local aside = math.ceil(try / 2) * step * (if try % 2 == 0 then 1 else -1)
		local away = START.Away + round * START.Apart
		local x, z = wake[1] + math.cos(ahead + aside) * away, wake[2] + math.sin(ahead + aside) * away
		if isClear(x, z) and not (isBlocked and isBlocked(x, z)) then
			local isApart = true
			for _, other in taken do
				if (other[1] - x) ^ 2 + (other[2] - z) ^ 2 < START.Apart ^ 2 then
					isApart = false
					break
				end
			end
			if isApart then
				table.insert(taken, { x, z })
				if #taken == index then
					return x, z
				end
			end
		end
	end
	return wake[1] + math.cos(ahead) * START.Away, wake[2] + math.sin(ahead) * START.Away
end

return table.freeze(GiantsField)
