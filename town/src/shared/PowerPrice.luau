--!strict
-- What the anvil asks for the step from `level` of a power to the next one, nil at the top or for an unknown power. Goods
-- that round to nothing are left out, so finer things join in as the levels rise.
local PowerConfig = require(script.Parent.Config.PowerConfig)

return function(id: string, level: number): { [string]: number }?
	local config = PowerConfig[id]
	if config == nil or level >= config.MostLevel then
		return nil
	end
	local cost: { [string]: number } = {}
	for good, amount in config.Cost do
		local rounded = math.floor(amount * config.Growth ^ level + 0.5)
		if rounded > 0 then
			cost[good] = rounded
		end
	end
	return cost
end
