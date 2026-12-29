--!nonstrict
-- CAVERNS: both
-- The shelves in packed rock (GridConfig, `Pack`): rock opens and shuts them, steps of their own lead there, one plans on
-- them as on any other land, and saves from before them come through.
return function(h)
	local CityConfig = h.load("Config/CityConfig")
	local CliffConfig = h.load("Config/CliffConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local LinkConfig = h.load("Config/LinkConfig")
	local MassConfig = h.load("Config/MassConfig")
	local Unlocks = h.load("Unlocks")
	local test, expect, check = h.test, h.expect, h.check

	local CALM = {
		Speed = 0,
		Impact = 0,
		Rain = 0,
		Sun = 0.9,
		Cold = 0,
		Submerged = 0,
		StillSeconds = 0,
		Night = false,
		Friend = false,
	}

	local function rich()
		local state = KingdomSim.new(7, "Test")
		state.MostPeople = 400
		for good in state.Goods do
			state.Goods[good], state.Limits[good] = 90000, 100000
		end
		state.Coins = 90000
		for _, id in { "LeftShoulder", "RightShoulder", "Back", "Crown" } do
			state.Open[id] = true
		end
		return state
	end
	local function pack(state, part, levels)
		for _ = 1, levels do
			check(KingdomSim.PackMass(state, part, true))
		end
	end
	local shelves = {}
	for _, id in Grid.Ids do
		if GridConfig.Grids[id].Pack then
			table.insert(shelves, id)
		end
	end
	local function shelfOf(part, number)
		return `{if part == "Back" then "Back" elseif part == "LeftArm" then "Left" else "Right"}Cliff{number}`
	end

	test("shelves: three on each arm and three on the back, each at its own level of rock", function()
		expect(#shelves).toBe(9)
		for part in GridConfig.HasShelves do
			check(MassConfig.Parts[part], part)
			local state, seen = rich(), {}
			for level = 1, MassConfig.MostLevel do
				pack(state, part, 1)
				for number = 1, 3 do
					local id = shelfOf(part, number)
					expect(state.Open[id] == true).toBe(level >= GridConfig.Grids[id].Pack.Level)
					expect(Unlocks.IsOpen(state, id)).toBe(state.Open[id] == true)
					seen[id] = state.Open[id]
				end
			end
			for number = 1, 3 do
				check(seen[shelfOf(part, number)], "never opened")
			end
		end
	end)

	test("shelves: people alone never open one, and it says which rock does", function()
		local state = rich()
		state.MostPeople = 5000
		for _ = 1, 5 do
			KingdomSim.Step(state, CALM, 1)
		end
		for _, id in shelves do
			expect(state.Open[id] == true).toBe(false)
			check(string.find(Grid.Closed(id), "rock of level"), Grid.Closed(id))
		end
	end)

	test("shelves: their steps come by themselves and can't be bought", function()
		local state = rich()
		pack(state, "Back", 2)
		expect(state.Links.BackCliff1).toBe(1)
		expect(state.Links.BackCliff2).toBeNil()
		for _, place in { Grid.LinkEnds("BackCliff1") } do
			expect(string.sub(state.Land[place.Grid].Cells, place.Cell, place.Cell)).toBe("r")
		end
		pack(state, "Back", 3)
		expect(state.Links.BackCliff2).toBe(1)
		for link, config in LinkConfig.Links do
			if config.Own then
				check(not KingdomSim.CanLink(state, link), link)
			end
		end
	end)

	test(
		"shelves: the back opens with its first shelf, so that its steps lead somewhere in a small town too",
		function()
			local state = KingdomSim.new(7, "Small")
			state.MostPeople = 40
			state.Goods.Stone, state.Limits.Stone = 90000, 100000
			check(not state.Open.Back, "closed at first")
			pack(state, "Back", 2)
			KingdomSim.Step(state, CALM, 1)
			check(state.Open.Back and state.Open.BackCliff1, "both are open")
			expect(state.Links.BackCliff1).toBe(1)
			local saved = KingdomSim.Export(state)
			check(KingdomSim.Import(saved, 7, "Small").Open.Back, "and after a save")
			check(KingdomSim.PackMass(state, "Back", false))
			KingdomSim.Step(state, CALM, 1)
			check(state.Open.Back and not state.Open.BackCliff1, "land once found stays when the rock is taken off")
			check(KingdomSim.Import(KingdomSim.Export(state), 7, "Small").Open.Back, "and after a save")
		end
	)

	test("shelves: houses and roads as on any land, and rock with houses on it stays", function()
		local state = rich()
		pack(state, "LeftArm", 2)
		local up = LinkConfig.Links.LeftCliff1
		local cell = Grid.Cell("LeftCliff1", up.ColumnB, up.RowB)
		local plot, turn = Grid.FindRoom(state, "LeftCliff1", "House")
		check(plot, "no room for a house")
		check(KingdomSim.Build(state, "House", "LeftCliff1", plot, turn or 0))
		local done, reason = KingdomSim.PackMass(state, "LeftArm", false)
		expect(done).toBe(false)
		check(#reason > 5, "no reason")
		table.clear(state.Buildings)
		check(KingdomSim.PackMass(state, "LeftArm", false))
		expect(state.Open.LeftCliff1 == true).toBe(false)
		expect(state.Links.LeftCliff1).toBeNil()
		expect(state.Land.LeftCliff1.Cells).toBe(Grid.Start("LeftCliff1"))
		pack(state, "LeftArm", 1)
		expect(string.sub(state.Land.LeftCliff1.Cells, cell, cell)).toBe("r")
	end)

	test("shelves: a castle fits on every uppermost one, and nowhere under another", function()
		local state = rich()
		for part in GridConfig.HasShelves do
			pack(state, part, MassConfig.MostLevel)
		end
		for _, id in shelves do
			local room = 0
			for cell = 1, Grid.Count(id) do
				room += if Grid.Fits(state, id, "Keep", cell, 0) then 1 else 0
			end
			expect(room > 20).toBe(GridConfig.Grids[id].Roof == nil)
		end
	end)

	test("shelves: whatever may stand under another shelf is lower than that one", function()
		local least = 9
		for _, id in shelves do
			least = math.min(least, GridConfig.Grids[id].Roof or 9)
		end
		for _, name in { "Defence", "Homes", "Kingdom", "Raw", "Services", "Small", "Workshops" } do
			for key, asset in h.load(`Config/CityMeshes/{name}`) do
				local config = CityConfig[asset.Kind]
				if config == nil or config.Place == "Cave" or GridConfig.TooTall[asset.Kind] then
					continue
				end
				local top = 0
				for _, piece in asset.Pieces or asset do
					if type(piece) == "table" and piece.At and piece.Size then
						top = math.max(top, piece.At.Y + piece.Size.Y / 2)
					end
				end
				check(top * GridConfig.Cell < least, `{key} is {top * GridConfig.Cell} high`)
			end
		end
	end)

	test("shelves: saved with what stands on them", function()
		local state = rich()
		pack(state, "RightArm", 5)
		local plot, turn = Grid.FindRoom(state, "RightCliff2", "House")
		check(KingdomSim.Build(state, "House", "RightCliff2", plot, turn or 0))
		local back = KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
		expect(back.Open.RightCliff2).toBe(true)
		expect(back.Links.RightCliff2).toBe(1)
		expect(back.Land.RightCliff2.Cells).toBe(state.Land.RightCliff2.Cells)
		expect(#back.Buildings).toBe(#state.Buildings)
	end)

	test("shelves: ledges on the arms from before are paid back, and the land is there", function()
		local state = rich()
		state.Mass = { LeftArm = 4 }
		local data = KingdomSim.Export(state)
		for good in data.State.Goods do
			data.State.Goods[good] = 0
		end
		local kind = next(CliffConfig.Kinds)
		data.State.Cliffs = { LeftArm = { kind, kind } }
		local back = KingdomSim.Import(data, 7, "Test")
		expect(back.Cliffs.LeftArm).toBeNil()
		expect(back.Open.LeftCliff1).toBe(true)
		for good, amount in CliffConfig.Kinds[kind].Cost do
			expect(back.Goods[good]).toBe(amount * 2)
		end
	end)
end
