--!nonstrict
return function(h)
	local TownSim = h.load("Sim/TownSim")
	local TownConfig = h.load("Config/TownConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local DistrictConfig = h.load("Config/DistrictConfig")
	local RequestConfig = h.load("Config/RequestConfig")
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

	-- A finished building, for free.
	local function place(state, kind, district, plot)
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
		local events = run(state, 12)
		expect(count(events, "RequestDone")).toBe(2)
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
						local free = #state.Buildings
						local district = if free < 6 then "LeftShoulder" else "RightShoulder"
						expect(TownSim.Build(state, kind, district, free % 6 + 1)).toBe(true)
					end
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

	test("no district can fill up before people can reach the next one", function()
		-- The first shoulder must hold homes for the right shoulder with room for a barrel, a farm and two more.
		local plots = #DistrictConfig.LeftShoulder.Plots
		check((plots - 4) * BuildingConfig.Hut.Housing >= DistrictConfig.RightShoulder.UnlockPopulation)
	end)
end
