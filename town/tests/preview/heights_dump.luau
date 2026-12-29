-- The decks' ground as numbers, for art/land/mountains.py: `lune run tests/preview/heights_dump.luau /tmp/heights.json`
-- Per mountain the height of every cell's middle (body units), row by row, and which cells there are.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local Grid = Rig.Loader.Require("src/shared/Grid.luau")
local GridConfig = Rig.Loader.Require("src/shared/Config/GridConfig.luau")

local out = { Cell = GridConfig.Cell, Grids = {} }
for id in GridConfig.Mountains do
	local config, start = GridConfig.Grids[id], Grid.Start(id)
	local rise, land, tier = {}, {}, {}
	for row = 1, config.Rows do
		for column = 1, config.Columns do
			local cell = Grid.Cell(id, column, row)
			rise[cell] = Grid.Rise(id, column, row)
			land[cell] = string.sub(start, cell, cell) ~= "x"
			tier[cell] = Grid.Tier(id, cell)
		end
	end
	out.Grids[id] = {
		Columns = config.Columns,
		Rows = config.Rows,
		Center = { config.Center.X, config.Center.Y, config.Center.Z },
		Rise = rise,
		Land = land,
		Tier = tier,
	}
end
fs.writeFile(process.args[1] or "/tmp/heights.json", serde.encode("json", out))
