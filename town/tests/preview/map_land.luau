-- The land as the map of the world shows it, for the painted picture of art/ui/map.py:
--   lune run tests/preview/map_land.luau /tmp/ui/land.json && python3 art/ui/map.py /tmp/ui
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Loader = require("../roblox_loader")

local MapLayout = Loader.Require("src/client/Ui/MapLayout.luau")
local TravelConfig = Loader.Require("src/shared/Config/TravelConfig.luau")

fs.writeFile(
	process.args[1] or "/tmp/ui/land.json",
	serde.encode("json", {
		Ratio = MapLayout.Ratio,
		Columns = TravelConfig.Map.Columns,
		Rows = TravelConfig.Map.Rows,
		Tiles = MapLayout.Tiles(function() end),
		Rivers = MapLayout.Rivers(),
		Roads = MapLayout.Roads(),
	})
)
