--!nonstrict
-- Runes of Giants' Rest in the simulation: Digger, Gatherer and Rain change what a town yields, only by what is saved
-- in state.Discoveries, by the Share that RuneConfig names, and not at all on Battle Isle.
return function(h)
	local check, expect = h.check, h.expect
	local BattleSim = h.load("Sim/BattleSim")
	local CityConfig = h.load("Config/CityConfig")
	local DeedConfig = h.load("Config/DeedConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Runes = h.load("Config/RuneConfig")
	local TownConfig = h.load("Config/TownConfig")
	local DT = TownConfig.StepSeconds
	local DIG = TownConfig.Kingdom.Digging

	local function feel(changes)
		local sensors = {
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
		for key, value in changes or {} do
			sensors[key] = value
		end
		return sensors
	end
	local function run(state, seconds, changes)
		local sensors = feel(changes)
		for _ = 1, math.ceil(seconds / DT) do
			KingdomSim.Step(state, sensors, DT)
		end
	end
	-- A new town; with `rune` as if the deed had been done
	local function town(rune)
		local state = KingdomSim.new(-5, "Test")
		if rune then
			state.Discoveries[Runes[rune].Discovery] = true
		end
		return state
	end
	local function near(value, wanted, slack, what)
		check(math.abs(value - wanted) <= slack, `{what}: {value} is not {wanted}`)
	end

	h.test("every rune is Ready, says its share, and one deed of Giants' Rest gives it", function()
		local given = {}
		for _, deed in DeedConfig.List do
			if deed.Rune then
				check(given[deed.Rune] == nil, `{deed.Rune} is given twice`)
				given[deed.Rune] = deed.Id
				expect(DeedConfig.RegionOf[deed.Id]).toBe("Rest")
				for good in deed.Reward do
					check(good == "Stone" or good == "Ore" or good == "Herbs", `{deed.Id} gives {good}`)
				end
			end
		end
		for id, rune in Runes do
			check(given[id] ~= nil, `no deed gives {id}`)
			check(rune.Ready, `{id} is not ready`)
			local percent = `{math.floor(rune.Share * 100 + 0.5)}%`
			check(string.find(rune.Text, percent, 1, true) ~= nil, `{id}: "{rune.Text}" does not say {percent}`)
		end
		expect(Runes.Digger.Share).toBe(0.08)
		expect(Runes.Gatherer.Share).toBe(0.15)
		expect(Runes.Rain.Share).toBe(0.15)
	end)

	h.test("Gatherer: a gather place brings 15% more, and nothing more without the rune", function()
		local function stone(rune, discovery)
			local state = town(rune)
			if discovery then
				state.Discoveries[discovery] = true
			end
			state.Goods.Stone = 0
			run(state, 20, { Gathering = "Ore" })
			return state.Goods.Stone
		end
		local plain, runed = stone(nil), stone("Gatherer")
		check(plain > 1, `only {plain} stone gathered`)
		near(runed / plain, 1 + Runes.Gatherer.Share, 0.02, "stone with the rune")
		-- Other runes and other finds do nothing here
		near(stone("Digger") / plain, 1, 0.005, "stone with the Digger")
		near(stone("Rain") / plain, 1, 0.005, "stone with the Rain")
		near(stone(nil, "WayRest") / plain, 1, 0.005, "stone with a waystone")
	end)

	h.test("Digger: marked rock is dug 8% faster, within the same least and most", function()
		local function rate(rune)
			local state = town(rune)
			state.Totals.Dug = DIG.QuickCells -- past the quick beginning
			local cell = Grid.Cell("Chest", GridConfig.Heart.Left, GridConfig.Heart.Bottom - 1)
			KingdomSim.Paint(state, "Chest", { cell }, "Dig")
			run(state, DT * 2)
			return state.DigRate
		end
		local plain, runed = rate(nil), rate("Digger")
		check(type(plain) == "number" and plain > 0, `no digging rate: {plain}`)
		check(plain < DIG.Most / 1.1, `the plain rate {plain} leaves no room to see the rune`)
		near(runed / plain, 1 + Runes.Digger.Share, 0.03, "digging with the rune")
		near(rate("Gatherer") / plain, 1, 0.001, "digging with the Gatherer")
		check(runed <= DIG.Most and runed >= DIG.Least, `rate {runed} is out of its limits`)
	end)

	h.test("Rain: weak rain counts 15% stronger at a rain barrel, full rain stays full", function()
		local function work(rune, rain)
			local state = town(rune)
			state.MostPeople = 1000
			state.People.Settlers, state.People.Crafters = 30, 30
			for _, way in GridConfig.Ways do
				if way.B == "LeftShoulder" then
					local cells = {}
					for column = GridConfig.Heart.Left, 1, -1 do
						table.insert(cells, Grid.Cell("Chest", column, way.RowA))
					end
					for row = GridConfig.Heart.Top + 1, way.RowA do
						table.insert(cells, Grid.Cell("Chest", GridConfig.Heart.Left, row))
					end
					KingdomSim.DigNow(state, "Chest", cells)
				end
			end
			local plot, turn, cells = Grid.FindRoom(state, "LeftShoulder", "RainBarrel")
			check(plot, "no room for a rain barrel")
			for _, cell in cells do
				local land = state.Land.LeftShoulder
				land.Cells = Grid.Set(land.Cells, cell, "r")
			end
			local building = {
				Id = state.NextId,
				Kind = "RainBarrel",
				Grid = "LeftShoulder",
				Plot = plot,
				Turn = turn,
				Level = 1,
				Health = 1,
				Progress = 1,
				Work = 0,
			}
			state.NextId += 1
			table.insert(state.Buildings, building)
			state.Goods[CityConfig.RainBarrel.Makes.Good] = 20
			run(state, 1, { Rain = rain, Sun = 0 })
			return building.Work
		end
		local least = TownConfig.Kingdom.Least.Rain
		local plain, runed = work(nil, 0.4), work("Rain", 0.4)
		check(plain > least and plain < 0.9, `a barrel in weak rain works {plain}`)
		-- Work = least + (1 - least) * strength, and only the strength grows
		near((runed - least) / (plain - least), 1 + Runes.Rain.Share, 0.06, "rain's strength with the rune")
		near(work("Gatherer", 0.4), plain, 0.001, "a barrel with the Gatherer")
		near(work("Rain", 0), work(nil, 0), 0.001, "a barrel without rain")
		check(work("Rain", 1) <= 1, "more than full work")
	end)

	h.test("a rune is read from the saved town and nowhere else", function()
		local state = town("Gatherer")
		local back = KingdomSim.Import(KingdomSim.Export(state), -5, "Test")
		check(back ~= nil and back.Discoveries[Runes.Gatherer.Discovery] == true, "the rune was not saved")
		local plain = town(nil)
		back.Goods.Stone, plain.Goods.Stone = 0, 0
		run(back, 20, { Gathering = "Ore" })
		run(plain, 20, { Gathering = "Ore" })
		near(back.Goods.Stone / plain.Goods.Stone, 1 + Runes.Gatherer.Share, 0.02, "stone after loading")
	end)

	h.test("runes do not count on Battle Isle", function()
		local function flat(value, into, path)
			if type(value) == "table" then
				for key, inner in value do
					flat(inner, into, `{path}.{tostring(key)}`)
				end
			else
				table.insert(into, `{path}={tostring(value)}`)
			end
			return into
		end
		local function loadout(state)
			local list = flat(BattleSim.Loadout(state), {}, "")
			table.sort(list)
			return table.concat(list, ";")
		end
		local plain, runed = town(nil), town(nil)
		for _, rune in Runes do
			runed.Discoveries[rune.Discovery] = true
		end
		expect(loadout(runed)).toBe(loadout(plain))
		expect(BattleSim.CanEnter(runed)).toBe(BattleSim.CanEnter(plain))
	end)
end
