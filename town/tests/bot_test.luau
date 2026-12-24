--!nonstrict
-- Simulated players: how a town grows over the first hour for a sensible, a careless and an absent giant.
return function(h)
	local TownSim = h.load("Sim/TownSim")
	local TownConfig = h.load("Config/TownConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local DistrictConfig = h.load("Config/DistrictConfig")
	local RequestConfig = h.load("Config/RequestConfig")
	local FestivalConfig = h.load("Config/FestivalConfig")
	local DiscoveryConfig = h.load("Config/DiscoveryConfig")
	local ResidentConfig = h.load("Config/ResidentConfig")
	local WorldConfig = h.load("Config/WorldConfig")
	local expect, test = h.expect, h.test
	local DT = TownConfig.StepSeconds

	local lake, rain, peak = WorldConfig.Lake.Center, WorldConfig.RainValley.Center, WorldConfig.Mountain.Center
	local SPOTS = {
		Meadow = { X = 0, Z = 0 },
		RainValley = { X = rain.X, Z = rain.Z },
		Lake = { X = lake.X, Z = lake.Z },
		Mountain = { X = peak.X, Z = peak.Z },
		Grove = { X = WorldConfig.Groves[1].X, Z = WorldConfig.Groves[1].Z },
		Outcrop = { X = WorldConfig.Outcrops[1].X, Z = WorldConfig.Outcrops[1].Z },
		OldMoss = { X = WorldConfig.OldMoss.Position.X, Z = WorldConfig.OldMoss.Position.Z },
	}

	for id, discovery in DiscoveryConfig do
		SPOTS[id] = { X = discovery.Position.X, Z = discovery.Position.Z }
	end
	-- Where the bot holds each festival. It only knows the ones that its place and the hour allow.
	local FESTIVAL_PLACES = {
		QuietFeast = "Meadow",
		RainDance = "RainValley",
		LanternNight = "Meadow",
		SnowDay = "Mountain",
		Regatta = "Lake",
		TwoTowns = "OldMoss",
	}
	local WONDERS = {}
	for kind, building in BuildingConfig do
		if building.Culture then
			table.insert(WONDERS, kind)
		end
	end
	table.sort(WONDERS)

	local function isNight(clock)
		return clock % WorldConfig.DaySeconds > WorldConfig.DaySeconds * (1 - WorldConfig.NightShare)
	end

	-- `curious`: seconds between outings, by turns to a festival and to a place nobody has been to.
	-- `jumpEvery`: seconds between hard landings of strength `jump`. `absent`: never moves, never builds.
	-- `state`: carry on with this town. Goes on until the town's clock reaches `minutes`.
	local function play(options)
		local state = options.state or TownSim.new(1, "Bot")
		local bot = {
			X = 0,
			Z = 0,
			Still = 0,
			Place = "Meadow",
			Think = 6,
			NextJump = if options.jumpEvery then state.Clock + options.jumpEvery else math.huge,
		}
		bot.NextOuting = if options.curious then state.Clock + options.curious else math.huge
		local log = { Unlocks = {}, Requests = {}, News = {}, Broken = 0, Low = math.huge, State = state, Samples = {} }

		local function plan()
			local r, c = state.Resources, state.Capacity
			local free = {}
			for id, district in DistrictConfig do
				if state.Unlocked[id] then
					for plot = 1, #district.Plots do
						local taken = false
						for _, b in state.Buildings do
							taken = taken or (b.District == id and b.Plot == plot)
						end
						if not taken then
							table.insert(free, { id, plot, district.Order })
						end
					end
				end
			end
			table.sort(free, function(a, b)
				return a[3] * 100 + a[2] < b[3] * 100 + b[2]
			end)
			local count, homes = {}, 0
			for _, b in state.Buildings do
				count[b.Kind] = (count[b.Kind] or 0) + 1
				homes += BuildingConfig[b.Kind].Housing or 0
			end

			-- Mend first, then build what was asked for, then what the town lacks.
			local need = {}
			if not options.lazy then
				for _, b in state.Buildings do
					local cost = b.Health < 0.7
						and state.Clock > (bot.NextRepair or 0)
						and TownSim.RepairCost(state, b.Id)
					if cost then
						if TownSim.Repair(state, b.Id) then
							-- Three at a time, then something else.
							bot.Repairs = (bot.Repairs or 0) + 1
							if bot.Repairs % 3 == 0 then
								bot.NextRepair = state.Clock + 40
							end
							return nil, 3
						end
						need.Wood = cost
					end
				end
			end
			local want
			local asked = state.Request and string.match(RequestConfig[state.Request.Kind].Goal, "^Build:(%a+)$")
			local pop = math.floor(state.Population)
			local function lacks(kind, n)
				return want == nil and pop >= BuildingConfig[kind].UnlockPopulation and (count[kind] or 0) < n
			end
			if asked and (count[asked] or 0) < RequestConfig[state.Request.Kind].Amount then
				want = asked
			else
				-- A wonder as soon as the people have lived that way long enough
				for _, kind in WONDERS do
					if lacks(kind, 1) and TownSim.CultureProgress(state, kind) >= 1 then
						want = kind
					end
				end
				-- Its price does not fit in the first stores
				if want and (c.Wood < BuildingConfig[want].Cost.Wood or c.Ore < BuildingConfig[want].Cost.Ore) then
					want = "Storehouse"
				end
			end
			if want then
				-- decided above
			elseif lacks("RainBarrel", 1 + pop // 22) then
				want = "RainBarrel"
			elseif lacks("Farm", 1 + pop // 16) then
				want = "Farm"
			elseif homes - pop < 4 then
				want = if pop >= BuildingConfig.Cottage.UnlockPopulation then "Cottage" else "Hut"
			else
				for _, kind in { "Storehouse", "Windmill", "Springs", "Square", "Dock", "Lantern" } do
					if #free > 2 and lacks(kind, 1) then
						want = kind
					end
				end
			end
			if want and #free == 0 then
				-- Swap an old hut for something better, or a tall house for a wonder.
				local cost = BuildingConfig[want].Cost
				if r.Wood < cost.Wood or r.Ore < (cost.Ore or 0) then
					need = table.clone(cost)
				elseif want ~= "Hut" then
					local least = if BuildingConfig[want].Culture and not count.Hut then "Cottage" else "Hut"
					for _, b in state.Buildings do
						if b.Kind == least then
							TownSim.Remove(state, b.Id)
							return nil, 3
						end
					end
				end
				want = nil
			end
			if want then
				if TownSim.Build(state, want, free[1][1], free[1][2]) then
					return nil, 7 -- sit, choose, place
				end
				for resource, amount in BuildingConfig[want].Cost do
					if r[resource] < amount then
						need[resource] = amount
					end
				end
			end

			if r.Water < c.Water * 0.25 and count.RainBarrel then
				return "RainValley", 14
			elseif r.Food < c.Food * 0.25 and count.Farm then
				local dark = isNight(state.Clock)
				if dark and count.Windmill then
					return "Run", 14
				elseif not dark then
					return "Meadow", 14
				end
			end
			if need.Ore then
				return "Outcrop", 8
			elseif need.Wood then
				return "Grove", 8
			end
			local request = state.Request and RequestConfig[state.Request.Kind]
			if request and request.Goal == "Feel:Speed" then
				return "Run", 6
			end
			return request and request.Place or "Meadow", 6
		end

		-- Something for its own sake: a festival not held yet, or a place not found yet. Returns place and seconds.
		local function outing()
			local night = isNight(state.Clock)
			local function festival()
				local best
				for id, config in FestivalConfig do
					local fits = (config.Need.Night == nil or night) and (id ~= "QuietFeast" or not night)
					if
						fits
						and not state.Festivals[id]
						and (best == nil or config.Order < FestivalConfig[best].Order)
					then
						best = id
					end
				end
				if best then
					local config = FestivalConfig[best]
					bot.Calm = true
					return FESTIVAL_PLACES[best], config.Need.Still + config.HoldSeconds + config.Seconds + 4
				end
				return nil
			end
			local function discovery()
				local best, nearest = nil, math.huge
				for id, config in DiscoveryConfig do
					local dx, dz = config.Position.X - bot.X, config.Position.Z - bot.Z
					local distance = dx * dx + dz * dz
					if not state.Discoveries[id] and (night or not config.NightOnly) and distance < nearest then
						best, nearest = id, distance
					end
				end
				return best, 4
			end
			bot.Outings = (bot.Outings or 0) + 1
			local square = false
			for _, building in state.Buildings do
				square = square or (building.Kind == "Square" and building.Progress >= 1)
			end
			if square and bot.Outings % 2 == 0 then
				local place, seconds = festival()
				if place then
					return place, seconds
				end
			end
			return discovery()
		end

		while state.Clock < options.minutes * 60 do
			local s = {
				Speed = 0,
				Impact = 0,
				Rain = 0,
				Sun = 0,
				Cold = 0,
				Submerged = 0,
				StillSeconds = 0,
				Night = isNight(state.Clock),
				Gathering = nil,
				Friend = false,
			}
			if options.absent then
				bot.Still += DT
			else
				bot.Think -= DT
				if bot.Think <= 0 then
					bot.Calm = false
					local place, seconds
					if state.Clock >= bot.NextOuting then
						bot.NextOuting = state.Clock + options.curious
						place, seconds = outing()
					end
					if place == nil then
						place, seconds = plan()
					end
					bot.Place = place or bot.Place
					bot.Think = seconds
				end
				local goal = SPOTS[bot.Place]
				local dx, dz = 0, 0
				if goal then
					dx, dz = goal.X - bot.X, goal.Z - bot.Z
				end
				local distance = math.sqrt(dx * dx + dz * dz)
				if bot.Place == "Run" then
					s.Speed = 0.9
					bot.Still = 0
				elseif distance > 20 then
					local step = math.min(distance, WorldConfig.RunSpeed * 0.75 * DT)
					bot.X += dx / distance * step
					bot.Z += dz / distance * step
					bot.Think += DT -- thinking starts on arrival
					bot.Still = 0
					s.Speed = 0.75
				else
					bot.Still += DT
					s.Rain = if bot.Place == "RainValley" then 0.8 else 0
					s.Cold = if bot.Place == "Mountain" then 0.8 else 0
					s.Submerged = if bot.Place == "Lake" then 0.7 else 0
					s.Friend = bot.Place == "OldMoss" and bot.Still > WorldConfig.BridgeStillSeconds
					s.Gathering = if bot.Place == "Grove" then "Wood" elseif bot.Place == "Outcrop" then "Ore" else nil
				end
				for id, discovery in DiscoveryConfig do
					local x, z = discovery.Position.X - bot.X, discovery.Position.Z - bot.Z
					if x * x + z * z < discovery.Radius ^ 2 and (s.Night or not discovery.NightOnly) then
						s.At = id
					end
				end
				if state.Clock >= bot.NextJump and not bot.Calm then
					bot.NextJump = state.Clock + options.jumpEvery
					s.Impact = options.jump
					bot.Still = 0
				end
			end
			s.StillSeconds = bot.Still
			s.Sun = if s.Night or s.Rain > 0 then 0 else 0.9

			for _, event in TownSim.Step(state, s, DT) do
				if event.Kind == "DistrictUnlocked" then
					log.Unlocks[event.District] = state.Clock / 60
					table.insert(log.News, { state.Clock, DistrictConfig[event.District].Name })
				elseif event.Kind == "TierUp" then
					table.insert(log.News, { state.Clock, TownConfig.Tiers[event.Amount].Name })
				elseif event.Kind == "Resident" then
					table.insert(log.News, { state.Clock, `{ResidentConfig[event.Id].Name} moves in` })
				elseif event.Kind == "Discovery" then
					table.insert(log.News, { state.Clock, `found: {DiscoveryConfig[event.Id].Name}` })
				elseif event.Kind == "FestivalStart" then
					log.Held = (log.Held or 0) + 1
					if state.Festivals[event.Id] == 1 then
						table.insert(log.News, { state.Clock, `festival: {FestivalConfig[event.Id].Name}` })
					end
				elseif event.Kind == "Built" then
					for _, building in state.Buildings do
						if building.Id == event.BuildingId and BuildingConfig[building.Kind].Culture then
							table.insert(log.News, { state.Clock, `wonder: {BuildingConfig[building.Kind].Name}` })
						end
					end
				elseif event.Kind == "RequestDone" then
					table.insert(log.Requests, state.Clock)
				elseif event.Kind == "Broken" then
					log.Broken += 1
				elseif event.Kind == "Arrived" then
					for _, building in BuildingConfig do
						if
							building.Culture == nil
							and building.UnlockPopulation > (log.Most or 2)
							and building.UnlockPopulation <= state.Population + 1e-6
						then
							table.insert(log.News, { state.Clock, building.Name })
						end
					end
					log.Most = math.max(log.Most or 2, math.floor(state.Population + 1e-6))
				end
			end
			log.Low = math.min(log.Low, state.Mood)
			if state.Clock % 60 < DT then
				table.insert(log.Samples, math.floor(state.Population))
				if options.show and state.Clock % 300 < DT then
					local r = state.Resources
					print(
						string.format(
							"  %4.0f min  people %3d/%-3d  tier %d  mood %.2f  water %3d food %3d wood %3d ore %3d  buildings %2d  requests %2d",
							state.Clock / 60,
							state.Population,
							state.Housing,
							state.Tier,
							state.Mood,
							r.Water,
							r.Food,
							r.Wood,
							r.Ore,
							#state.Buildings,
							#log.Requests
						)
					)
				end
			end
		end
		if options.show then
			for _, news in log.News do
				print(string.format("  %5.1f min  %s", news[1] / 60, news[2]))
			end
			print(`  broken {log.Broken} times, first request at {log.Requests[1]} s`)
			for _, legend in state.Legends do
				print("  - " .. legend)
			end
		end
		return log
	end

	test("a sensible player", function()
		local log = play({ minutes = 45, show = true, jumpEvery = 45, jump = 0.5, curious = 150 })
		h.check(log.Requests[1] < 30, `first request took {log.Requests[1]} s`)
		local right, head = log.Unlocks.RightShoulder, log.Unlocks.Head
		h.check(right and right >= 4 and right <= 6, `Right Shoulder at {right}`)
		h.check(head and head >= 15 and head <= 22, `Head at {head}`)
		-- Something new all the time; a little further apart once every district is open.
		local last, longest = 0, 0
		for _, news in log.News do
			local gap = news[1] - last
			h.check(gap <= (if last < head * 60 then 200 else 360), `nothing new for {gap} s before {news[2]}`)
			longest = math.max(longest, gap)
			last = news[1]
		end
		print(string.format("  longest time without anything new: %d s, last news at %.1f min", longest, last / 60))
		h.check(last > 40 * 60, `nothing new after {last / 60} min`)
		h.check(#log.Requests >= 15, `only {#log.Requests} requests`)
	end)

	test("a player who follows requests but never repairs or jumps", function()
		local log = play({ minutes = 30, lazy = true })
		expect(log.Unlocks.Head ~= nil).toBe(true)
	end)

	test("a careless player suffers, then recovers after calming down", function()
		local log = play({ minutes = 15, show = true, jumpEvery = 4, jump = 0.7 })
		h.check(log.Broken > 10, `only {log.Broken} broken`)
		h.check(#log.Requests >= 4, `only {#log.Requests} requests`)
		h.check(not log.Unlocks.Head, "jumping all day should not reach the Head so soon")
		local before = log.State.Population
		local calm = play({ minutes = 25, state = log.State })
		h.check(calm.State.Population > before + 10, `{before} then {calm.State.Population}`)
	end)

	test("a player who never does anything keeps the first people", function()
		local log = play({ minutes = 30, absent = true })
		expect(log.State.Population).toBe(TownConfig.MinPopulation)
	end)

	test("a grown town survives half an hour of standing still", function()
		local log = play({ minutes = 15 })
		local people, buildings = log.State.Population, #log.State.Buildings
		local after = play({ minutes = 45, state = log.State, absent = true })
		h.check(after.State.Population >= people / 2, `{people} then {after.State.Population}`)
		expect(#after.State.Buildings).toBe(buildings)
		for _, building in after.State.Buildings do
			expect(building.Health).toBe(1)
		end
	end)
end
