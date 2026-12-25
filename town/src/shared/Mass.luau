--!strict
-- What the rock packed onto a golem costs and does (Config/MassConfig). Pure. `levels`: key of MassConfig.Parts → level,
-- a part without any is missing.
local MassConfig = require(script.Parent.Config.MassConfig)

export type Levels = { [string]: number }

local Mass = {}

-- Stone for the step from `level` to the next one; nil at the top.
function Mass.Cost(level: number): number?
	if level >= MassConfig.MostLevel then
		return nil
	end
	return math.floor(MassConfig.Stone * MassConfig.Growth ^ level + 0.5)
end

-- Stone that comes back when the topmost of `level` levels is taken off; nil when there is none.
function Mass.Refund(level: number): number?
	local paid = if level > 0 then Mass.Cost(level - 1) else nil
	return if paid then math.floor(paid * MassConfig.GiveBack) else nil
end

-- What all parts that give this add up to: 1 = a new golem.
function Mass.Factor(levels: Levels, gives: string): number
	local factor = 1
	for id, part in MassConfig.Parts do
		if part.Gives == gives then
			factor += (levels[id] or 0) * part.PerLevel
		end
	end
	return factor
end

-- Share of its speed that a golem keeps under this weight.
function Mass.Speed(levels: Levels): number
	local total = 0
	for id in MassConfig.Parts do
		total += levels[id] or 0
	end
	return 1 - total * MassConfig.SlowPerLevel
end

return table.freeze(Mass)
