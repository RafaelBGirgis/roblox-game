-- Until the rules of CAVERNS.md are in Grid and GridConfig: a GridConfig in which the Chest is a cavern, for the pictures of
-- cavern.luau only. A cavern is ground seen from above, so everything that works on a deck works on it.
--   require("./cavern_standin")(Loader) before anything else is loaded; gives the config.
return function(Loader)
	local real = Loader.Require("src/shared/Config/GridConfig.luau")
	if real.Caverns ~= nil then
		-- The rules are here: only the switch is turned on
		local on = table.clone(real)
		on.Caverns = true
		Loader.Replace("src/shared/Config/GridConfig.luau", on)
		return on, false
	end
	local config = table.clone(real)
	local grids = table.clone(real.Grids)
	local chest = table.clone(real.Grids.Chest)
	chest.Kind = "Deck"
	chest.Columns, chest.Rows = 48, 44
	grids.Chest = chest
	config.Grids = grids
	config.Heart = { Grid = "Chest", Left = 21, Right = 28, Bottom = 19, Top = 26 }
	config.Paths = { real.Paths[2] }
	Loader.Replace("src/shared/Config/GridConfig.luau", config)
	return config, true
end
