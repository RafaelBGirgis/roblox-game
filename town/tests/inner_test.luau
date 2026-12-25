--!nonstrict
-- What the golem is made of inside (INNER.md): rock, layers, hidden places and the heart.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local Inner = h.load("Inner")
	local InnerConfig = h.load("Config/InnerConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local expect, test, check = h.expect, h.test, h.check
	local TOWNS = { -5, 1, 77, 123456, 89926956, 2 ^ 31 + 5 }
	for townId = 2, 60 do
		table.insert(TOWNS, townId * 7919)
	end

	local function fresh(townId)
		return KingdomSim.new(townId or -5, "Test")
	end

	test("every good the rock and the places give is a real good", function()
		for id, rock in InnerConfig.Rocks do
			for good in rock.Gives do
				check(GoodsConfig[good] ~= nil, `{id} gives {good}`)
			end
		end
		for id, place in InnerConfig.Places do
			for good in place.Gives or {} do
				check(GoodsConfig[good] ~= nil, `{id} gives {good}`)
			end
			for good in place.Yields or {} do
				check(GoodsConfig[good] ~= nil, `{id} yields {good}`)
			end
			check(#place.Texts > 0, id)
		end
		for _, level in InnerConfig.Heart.Levels do
			for good in level.Cost do
				check(GoodsConfig[good] ~= nil, `the heart costs {good}`)
			end
		end
	end)

	test("every cave has strata and every deck has none", function()
		for _, id in Grid.Ids do
			local isCave = GridConfig.Grids[id].Kind == "Cave"
			expect((InnerConfig.Strata[id] ~= nil)).toBe(isCave)
			expect((Inner.Rock(1, id, 1)) ~= nil).toBe(isCave)
		end
	end)

	test("rock is the same every time, differs between towns, and every kind turns up", function()
		local seen = {}
		local differs = 0
		for _, townId in TOWNS do
			for _, id in Inner.Caves do
				for cell = 1, Grid.Count(id) do
					local rock, layer = Inner.Rock(townId, id, cell)
					local again, layerAgain = Inner.Rock(townId, id, cell)
					check(rock == again and layer == layerAgain, "same again")
					check(layer >= 1 and layer <= 3, "layer")
					seen[rock] = (seen[rock] or 0) + 1
					if rock ~= Inner.Rock(townId + 1, id, cell) then
						differs += 1
					end
					check(Inner.Toil(townId, id, cell) > 0.3 and Inner.Toil(townId, id, cell) < 3.5, "toil")
				end
			end
		end
		for id in InnerConfig.Rocks do
			check((seen[id] or 0) > 20, `{id} is hardly anywhere: {seen[id] or 0}`)
		end
		check(differs > 1000, "towns differ")
	end)

	test("the cells beside the heart are the first layer, the far corners the third", function()
		local heart = GridConfig.Heart
		expect(Inner.Layer("Chest", Grid.Cell("Chest", heart.Left - 1, heart.Bottom))).toBe(1)
		expect(Inner.Layer("Chest", Grid.Cell("Chest", 1, 1))).toBe(3)
		for _, id in Inner.Caves do
			local column, row = Inner.Entrance(id)
			expect(Inner.Layer(id, Grid.Cell(id, math.floor(column), math.floor(row)))).toBe(1)
			local layers = {}
			for cell = 1, Grid.Count(id) do
				layers[Inner.Layer(id, cell)] = true
			end
			check(layers[1] and layers[2] and layers[3], `{id} has three layers`)
		end
	end)

	test("places lie in rock that may be dug, apart from each other, in every town", function()
		for _, townId in TOWNS do
			local state = fresh(townId)
			for _, id in Grid.Ids do
				state.Open[id] = true
			end
			local shards = 0
			for _, id in Inner.Caves do
				local used = {}
				local wanted = 0
				for _, hidden in InnerConfig.Hides[id] do
					wanted += hidden.Count
				end
				local spots = Inner.Spots(townId, id)
				check(#spots == wanted, `{id} of {townId}: {#spots} of {wanted} places`)
				local start = Grid.Start(id)
				for _, spot in spots do
					local place = InnerConfig.Places[spot.Id]
					expect(#spot.Cells).toBe(place.Wide * place.High)
					shards += place.Shards or 0
					for _, cell in spot.Cells do
						check(not used[cell], "places overlap")
						used[cell] = true
						check(string.sub(start, cell, cell) == "0", "a place in open ground")
						check(not Grid.IsHeart(id, cell) and not Grid.IsWay(id, cell), "a place in the heart or a way")
						check(Grid.CanMark(state, id, cell), `{spot.Id} in {id} can't be dug`)
						check(Inner.SpotAt(townId, id, cell) == spot, "SpotAt")
					end
				end
			end
			-- The heart can always grow all the way
			expect(shards).toBe(#Inner.Caves)
			check(shards >= InnerConfig.Heart.Levels[#InnerConfig.Heart.Levels].Shards, "enough shards")
		end
	end)

	test("a place is found once, gives once, and an old chamber opens whole", function()
		local state = fresh(7)
		local chamber
		for _, spot in Inner.Spots(7, "Chest") do
			if spot.Id == "OldChamber" then
				chamber = spot
				break
			end
		end
		check(chamber ~= nil, "a chamber in the chest")
		expect(Inner.PlaceAt(state, "Chest", chamber.Cells[1])).toBe(nil)
		local find = Inner.Unearth(state, "Chest", chamber.Cells[1])
		expect(find.Spot).toBe(chamber)
		expect(#find.Opens).toBe(#chamber.Cells - 1)
		check(find.Coins > 0, "coins")
		expect(Inner.PlaceAt(state, "Chest", chamber.Cells[2])).toBe(chamber)
		local again = Inner.Unearth(state, "Chest", chamber.Cells[2])
		expect(again.Spot).toBe(nil)
		expect(again.Coins).toBe(0)
		expect(#Inner.Found(state, "Chest")).toBe(1)
	end)

	test("hints show only beside open ground and stop once found", function()
		local state = fresh(7)
		local spot = Inner.Spots(7, "Chest")[1]
		expect(next(Inner.Hints(state, "Chest"))).toBe(nil)
		local column, row = Grid.At("Chest", spot.Cells[1])
		local beside = Grid.Cell("Chest", column - 1, row)
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, beside, "1")
		expect(Inner.Hints(state, "Chest")[spot.Cells[1]]).toBe(spot.Id)
		Inner.Unearth(state, "Chest", spot.Cells[1])
		expect(next(Inner.Hints(state, "Chest"))).toBe(nil)
	end)

	test("springs and gardens yield for ever, and warmth helps what works with fire nearby", function()
		local state = fresh(7)
		expect(next(Inner.Yields(state))).toBe(nil)
		expect(Inner.Cheer(state)).toBe(0)
		local vein
		for _, id in Inner.Caves do
			for _, spot in Inner.Spots(7, id) do
				Inner.Unearth(state, id, spot.Cells[1])
				if spot.Id == "EmberVein" and id == "Chest" then
					vein = spot
				end
			end
		end
		local yields = Inner.Yields(state)
		check(yields.Water >= 6 and yields.Mushrooms >= 4 and yields.Wood >= 3, "yields")
		check(Inner.Cheer(state) > 0 and Inner.Cheer(state) <= InnerConfig.MostCheer, "cheer")
		expect(Inner.Shards(state)).toBe(#Inner.Caves)
		check(Inner.IsFiery("HeartForge") and Inner.IsFiery("Brickworks") and not Inner.IsFiery("Bakery"), "fiery")
		local near = Grid.Cell("Chest", vein.Left - 3, vein.Bottom)
		expect(Inner.WorkAt(state, "HeartForge", "Chest", near)).toBe(InnerConfig.Places.EmberVein.Warmth.Work)
		expect(Inner.WorkAt(state, "Bakery", "Chest", near)).toBe(1)
		expect((Inner.WarmthAt(state, "LeftShoulder", 5))).toBe(1)
	end)

	test("the heart grows with shards and goods, one level at a time", function()
		local state = fresh(7)
		local allowed, reason = Inner.CanGrowHeart(state)
		expect(allowed).toBe(false)
		check(string.find(reason, "shard") ~= nil, reason)
		for _, id in Inner.Caves do
			for _, spot in Inner.Spots(7, id) do
				if spot.Id == "HeartShard" then
					Inner.Unearth(state, id, spot.Cells[1])
				end
			end
		end
		allowed, reason = Inner.CanGrowHeart(state)
		expect(allowed).toBe(false)
		check(string.find(reason, "shard") == nil, reason)
		for good in GoodsConfig do
			state.Goods[good] = 2000
		end
		for level = 1, #InnerConfig.Heart.Levels do
			expect((Inner.GrowHeart(state))).toBe(true)
			expect(Inner.Heart(state)).toBe(level)
		end
		expect((Inner.GrowHeart(state))).toBe(false)
		check(Inner.DigBoost(state) > 1 and Inner.HealthBoost(state) > 1, "boosts")
		check(state.Goods.Coal < 2000, "paid")
		check(Inner.WorkAt(state, "HeartForge", "LeftShoulder", 5) > 1, "the heart fires the forge everywhere")
	end)

	test("saving keeps what was found and trusts nothing", function()
		local state = fresh(7)
		expect(Inner.Export(state)).toBe(nil)
		for _, id in Inner.Caves do
			for _, spot in Inner.Spots(7, id) do
				if spot.Id == "HeartShard" then
					Inner.Unearth(state, id, spot.Cells[1])
				end
			end
		end
		for good in GoodsConfig do
			state.Goods[good] = 2000
		end
		Inner.GrowHeart(state)
		Inner.GrowHeart(state)
		local saved = Inner.Export(state)
		local other = fresh(7)
		Inner.Import(other, saved)
		expect(Inner.Heart(other)).toBe(2)
		expect(Inner.Shards(other)).toBe(#Inner.Caves)
		local cheat = fresh(7)
		Inner.Import(cheat, { Found = { "Chest:99", 5, "Nowhere:1" }, Heart = 5 })
		expect(Inner.Heart(cheat)).toBe(0)
		expect(Inner.Shards(cheat)).toBe(0)
		Inner.Import(cheat, "nonsense")
		expect(Inner.Heart(cheat)).toBe(0)
		Inner.Import(cheat, { Heart = 0 / 0 })
		expect(Inner.Heart(cheat)).toBe(0)
	end)
end
