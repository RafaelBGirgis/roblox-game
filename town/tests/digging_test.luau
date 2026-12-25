--!nonstrict
-- CAVERNS: off
-- Digging that takes time (KINGDOM.md, "Second round"): marks, how fast it goes, time away, saving and sending.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomPatch = h.load("KingdomPatch")
	local KingdomSim = h.load("Sim/KingdomSim")
	local MarkCode = h.load("MarkCode")
	local TownConfig = h.load("Config/TownConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local DIG = TownConfig.Kingdom.Digging
	local HEART = GridConfig.Heart
	local DT = TownConfig.StepSeconds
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

	local function fresh(townId)
		return KingdomSim.new(townId or -5, "Test")
	end

	local function run(state, seconds)
		local events = {}
		for _ = 1, math.ceil(seconds / DT) do
			for _, event in KingdomSim.Step(state, CALM, DT) do
				table.insert(events, event)
			end
		end
		return events
	end

	-- Rock under the start cave, the nearest row first
	local function below(rows, columns)
		local cells = {}
		for row = HEART.Bottom - 1, HEART.Bottom - rows, -1 do
			for column = HEART.Left, HEART.Left + columns - 1 do
				local cell = Grid.Cell("Chest", column, row)
				if not Grid.IsDug(Grid.Start("Chest"), cell) then
					table.insert(cells, cell)
				end
			end
		end
		return cells
	end

	local function dugOf(state, cells)
		local count = 0
		for _, cell in cells do
			count += if Grid.IsDug(state.Land.Chest.Cells, cell) then 1 else 0
		end
		return count
	end

	test("a stroke only marks; unmark cancels; both are free", function()
		local state = fresh()
		local cells = below(8, 6)
		local before, goods = state.Land.Chest.Cells, table.clone(state.Goods)
		expect((KingdomSim.Paint(state, "Chest", cells, "Dig"))).toBe(#cells)
		expect((KingdomSim.Paint(state, "Chest", cells, "Dig"))).toBe(0)
		expect(state.Land.Chest.Cells).toBe(before)
		expect(#state.Marks.Chest).toBe(#cells)
		expect((KingdomSim.Paint(state, "Chest", { cells[1], cells[2], 1 }, "Unmark"))).toBe(2)
		expect(state.Marks.Chest[1]).toBe(cells[3])
		expect((KingdomSim.Paint(state, "Chest", cells, "Unmark"))).toBe(#cells - 2)
		expect(state.Marks).toBe(nil)
		run(state, 20)
		expect(state.Land.Chest.Cells).toBe(before)
		for good, amount in goods do
			check(state.Goods[good] >= amount - 1 or good == "Water" or good == "Mushrooms", good)
		end
	end)

	test("the first cells are quick, later ones take their time", function()
		local state = fresh()
		local cells = below(16, 6)
		KingdomSim.Paint(state, "Chest", cells, "Dig")
		local events = run(state, DIG.QuickCells / DIG.QuickRate + 1)
		local quick = dugOf(state, cells)
		check(quick >= DIG.QuickCells and quick <= DIG.QuickCells + 6, `{quick} cells`)
		expect(state.Totals.Dug).toBe(quick)
		local told = 0
		for _, event in events do
			if event.Kind == "Painted" and event.Id == "Dig" then
				told += #event.Cells
			end
		end
		expect(told).toBe(quick)
		check(state.Digging and state.Digging.Grid == "Chest", "nobody digs")
		run(state, 20)
		local slow = dugOf(state, cells) - quick
		check(slow >= 20 * DIG.Least - 4 and slow <= 20 * DIG.Most + 4, `{slow} cells`)
		check(math.abs(slow - 20 * state.DigRate) <= 5, `{slow} cells at {state.DigRate} a second`)
		run(state, 400)
		expect(dugOf(state, cells)).toBe(#cells)
		expect(state.Marks).toBe(nil)
		expect(state.Digging).toBe(nil)
	end)

	test("oldest first, and only what touches a cave", function()
		local state = fresh()
		state.Totals.Dug = 1000
		local far = Grid.Cell("Chest", 3, 3)
		local cells = below(6, 1)
		KingdomSim.Paint(state, "Chest", { far }, "Dig")
		KingdomSim.Paint(state, "Chest", cells, "Dig")
		run(state, 60)
		expect(dugOf(state, cells)).toBe(#cells)
		expect(#state.Marks.Chest).toBe(1)
		expect(state.Digging).toBe(nil)
		check(not Grid.IsDug(state.Land.Chest.Cells, far))
	end)

	test("hands, tools and the pick speed it up, the way there slows it down", function()
		local function rate(change, grid)
			local state = fresh()
			state.Totals.Dug = 1000
			state.Open.LeftArm = true
			local near = Grid.Cell("Chest", HEART.Left, HEART.Bottom - 6)
			state.Marks = { [grid or "Chest"] = { near } }
			state.Digging = { Grid = grid or "Chest", Cell = near, Share = 0 }
			change(state)
			KingdomSim.Step(state, CALM, 0.01)
			return state.DigRate
		end
		local base = rate(function() end)
		check(rate(function(state)
			state.People.Settlers = 60
		end) > base * 1.5)
		check(rate(function(state)
			state.Goods.Tools = 40
		end) > base * 1.3)
		check(rate(function(state)
			state.Power.Pick = 5
		end) > base * 1.2)
		check(rate(function() end, "LeftArm") < base)
		local most = rate(function(state)
			state.People.Settlers, state.Goods.Tools, state.Power.Pick = 3000, 60, 15
		end)
		expect(most).toBe(DIG.Most)
	end)

	test("there is a most of marks, and a word about it", function()
		local state = fresh()
		local all = {}
		for cell = 1, Grid.Count("Chest") do
			table.insert(all, cell)
		end
		local count, reason = KingdomSim.Paint(state, "Chest", all, "Dig")
		expect(count).toBe(DIG.MostMarks)
		check(type(reason) == "string")
		expect(KingdomSim.MarkCount(state)).toBe(DIG.MostMarks)
	end)

	test("they dig on while the golem sleeps, as fast as before", function()
		local state = fresh()
		state.Totals.Dug = 1000
		local cells = below(20, 6)
		KingdomSim.Paint(state, "Chest", cells, "Dig")
		run(state, 5)
		local before, rate = dugOf(state, cells), state.DigRate
		local copy = KingdomSim.Import(KingdomSim.Export(state), -5, "Test")
		KingdomSim.Away(copy, 40)
		local dug = dugOf(copy, cells) - before
		check(math.abs(dug - 40 * rate) <= 1, `{dug} cells in 40 s at {rate}`)
		KingdomSim.Away(copy, 8 * 3600)
		expect(dugOf(copy, cells)).toBe(#cells)
		expect(copy.Marks).toBe(nil)
	end)

	test("marks survive a save; damaged ones are left out", function()
		local state = fresh()
		local cells = below(10, 6)
		KingdomSim.Paint(state, "Chest", cells, "Dig")
		local data = KingdomSim.Export(state)
		assertStorable(data)
		local copy = KingdomSim.Import(data, -5, "Test")
		expect(table.concat(copy.Marks.Chest, " ")).toBe(table.concat(state.Marks.Chest, " "))
		for _, text in { "zz", "0", "?!", 7, "__", MarkCode.Write({ cells[1], cells[1], 9 }) } do
			data.State.Marks = { Chest = text, Crown = "0102", Nowhere = "01" }
			local damaged = KingdomSim.Import(data, -5, "Test")
			check(damaged ~= nil)
			for grid, list in damaged.Marks or {} do
				expect(grid).toBe("Chest")
				check(#list <= 2)
			end
		end
	end)

	test("a floor stays through a save", function()
		local state = fresh()
		local cells = below(6, 6)
		KingdomSim.DigNow(state, "Chest", cells)
		state.Goods.Wood = 40
		local laid = KingdomSim.Paint(state, "Chest", cells, "Floor")
		expect(laid).toBe(#cells)
		expect(state.Goods.Wood).toBe(40 - #cells * TownConfig.Kingdom.Paint.Floor.Wood)
		local copy = KingdomSim.Import(KingdomSim.Export(state), -5, "Test")
		expect(copy.Land.Chest.Cells).toBe(state.Land.Chest.Cells)
		expect(copy.Land.Chest.Found).toBe(state.Land.Chest.Found)
		expect((KingdomSim.Paint(state, "Chest", cells, "Clear"))).toBe(#cells)
		expect(string.find(state.Land.Chest.Cells, "2", 1, true)).toBe(nil)
	end)

	test("a town of the smaller grid is paid back and starts again", function()
		local state = fresh(8)
		state.People.Settlers = 30
		state.MostPeople = 70
		state.Goods.Wood, state.Coins = 10, 100
		local data = KingdomSim.Export(state)
		data.Version = 2
		data.State.Land.Chest = { Cells = string.rep("0", 400), Found = string.rep("0", 400) }
		data.State.Buildings = {
			{ Id = 1, Kind = "House", Grid = "Chest", Plot = 150, Turn = 0, Level = 1, Health = 1, Progress = 1 },
			{
				Id = 2,
				Kind = "Market",
				Grid = "LeftShoulder",
				Plot = 90,
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
			},
		}
		local copy = KingdomSim.Import(data, 8, "Test")
		expect(#copy.Buildings).toBe(0)
		expect(copy.MostPeople).toBe(70)
		expect(copy.Land.Chest.Cells).toBe(Grid.Start("Chest"))
		local CityConfig = h.load("Config/CityConfig")
		expect(copy.Goods.Wood).toBe(10 + (CityConfig.House.Cost.Wood or 0) + (CityConfig.Market.Cost.Wood or 0))
		expect(copy.Coins).toBe(100 + CityConfig.House.Coins + CityConfig.Market.Coins)
		run(copy, 5)
	end)

	test("the player's client knows every mark, for little", function()
		local state = fresh()
		local client = KingdomSim.Import(KingdomSim.Export(state), -5, "Test")
		local base = KingdomPatch.Base(state, "Mine", 0)
		local now, letters, most = 0, 0, 0
		local function send()
			now += 1
			local patch = KingdomPatch.Diff(base, state, now, true)
			if patch then
				for _, text in patch.Marks or {} do
					letters += #text
					most = math.max(most, #text)
				end
				KingdomPatch.Apply(client, table.clone(patch))
			end
			local function shown(town)
				return table.concat(town.Marks and town.Marks.Chest or {}, " ")
			end
			expect(shown(client)).toBe(shown(state))
			expect(client.Land.Chest.Cells).toBe(state.Land.Chest.Cells)
		end
		local cells = below(20, 10)
		for first = 1, #cells, 20 do
			KingdomSim.Paint(state, "Chest", table.move(cells, first, first + 19, 1, {}), "Dig")
			send()
			run(state, 1)
			send()
		end
		check(most <= 41, `{most} letters for one stroke`)
		check(letters <= #cells * 2 + 40, `{letters} letters for {#cells} cells`)
		KingdomSim.Paint(state, "Chest", { cells[#cells - 1], cells[#cells - 7] }, "Unmark")
		send()
		KingdomPatch.Apply(client, KingdomPatch.Ground(state, "Chest"))
		send()
		run(state, 600)
		send()
		expect(client.Marks).toBe(nil)
	end)
end
