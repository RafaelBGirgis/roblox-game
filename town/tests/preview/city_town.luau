-- The town in the pictures of the city view, for the screens (cityview.luau) and for the land under them (land.luau):
-- Old Moss, the richest kingdom there is, with a few homes taken away so that there is room to build in the middle.
-- With FULL=1 it is the finished kingdom instead, with all its rock packed on and a town on every shelf.
-- Also returns the plot of the last of them on each grid.
local process = require("@lune/process")

return function(Loader)
	local Grid = Loader.Require("src/shared/Grid.luau")
	local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
	local Maker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
	local full = (process.env.FULL or "") ~= ""
	local town = if full then Maker.Finished(-1, "Old Moss") else Maker.OldMoss(-1, "Old Moss", 4)
	local freed = {}
	for _, id in if full then { "LeftShoulder", "Crown", "LeftCliff2" } else { "LeftShoulder", "Crown" } do
		local middle = Grid.Place(id, CityMath.Home(town, id))
		local function far(building)
			return (Grid.Place(id, building.Plot) - middle).Magnitude
		end
		local homes = {}
		for _, building in town.Buildings do
			if building.Grid == id and building.Kind == "House" then
				table.insert(homes, building)
			end
		end
		table.sort(homes, function(a, b)
			return far(a) < far(b)
		end)
		freed[id] = homes[2].Plot
		for index = 1, 2 do
			table.remove(town.Buildings, table.find(town.Buildings, homes[index]))
		end
	end
	return town, freed
end
