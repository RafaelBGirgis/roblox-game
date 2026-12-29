--!nonstrict
-- CAVERNS: both
-- A save made with the other setting of GridConfig.Caverns loads without error (CAVERNS.md): the six grids start as new
-- land, what stood in them is paid back, and everything else is kept. Runs with the switch off and on; each time the
-- save of the other setting is made by hand.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local Inner = h.load("Inner")
	local KingdomSim = h.load("Sim/KingdomSim")
	local MarkCode = h.load("MarkCode")
	local TownConfig = h.load("Config/TownConfig")
	local assertStorable = require("./server_sim").assertStorable
	local test, check = h.test, h.check
	local CAVERNS = GridConfig.Caverns
	local INSIDE = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }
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

	local function expect(actual, expected, what)
		check(actual == expected, `{what or ""}: expected {expected}, got {actual}`)
	end

	-- The sizes of the six grids with the other setting, and what their cells look like there
	local function otherSize(id)
		if CAVERNS then
			return GridConfig.Caves[id].Columns * GridConfig.Caves[id].Rows
		end
		return GridConfig.CavernSizes[id].Columns * GridConfig.CavernSizes[id].Rows
	end
	local ROCK, OPEN = "0", if CAVERNS then "1" else "."

	-- A save as the other setting would have written it: land of the other size, with a dug room, buildings, marks
	-- and plans in it, a street and a house on the left shoulder, people, goods, and a heart that has grown
	local function otherSave(townId)
		local state = KingdomSim.new(townId, "Test")
		state.MostPeople = 300
		state.People.Settlers = 40
		state.Goods.Wood = 55
		state.Coins = 321
		for _, id in Grid.Ids do
			state.Open[id] = not Grid.Shape(id).Storey -- those open by their stairs (STOREYS.md)
		end
		local street = {}
		for column = 10, 15 do
			table.insert(street, Grid.Cell("LeftShoulder", column, 18))
		end
		KingdomSim.Paint(state, "LeftShoulder", street, "Road")
		local built, why = KingdomSim.Build(state, "House", "LeftShoulder", Grid.Cell("LeftShoulder", 12, 16), 2)
		check(built, `a house on the shoulder: {why}`)
		local saved = KingdomSim.Export(state)
		for _, id in INSIDE do
			local count = otherSize(id)
			local cells = {}
			for cell = 1, count do
				cells[cell] = if cell % 7 < 3 then OPEN else ROCK
			end
			saved.State.Land[id] = { Cells = table.concat(cells), Found = string.rep("1", count) }
			saved.State.Marks[id] = MarkCode.Write({ 5, 6, 7, count - 3, count })
			table.insert(saved.State.Buildings, {
				Id = 900 + #saved.State.Buildings,
				Kind = "House",
				Grid = id,
				Plot = count // 2,
				Turn = 0,
				Level = 2,
				Health = 1,
				Progress = 1,
			})
			table.insert(
				saved.State.Plans,
				{ Id = 950 + #saved.State.Plans, Kind = "House", Grid = id, Plot = 30, Turn = 0 }
			)
		end
		-- A house that would, by chance, fit the new chest where it says it stands: it is not kept there either
		local heart = GridConfig.Heart
		table.insert(saved.State.Buildings, {
			Id = 990,
			Kind = "Lantern",
			Grid = "Chest",
			Plot = Grid.Cell("Chest", heart.Left - 1, heart.Bottom + 1),
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
		})
		saved.State.NextId = 1000
		saved.State.Inner = { Found = { "Chest:1", "Skull:2", "Nowhere:9" }, Heart = 1 }
		return saved, state
	end

	test("a save of the other setting loads: the inside starts as new land, the rest is kept", function()
		for _, townId in { 7, 11, 300 } do
			local saved, before = otherSave(townId)
			assertStorable(saved)
			local state = KingdomSim.Import(saved, townId, "Test")
			check(state ~= nil, "it loads")
			for _, id in INSIDE do
				expect(state.Land[id].Cells, Grid.Start(id), `{id} starts as new land`)
				expect(state.Land[id].Found, Grid.Searched(id), `nothing is searched in {id}`)
				check(Grid.Valid(id, state.Land[id].Cells), "valid")
			end
			for _, id in { "LeftShoulder", "RightShoulder", "Back", "Crown" } do
				expect(state.Land[id].Cells, before.Land[id].Cells, `{id} is kept`)
			end
			-- What stood inside is paid back, the house on the shoulder stands
			expect(#state.Buildings, 1, "buildings")
			expect(state.Buildings[1].Grid, "LeftShoulder")
			expect(state.Buildings[1].Turn, 2)
			check(state.Goods.Wood > 55, `the houses' wood came back: {state.Goods.Wood}`)
			expect(state.Marks, nil, "marks")
			expect(state.Plans, nil, "plans")
			expect(state.People.Settlers, 40)
			expect(state.MostPeople, 300)
			-- Places follow Inner.Import: what the save names is found, what is not a place is dropped
			local inner = Inner.Of(state)
			check(inner.Found["Chest:1"] and inner.Found["Skull:2"] and not inner.Found["Nowhere:9"], "found places")
			check(inner.Heart <= inner.Shards, "a heart never exceeds its shards")
			-- And it lives on: steps, strokes and a second save
			for _ = 1, 100 do
				KingdomSim.Step(state, CALM, TownConfig.StepSeconds)
			end
			local rock
			for cell = 1, Grid.Count("Chest") do
				if KingdomSim.CanPaint(state, "Chest", cell, "Dig") and Grid.CanPaint(state, "Chest", cell, "Dig") then
					rock = cell
					break
				end
			end
			check(rock ~= nil, "there is rock to dig")
			expect((KingdomSim.Paint(state, "Chest", { rock }, "Dig")), 1)
			for _ = 1, 100 do
				KingdomSim.Step(state, CALM, TownConfig.StepSeconds)
			end
			check(Grid.IsDug(state.Land.Chest.Cells, rock), "and it is dug")
			local again = KingdomSim.Export(state)
			assertStorable(again)
			local third = KingdomSim.Import(again, townId, "Test")
			expect(third.Land.Chest.Cells, state.Land.Chest.Cells, "a save of this setting comes back as it was")
		end
	end)

	test("land of the right size with the other setting's letters starts anew as well", function()
		local state = KingdomSim.new(5, "Test")
		local saved = KingdomSim.Export(state)
		local count = Grid.Count("Chest")
		saved.State.Land.Chest.Cells = string.rep(if CAVERNS then "1" else ".", count)
		local again = KingdomSim.Import(saved, 5, "Test")
		expect(again.Land.Chest.Cells, Grid.Start("Chest"))
		saved.State.Land.Chest.Cells = string.rep("0", count) -- no heart, no ways
		again = KingdomSim.Import(saved, 5, "Test")
		expect(again.Land.Chest.Cells, Grid.Start("Chest"))
	end)
end
