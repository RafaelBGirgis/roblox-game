--!nonstrict
-- CAVERNS: both
-- Bridges and stairs between the towns (LinkConfig): what they cost, what they join, and that they last.
return function(h)
	local CityConfig = h.load("Config/CityConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomPatch = h.load("KingdomPatch")
	local KingdomSim = h.load("Sim/KingdomSim")
	local LinkConfig = h.load("Config/LinkConfig")
	local test, expect, check = h.test, h.expect, h.check

	local function town()
		local state = KingdomSim.new(7, "Test")
		for _, id in Grid.Ids do
			state.Open[id] = true
		end
		for good in state.Goods do
			state.Goods[good] = 60
		end
		return state
	end
	local function road(state, id, left, bottom, right, top)
		for row = bottom, top do
			for column = left, right do
				local land = state.Land[id]
				land.Cells = Grid.Set(land.Cells, Grid.Cell(id, column, row), "r")
			end
		end
	end

	test("every link ends on ground of two towns, away from the ways and from the other links", function()
		local taken = {}
		for link, config in LinkConfig.Links do
			local a, b = Grid.LinkEnds(link)
			check(a.Grid == config.A and b.Grid == config.B and a.Grid ~= b.Grid, link)
			for _, place in { a, b } do
				check(Grid.Of(place.Grid).Kind == "Deck", link)
				check(
					string.sub(Grid.Start(place.Grid), place.Cell, place.Cell) == ".",
					`{link}: no free ground in {place.Grid}`
				)
				check(not Grid.IsWay(place.Grid, place.Cell), link)
				local key = `{place.Grid} {place.Cell}`
				check(not taken[key], `{link}: another ends at {key}`)
				taken[key] = true
			end
		end
		for _, level in LinkConfig.Levels do
			for good, amount in level.Cost do
				check(h.load("Config/GoodsConfig")[good].Limit >= amount, `{good}: more than a new town can store`)
			end
		end
	end)

	test("a bridge costs goods, needs open towns and free ends, and joins the roads", function()
		local state = town()
		state.Open.Crown = false
		local a, b = Grid.LinkEnds("LeftCrown")
		local done, reason = KingdomSim.Link(state, "LeftCrown")
		expect(done).toBe(false)
		check(string.find(reason, "Crown") ~= nil, reason)
		state.Open.Crown = true
		expect(Grid.Path(state, a.Grid, a.Cell, b.Grid, b.Cell)).toBe(nil)

		state.Goods.Stone = 3
		expect((KingdomSim.Link(state, "LeftCrown"))).toBe(false)
		expect(state.Goods.Wood).toBe(60)
		state.Goods.Stone = 60
		expect((KingdomSim.Link(state, "LeftCrown"))).toBe(true)
		expect(state.Goods.Stone).toBe(60 - LinkConfig.Levels[1].Cost.Stone)
		expect(state.Goods.Wood).toBe(60 - LinkConfig.Levels[1].Cost.Wood)
		expect(state.Links.LeftCrown).toBe(1)
		local path = Grid.Path(state, a.Grid, a.Cell, b.Grid, b.Cell)
		expect(#path).toBe(2)
		expect(Grid.LinkAt(state, a.Grid, a.Cell)).toBe("LeftCrown")

		-- Another town without it knows nothing of it, and this one still does after that was asked
		local other = town()
		expect(Grid.Path(other, a.Grid, a.Cell, b.Grid, b.Cell)).toBe(nil)
		expect(#Grid.Path(state, a.Grid, a.Cell, b.Grid, b.Cell)).toBe(2)
		expect(#Grid.Neighbours(state, a.Grid, a.Cell)).toBe(1)

		-- Its ends stay road
		for _, tool in { "Clear", "Water", "Wall" } do
			expect((Grid.CanPaint(state, a.Grid, a.Cell, tool)), tool).toBe(false)
		end
		expect((Grid.Fits(state, a.Grid, "Gatehouse", a.Cell, 0))).toBe(false)
		expect((KingdomSim.Link(state, "Nowhere"))).toBe(false)
	end)

	test("a town that only a bridge leads to is reached, and a storehouse serves over it", function()
		local state = town()
		-- From the heart's way to the right shoulder on to the end of the long bridge
		local reached = Grid.Reached(state)
		local from, to = "LeftShoulder", "RightShoulder"
		if not reached[from] then
			from, to = to, from
		end
		check(reached[from] == true and not reached[to], "a new town reaches one shoulder")
		local a, b = Grid.LinkEnds("Shoulders")
		local near, far = if a.Grid == from then a else b, if a.Grid == from then b else a
		local column, row = Grid.At(from, near.Cell)
		for _, way in GridConfig.Ways do
			local c, r =
				if way.A == from then way.ColumnA else way.ColumnB, if way.A == from then way.RowA else way.RowB
			if (way.A == "Chest" and way.B == from) or (way.B == "Chest" and way.A == from) then
				road(state, from, math.min(c, column), r, math.max(c, column), r)
				road(state, from, column, math.min(r, row), column, math.max(r, row))
			end
		end
		expect((KingdomSim.Link(state, "Shoulders"))).toBe(true)
		expect(Grid.Reached(state)[to]).toBe(true)
		local farColumn, farRow = Grid.At(far.Grid, far.Cell)
		road(state, far.Grid, farColumn, farRow - 4, farColumn, farRow)
		-- A house beside the new road over there is part of the town
		local built = false
		for _, side in { -2, 2 } do
			for turn = 0, 3 do
				local c = farColumn + side
				if not built and c >= 2 and c <= Grid.Of(to).Columns - 1 then
					local plot = Grid.Cell(to, c, farRow - 2)
					if Grid.Fits(state, to, "House", plot, turn) then
						state.Goods.Wood = 60
						built = KingdomSim.Build(state, "House", to, plot, turn)
						if built and not Grid.Reach(state)[state.Buildings[#state.Buildings].Id] then
							table.remove(state.Buildings)
							built = false
						end
					end
				end
			end
		end
		check(built, "a house beyond the bridge is not reached")
	end)

	test("the second level lets the stores hold more, and there is no third", function()
		local state = town()
		KingdomSim.Link(state, "LeftBack")
		local before = state.Limits.Wood
		expect((KingdomSim.Link(state, "LeftBack"))).toBe(true)
		expect(state.Limits.Wood).toBe(before + LinkConfig.Levels[2].Stock)
		expect(KingdomSim.LinkCost(state, "LeftBack")).toBe(nil)
		expect((KingdomSim.Link(state, "LeftBack"))).toBe(false)
	end)

	test("links are saved and sent, and one whose end is no road any more is gone", function()
		local state = town()
		state.MostPeople = 1000
		KingdomSim.Link(state, "LeftBack")
		KingdomSim.Link(state, "LeftBack")
		KingdomSim.Link(state, "Shoulders")
		local saved = KingdomSim.Export(state)
		local again = KingdomSim.Import(saved, 7, "Test")
		expect(again.Links).toEqual({ LeftBack = 2, Shoulders = 1 })
		expect(again.Limits.Wood).toBe(state.Limits.Wood)
		local a = Grid.LinkEnds("Shoulders")
		saved.State.Land[a.Grid].Cells = Grid.Set(saved.State.Land[a.Grid].Cells, a.Cell, ".")
		expect(KingdomSim.Import(saved, 7, "Test").Links).toEqual({ LeftBack = 2 })
		saved.State.Links = { LeftBack = 99, Nowhere = 1, Shoulders = "x" }
		local odd = KingdomSim.Import(saved, 7, "Test")
		check((odd.Links.LeftBack or 0) <= #LinkConfig.Levels and odd.Links.Nowhere == nil, "odd values")
		saved.State.Links = nil
		expect(KingdomSim.Import(saved, 7, "Test").Links).toEqual({})
		check(CityConfig.House ~= nil and KingdomPatch ~= nil, "loaded")
	end)

	test("Old Moss has every link, with streets to both ends", function()
		local moss = h.load("Sim/KingdomMaker").OldMoss(1, "Old Moss", 5)
		for link, config in LinkConfig.Links do
			if config.Own then
				continue -- the steps to the shelves come with the rock, and he has packed none
			end
			expect(moss.Links[link], link).toBe(#LinkConfig.Levels)
			for _, place in { Grid.LinkEnds(link) } do
				check(#Grid.Neighbours(moss, place.Grid, place.Cell) >= 2, `{link}: no street in {place.Grid}`)
			end
		end
	end)
end
