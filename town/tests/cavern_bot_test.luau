--!nonstrict
-- CAVERNS: on
-- The simulated player in caverns (CAVERNS.md): it digs rock away and builds a town on the floors. The pace of a whole
-- game is kingdom_bot_test's business, which runs with the switch on as well; this looks at what the first hour leaves.
return function(h)
	local play = require("./kingdom_bot")(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local test, check = h.test, h.check

	test("an hour of play: rock is dug, and buildings stand on cavern floors with roads to their doors", function()
		check(GridConfig.Caverns, "this file runs with the switch on")
		local log = play({ minutes = 60, jumpEvery = 60, jump = 0.5 })
		local state = log.State
		local inside, joined, kinds = 0, 0, {}
		local reach = Grid.Reach(state)
		for _, building in state.Buildings do
			if Grid.Shape(building.Grid).Cavern then
				inside += 1
				joined += if reach[building.Id] then 1 else 0
				kinds[building.Kind] = true
				for _, cell in Grid.Footprint(building.Grid, building.Kind, building.Plot, building.Turn) do
					local ground = string.sub(state.Land[building.Grid].Cells, cell, cell)
					check(ground == ".", `{building.Kind} in {building.Grid} stands on "{ground}"`)
				end
			end
		end
		local count = 0
		for _ in kinds do
			count += 1
		end
		local roads, floor, rock = 0, 0, 0
		for cell = 1, Grid.Count("Chest") do
			local ground = string.sub(state.Land.Chest.Cells, cell, cell)
			roads += if ground == "r" then 1 else 0
			floor += if ground == "." then 1 else 0
			rock += if ground == "0" then 1 else 0
		end
		print(
			`  after an hour: {inside} of {#state.Buildings} buildings in caverns ({count} kinds), {state.Totals.Dug} cells dug, `
				.. `chest: {floor} floor, {roads} road, {rock} rock; {log.Lost or 0} rooms given up`
		)
		check(inside >= 12, `{inside} buildings in caverns`)
		check(joined >= inside - 2, `{joined} of {inside} have a road to the heart`)
		check(count >= 4, `{count} kinds of building in caverns`)
		check(state.Totals.Dug >= 200, `{state.Totals.Dug} cells dug`)
		check(roads > 23, `{roads} cells of road in the chest: more than at birth`)
		check((log.Lost or 0) <= 2, `{log.Lost} rooms were never dug`)
		for _, id in Grid.Ids do
			check(Grid.Valid(id, state.Land[id].Cells), `{id} is valid land`)
		end
	end)
end
