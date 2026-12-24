--!nonstrict
-- Digging, building in caves, secrets, decorations, saves of caves, and caves made by hand.
return function(h)
	local Cave = h.load("Cave")
	local TownSim = h.load("Sim/TownSim")
	local BattleSim = h.load("Sim/BattleSim")
	local TownConfig = h.load("Config/TownConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local CavePlans = h.load("Config/CavePlans")
	local SecretConfig = h.load("Config/SecretConfig")
	local RequestConfig = h.load("Config/RequestConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local SHAPE = Cave.Shape("Chest")
	local COLUMNS, ROWS = SHAPE.Columns, SHAPE.Rows
	local CELLS = COLUMNS * ROWS
	local DT = TownConfig.StepSeconds

	local function dice(seed)
		local state = seed * 7919 + 13
		return function(most)
			state = (state * 48271) % 2147483647
			return state % most + 1
		end
	end

	local function rich(townId)
		local state = TownSim.new(townId or 7, "Test")
		state.Resources = { Water = 1000, Food = 1000, Wood = 1000, Ore = 1000 }
		state.Population, state.MostPeople = 40, 40
		return state
	end

	local function step(state, changes)
		local sensors = {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 0,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 0,
			Night = false,
			Friend = false,
		}
		for key, value in changes or {} do
			sensors[key] = value
		end
		return TownSim.Step(state, sensors, DT)
	end

	local function of(events, kind)
		local list = {}
		for _, event in events do
			if event.Kind == kind then
				table.insert(list, event)
			end
		end
		return list
	end

	local function cell(column, row)
		return Cave.Cell(SHAPE, column, row)
	end

	local function block(left, right, bottom, top)
		local list = {}
		for row = bottom, top do
			for column = left, right do
				table.insert(list, cell(column, row))
			end
		end
		return list
	end

	-- Every rule of the caves, counted from the bare numbers and not with the code that is tested.
	local function assertSound(state, why)
		local dug = state.Caves.Chest.Dug
		check(#dug == CELLS and not string.find(dug, "[^01]"), `{why}: not a cave`)
		local function open(column, row)
			return column >= 1
				and column <= COLUMNS
				and row >= 1
				and row <= ROWS
				and string.sub(dug, (row - 1) * COLUMNS + column, (row - 1) * COLUMNS + column) == "1"
		end
		for column = 6, 7 do
			for row = 9, 11 do
				check(open(column, row), `{why}: rock in the heart`)
			end
		end
		local taken = {}
		for _, building in state.Buildings do
			if building.District == "Chest" then
				local config = BuildingConfig[building.Kind]
				local fit = config.Fit or { W = 3, H = 3 }
				local middle, row = (building.Plot - 1) % COLUMNS + 1, (building.Plot - 1) // COLUMNS + 1
				local bottom = if config.Hangs then row - fit.H + 1 else row
				local name = `{why}: {building.Kind} at {middle}, {row}`
				for column = middle - (fit.W - 1) / 2, middle + (fit.W - 1) / 2 do
					for at = bottom, bottom + fit.H - 1 do
						check(open(column, at), `{name} stands in rock`)
						check(not (column >= 6 and column <= 7 and at >= 9 and at <= 11), `{name} is in the heart`)
						local key = at * 100 + column
						check(not taken[key], `{name} is in another one`)
						taken[key] = true
					end
					check(not open(column, if config.Hangs then bottom + fit.H else bottom - 1), `{name} floats`)
				end
			end
		end
	end

	test("a new golem has a small cave around the heart, and nothing buried in it", function()
		local state = TownSim.new(7, "Test")
		assertSound(state, "new")
		expect(state.Caves.Chest.Dug).toBe(Cave.Start(SHAPE))
		expect(state.Caves.Chest.Found).toBe(Cave.Start(SHAPE))
		local _, open = string.gsub(state.Caves.Chest.Dug, "1", "")
		check(open >= 9 and open <= 30, `{open} cells open`)
	end)

	test("Dig takes cells in an order that works, once each, and does what it can", function()
		local state = rich()
		-- Column 3 touches the cave, 1 and 2 only once it is gone
		local cells = { cell(1, 9), cell(2, 9), cell(3, 9), cell(3, 9), cell(4, 9), cell(1, 1) }
		for _, bad in { 0, -1, CELLS + 1, 1.5, 0 / 0, math.huge, "3" } do
			table.insert(cells, bad)
		end
		local before = table.clone(cells)
		local count, reason = TownSim.Dig(state, "Chest", cells, false)
		expect(count).toBe(3)
		expect(reason).toBeNil()
		expect(#cells).toBe(#before)
		local dug = of(step(state), "Dug")
		expect(#dug).toBe(1)
		expect(dug[1].District).toBe("Chest")
		expect(dug[1].Amount).toBe(1)
		expect(dug[1].Cells).toEqual({ cell(3, 9), cell(2, 9), cell(1, 9) })
		expect(#of(step(state), "Dug")).toBe(0)

		expect((TownSim.Dig(state, "Chest", { cell(3, 9) }, false)), "again").toBe(0)
		count, reason = TownSim.Dig(state, "Chest", { cell(1, 1) }, false)
		expect(count).toBe(0)
		check(string.find(reason, "edge", 1, true))
		expect((TownSim.Dig(state, "Chest", {}, false))).toBe(0)
		for _, district in { "Back", "Elbow" } do
			count, reason = TownSim.Dig(state, district, { 1 }, false)
			check(count == 0 and #reason > 0, district)
		end
	end)

	test("filling: not the heart, not a house, and its own event", function()
		local state = rich()
		expect((TownSim.Dig(state, "Chest", block(1, 3, 9, 11), false))).toBe(9)
		expect((TownSim.Build(state, "Hut", "Chest", cell(2, 9)))).toBe(true)
		step(state)
		local count, reason = TownSim.Dig(state, "Chest", { cell(6, 9) }, true)
		check(count == 0 and string.find(reason, "heart", 1, true))
		count, reason = TownSim.Dig(state, "Chest", { cell(1, 9) }, true)
		check(count == 0 and string.find(reason, "Hut", 1, true))
		expect((TownSim.Dig(state, "Chest", { cell(4, 9), cell(5, 9), cell(6, 9), cell(1, 9) }, true))).toBe(2)
		local events = step(state)
		expect(of(events, "Dug")[1].Amount).toBe(0)
		expect(of(events, "Dug")[1].Cells).toEqual({ cell(4, 9), cell(5, 9) })
		assertSound(state, "filled")
	end)

	test("rock that holds a house or a lamp stays, until they are gone", function()
		local state = rich()
		TownSim.Dig(state, "Chest", block(1, 3, 9, 11), false)
		check(TownSim.Build(state, "Hut", "Chest", cell(2, 9)))
		check(TownSim.Build(state, "CaveLamp", "Chest", cell(4, 11)))
		TownSim.Dig(state, "Chest", block(4, 4, 7, 8), false)
		for _, at in { cell(3, 8), cell(4, 12) } do
			local count, reason = TownSim.Dig(state, "Chest", { at }, false)
			check(count == 0 and string.find(reason, "holds up", 1, true))
		end
		expect((TownSim.Dig(state, "Chest", { cell(3, 7), cell(5, 12) }, false))).toBe(2)
		check(TownSim.Remove(state, 1))
		check(TownSim.Remove(state, 2))
		expect((TownSim.Dig(state, "Chest", { cell(3, 8), cell(4, 12) }, false))).toBe(2)
	end)

	test("CanBuild asks the cave: room, ground, ceiling, heart and neighbours", function()
		local state = rich()
		local function refused(kind, column, row, word)
			local allowed, reason = TownSim.CanBuild(state, kind, "Chest", cell(column, row))
			check(not allowed and string.find(reason, word, 1, true), `{kind} {column} {row}: {reason}`)
		end
		refused("Hut", 4, 9, "bigger")
		refused("Hut", 1, 9, "bigger")
		TownSim.Dig(state, "Chest", block(1, 3, 9, 11), false)
		refused("Hut", 5, 9, "heart")
		refused("Fern", 5, 10, "solid rock")
		refused("CaveLamp", 5, 10, "hang")
		refused("Cottage", 3, 9, "bigger")
		check(TownSim.Build(state, "Hut", "Chest", cell(2, 9)))
		refused("Fern", 3, 9, "already")
		refused("Farm", 4, 9, "sky")
		check(TownSim.Build(state, "Fern", "Chest", cell(4, 9)))
		check(TownSim.Build(state, "Banner", "Chest", cell(5, 11)))
		assertSound(state, "built")
	end)

	-- Secrets ------------------------------------------------------------------------------------------------

	test("every secret pays once, also into full stores", function()
		local state = TownSim.new(7, "Test")
		state.Resources = { Water = 30, Food = 30, Wood = 60, Ore = 30 }
		local wanted = { Water = 30, Food = 30, Wood = 60, Ore = 30 }
		local all, buried = {}, 0
		for at = 1, CELLS do
			table.insert(all, at)
			local secret = Cave.Secret(7, "Chest", at)
			if secret and string.sub(Cave.Start(SHAPE), at, at) == "0" then
				buried += 1
				for resource, amount in SecretConfig[secret].Gives do
					wanted[resource] += amount
				end
			end
		end
		TownSim.Dig(state, "Chest", all, false)
		expect(state.Resources).toEqual(wanted)
		local events = step(state)
		local found = of(events, "Secret")
		expect(#found).toBe(buried)
		for _, event in found do
			expect(event.Id).toBe(Cave.Secret(7, "Chest", event.Amount))
			check(event.District == "Chest" and #event.Text > 0 and #event.Text <= 70, event.Text)
		end
		for _ = 1, 3 do
			TownSim.Dig(state, "Chest", all, true)
			TownSim.Dig(state, "Chest", all, false)
			expect(#of(step(state), "Secret")).toBe(0)
		end
		check(state.Resources.Ore <= wanted.Ore)
		-- Not after a save either
		local copy = TownSim.Import(TownSim.Export(state), 7, "Test")
		TownSim.Dig(copy, "Chest", all, true)
		TownSim.Dig(copy, "Chest", all, false)
		expect(#of(step(copy), "Secret")).toBe(0)
	end)

	test("digging everything helps at the start and never replaces work", function()
		local sums = { Ore = 0, Wood = 0, Water = 0 }
		local bestOre = 0
		for townId = 1, 300 do
			local ore = 0
			for at = 1, CELLS do
				local secret = Cave.Secret(townId * 3779, "Chest", at)
				for resource, amount in if secret then SecretConfig[secret].Gives else {} do
					sums[resource] += amount / 300
					ore += if resource == "Ore" then amount else 0
				end
			end
			bestOre = math.max(bestOre, ore)
		end
		print(
			string.format(
				"  buried on average: ore %.0f, wood %.0f, water %.0f; at most %d ore",
				sums.Ore,
				sums.Wood,
				sums.Water,
				bestOre
			)
		)
		check(sums.Ore >= BuildingConfig.Springs.Cost.Ore * 3, "worth looking for")
		-- Less than a minute beside the grey rocks, even with the best luck
		check(bestOre <= TownConfig.GatherRate * 60, `{bestOre} ore`)
		check(sums.Wood <= TownConfig.GatherRate * 20, `{sums.Wood} wood`)
	end)

	test("fossils always and the first crystal become legends", function()
		for id, secret in SecretConfig do
			local state = rich()
			local told = 0
			for townId = 1, 400 do
				state = rich(townId)
				state.Caves.Chest.Dug = string.rep("1", CELLS)
				state.Caves.Chest.Found = string.rep("1", CELLS)
				for at = 1, CELLS do
					if Cave.Secret(townId, "Chest", at) == id and not Cave.IsHeart(SHAPE, Cave.At(SHAPE, at)) then
						state.Caves.Chest.Found = Cave.Set(state.Caves.Chest.Found, at, false)
						TownSim.Dig(state, "Chest", { at }, true)
						TownSim.Dig(state, "Chest", { at }, false)
						for _, text in secret.Texts do
							told += if table.find(state.Legends, text) then 1 else 0
						end
						break
					end
				end
				if told > 0 then
					break
				end
			end
			expect(told > 0, id).toBe(secret.Legend ~= nil)
		end
	end)

	-- Decorations ----------------------------------------------------------------------------------------------

	test("decorations cheer a little, up to a limit, and nothing breaks them", function()
		local function moodWith(count)
			local state = rich(-5)
			state.Caves.Chest.Dug = string.rep("1", CELLS)
			state.Population = 2
			state.Residents = { "Twyla" } -- would come for the many and cheer them up too
			for column = 1, count do
				local column, row = (column - 1) % 12 + 1, if column > 12 then 12 else 1
				local kind = if row == 12 then "CaveLamp" else "Fern"
				local built, reason = TownSim.Build(state, kind, "Chest", cell(column, row))
				check(built, reason)
			end
			for _ = 1, 100 do
				step(state)
			end
			assertSound(state, "decor")
			return state.Mood, state
		end
		local none, few, many, more = moodWith(0), moodWith(5), moodWith(15), moodWith(24)
		expect(few - none).toBeNear(5 * BuildingConfig.Fern.Mood, 1e-6)
		expect(many - none).toBeNear(TownConfig.Mood.MaxFromDecor, 1e-6)
		expect(more).toBe(many)

		local _, state = moodWith(6)
		local events = step(state, { Impact = 1 })
		expect(#of(events, "Quake")).toBe(1)
		expect(#of(events, "Damaged") + #of(events, "Broken")).toBe(0)
		for _, building in state.Buildings do
			expect(building.Health).toBe(1)
		end
		for kind, config in BuildingConfig do
			if config.Decor then
				check(config.Place == "Inside" and config.Fragile == 0 and config.Mood <= 0.01, kind)
				check(config.Housing == nil and config.Makes == nil and config.Capacity == nil, kind)
			end
		end
		-- Half the wood comes back, as from any building
		local wood = state.Resources.Wood
		check(TownSim.Remove(state, 1))
		expect(state.Resources.Wood).toBe(wood) -- stores over their capacity take nothing more
		state.Resources.Wood = 0
		check(TownSim.Remove(state, 2))
		expect(state.Resources.Wood).toBe(math.floor(BuildingConfig.Fern.Cost.Wood / 2))
	end)

	test("a pretty cave does not hide that the houses are broken", function()
		local function moodOf(ferns)
			local state = rich(-5)
			table.insert(
				state.Buildings,
				{ Id = 99, Kind = "Farm", District = "LeftShoulder", Plot = 1, Health = 0, Progress = 1 }
			)
			state.Caves.Chest.Dug = string.rep("1", CELLS)
			for column = 1, ferns do
				check(TownSim.Build(state, "Fern", "Chest", cell(column, 1)))
			end
			for _ = 1, 100 do
				step(state)
			end
			return state.Mood
		end
		expect(moodOf(10) - moodOf(0)).toBeNear(10 * BuildingConfig.Fern.Mood, 1e-6)
	end)

	-- Requests -------------------------------------------------------------------------------------------------

	test("the first minutes: dig a room, put a hut in it", function()
		local state = TownSim.new(7, "Test")
		step(state)
		expect(state.Request.Kind).toBe("FirstDig")
		TownSim.Dig(state, "Chest", block(1, 3, 9, 11), false)
		local events = step(state)
		expect(#of(events, "RequestDone")).toBe(1)
		for _ = 1, 10 do
			step(state)
		end
		expect(state.Request.Kind).toBe("FirstHome")
		check(TownSim.Build(state, "Hut", "Chest", cell(2, 9)))
		local done = false
		for _ = 1, 20 do
			done = done or #of(step(state), "RequestDone") > 0
		end
		check(done, "the hut in the cave did not count")
	end)

	test("wishes about digging go away when there is no rock for them", function()
		for _, kind in { "FirstDig", "SecondRoom", "DeepDown" } do
			local state = rich()
			state.Request = { Id = 1, Kind = kind, Progress = 0 }
			step(state)
			expect(state.Request.Kind).toBe(kind)
		end
		local state = rich()
		state.Caves.Chest.Dug = string.rep("1", CELLS)
		state.Request = { Id = 1, Kind = "SecondRoom", Progress = 0 }
		step(state)
		check(state.Request == nil or state.Request.Kind ~= "SecondRoom")
		-- Down there already: done at once
		state.Request = { Id = 2, Kind = "DeepDown", Progress = 0 }
		expect(#of(step(state), "RequestDone")).toBe(1)
		-- Almost done, and just enough rock left for the rest
		state.Caves.Chest.Dug = Cave.Set(state.Caves.Chest.Dug, 1, false)
		state.Request = { Id = 3, Kind = "SecondRoom", Progress = 1 - 1 / RequestConfig.SecondRoom.Amount }
		step(state)
		expect(state.Request.Kind).toBe("SecondRoom")
		TownSim.Dig(state, "Chest", { 1 }, false)
		expect(#of(step(state), "RequestDone")).toBe(1)
	end)

	test("DeepDown counts rows and is done in the lowest one", function()
		expect(RequestConfig.DeepDown.Amount).toBe(8)
		local state = rich()
		state.Request = { Id = 1, Kind = "DeepDown", Progress = 0 }
		TownSim.Dig(state, "Chest", block(6, 6, 5, 8), false)
		step(state)
		expect(state.Request.Progress).toBeNear(0.5)
		TownSim.Dig(state, "Chest", block(6, 6, 1, 4), false)
		expect(#of(step(state), "RequestDone")).toBe(1)
	end)

	-- Finding room ---------------------------------------------------------------------------------------------

	test("FindRoom: digging what it says makes room, wherever it finds any", function()
		local kinds = {}
		for kind in BuildingConfig do
			if TownSim.CanStand(kind, "Chest") then
				table.insert(kinds, kind)
			end
		end
		table.sort(kinds)
		for seed = 1, 60 do
			local roll = dice(seed)
			local state = rich(seed)
			for _ = 1, 25 do
				local kind = kinds[roll(#kinds)]
				local cave = state.Caves.Chest
				local plot, cells = Cave.FindRoom(SHAPE, cave.Dug, state.Buildings, "Chest", kind)
				if plot then
					expect((TownSim.Dig(state, "Chest", cells, false)), `{seed} {kind}`).toBe(#cells)
					local fits, reason = Cave.Fits(SHAPE, cave.Dug, state.Buildings, "Chest", kind, plot)
					check(fits, `{seed} {kind}: {reason}`)
					table.insert(
						state.Buildings,
						{ Id = 1000, Kind = kind, District = "Chest", Plot = plot, Health = 1, Progress = 1 }
					)
				end
			end
			assertSound(state, `seed {seed}`)
		end
	end)

	-- Anything the player can do, in any order --------------------------------------------------------------------

	test(
		"fuzz: digging, filling, building and removing never leave anything floating, in rock or in another",
		function()
			local kinds = {}
			for kind in BuildingConfig do
				table.insert(kinds, kind)
			end
			table.sort(kinds)
			local built, removed, dug, filled, kept = 0, 0, 0, 0, 0
			for seed = 1, 150 do
				local roll = dice(seed)
				local state = rich(seed)
				state.Population = 200
				for culture in state.Culture do
					state.Culture[culture] = 1000
				end
				for move = 1, 120 do
					local what = roll(10)
					local before = state.Caves.Chest.Dug
					if what <= 5 then
						-- A stroke of the finger: cells beside each other, now and then nonsense
						local fill = what == 5
						local cells = {}
						local column, row = roll(COLUMNS), roll(ROWS)
						local width, height = roll(4), roll(4)
						for c = column, column + width do
							for r = row, row + height do
								table.insert(cells, (r - 1) * COLUMNS + c)
							end
						end
						local count = TownSim.Dig(state, "Chest", cells, fill)
						local changed = 0
						for at = 1, CELLS do
							local was, is = string.sub(before, at, at), string.sub(state.Caves.Chest.Dug, at, at)
							if was ~= is then
								changed += 1
								check(
									is == (if fill then "0" else "1") and table.find(cells, at),
									"changed another cell"
								)
							end
						end
						expect(count).toBe(changed)
						if fill then
							filled += count
						else
							dug += count
						end
					elseif what <= 9 then
						-- A few tries in random cells
						local kind = kinds[roll(#kinds)]
						for _ = 1, 12 do
							if TownSim.Build(state, kind, "Chest", roll(CELLS)) then
								built += 1
								break
							end
						end
					elseif #state.Buildings > 0 then
						check(TownSim.Remove(state, state.Buildings[roll(#state.Buildings)].Id))
						removed += 1
					end
					assertSound(state, `seed {seed}, move {move}`)
				end
				-- And a save changes nothing
				local copy = TownSim.Import(TownSim.Export(state), seed, "Test")
				expect(copy.Caves).toEqual(state.Caves)
				expect(copy.Buildings).toEqual(state.Buildings)
				kept += #copy.Buildings
			end
			print(`  {dug} cells dug, {filled} filled, {built} built, {removed} removed, {kept} saved`)
			check(built > 1000 and removed > 500 and filled > 1000, "the fuzz hardly did anything")
		end
	)

	-- Saves ------------------------------------------------------------------------------------------------------

	local function save(change)
		local data = TownSim.Export(TownSim.new(7, "Test"))
		data.State.Resources = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
		data.State.Buildings = {}
		change(data.State)
		return TownSim.Import(data, 7, "Test")
	end
	local function entry(kind, plot, id)
		return { Id = id or plot, Kind = kind, District = "Chest", Plot = plot, Health = 0.5, Progress = 1 }
	end

	test("caves are saved as plain text and come back", function()
		local state = rich()
		TownSim.Dig(state, "Chest", block(1, 3, 9, 11), false)
		TownSim.Dig(state, "Chest", { cell(3, 11) }, true)
		local data = TownSim.Export(state)
		assertStorable(data)
		local copy = TownSim.Import(data, 7, "Test")
		expect(copy.Caves).toEqual(state.Caves)
		expect(string.sub(copy.Caves.Chest.Found, cell(3, 11), cell(3, 11))).toBe("1")
		TownSim.Dig(copy, "Chest", { cell(4, 8) }, false)
		check(copy.Caves.Chest.Dug ~= state.Caves.Chest.Dug)
	end)

	test("a damaged cave becomes the cave of birth, and the heart is never buried", function()
		local start = Cave.Start(SHAPE)
		for name, bad in
			{
				short = "101",
				long = string.rep("1", CELLS + 1),
				letters = string.rep("1", CELLS - 1) .. "x",
				newline = string.rep("1", CELLS - 1) .. "\n",
				number = 5,
				list = { "1" },
				empty = "",
			}
		do
			local state = save(function(saved)
				saved.Caves = { Chest = { Dug = bad, Found = bad } }
			end)
			expect(state.Caves.Chest.Dug, name).toBe(start)
			expect(state.Caves.Chest.Found, name).toBe(start)
		end
		for _, bad in { "x", false, { Chest = 4 }, { Chest = {} }, { Back = { Dug = start } } } do
			expect(save(function(saved)
				saved.Caves = bad
			end).Caves).toEqual(TownSim.new(7, "Test").Caves)
		end
		local buried = save(function(saved)
			saved.Caves = { Chest = { Dug = string.rep("0", CELLS), Found = string.rep("0", CELLS) } }
		end)
		assertSound(buried, "buried")
		-- What lies open counts as found, whatever the save says
		local open = save(function(saved)
			saved.Caves = { Chest = { Dug = string.rep("1", CELLS), Found = "?" } }
		end)
		expect(open.Caves.Chest.Found).toBe(string.rep("1", CELLS))
	end)

	test("buildings without room or ground are taken down and paid back, once per plot", function()
		local state = save(function(saved)
			local dug = Cave.Start(SHAPE)
			for _, at in block(1, 3, 9, 11) do
				dug = Cave.Set(dug, at, true)
			end
			saved.Caves = { Chest = { Dug = dug, Found = dug } }
			saved.Buildings = {
				entry("Hut", cell(2, 9), 1),
				entry("Storehouse", cell(3, 9), 2), -- in the hut
				entry("HeartForge", cell(9, 9), 3), -- in rock
				entry("HeartForge", cell(9, 9), 4), -- the same again
				entry("Fern", cell(9, 10), 5), -- in the air
				entry("Fern", cell(9, 9), 6), -- its place was a bad one before: gone, not paid twice
				entry("CaveLamp", cell(8, 11), 7),
				entry("CaveLamp", cell(8, 11), 8),
			}
		end)
		assertSound(state, "import")
		expect(#state.Buildings).toBe(2)
		expect(state.Buildings[1].Kind).toBe("Hut")
		expect(state.Buildings[1].Health).toBe(0.5)
		expect(state.Buildings[2].Kind).toBe("CaveLamp")
		local costs = 0
		for _, kind in { "Storehouse", "HeartForge", "Fern" } do
			costs += BuildingConfig[kind].Cost.Wood
		end
		expect(state.Resources.Wood).toBe(costs)
		expect(state.Resources.Ore).toBe(BuildingConfig.HeartForge.Cost.Ore)
	end)

	test("towns from before the caves: rooms are dug for what stood on the floors", function()
		local FLOORS = {
			{ "Hut", "Hut", "Burrow", "MushroomCellar", "DripWell", "Storehouse", "Burrow", "Hut" },
			{ "MushroomCellar", "Burrow", "DripWell", "Burrow", "EchoHall", "Storehouse", "Burrow", "HeartForge" },
			{ "EchoHall", "HeartForge", "Square", "Lantern", "Cottage", "Cottage", "DreamGarden", "Cottage" },
			{ "Hut" },
		}
		for index, floors in FLOORS do
			local state = save(function(saved)
				saved.Caves = nil
				for plot, kind in floors do
					table.insert(saved.Buildings, entry(kind, plot))
				end
				table.insert(saved.Buildings, entry("Hut", 1)) -- twice on one plot: only the first counts
				table.insert(
					saved.Buildings,
					{ Id = 50, Kind = "Farm", District = "Back", Plot = 1, Health = 1, Progress = 1 }
				)
			end)
			assertSound(state, `old town {index}`)
			local wood, standing = 0, 0
			for _, kind in floors do
				wood += BuildingConfig[kind].Cost.Wood
			end
			for _, building in state.Buildings do
				if building.District == "Chest" then
					standing += 1
					wood -= BuildingConfig[building.Kind].Cost.Wood
					expect(building.Health).toBe(0.5)
					expect(building.Kind).toBe(floors[building.Id])
				end
			end
			print(`  old town {index}: {standing} of {#floors} keep their place, {wood} wood paid back`)
			expect(state.Resources.Wood, "standing or paid back").toBe(wood)
			check(standing >= (if index == 3 then 4 else #floors), `only {standing} of town {index}`)
			-- One cave: everybody can get to the heart
			local shut = 0
			for at, steps in Cave.Survey(SHAPE, state.Caves.Chest.Dug, {}, "Chest").Steps do
				shut += if steps == 0 and string.sub(state.Caves.Chest.Dug, at, at) == "0" then 1 else 0
			end
			expect(shut).toBe(0)
			expect(#of(step(state), "Secret")).toBe(0)
		end
	end)

	-- Caves made by hand -------------------------------------------------------------------------------------------

	test("every hand-made cave: sound, in one piece, and each room holds a house of its height", function()
		local plans = table.clone(CavePlans.Rivals)
		table.insert(plans, CavePlans.OldMoss)
		local pictures = {}
		for index, plan in plans do
			for _, flip in { false, true } do
				local state = rich(-10)
				local rooms = BattleSim.UsePlan(state, "Chest", plan, flip)
				expect(#rooms).toBe(#plan.Rooms)
				for _, room in rooms do
					local kind = if room.Height >= 4 then "Cottage" else "Hut"
					local built, reason = TownSim.Build(state, kind, "Chest", room.Plot)
					check(built, `plan {index}, plot {room.Plot}: {reason}`)
				end
				assertSound(state, `plan {index}`)
				local dug = state.Caves.Chest.Dug
				check(not pictures[dug], "two plans look the same")
				pictures[dug] = true
				-- Walk from the heart
				local seen, queue = { [cell(6, 9)] = true }, { cell(6, 9) }
				while #queue > 0 do
					for _, beside in Cave.Beside(SHAPE, table.remove(queue)) do
						if not seen[beside] and string.sub(dug, beside, beside) == "1" then
							seen[beside] = true
							table.insert(queue, beside)
						end
					end
				end
				for at = 1, CELLS do
					check(seen[at] or string.sub(dug, at, at) == "0", `plan {index}: cell {at} is shut off`)
				end
			end
		end
	end)
end
