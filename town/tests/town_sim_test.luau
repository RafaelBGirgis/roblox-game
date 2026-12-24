--!nonstrict
return function(h)
	local TownSim = h.load("Sim/TownSim")
	local Cave = h.load("Cave")
	local TownConfig = h.load("Config/TownConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local DistrictConfig = h.load("Config/DistrictConfig")
	local RequestConfig = h.load("Config/RequestConfig")
	local ResidentConfig = h.load("Config/ResidentConfig")
	local FestivalConfig = h.load("Config/FestivalConfig")
	local DiscoveryConfig = h.load("Config/DiscoveryConfig")
	local GolemConfig = h.load("Config/GolemConfig")
	local SaveConfig = h.load("Config/SaveConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local DT = TownConfig.StepSeconds

	local function feel(changes)
		local sensors = {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 0,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 0,
			Night = false,
			Gathering = nil,
			Friend = false,
		}
		for key, value in changes or {} do
			sensors[key] = value
		end
		return sensors
	end

	local function run(state, seconds, changes)
		local events = {}
		for _ = 1, math.ceil(seconds / DT) do
			for _, event in TownSim.Step(state, feel(changes), DT) do
				table.insert(events, event)
			end
		end
		return events
	end

	local function count(events, kind)
		local n = 0
		for _, event in events do
			n += if event.Kind == kind then 1 else 0
		end
		return n
	end

	-- A finished building, for free. In the chest the `plot` is a number of a room: 1, 2, ... are dug out where one fits.
	local function place(state, kind, district, plot)
		local shape = Cave.Shape(district)
		if shape then
			local cave = state.Caves[district]
			local cells
			plot, cells = Cave.FindRoom(shape, cave.Dug, state.Buildings, district, kind)
			check(plot, `no room for a {kind}`)
			for _, cell in cells do
				cave.Dug = Cave.Set(cave.Dug, cell, true)
			end
		end
		local building =
			{ Id = state.NextBuildingId, Kind = kind, District = district, Plot = plot, Health = 1, Progress = 1 }
		state.NextBuildingId += 1
		table.insert(state.Buildings, building)
		return building
	end

	local function rich(townId)
		local state = TownSim.new(townId or -5, "Test")
		state.Resources = { Water = 1000, Food = 1000, Wood = 1000, Ore = 1000 }
		return state
	end

	test("building costs wood, takes time and gives homes", function()
		local state = TownSim.new(-5, "Test")
		expect(TownSim.Build(state, "Hut", "LeftShoulder", 1)).toBe(true)
		expect(state.Resources.Wood).toBe(TownConfig.StartResources.Wood - BuildingConfig.Hut.Cost.Wood)
		expect(state.Housing).toBe(0)
		local events = run(state, BuildingConfig.Hut.BuildSeconds + 1)
		expect(count(events, "Built")).toBe(1)
		expect(state.Housing).toBe(BuildingConfig.Hut.Housing)
	end)

	test("CanBuild refuses what it should, with a reason", function()
		local state = rich()
		local function refused(kind, district, plot)
			local allowed, reason = TownSim.CanBuild(state, kind, district, plot)
			expect(allowed, `{kind} {district} {plot}`).toBe(false)
			check(type(reason) == "string" and #reason > 0)
		end
		refused("Castle", "LeftShoulder", 1)
		refused("Hut", "Elbow", 1)
		refused("Hut", "LeftShoulder", 0)
		refused("Hut", "LeftShoulder", 7)
		refused("Hut", "LeftShoulder", 1.5)
		refused("Hut", "Head", 1)
		refused("BridgeHouse", "LeftShoulder", 1)
		place(state, "Hut", "LeftShoulder", 1)
		refused("Hut", "LeftShoulder", 1)
		state.Resources.Wood = 0
		refused("Hut", "LeftShoulder", 2)
		expect(#state.Buildings).toBe(1)
	end)

	test("people drink and eat, and shortages are reported once", function()
		local state = TownSim.new(-5, "Test")
		local events = run(state, 1200)
		expect(state.Resources.Water).toBe(0)
		expect(state.Resources.Food).toBe(0)
		expect(count(events, "Shortage")).toBe(2)
		expect(state.Population).toBe(TownConfig.MinPopulation)
	end)

	test("each producer follows its own sensor and district", function()
		local function made(kind, district, sensors)
			local state = TownSim.new(-5, "Test")
			state.Population = 0.001
			place(state, kind, district, 1)
			local resource = BuildingConfig[kind].Makes.Resource
			state.Resources[resource] = 0
			run(state, 5, sensors)
			return state.Resources[resource]
		end
		for kind, sensors in
			{
				Farm = { Sun = 1 },
				RainBarrel = { Rain = 1 },
				Windmill = { Speed = 1 },
				Dock = { Submerged = 1 },
				IceMine = { Cold = 1 },
			}
		do
			local all = made(kind, "LeftShoulder", sensors)
			local share = if kind == "Windmill" then DistrictConfig.LeftShoulder.WindShare else 1
			expect(all, kind).toBeNear(BuildingConfig[kind].Makes.Rate * share * 5, 0.01)
			expect(made(kind, "LeftShoulder", {}), kind).toBeNear(0, 0.01)
		end
		check(made("Windmill", "Head", { Speed = 1 }) > made("Windmill", "Back", { Speed = 1 }))
	end)

	test("stores never fill past their capacity", function()
		local state = TownSim.new(-5, "Test")
		run(state, 60, { Gathering = "Wood" })
		expect(state.Resources.Wood).toBe(TownConfig.BaseCapacity.Wood)
		place(state, "Storehouse", "LeftShoulder", 1)
		run(state, 60, { Gathering = "Wood" })
		expect(state.Resources.Wood).toBe(TownConfig.BaseCapacity.Wood + BuildingConfig.Storehouse.Capacity.Wood)
	end)

	test("quakes: threshold, district share, fragile, springs and cooldown", function()
		local state = rich()
		local hut = place(state, "Hut", "LeftShoulder", 1)
		local back = place(state, "Hut", "Back", 1)
		local lantern = place(state, "Lantern", "LeftShoulder", 2)
		expect(count(run(state, DT, { Impact = TownConfig.QuakeFrom }), "Quake")).toBe(0)
		expect(hut.Health).toBe(1)
		expect(count(run(state, DT, { Impact = 1 }), "Quake")).toBe(1)
		expect(1 - hut.Health).toBeNear(TownConfig.QuakeDamage, 1e-9)
		expect(1 - back.Health).toBeNear(TownConfig.QuakeDamage * DistrictConfig.Back.QuakeShare, 1e-9)
		check(lantern.Health < hut.Health)
		expect(count(run(state, DT, { Impact = 1 }), "Quake"), "cooldown").toBe(0)

		local guarded = rich()
		local safe = place(guarded, "Hut", "LeftShoulder", 1)
		local springs = place(guarded, "Springs", "LeftShoulder", 2)
		run(guarded, DT, { Impact = 1 })
		expect(1 - safe.Health).toBeNear(TownConfig.QuakeDamage * (1 - BuildingConfig.Springs.QuakeGuard), 1e-9)
		expect(springs.Health).toBe(1)
	end)

	test("broken buildings give nothing; repair and rest mend them", function()
		local state = rich()
		local hut = place(state, "Hut", "LeftShoulder", 1)
		local other = place(state, "Hut", "LeftShoulder", 2)
		local events = run(state, 12, { Impact = 1 })
		expect(count(events, "Broken")).toBe(2)
		check(count(events, "Legend") >= 1)
		check(string.find(state.Legends[1], "The Great Shake broke our hut", 1, true) ~= nil)
		expect(state.Housing).toBe(0)

		local wood, cost = state.Resources.Wood, TownSim.RepairCost(state, hut.Id)
		check(cost > 0 and cost <= math.ceil(BuildingConfig.Hut.Cost.Wood * TownConfig.RepairWoodShare))
		expect(TownSim.Repair(state, hut.Id)).toBe(true)
		expect(state.Resources.Wood).toBe(wood - cost)
		expect(state.Housing).toBe(BuildingConfig.Hut.Housing)
		expect(TownSim.RepairCost(state, hut.Id)).toBeNil()
		expect((TownSim.Repair(state, hut.Id))).toBe(false)
		expect((TownSim.Repair(state, 999))).toBe(false)

		events = run(state, 1 / TownConfig.SelfRepair + 1, { StillSeconds = 10 })
		expect(count(events, "Repaired")).toBe(2)
		expect(other.Health).toBe(1)
	end)

	test("removing gives half the wood back", function()
		local state = TownSim.new(-5, "Test")
		TownSim.Build(state, "Farm", "LeftShoulder", 1)
		local wood = state.Resources.Wood
		expect(TownSim.Remove(state, 1)).toBe(true)
		expect(state.Resources.Wood).toBe(wood + BuildingConfig.Farm.Cost.Wood / 2)
		expect((TownSim.Remove(state, 1))).toBe(false)
	end)

	test("rain floods only a town that is full of water, and it drains", function()
		local state = TownSim.new(-5, "Test")
		local barrel = place(state, "RainBarrel", "LeftShoulder", 1)
		run(state, 10, { Rain = 1 })
		expect(state.Flood).toBe(0)
		local events = run(state, 90, { Rain = 1 })
		expect(count(events, "FloodStart")).toBe(1)
		expect(state.Flood).toBeNear(1, 0.02)
		check(barrel.Health < 1, "a deep flood damages")
		events = run(state, 60)
		expect(count(events, "FloodEnd")).toBe(1)
		expect(state.Flood).toBe(0)
	end)

	test("a friend sends what is scarcest", function()
		local state = TownSim.new(-5, "Test")
		run(state, 10, { Friend = true })
		expect(state.Resources.Ore).toBeNear(TownConfig.TradeRate * 10, 0.01)
	end)

	test("people arrive in good times, leave in bad ones, and land is kept", function()
		local state = rich()
		for plot = 1, 6 do
			place(state, "Hut", "LeftShoulder", plot)
		end
		local events = run(state, 1200, { StillSeconds = 10 })
		expect(state.Population).toBe(6 * BuildingConfig.Hut.Housing)
		expect(count(events, "Arrived")).toBe(6 * BuildingConfig.Hut.Housing - TownConfig.StartPopulation)
		expect(state.Unlocked.RightShoulder).toBe(true)
		check(state.Tier > 1)
		local tier = state.Tier
		state.Resources.Water, state.Resources.Food = 0, 0
		events = run(state, 1200)
		check(count(events, "Left") > 0)
		expect(state.Population).toBe(TownConfig.MinPopulation)
		expect(state.Tier).toBe(tier)
		expect(state.Unlocked.RightShoulder).toBe(true)
	end)

	test("culture follows what the body does", function()
		local state = rich()
		expect(TownSim.MainCulture(state)).toBeNil()
		run(state, 60, { Submerged = 1, Sun = 1 })
		expect(TownSim.MainCulture(state)).toBe("Sea")
	end)

	test("requests come in order and finished buildings count", function()
		local state = rich(7)
		place(state, "Hut", "LeftShoulder", 1)
		place(state, "RainBarrel", "LeftShoulder", 2)
		run(state, 1)
		expect(state.Request.Kind).toBe("FirstDig")
		TownSim.Dig(state, "Chest", { 97, 98, 99 }, false)
		local events = run(state, 5)
		expect(count(events, "RequestDone")).toBe(0)
		expect(state.Request.Progress).toBeNear(3 / RequestConfig.FirstDig.Amount)
		TownSim.Dig(state, "Chest", { 109, 110, 111, 121, 122, 123 }, false)
		events = run(state, 16)
		expect(count(events, "RequestDone")).toBe(3)
		expect(state.Request.Kind).toBe("FindRain")
		run(state, 60, { Rain = 1 })
		expect(state.Request.Kind).toBe("FirstFarm")
	end)

	test("gathering counts even when the store is full", function()
		local state = rich(7)
		run(state, 1)
		state.Request = { Id = 99, Kind = "GatherWood", Progress = 0 }
		expect(count(run(state, 60, { Gathering = "Wood" }), "RequestDone")).toBe(1)
	end)

	test("no request is ever impossible, and every one comes up", function()
		local state = rich(7)
		state.Population = 2
		local seen = {}
		for step = 1, 4000 do
			run(state, DT, {
				Rain = 0.5,
				Speed = 0.5,
				Cold = 0.5,
				Submerged = 0.5,
				StillSeconds = 1,
				Friend = true,
				Gathering = if step % 2 == 0 then "Wood" else "Ore",
			})
			if step == 1000 then
				state.Population = 60
			end
			if state.Request then
				seen[state.Request.Kind] = true
				local kind = string.match(RequestConfig[state.Request.Kind].Goal, "^Build:(%a+)$")
				if kind then
					check(state.Population >= BuildingConfig[kind].UnlockPopulation, `{kind} asked too early`)
					state.Resources = { Water = 1000, Food = 1000, Wood = 1000, Ore = 1000 }
					local standing = 0
					for _, building in state.Buildings do
						standing += if building.Kind == kind then 1 else 0
					end
					if standing < RequestConfig[state.Request.Kind].Amount then
						local built = false
						-- Enough rock is free for it: digging alone makes a room
						if TownSim.CanStand(kind, "Chest") then
							local plot, cells = Cave.FindRoom(
								Cave.Shape("Chest"),
								state.Caves.Chest.Dug,
								state.Buildings,
								"Chest",
								kind
							)
							check(plot, `no room for a {kind}`)
							expect(TownSim.Dig(state, "Chest", cells, false)).toBe(#cells)
						end
						for district, land in DistrictConfig do
							for plot in land.Plots do
								built = built or (TownSim.Build(state, kind, district, plot))
							end
						end
						expect(built, kind).toBe(true)
					end
				elseif string.match(RequestConfig[state.Request.Kind].Goal, "^D") then
					-- Rock at the edge of a cave: far down for "Deep", else high up beside the heart
					local shape, best = Cave.Shape("Chest"), nil
					for cell, steps in Cave.Survey(shape, state.Caves.Chest.Dug, state.Buildings, "Chest").Steps do
						local lower = RequestConfig[state.Request.Kind].Goal == "Deep"
						if steps == 1 and (best == nil or (cell < best) == lower) then
							best = cell
						end
					end
					expect(TownSim.Dig(state, "Chest", { best }, false)).toBe(1)
				end
			end
		end
		for kind in RequestConfig do
			check(seen[kind], `{kind} never came up`)
		end
	end)

	test("a ruined, empty town recovers", function()
		local state = TownSim.new(7, "Test")
		for plot, kind in { "Hut", "RainBarrel", "Farm", "Hut" } do
			place(state, kind, "LeftShoulder", plot).Health = 0
		end
		state.Resources = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
		state.Mood = 0
		run(state, 60, { StillSeconds = 10, Sun = 1 })
		run(state, 30, { Rain = 1 })
		run(state, 30, { Gathering = "Wood", Sun = 1 })
		run(state, 120, { StillSeconds = 10, Sun = 1 })
		check(state.Population > 4, `{state.Population} people`)
		check(state.Resources.Wood > 20)
	end)

	test("odd input is harmless", function()
		local state = TownSim.new(7, "Test")
		local nan = 0 / 0
		TownSim.Step(state, feel({ Speed = nan, Rain = nan, Impact = 1e9, Sun = -4 }), DT)
		TownSim.Step(state, feel(), nan)
		TownSim.Step(state, feel(), -1)
		TownSim.Step(state, feel(), 0)
		expect(state.Clock).toBe(DT)
		check(state.Mood == state.Mood and state.Resources.Water == state.Resources.Water)
	end)

	test("the same inputs make the same town", function()
		local function play()
			local state = TownSim.new(7, "Test")
			TownSim.Build(state, "Hut", "LeftShoulder", 1)
			run(state, 200, { Sun = 1, Impact = 0.6, Speed = 0.5 })
			return state
		end
		expect(play()).toEqual(play())
	end)

	test("texts fit their cards", function()
		for kind, building in BuildingConfig do
			check(#building.Description <= 60, kind)
		end
		for kind, request in RequestConfig do
			check(#request.Text <= 60, `{kind}: {#request.Text}`)
		end
	end)

	test("wonders: people, culture and only one of each", function()
		local cultures = {}
		for kind, config in BuildingConfig do
			if config.Culture == nil then
				expect(TownSim.CultureProgress(rich(), kind)).toBe(1)
				continue
			end
			cultures[config.Culture] = true
			local state = rich(7)
			state.Culture[config.Culture] = config.CulturePoints
			local allowed, reason = TownSim.CanBuild(state, kind, "LeftShoulder", 1)
			expect(allowed, `{kind} without people`).toBe(false)
			check(string.find(reason, "people", 1, true))
			state.Population = config.UnlockPopulation
			state.Culture[config.Culture] = config.CulturePoints / 2
			expect(TownSim.CultureProgress(state, kind)).toBeNear(0.5)
			allowed, reason = TownSim.Build(state, kind, "LeftShoulder", 1)
			expect(allowed, `{kind} without culture`).toBe(false)
			check(string.find(reason, "more days", 1, true))
			expect(#state.Buildings).toBe(0)
			state.Culture[config.Culture] = config.CulturePoints
			for other in state.Culture do
				state.Culture[other] += 500 -- another main culture does not matter
			end
			expect(TownSim.Build(state, kind, "LeftShoulder", 1)).toBe(true)
			allowed, reason = TownSim.Build(state, kind, "LeftShoulder", 2)
			expect(allowed, `a second {kind}`).toBe(false)
			check(string.find(reason, "plenty", 1, true))
			local events = run(state, config.BuildSeconds + 1)
			expect(count(events, "Built")).toBe(1)
			TownSim.Remove(state, 1)
			state.Resources.Wood, state.Resources.Ore = 1000, 1000
			expect(TownSim.Build(state, kind, "LeftShoulder", 2)).toBe(true)
		end
		for id in TownSim.new(7, "Test").Culture do
			check(cultures[id], `no wonder for {id}`)
		end
	end)

	test("every resident moves in for their own reason, once, one by one", function()
		local reasons = {
			Pim = function(s)
				s.Population = 10
			end,
			Quill = function(s)
				s.Population = 70
			end,
			Crumb = function(s)
				s.Population = 90
			end,
			Tumble = function(s)
				s.Population = 105
			end,
			Thump = function(s)
				place(s, "HeartForge", "Chest", 1)
			end,
			Dibs = function(s)
				s.Caves.Chest.Found = string.rep("1", 300) .. string.rep("0", 54)
			end,
			Flint = function(s)
				s.Caves.Chest.Found = string.rep("1", 900) -- the rock of the kingdom, which he asks for, is bigger
			end,
			Twyla = function(s)
				for index = 1, 12 do
					place(s, if index % 2 == 0 then "Fern" else "CaveLamp", "Chest", index)
				end
			end,
			Nan = function(s)
				s.Clock = 2520
			end,
			Bram = function(s)
				s.Totals.Quakes = 3
			end,
			Mossling = function(s)
				s.Totals.FriendSeconds = 60
			end,
			Lune = function(s)
				s.Totals.NightSeconds = 240
			end,
			Juniper = function(s)
				place(s, "Springs", "LeftShoulder", 1)
				place(s, "Springs", "LeftShoulder", 2)
			end,
			Fennel = function(s)
				for id in h.load("Config/DiscoveryConfig") do
					s.Discoveries[id] = true
				end
			end,
			Sol = function(s)
				s.Festivals = { RainDance = 1, SnowDay = 2 }
			end,
		}
		for id, resident in ResidentConfig do
			local state = rich()
			expect(#state.Residents).toBe(0)
			expect(count(run(state, 5), "Resident"), id).toBe(0)
			local when = resident.When
			if when.Kind == "Culture" then
				state.Culture[when.Id] = when.Amount
			else
				reasons[id](state)
			end
			local events = run(state, 100)
			check(table.find(state.Residents, id), `{id} never came`)
			local seen = 0
			for _, event in events do
				if event.Kind == "Resident" and event.Id == id then
					seen += 1
					expect(event.Text).toBe(resident.Hello)
				end
			end
			expect(seen, id).toBe(1)
		end

		local state = rich()
		for _, culture in { "Wind", "Rain", "Sea" } do
			state.Culture[culture] = 60
		end
		expect(count(run(state, DT), "Resident")).toBe(1)
		expect(count(run(state, TownConfig.ResidentGapSeconds - 2 * DT), "Resident")).toBe(0)
		expect(count(run(state, TownConfig.ResidentGapSeconds * 2 + 1), "Resident")).toBe(2)
	end)

	test("every kind of gift does what it says", function()
		-- What `measure` gives with this resident, over what it gives without.
		local function effect(id, measure)
			local with, without = rich(), rich()
			with.Residents = { id }
			for _, state in { with, without } do
				-- Nobody else may come and disturb the comparison
				for _, other in { "Pim" } do
					if other ~= id then
						table.insert(state.Residents, other)
					end
				end
			end
			return measure(with) / measure(without)
		end
		local function makes(kind, sensors)
			return function(state)
				state.Population = 0.001
				state.Resources = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
				place(state, kind, "LeftShoulder", 1)
				run(state, 2, sensors)
				return state.Resources[BuildingConfig[kind].Makes.Resource]
			end
		end
		expect(effect("Odda", makes("Farm", { Sun = 1 }))).toBeNear(1.2, 1e-3)
		expect(effect("Captain", makes("Dock", { Submerged = 1 }))).toBeNear(1.2, 1e-3)
		expect(effect("Wella", makes("RainBarrel", { Rain = 1 }))).toBeNear(1.25, 1e-3)
		expect(effect("Hale", makes("IceMine", { Cold = 1 }))).toBeNear(1.3, 1e-3)
		expect(effect("Hale", makes("Farm", { Sun = 1 }))).toBeNear(1, 1e-3)
		expect(effect("Juniper", function(state)
			local hut = place(state, "Hut", "LeftShoulder", 1)
			run(state, DT, { Impact = 1 })
			return 1 - hut.Health
		end)).toBeNear(0.8, 1e-6)
		expect(effect("Bram", function(state)
			local hut = place(state, "Hut", "LeftShoulder", 1)
			hut.Health = 0.4
			run(state, 10, { StillSeconds = 10 })
			return hut.Health - 0.4
		end)).toBeNear(2, 1e-6)
		expect(effect("Mossling", function(state)
			state.Resources.Ore = 0
			run(state, 4, { Friend = true })
			return state.Resources.Ore
		end)).toBeNear(1.4, 1e-6)
		expect(effect("Fennel", function(state)
			for plot = 1, 6 do
				place(state, "Hut", "LeftShoulder", plot)
			end
			run(state, 10)
			return state.Population - TownConfig.StartPopulation
		end)).toBeNear(1.25, 1e-6)
		for _, id in { "Lune", "Sol" } do
			check(effect(id, function(state)
				run(state, 60)
				return state.Mood
			end) > 1.01, id)
		end
		local state = rich()
		state.Residents = { "Quill" }
		expect(TownSim.CostOf(state, "Storehouse").Wood).toBe(13) -- 14 less a tenth, rounded up
		expect(TownSim.CostOf(state, "Hut").Wood).toBe(8)
		state.Population = 20
		TownSim.Build(state, "Square", "LeftShoulder", 1)
		expect(state.Resources.Wood).toBe(1000 - 18)
		expect(state.Resources.Ore).toBe(1000 - 4)
		check(TownSim.Remove(state, 1))
		check(state.Resources.Wood <= 1000 - 18 + 9)
	end)

	test("every festival can be held, needs a square, and tells its story once", function()
		for id, festival in FestivalConfig do
			local sensors = {}
			for name, least in festival.Need do
				if name == "Still" then
					sensors.StillSeconds = least
				elseif name == "Night" or name == "Friend" then
					sensors[name] = true
				else
					sensors[name] = least
				end
			end
			local state = rich()
			expect(count(run(state, 60, sensors), "FestivalStart"), `{id} without a square`).toBe(0)
			local square = place(state, "Square", "LeftShoulder", 1)
			square.Health = 0.1
			expect(count(run(state, 5, sensors), "FestivalStart"), `{id} on a broken square`).toBe(0)
			square.Health = 1
			if festival.Building then
				expect(count(run(state, 5, sensors), "FestivalStart"), `{id} without its building`).toBe(0)
				-- Another festival with the same weather may have started: a fresh town has none of that behind it
				state = rich()
				place(state, "Square", "LeftShoulder", 1)
				place(state, festival.Building, if festival.Building == "EchoHall" then "Chest" else "LeftShoulder", 2)
			end

			expect(count(run(state, festival.HoldSeconds - DT, sensors), "FestivalStart"), id).toBe(0)
			local events = run(state, DT, sensors)
			expect(state.Festival).toBe(id)
			expect(count(events, "FestivalStart")).toBe(1)
			expect(state.Festivals[id]).toBe(1)
			check(table.find(state.Legends, festival.Story), `{id} left no legend`)
			local mood = state.Mood
			events = run(state, festival.Seconds - DT, sensors)
			expect(count(events, "FestivalEnd"), id).toBe(0)
			check(state.Mood > mood, "a festival cheers people up")
			state.Resources = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
			events = run(state, DT, sensors)
			expect(count(events, "FestivalEnd"), id).toBe(1)
			expect(state.Festival).toBeNil()
			for resource, amount in festival.Reward do
				check(state.Resources[resource] >= math.min(amount, state.Capacity[resource]) - 1e-6, `{id} {resource}`)
			end

			-- After its rest it comes back, without the legend.
			events = run(state, TownConfig.FestivalRestSeconds - DT, sensors)
			for _, event in events do
				check(event.Kind ~= "FestivalStart" or event.Id ~= id, `{id} did not rest`)
			end
			events = run(state, 200, sensors)
			check(state.Festivals[id] >= 2, `{id} never came back`)
			for _, event in events do
				check(event.Text ~= festival.Story, `{id} told twice`)
			end
		end
	end)

	test("a disturbed festival ends and leaves part of its reward", function()
		for _, trouble in { { Speed = 0.31 }, { Impact = 0.5 } } do
			local state = rich()
			place(state, "Square", "LeftShoulder", 1)
			run(state, 5, { Rain = 1, StillSeconds = 10 })
			expect(state.Festival).toBe("RainDance")
			expect(count(run(state, 10, { Speed = 0.3, Impact = 0.2 }), "FestivalEnd")).toBe(0)
			state.Resources.Water = 0
			expect(count(run(state, DT, trouble), "FestivalEnd")).toBe(1)
			expect(state.Festival).toBeNil()
			check(state.Resources.Water > 5 and state.Resources.Water < 20)
		end
		-- The recipe has to hold without a break.
		local state = rich()
		place(state, "Square", "LeftShoulder", 1)
		for _ = 1, 10 do
			run(state, 3, { Rain = 1, StillSeconds = 10 })
			run(state, DT, { Rain = 1 })
		end
		expect(next(state.Festivals)).toBeNil()
	end)

	test("discoveries are found once, some only at night", function()
		for id, discovery in DiscoveryConfig do
			local state = rich()
			if discovery.NightOnly then
				expect(count(run(state, 5, { At = id }), "Discovery"), id).toBe(0)
			end
			local events = run(state, 5, { At = id, Night = discovery.NightOnly == true })
			expect(count(events, "Discovery"), id).toBe(1)
			expect(state.Discoveries[id]).toBe(true)
			expect(state.Legends[#state.Legends]).toBe(discovery.Story)
		end
		local state = rich()
		run(state, 5, { At = "Atlantis" })
		expect(next(state.Discoveries)).toBeNil()
	end)

	test("totals count quakes, nights, friends and visits", function()
		local state = rich()
		run(state, 10, { Impact = 1 })
		check(state.Totals.Quakes >= 6)
		run(state, 10, { Night = true, Friend = true })
		run(state, 5)
		run(state, 10, { Friend = true })
		expect(state.Totals.NightSeconds).toBe(10)
		expect(state.Totals.FriendSeconds).toBe(20)
		expect(state.Totals.Visitors).toBe(2)
	end)

	test("fights: presents fit the stores, and a share of the damage can stay", function()
		local state = TownSim.new(-5, "Test")
		TownSim.Give(state, "Wood", 1e9)
		expect(state.Resources.Wood).toBe(state.Capacity.Wood)
		for _, amount in { 0 / 0, -5, math.huge } do
			TownSim.Give(state, "Food", amount)
		end
		TownSim.Give(state, "Gold", 5)
		expect(state.Resources.Food).toBe(TownConfig.StartResources.Food)
		expect(state.Resources.Gold).toBeNil()

		for share, health in { [0] = 0.9, [0.5] = 0.55, [1] = 0.2 } do
			local real, fought = rich(), rich()
			local hut, copy = place(real, "Hut", "LeftShoulder", 1), place(fought, "Hut", "LeftShoulder", 1)
			local other, mended = place(real, "Hut", "LeftShoulder", 2), place(fought, "Hut", "LeftShoulder", 2)
			hut.Health, copy.Health = 0.9, 0.2
			other.Health, mended.Health = 0.5, 1
			TownSim.KeepDamage(real, fought, share)
			expect(hut.Health).toBeNear(health)
			expect(other.Health).toBe(0.5)
		end
	end)

	-- Saving -----------------------------------------------------------------------------------------------

	-- A town in which every field and all of Memory hold something.
	local function lived()
		local state = rich(7)
		state.Population = 30
		for plot, kind in { "Hut", "Square", "Cottage", "RainBarrel", "Farm" } do
			place(state, kind, "LeftShoulder", plot)
		end
		run(state, 40, { Rain = 1, Impact = 0.7, At = "OldBoot", Night = true, Friend = true })
		state.Culture.Wind = 300
		run(state, 80, { Sun = 1, Cold = 1, StillSeconds = 10, Night = true })
		state.Resources.Wood, state.Resources.Ore = 100, 100
		state.Population = 30.5
		state.Unlocked.RightShoulder = true
		check(TownSim.Build(state, "KiteTower", "RightShoulder", 1))
		run(state, 25, { Rain = 1, StillSeconds = 10, Speed = 0.1 })
		check(state.Festival and #state.Residents > 0 and state.Request and #state.Legends > 3)
		return state
	end

	test("Export and Import give the same town, which goes on in the same way", function()
		local state = lived()
		local data = TownSim.Export(state)
		assertStorable(data)
		local copy = TownSim.Import(data, 7, "Test")
		expect(copy).toEqual(state)
		assertStorable(TownSim.Export(copy))
		expect(TownSim.Export(copy)).toEqual(data)
		for _, sensors in
			{
				{ StillSeconds = 10, Rain = 1 },
				{ Speed = 1 },
				{ Impact = 0.9 },
				{ StillSeconds = 10, Night = true, Friend = true },
				{ Gathering = "Wood", Sun = 1 },
			}
		do
			local a, b = run(state, 60, sensors), run(copy, 60, sensors)
			expect(b).toEqual(a)
			expect(copy).toEqual(state)
		end
		expect(TownSim.Export(copy)).toEqual(TownSim.Export(state))
	end)

	test("an export is a copy, and an import keeps none of the data", function()
		local state = lived()
		local data = TownSim.Export(state)
		local again = TownSim.Export(state)
		local copy = TownSim.Import(data, 7, "Test")
		run(state, 60, { Impact = 1, Speed = 1 })
		run(copy, 60, { Impact = 1, Speed = 1 })
		expect(data).toEqual(again)
	end)

	test("a town with broken numbers still exports plain data", function()
		local state = TownSim.new(7, "Test")
		place(state, "Hut", "LeftShoulder", 1).Health = 0 / 0
		state.Mood = 0 / 0
		state.Resources.Wood = math.huge
		local data = TownSim.Export(state)
		assertStorable(data)
		check(TownSim.Import(data, 7, "Test"))
	end)

	test("what is not a town gives nil", function()
		local newer = TownSim.Export(TownSim.new(7, "Test"))
		newer.Version = 2
		for _, data in { false, 5, "town", {}, { Version = 1 }, { State = {} }, newer } do
			expect(TownSim.Import(data, 7, "Test")).toBeNil()
		end
		expect(TownSim.Import(nil, 7, "Test")).toBeNil()
		for _, version in { 0 / 0, math.huge, -1, "1" } do
			expect(TownSim.Import({ Version = version, State = {} }, 7, "Test")).toBeNil()
		end
	end)

	test("an old save without the newer fields loads, and nothing earned is announced again", function()
		local data = TownSim.Export(lived())
		for _, field in { "Residents", "Festivals", "Festival", "Discoveries", "Totals", "Tier", "Unlocked" } do
			data.State[field] = nil
		end
		data.Memory = nil
		local state = TownSim.Import(data, 7, "Test")
		expect(#state.Buildings).toBe(6)
		expect(state.Totals.Quakes).toBe(0)
		expect(state.Tier).toBe(3)
		expect(state.Unlocked.Back).toBe(true)
		local events = run(state, 5)
		expect(count(events, "TierUp") + count(events, "DistrictUnlocked")).toBe(0)
		check(TownSim.Import({ Version = 1, State = {} }, 7, "Test"))
	end)

	test("bad buildings are dropped or put right", function()
		local function import(buildings)
			local state = TownSim.Import({ Version = 1, State = { Buildings = buildings, NextBuildingId = 3 } }, 7, "T")
			run(state, 5, { Impact = 1 })
			local ids = {}
			for _, building in state.Buildings do
				check(building.Id >= 1 and building.Id < state.NextBuildingId and not ids[building.Id], "bad id")
				ids[building.Id] = true
			end
			return state
		end
		local function hut(plot, changes)
			local building =
				{ Id = plot, Kind = "Hut", District = "LeftShoulder", Plot = plot, Health = 1, Progress = 1 }
			for key, value in changes or {} do
				building[key] = value
			end
			return building
		end
		expect(#import({ hut(1), hut(1, { Id = 2, Kind = "Farm" }) }).Buildings, "same plot").toBe(1)
		expect(#import({ hut(1), hut(2, { Id = 1 }), hut(3, { Id = 0 / 0 }), hut(4, { Id = 1e300 }) }).Buildings).toBe(
			4
		)
		for _, changes in
			{
				{ Kind = "Castle" },
				{ Kind = 4 },
				{ District = "Elbow" },
				{ District = {} },
				{ Plot = 7 },
				{ Plot = 0 / 0 },
				{ Plot = -1 },
				{ Plot = "1" },
			}
		do
			expect(#import({ hut(1, changes), hut(2) }).Buildings).toBe(1)
		end
		expect(#import({ 5, "hut", {}, hut(1) }).Buildings).toBe(1)
		-- Two wonders of a kind can't be; one whose culture is not in the save stays.
		local wonders = import({ hut(1, { Kind = "SunTemple" }), hut(2, { Kind = "SunTemple" }) })
		expect(#wonders.Buildings).toBe(1)
		expect(wonders.Culture.Sun).toBe(0)
		-- Nobody loses a building because its land is locked.
		expect(import({ hut(1, { District = "Head" }) }).Unlocked.Head).toBe(true)
	end)

	test("Import survives any damage to any field", function()
		local function long(value)
			local list = {}
			for index = 1, 50000 do
				list[index] = value
			end
			return list
		end
		local values = {
			0 / 0,
			math.huge,
			-math.huge,
			-1e300,
			1e300,
			0.5,
			"text",
			string.rep("x", 1e5),
			"\255\254",
			false,
			true,
			{},
			long("Hut"),
			long({ Kind = "Hut", District = "Back", Plot = 1 }),
			{ 1, 2, x = 3 },
			{ [0 / 1] = true, Water = {}, Sun = "a" },
			function() end,
		}
		local original = lived()
		local tried = 0
		local function attempt(data)
			tried += 1
			local state = TownSim.Import(data, 7, "Test")
			if state == nil then
				return
			end
			local residents = 0
			for _ in ResidentConfig do
				residents += 1
			end
			check(#state.Buildings <= 25 + 144 and #state.Legends <= TownConfig.MaxLegends)
			check(#state.Residents <= residents)
			check(GolemConfig.Kinds[state.Golem] and state.MostPeople >= math.floor(state.Population))
			TownSim.Away(state, 4000)
			for _, sensors in { { StillSeconds = 10, Rain = 1 }, { Impact = 1, Speed = 1, Friend = true } } do
				run(state, 10, sensors)
			end
			check(state.Mood >= 0 and state.Mood <= 1 and state.Population >= TownConfig.MinPopulation)
			local export = TownSim.Export(state)
			assertStorable(export)
			check(TownSim.Import(export, 7, "Test"))
		end
		-- Every field, in turn, replaced by every value.
		local function damage(data, parent)
			for key, value in table.clone(parent) do
				for _, bad in values do
					parent[key] = bad
					attempt(data)
				end
				parent[key] = nil
				attempt(data)
				parent[key] = value
				if type(value) == "table" then
					damage(data, value)
				end
			end
		end
		local data = TownSim.Export(original)
		-- One building and one legend are as good as all of them.
		data.State.Buildings = { data.State.Buildings[1], data.State.Buildings[6] }
		data.State.Legends = { data.State.Legends[1] }
		data.Memory.Told = { Swim = true }
		damage(data, data)
		check(tried > 1000)
	end)

	test("Import keeps strange text and endless lists out", function()
		local data = TownSim.Export(TownSim.new(7, "Test"))
		data.State.Legends = { "good", "\255\254", string.rep("x", 1000), 5 }
		data.State.Residents = { "Pim", "Pim", "Nobody", 5, "Odda" }
		data.State.Festivals = { RainDance = 2, Gone = 4 }
		data.State.Discoveries = { OldBoot = true, Gone = true, TeaTable = "yes" }
		data.State.Festival = "Gone"
		data.State.Request = { Id = 5, Kind = "Gone", Progress = 0.5 }
		data.Memory.Finished = { FirstHome = 1, Gone = 2 }
		data.Memory.Told = {}
		for index = 1, 5000 do
			data.Memory.Told[`Story{index}`] = true
		end
		local state = TownSim.Import(data, 7, "Test")
		expect(state.Legends).toEqual({ "good" })
		expect(state.Residents).toEqual({ "Pim", "Odda" })
		expect(state.Festivals).toEqual({ RainDance = 2 })
		expect(state.Discoveries).toEqual({ OldBoot = true })
		expect(state.Festival).toBeNil()
		expect(state.Request).toBeNil()
		local told = 0
		for _ in TownSim.Export(state).Memory.Told do
			told += 1
		end
		expect(told).toBe(300)
	end)

	test("Away mends, dries and fills the stores a little, and never takes anything", function()
		local function tired()
			local state = TownSim.new(7, "Test")
			place(state, "Hut", "LeftShoulder", 1).Health = 0.1
			place(state, "Farm", "LeftShoulder", 2).Progress = 0.2
			place(state, "Storehouse", "LeftShoulder", 3)
			run(state, DT)
			state.Resources = { Water = 0, Food = 5, Wood = 95, Ore = 0 }
			state.Population, state.Mood, state.Flood = 9, 0.1, 0.9
			return state
		end
		for _, seconds in { 0, -5, 0 / 0, math.huge, SaveConfig.AwayFromSeconds - 1 } do
			local state, same = tired(), tired()
			TownSim.Away(state, seconds)
			expect(state).toEqual(same)
			expect(count(run(state, DT), "Away")).toBe(0)
		end
		local last = -1
		for _, seconds in { SaveConfig.AwayFromSeconds, 3600, SaveConfig.AwayFullSeconds, 1e8 } do
			local state = tired()
			TownSim.Away(state, seconds)
			expect(state.Buildings[1].Health).toBe(1)
			expect(state.Flood).toBe(0)
			expect(state.Population).toBe(9)
			expect(state.Resources.Wood).toBe(95) -- already over the share
			check(state.Mood >= TownConfig.Mood.Base)
			check(state.Resources.Water <= state.Capacity.Water * SaveConfig.AwayStoreShare + 1e-6)
			check(state.Resources.Water > last or seconds == 1e8)
			last = state.Resources.Water
			local events = run(state, DT)
			expect(count(events, "Away")).toBe(1)
			expect(events[1].Amount).toBe(seconds)
			check(#events[1].Text > 0)
			expect(count(events, "Built")).toBe(1)
			expect(count(run(state, 5), "Away")).toBe(0)
		end
		expect(last).toBeNear((TownConfig.BaseCapacity.Water + 25) * SaveConfig.AwayStoreShare, 1e-6)
	end)

	test("giants without a player do not dream of wonders", function()
		for townId, dreams in { [7] = 1, [-1] = 0 } do
			local state = rich(townId)
			state.Population = 30
			state.Culture.Rest = 300
			run(state, 5)
			local told = 0
			for _, legend in state.Legends do
				told += if string.find(legend, "Dream Garden", 1, true) then 1 else 0
			end
			expect(told).toBe(dreams)
		end
	end)

	test("no district can fill up before people can reach the next one", function()
		-- A third of the plots so far, as plain huts, must hold the people that open the next district. A cave counts
		-- as many plots as huts fit in it.
		local order = {}
		for _, district in DistrictConfig do
			table.insert(order, district)
		end
		table.sort(order, function(a, b)
			return a.Order < b.Order
		end)
		expect(order[2].Inside).toBe(true)
		local plots = 0
		for index, district in order do
			if index > 1 then
				local last = order[index - 1].UnlockPopulation
				check(district.UnlockPopulation > last or index == 2, district.Name) -- the first two are there from birth
				check(plots // 3 * BuildingConfig.Hut.Housing >= district.UnlockPopulation, district.Name)
			end
			if district.Cave then
				local state = rich()
				local room = true
				while room do
					room = Cave.FindRoom(district.Cave, state.Caves.Chest.Dug, state.Buildings, "Chest", "Hut")
					if room then
						place(state, "Hut", "Chest")
						plots += 1
					end
				end
				check(#state.Buildings >= 8, `only {#state.Buildings} huts fit inside`)
			else
				plots += #district.Plots
			end
		end
	end)

	-- The town inside --------------------------------------------------------------------------------------

	test("what needs weather stays outside, what needs shelter goes in the chest", function()
		local inside, outside = 0, 0
		for kind, config in BuildingConfig do
			for id, land in DistrictConfig do
				local state = rich()
				state.Population = 200
				state.Unlocked[id] = true
				if config.Culture then
					state.Culture[config.Culture] = config.CulturePoints
				end
				local plot = 1
				if land.Cave and TownSim.CanStand(kind, id) then
					local cells
					plot, cells = Cave.FindRoom(land.Cave, state.Caves[id].Dug, {}, id, kind)
					TownSim.Dig(state, id, cells, false)
				end
				local allowed, reason = TownSim.Build(state, kind, id, plot)
				local fits = config.Place == nil or (config.Place == "Inside") == (land.Inside == true)
				expect(allowed, `{kind} in {id}`).toBe(fits)
				expect(TownSim.CanStand(kind, id)).toBe(fits)
				if not fits then
					inside += if config.Place == "Inside" then 1 else 0
					outside += if config.Place == "Outside" then 1 else 0
					check(string.find(reason, config.Name, 1, true) and #reason <= 60, reason)
					expect(#state.Buildings).toBe(0)
				end
			end
		end
		check(inside > 0 and outside > 0)
	end)

	test("the heart works a little at rest and a lot at a run", function()
		local function ore(sensors)
			local state = rich()
			state.Resources.Ore = 0
			state.Residents = { "Thump" } -- would come and help halfway through
			place(state, "HeartForge", "Chest", 1)
			run(state, 5, sensors)
			return state.Resources.Ore
		end
		local rate = BuildingConfig.HeartForge.Makes.Rate * 5 * (1 + ResidentConfig.Thump.Gift.Amount)
		expect(ore({ Speed = 1 })).toBeNear(rate, 0.01)
		expect(ore({ Speed = 0 })).toBeNear(rate * TownConfig.HeartAtRest, 0.01)
		check(ore({ Speed = 0.5 }) > ore({}) and ore({ Speed = 0.5 }) < rate)
	end)

	test("a cellar and a well give the same whatever the weather", function()
		for _, sensors in { {}, { Rain = 1, Speed = 1 }, { Sun = 1 }, { Submerged = 1, Night = true } } do
			local state = rich()
			state.Population = 0.001
			state.Resources = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
			place(state, "MushroomCellar", "Chest", 1)
			place(state, "DripWell", "Chest", 2)
			run(state, 10, sensors)
			expect(state.Resources.Food).toBeNear(BuildingConfig.MushroomCellar.Makes.Rate * 10, 0.01)
			local cups = TownConfig.BareRainRate * (sensors.Rain or 0)
			expect(state.Resources.Water).toBeNear((BuildingConfig.DripWell.Makes.Rate + cups) * 10, 0.01)
		end
	end)

	test("a deep flood never reaches the chest", function()
		local state = TownSim.new(-5, "Test")
		local dry, wet = place(state, "Hut", "Chest", 1), place(state, "Hut", "LeftShoulder", 1)
		run(state, 90, { Rain = 1 })
		check(wet.Health < 1)
		expect(dry.Health).toBe(1)
	end)

	test("the chest is open from birth; without room in it nobody asks for a cellar", function()
		local state = rich(7)
		expect(state.Unlocked.Chest).toBe(true)
		expect(state.Unlocked.RightShoulder).toBe(false)
		expect(count(run(state, 5), "DistrictUnlocked")).toBe(0)
		local finished = {}
		for kind, request in RequestConfig do
			finished[kind] = if request.Order < RequestConfig.LookInside.Order then 1 else nil
		end
		local save = TownSim.Export(state)
		save.Memory.Finished, save.State.Request = finished, nil
		state = TownSim.Import(save, 7, "Test")
		run(state, 10)
		expect(state.Request.Kind).toBe("LookInside")
		while Cave.FindRoom(Cave.Shape("Chest"), state.Caves.Chest.Dug, state.Buildings, "Chest", "Hut") do
			place(state, "Hut", "Chest")
		end
		run(state, 10)
		check(state.Request == nil or state.Request.Kind ~= "LookInside", "asked for a cellar without room")
	end)

	test("stones: only those the town has earned, and never lost with the people", function()
		local state = rich(7)
		expect(state.Golem).toBe(GolemConfig.Default)
		expect((TownSim.PickGolem(state, "Clay"))).toBe(true)
		local allowed, reason = TownSim.PickGolem(state, "Ember")
		expect(allowed).toBe(false)
		check(string.find(reason, "30", 1, true))
		expect((TownSim.PickGolem(state, "Marzipan"))).toBe(false)
		expect(state.Golem).toBe("Clay")
		state.Population = 30
		run(state, 1)
		state.Population = 5
		run(state, 1)
		expect(state.MostPeople).toBe(30)
		expect((TownSim.PickGolem(state, "Ember"))).toBe(true)
		local copy = TownSim.Import(TownSim.Export(state), 7, "Test")
		expect(copy.Golem).toBe("Ember")
		expect(copy.MostPeople).toBe(30)
	end)

	test("saves: a stone that is not earned, and towns from before the chest and the right shoulder", function()
		local function import(change)
			local data = TownSim.Export(rich(7))
			change(data.State)
			return TownSim.Import(data, 7, "Test")
		end
		for _, golem in { "Crystal", "Marzipan", 5, {} } do
			expect(import(function(saved)
				saved.Golem = golem
			end).Golem).toBe(GolemConfig.Default)
		end
		-- People may have left since; the size the giant kept shows how many there were
		local old = import(function(saved)
			saved.Golem, saved.MostPeople, saved.Unlocked.Chest = nil, nil, nil
			saved.Population, saved.Tier = 5, 3
			saved.Unlocked.RightShoulder = true
		end)
		expect(old.Golem).toBe(GolemConfig.Default)
		expect(old.MostPeople).toBe(TownConfig.Tiers[3].Population)
		expect(old.Unlocked.Chest).toBe(true)
		expect(old.Caves).toEqual(TownSim.new(7, "Test").Caves)
		-- Land that the save has never heard of is news
		local news = import(function(saved)
			saved.MostPeople, saved.Unlocked.RightShoulder = 20, nil
		end)
		expect(news.Unlocked.RightShoulder).toBe(false)
		local events = run(news, 1)
		expect(count(events, "DistrictUnlocked")).toBe(1)
		expect(news.Unlocked.RightShoulder).toBe(true)
	end)

	test("saves: a building on the wrong side of the stone is taken down and paid back", function()
		local data = TownSim.Export(TownSim.new(7, "Test"))
		data.State.Resources = { Water = 0, Food = 0, Wood = 5, Ore = 0 }
		local function add(kind, district, plot)
			table.insert(
				data.State.Buildings,
				{ Id = plot, Kind = kind, District = district, Plot = plot, Health = 0.5, Progress = 1 }
			)
		end
		add("Farm", "Chest", 1)
		add("Farm", "Chest", 1) -- a bad save pays once per plot
		add("HeartForge", "Back", 2)
		add("Hut", "Back", 3)
		local state = TownSim.Import(data, 7, "Test")
		expect(#state.Buildings).toBe(1)
		expect(state.Buildings[1].Kind).toBe("Hut")
		local forge = BuildingConfig.HeartForge.Cost
		expect(state.Resources.Wood).toBe(5 + BuildingConfig.Farm.Cost.Wood + forge.Wood)
		expect(state.Resources.Ore).toBe(forge.Ore)
	end)
end
