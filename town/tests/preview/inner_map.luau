-- Writes what one town's golem is made of inside as JSON, for inner_map.py to draw.
--   lune run tests/preview/inner_map.luau [townId] > /tmp/inner.json && python3 tests/preview/inner_map.py /tmp/inner.json out.png
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local Loader = require("../roblox_loader")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local Inner = Loader.Require("src/shared/Inner.luau")
local InnerConfig = Loader.Require("src/shared/Config/InnerConfig.luau")

local townId = tonumber(process.args[1]) or 89926956
local out = { TownId = townId, Caves = {}, Rocks = {}, Places = {}, Layers = {}, Heart = GridConfig.Heart }
for id, rock in InnerConfig.Rocks do
	local c = rock.Color
	out.Rocks[id] = {
		Name = rock.Name,
		Says = rock.Says,
		Order = rock.Order,
		Glow = rock.Glow or 0,
		Color = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) },
	}
end
for id, place in InnerConfig.Places do
	out.Places[id] = { Name = place.Name, Says = place.Says }
end
for index, layer in InnerConfig.Layers do
	out.Layers[index] = { Name = layer.Name, Shade = layer.Shade }
end
for _, id in Inner.Caves do
	local config = GridConfig.Grids[id]
	local rocks, layers = {}, {}
	for cell = 1, Grid.Count(id) do
		local rock, layer = Inner.Rock(townId, id, cell)
		rocks[cell] = InnerConfig.Rocks[rock].Order
		layers[cell] = layer
	end
	local spots = {}
	for _, spot in Inner.Spots(townId, id) do
		table.insert(spots, {
			Id = spot.Id,
			Left = spot.Left,
			Bottom = spot.Bottom,
			Right = spot.Right,
			Top = spot.Top,
			Layer = spot.Layer,
		})
	end
	local column, row = Inner.Entrance(id)
	out.Caves[id] = {
		Name = config.Name,
		Says = InnerConfig.Strata[id].Says,
		Columns = config.Columns,
		Rows = config.Rows,
		Faces = config.Faces,
		Start = Grid.Start(id),
		Rocks = rocks,
		Layers = layers,
		Spots = spots,
		Entrance = { column, row },
	}
end
stdio.write(serde.encode("json", out))
