--!nonstrict
-- CAVERNS: off
-- A save made with storeys (STOREYS.md), read by a game without caverns: what stood up there is paid back, the rest is there.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local StoreyConfig = h.load("Config/StoreyConfig")
	local expect, check, test = h.expect, h.check, h.test

	local function town()
		local state = KingdomSim.new(7, "Test")
		for good in state.Goods do
			state.Goods[good] = 100
			state.Limits[good] = 1000
		end
		local plot, turn = Grid.FindRoom(state, "LeftShoulder", "House")
		check(plot ~= nil and KingdomSim.Build(state, "House", "LeftShoulder", plot, turn or 0), "a house")
		return state
	end

	test("without caverns there is no storey and no stairs", function()
		for id in StoreyConfig.Storeys do
			check(GridConfig.Grids[id] == nil, id)
			local state = KingdomSim.new(7, "Test")
			local done, why = KingdomSim.OpenStorey(state, id)
			check(not done, id)
			expect(why).toBe("There is no floor like that.")
		end
		for _, way in GridConfig.Ways do
			check(not way.Stairs, "no stairs")
		end
		expect(Grid.Storeys("Chest")).toEqual({ "Chest" })
		expect(Grid.HighOf("Chest")).toBe(0)
	end)

	test("a save with storeys loses only them, and their price comes back", function()
		local state = town()
		local plain = KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
		local saved = KingdomSim.Export(state)
		local size = GridConfig.CavernSizes.Chest
		local count = size.Columns * size.Rows
		local by = StoreyConfig.Storeys.Chest2.Stairs.Landing
		local born = 1 + (by.Right - by.Left + 1) * (by.Back - by.Front + 1)
		-- The stairs' cell and the landing, and eleven more that were laid
		saved.State.Open.Chest2 = true
		saved.State.Land.Chest2 =
			{ Cells = string.rep("x", count - born - 11) .. string.rep(".", born + 11), Found = "" }
		saved.State.Marks = { Chest2 = "nonsense" }
		saved.State.Plans = { { Kind = "House", Grid = "Chest2", Plot = 500, Turn = 0 } }
		table.insert(
			saved.State.Buildings,
			{ Id = 77, Kind = "House", Grid = "Chest2", Plot = 500, Turn = 0, Level = 1 }
		)
		local back = KingdomSim.Import(saved, 7, "Test")
		expect(#back.Buildings).toBe(#plain.Buildings)
		expect(back.Buildings[1].Plot).toBe(plain.Buildings[1].Plot)
		check(back.Open.Chest2 == nil and back.Land.Chest2 == nil and back.Marks == nil)
		expect(#(back.Plans or {})).toBe(0)
		for id, land in plain.Land do
			expect(back.Land[id].Cells, id).toBe(land.Cells)
		end
		local price = StoreyConfig.Price[2]
		check(back.Coins >= plain.Coins + price.Coins, "coins")
		check(back.Goods.Stone >= plain.Goods.Stone + price.Goods.Stone, "stone")
		-- Wood: the stairs, eleven cells, and whatever the house gives back
		check(back.Goods.Wood >= plain.Goods.Wood + price.Goods.Wood + 11 * StoreyConfig.Cell.Wood, "wood")
		check(back.Goods.Wood <= plain.Goods.Wood + price.Goods.Wood + 11 * StoreyConfig.Cell.Wood + 100, "and no gift")
	end)

	test("nonsense in the place of a storey does no harm", function()
		for _, bad in { 5, "x", false, { Cells = 5 }, { Cells = "" } } do
			local saved = KingdomSim.Export(town())
			saved.State.Open.Chest2 = true
			saved.State.Open.Skull2 = "yes"
			saved.State.Land.Chest2 = bad
			local back = KingdomSim.Import(saved, 7, "Test")
			expect(#back.Buildings).toBe(1)
			check(back.Goods.Wood < 1000, "no gift")
		end
	end)
end
