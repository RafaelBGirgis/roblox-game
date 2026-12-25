--!nonstrict
-- A simulated player: walks to where the town's needs are, digs, builds, repairs, and goes on outings. Tests use it to see
-- how a town grows. local play = require("./bot")(h)
return function(h)
	local TownSim = h.load("Sim/TownSim")
	local Cave = h.load("Cave")
	local TownConfig = h.load("Config/TownConfig")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local DistrictConfig = h.load("Config/DistrictConfig")
	local RequestConfig = h.load("Config/RequestConfig")
	local FestivalConfig = h.load("Config/FestivalConfig")
	local DiscoveryConfig = h.load("Config/DiscoveryConfig")
	local ResidentConfig = h.load("Config/ResidentConfig")
	local WorldConfig = h.load("Config/WorldConfig")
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
		HearthNight = "Mountain",
	}
	local WONDERS = {}
	for kind, building in BuildingConfig do
		if building.Culture then
			table.insert(WONDERS, kind)
		end
	end
	table.sort(WONDERS)
	local DECOR = {}
	for kind, building in BuildingConfig do
		if building.Decor then
			table.insert(DECOR, kind)
		end
	end
	table.sort(DECOR, function(a, b)
		return BuildingConfig[a].Order < BuildingConfig[b].Order
	end)

	local function isNight(clock)
		return clock % WorldConfig.DaySeconds > WorldConfig.DaySeconds * (1 - WorldConfig.NightShare)
	end

	-- `curious`: seconds between outings, by turns to a festival and to a place nobody has been to.
	-- `jumpEvery`: seconds between hard landings of strength `jump`. `absent`: never moves, never builds.
	-- `only`: "Outside" never digs or builds in the chest, "Inside" builds nowhere else.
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
		local log = {
			Unlocks = {},
			Requests = {},
			News = {},
			Broken = 0,
			Dug = 0,
			Secrets = 0,
			Fetching = 0,
			Short = 0,
			Low = math.huge,
			State = state,
			Samples = {},
		}

		local function plan()
			local r, c = state.Resources, state.Capacity
			local free = {}
			local function mayUse(id)
				if options.only == "Outside" then
					return id ~= "Chest"
				elseif options.only == "Inside" then
					return id == "Chest"
				end
				return state.Unlocked[id]
			end
			for id, district in DistrictConfig do
				if state.Unlocked[id] and mayUse(id) and not district.Cave then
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
			local request = state.Request and RequestConfig[state.Request.Kind]
			local asked = request and string.match(request.Goal, "^Build:(%a+)$")
			local shape, cave = Cave.Shape("Chest"), state.Caves.Chest
			-- The place in the cave that takes the least digging: { district, plot, _, cells to dig }
			local function roomFor(kind, buildings)
				if not mayUse("Chest") or not TownSim.CanStand(kind, "Chest") then
					return nil
				end
				local plot, cells = Cave.FindRoom(shape, cave.Dug, buildings or state.Buildings, "Chest", kind)
				return plot and { "Chest", plot, 0, cells }
			end
			-- Where this kind can go. What can stand anywhere goes outside while there is room there, unless they ask.
			local function spotFor(kind)
				local wish = kind == asked and request.District
				for _, spot in free do
					if TownSim.CanStand(kind, spot[1]) and (wish == nil or not wish or wish == spot[1]) then
						return spot
					end
				end
				return roomFor(kind)
			end
			-- The shortest way to the lowest row
			local function shaft()
				local steps = Cave.Survey(shape, cave.Dug, state.Buildings, "Chest").Steps
				local at
				for cell = 1, shape.Columns do
					if steps[cell] and (at == nil or steps[cell] < steps[at]) then
						at = cell
					end
				end
				local cells = {}
				while at and steps[at] > 0 do
					table.insert(cells, 1, at)
					for _, beside in Cave.Beside(shape, at) do
						if steps[beside] == steps[at] - 1 then
							at = beside
							break
						end
					end
				end
				return cells
			end
			local function dig(cells)
				local count = TownSim.Dig(state, "Chest", { table.unpack(cells, 1, TownConfig.DigMostCells) }, false)
				log.Dug += count
				h.check(count > 0, "the bot could not dig what it wanted")
				return nil, 5 -- sit and paint
			end
			-- The home that would make room for this kind: an old hut, or a better one for what only fits there
			local function homeFor(kind)
				local config = BuildingConfig[kind]
				if config.Housing and not config.Culture then
					return nil
				end
				local homes = { "Hut" }
				if config.Place == "Inside" then
					table.insert(homes, "Burrow")
				elseif config.Culture then
					table.insert(homes, "Cottage")
				end
				for _, home in homes do
					for _, b in state.Buildings do
						if b.Kind == home and mayUse(b.District) and TownSim.CanStand(kind, b.District) then
							local others = table.clone(state.Buildings)
							table.remove(others, table.find(others, b))
							if b.District ~= "Chest" or roomFor(kind, others) then
								return b
							end
						end
					end
				end
				return nil
			end
			local function couldUse(kind)
				return (spotFor(kind) or homeFor(kind)) ~= nil
			end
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
			local pop = math.floor(state.Population)
			local function lacks(kind, n)
				return want == nil
					and pop >= BuildingConfig[kind].UnlockPopulation
					and (count[kind] or 0) < n
					and couldUse(kind)
			end
			if request and mayUse("Chest") and (request.Goal == "Dig" or request.Goal == "Deep") then
				local cells = {}
				if request.Goal == "Deep" then
					cells = shaft()
				else
					-- Rooms for the houses to come
					local dug, buildings = cave.Dug, table.clone(state.Buildings)
					while #cells < request.Amount do
						local plot, more = Cave.FindRoom(shape, dug, buildings, "Chest", "Hut")
						if plot == nil then
							break
						end
						for _, cell in more do
							dug = Cave.Set(dug, cell, true)
							table.insert(cells, cell)
						end
						table.insert(buildings, { Kind = "Hut", District = "Chest", Plot = plot })
					end
				end
				if #cells == 0 then
					-- The rock at the edge that lies lowest
					for cell, steps in Cave.Survey(shape, cave.Dug, state.Buildings, "Chest").Steps do
						if steps == 1 and (cells[1] == nil or cell < cells[1]) then
							cells[1] = cell
						end
					end
				end
				return dig(cells)
			end
			-- Something pretty now and then; when there is no room for more, digging goes on for the fun of it
			if state.Clock > (bot.NextDecor or 240) and r.Wood > 15 and mayUse("Chest") then
				bot.NextDecor = state.Clock + 150
				for _, kind in DECOR do
					local spot = lacks(kind, 1 + pop // 30) and spotFor(kind)
					if spot and #spot[4] == 0 and TownSim.Build(state, kind, spot[1], spot[2]) then
						return nil, 5
					end
				end
				local cells = {}
				for cell, steps in Cave.Survey(shape, cave.Dug, state.Buildings, "Chest").Steps do
					if steps > 0 and steps <= 3 and pop > 40 then
						table.insert(cells, cell)
					end
				end
				table.sort(cells)
				if #cells > 0 then
					return dig({ table.unpack(cells, 1, 8) })
				end
			end
			if asked and (count[asked] or 0) < RequestConfig[state.Request.Kind].Amount and couldUse(asked) then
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
			elseif lacks("RainBarrel", 1 + pop // (if options.only then 22 else 30)) then
				want = "RainBarrel"
			elseif lacks("Farm", 1 + pop // (if options.only then 16 else 24)) then
				want = "Farm"
			elseif lacks("MushroomCellar", 1 + pop // (if options.only == "Inside" then 12 else 40)) then
				want = "MushroomCellar"
			elseif lacks("DripWell", 1 + pop // (if options.only == "Inside" then 12 else 40)) then
				want = "DripWell"
			elseif homes - pop < 4 then
				want = "Hut"
				for _, kind in { "Burrow", "Cottage" } do
					local spot = pop >= BuildingConfig[kind].UnlockPopulation and spotFor(kind)
					want = if spot then kind else want
				end
			else
				for _, kind in
					{ "Storehouse", "Windmill", "Springs", "Square", "Dock", "HeartForge", "EchoHall", "Lantern" }
				do
					if (#free > 2 or BuildingConfig[kind].Place == "Inside") and lacks(kind, 1) then
						want = kind
					end
				end
			end
			local spot = want and spotFor(want)
			if want and spot == nil then
				local cost = BuildingConfig[want].Cost
				local home = homeFor(want)
				if home and (r.Wood < cost.Wood or r.Ore < (cost.Ore or 0)) then
					for resource, amount in cost do
						need[resource] = if r[resource] < amount then amount else nil
					end
				elseif home then
					TownSim.Remove(state, home.Id)
					return nil, 3
				end
				want = nil
			end
			if want then
				if spot[4] and #spot[4] > 0 then
					return dig(spot[4])
				end
				if TownSim.Build(state, want, spot[1], spot[2]) then
					return nil, 7 -- sit, choose, place
				end
				for resource, amount in BuildingConfig[want].Cost do
					if r[resource] < amount then
						need[resource] = amount
					end
				end
			end

			bot.Fetching = false
			if r.Water < c.Water * 0.25 and (count.RainBarrel or options.only == "Inside") then -- cups and hats do
				bot.Fetching = true
				return "RainValley", 14
			elseif r.Food < c.Food * 0.25 and count.Farm then
				local dark = isNight(state.Clock)
				bot.Fetching = not dark or count.Windmill ~= nil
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
			if request and request.Goal == "Feel:Speed" then
				return "Run", 6
			end
			return request and request.Place or "Meadow", 6
		end

		-- Something for its own sake: a festival not held yet, or a place not found yet. Returns place and seconds.
		local function outing()
			local night = isNight(state.Clock)
			local function finished(kind)
				for _, building in state.Buildings do
					if building.Kind == kind and building.Progress >= 1 then
						return true
					end
				end
				return false
			end
			local function festival()
				local best
				for id, config in FestivalConfig do
					-- What needs the night is worth the walk if it is still night at the end of it
					local spot = SPOTS[FESTIVAL_PLACES[id]]
					local far = if spot then math.sqrt((spot.X - bot.X) ^ 2 + (spot.Z - bot.Z) ^ 2) else 0
					local stay = far / (WorldConfig.RunSpeed * 0.75) + config.Need.Still + config.HoldSeconds
					local dark = night and isNight(state.Clock + stay)
					local fits = (config.Need.Night == nil or dark) and (id ~= "QuietFeast" or not night)
					if
						fits
						and (config.Building == nil or finished(config.Building))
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
			if finished("Square") and bot.Outings % 2 == 0 then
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
					-- The world is wide: nobody sensible sets off with little to eat and drink
					local r, c = state.Resources, state.Capacity
					local packed = state.Clock < 300 or (r.Water > c.Water * 0.4 and r.Food > c.Food * 0.4)
					if state.Clock >= bot.NextOuting and packed then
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
						if building.Id == event.BuildingId and building.District == "Chest" then
							log.FirstRoom = log.FirstRoom or state.Clock / 60
						end
						if building.Id == event.BuildingId and BuildingConfig[building.Kind].Culture then
							table.insert(log.News, { state.Clock, `wonder: {BuildingConfig[building.Kind].Name}` })
						end
					end
				elseif event.Kind == "Secret" then
					log.Secrets += 1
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
			log.Fetching += if bot.Fetching then DT else 0
			log.Short += if state.Resources.Water <= 0 or state.Resources.Food <= 0 then DT else 0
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
			local shape = Cave.Shape("Chest")
			for row = shape.Rows, 1, -1 do
				local line = ""
				for column = 1, shape.Columns do
					local cell = Cave.Cell(shape, column, row)
					local building = Cave.BuildingAt(shape, state.Buildings, "Chest", cell)
					line ..= if building
						then string.sub(building.Kind, 1, 1)
						elseif Cave.IsOpen(shape, state.Caves.Chest.Dug, column, row) then "."
						else "#"
				end
				print("    " .. line)
			end
			for _, news in log.News do
				print(string.format("  %5.1f min  %s", news[1] / 60, news[2]))
			end
			print(
				`  dug {log.Dug} cells, {log.Secrets} secrets; broken {log.Broken} times, first request at {log.Requests[1]} s`
			)
			for _, legend in state.Legends do
				print("  - " .. legend)
			end
		end
		return log
	end

	return play
end
