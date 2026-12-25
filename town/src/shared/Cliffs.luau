--!strict
-- The rules of the ledges in a golem's packed rock (Config/CliffConfig). Pure. `Settled`: key of MassConfig.Parts → what
-- stands on its ledges, from the first ledge on (keys of CliffConfig.Kinds); a part without any is missing.
local CliffConfig = require(script.Parent.Config.CliffConfig)
local MassConfig = require(script.Parent.Config.MassConfig)

export type Settled = { [string]: { string } }

local Cliffs = {}

-- How many ledges a part has at this level of rock
function Cliffs.Open(part: string, level: number): number
	local every = CliffConfig.LevelsPerLedge[part]
	return if every then math.floor(math.clamp(level, 0, MassConfig.MostLevel) / every) else 0
end

-- How many of all ledges hold this kind
function Cliffs.Count(settled: Settled, kind: string): number
	local count = 0
	for _, list in settled do
		for _, held in list do
			count += if held == kind then 1 else 0
		end
	end
	return count
end

function Cliffs.Beds(settled: Settled): number
	local beds = 0
	for kind, config in CliffConfig.Kinds do
		beds += (config.Beds or 0) * Cliffs.Count(settled, kind)
	end
	return beds
end

-- What all ledges make in a minute, by good
function Cliffs.Makes(settled: Settled): { [string]: number }
	local made: { [string]: number } = {}
	for kind, config in CliffConfig.Kinds do
		local count = if config.Makes then Cliffs.Count(settled, kind) else 0
		if config.Makes and count > 0 then
			made[config.Makes.Good] = (made[config.Makes.Good] or 0) + config.Makes.PerMinute * count
		end
	end
	return made
end

-- What comes back when a ledge with this on it is cleared
function Cliffs.Refund(kind: string): { [string]: number }
	local back: { [string]: number } = {}
	for good, amount in CliffConfig.Kinds[kind].Cost do
		back[good] = math.floor(amount * CliffConfig.GiveBack)
	end
	return back
end

return table.freeze(Cliffs)
