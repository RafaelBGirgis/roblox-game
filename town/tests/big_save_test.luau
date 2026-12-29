--!nonstrict
-- CAVERNS: on
-- A town that has grown as far as it can comes back from its save as it was: nobody and nothing is lost to a limit.
local Sim = require("./server_sim")

return function(h)
	local expect, check = h.expect, h.check
	local CityConfig = h.load("Config/CityConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomSim = h.load("Sim/KingdomSim")
	local SaveConfig = h.load("Config/SaveConfig")
	local TownConfig = h.load("Config/TownConfig")
	local sources = {}
	for path, source in require("./sources") do
		sources[if string.sub(path, 1, 7) == "Server/" then path else `Shared/{path}`] = source
	end
	Sim.configure(sources)
	local STORE = "YouAreTheTown_v1"
	local MOST = TownConfig.Kingdom.MostBuildings

	-- About as long as the text Roblox makes of it, rather longer
	local function length(value)
		if type(value) ~= "table" then
			return #tostring(value) + 2
		end
		local sum = 2
		for key, item in value do
			sum += length(item) + 1 + (if #value > 0 then 0 else #tostring(key) + 3)
		end
		return sum
	end

	-- What differs, except `skip`
	local function compare(old, new, path, skip, found)
		if skip[path] then
			return
		elseif type(old) ~= "table" or type(new) ~= "table" then
			if old ~= new then
				table.insert(
					found,
					`{path}: {string.sub(tostring(old), 1, 40)} is now {string.sub(tostring(new), 1, 40)}`
				)
			end
			return
		end
		for key, item in old do
			compare(item, new[key], `{path}.{key}`, skip, found)
		end
		for key, item in new do
			if old[key] == nil then
				compare(nil, item, `{path}.{key}`, skip, found)
			end
		end
	end

	local function comesBack(state)
		local data = KingdomSim.Export(state)
		local bytes = length(data)
		check(bytes < SaveConfig.MostBytes, `{bytes} bytes are not saved`)
		local back = KingdomSim.Import(data, 5, "Big")
		expect(#back.Buildings).toBe(#state.Buildings)
		local found = {}
		-- KingdomMaker lists somebody twice and never lets a request come; Inner is made when it is missing
		local skip = { [".State.Residents"] = true, [".Memory.RequestWait"] = true, [".State.Inner"] = true }
		compare(data, KingdomSim.Export(back), "", skip, found)
		check(#found == 0, table.concat(found, "; ", 1, math.min(#found, 5)))
		return back
	end

	h.test("a finished kingdom keeps all its people and buildings", function()
		local state = KingdomMaker.Finished(5, "Big")
		check(state.People.Courtiers > 5000, "too small to tell")
		comesBack(state)
	end)

	h.test("a kingdom with as many buildings as it may have is saved whole, and gets no more", function()
		local state = KingdomMaker.Finished(5, "Big")
		local small
		for kind, config in CityConfig do
			if config.Decor and not config.OnlyOne and #Grid.Footprint("LeftShoulder", kind, 300, 0) == 1 then
				small = if small == nil or kind < small then kind else small
			end
		end
		check(small, "nothing is one cell big")
		local bare = { Land = state.Land, Open = state.Open, Buildings = {} }
		local taken = {}
		for _, building in state.Buildings do
			for _, cell in Grid.Footprint(building.Grid, building.Kind, building.Plot, building.Turn) do
				taken[`{building.Grid} {cell}`] = true
			end
		end
		for _, id in Grid.Ids do
			for cell = 1, Grid.Count(id) do
				if #state.Buildings < MOST and not taken[`{id} {cell}`] and Grid.Fits(bare, id, small, cell, 0) then
					table.insert(state.Buildings, {
						Id = state.NextId,
						Kind = small,
						Grid = id,
						Plot = cell,
						Turn = 0,
						Level = 1,
						Health = 0.123456789012345,
						Progress = 1,
						Work = 0,
					})
					state.NextId += 1
				end
			end
		end
		expect(#state.Buildings).toBe(MOST)
		local free, plot
		for _, id in Grid.Ids do
			for cell = 1, Grid.Count(id) do
				if free == nil and Grid.Fits(state, id, small, cell, 0) then
					free, plot = id, cell
				end
			end
		end
		check(free, "no room left to try it")
		state.Coins, state.Goods.Wood = 1e6, 1e4
		local can, why = KingdomSim.CanBuild(state, small, free, plot, 0)
		check(not can and string.find(why, "more buildings"), tostring(why))
		local built, planned, reason = KingdomSim.Plan(state, small, free, { plot }, 0, true)
		check(built + planned == 0 and string.find(reason, "more buildings"), tostring(reason))
		print(`{#state.Buildings} buildings, {length(KingdomSim.Export(state))} bytes`)
		comesBack(state)
	end)

	-- On a server, with everything that goes on while its player is away
	local function visit(seconds)
		Sim.reset()
		local server = Sim.server({ Deep = true })
		local ann = server:join(1)
		Sim.advance(1)
		local service = server.Services.TownService
		local first = service:GetState(1)
		for key, value in KingdomMaker.Finished(1, "Big") do
			first[key] = value
		end
		first.Totals.Deepest = 5
		first.Army = { Spears = 6, Archers = 4 }
		first.Coins = 5000
		first.Mood = 1
		first.Expeditions = {}
		server.Load("Sim/Kingdom/Core").Memory(first)
		Sim.advance(3)
		server:send("PartyGo", ann, 1, "Clay", { Spears = 2, Archers = 1, Settlers = 2 }, 3600)
		server:send("SendExpedition", ann, "Wood", 4, 900)
		check(#first.Expeditions == 2, table.concat(server.Notes, "; "))
		local brings = {}
		for index, trip in first.Expeditions do
			brings[index] = Sim.copy(trip.Brings)
		end
		local before = { Buildings = #first.Buildings, People = 0, Heroes = Sim.copy(first.Heroes or {}) }
		server:leave(ann)
		for _, count in first.People do
			before.People += count
		end
		Sim.advance(2)
		-- Hours of an empty server take long to play, so the save is made older instead
		local stored = Sim.stored(STORE, "Player_1")
		stored.Data.SavedAt -= seconds
		Sim.seed(STORE, "Player_1", stored)
		ann = server:join(1)
		Sim.advance(0.5)
		local state = service:GetState(1)
		check(state ~= first, "the same table")
		expect(#state.Buildings).toBe(before.Buildings)
		local people = 0
		for _, count in state.People do
			people += count
		end
		expect(people).toBeNear(before.People, 1)
		expect(state.Army).toEqual({ Spears = 6, Archers = 4 })
		expect(#server.Warnings).toBe(0)
		expect(#state.Expeditions).toBe(2)
		for index, trip in state.Expeditions do
			expect(trip.Brings).toEqual(brings[index])
		end
		return state, server, ann, before
	end

	h.test("a finished kingdom's trips go on while its player is away, and wait to be unpacked", function()
		local state, server, ann = visit(1200)
		-- The hour in the mine is not over, the quarter of an hour in the wood is
		check(state.Expeditions[1].Left > 2300 and state.Expeditions[1].Left < 2420, `{state.Expeditions[1].Left}`)
		expect(state.Expeditions[2].Left).toBe(0)
		server:send("Unpack", ann, state.Expeditions[2].Id)
		check(#state.Expeditions == 1 or next(state.Expeditions[2].Brings), "not unpacked")
		local before
		state, server, ann, before = visit(9 * 3600)
		expect(state.Expeditions[1].Left).toBe(0)
		check((state.Heroes.Clay or 0) > (before.Heroes.Clay or 0), "the hero learned nothing")
		local told = {}
		for _, item in server.Clients[ann].Events do
			told[item.Event.Kind] = (told[item.Event.Kind] or 0) + 1
		end
		Sim.advance(2)
		for _, item in server.Clients[ann].Events do
			told[item.Event.Kind] = (told[item.Event.Kind] or 0) + 1
		end
		check(told.Away and (told.ExpeditionBack or 0) >= 2, "nobody tells what happened")
	end)
end
