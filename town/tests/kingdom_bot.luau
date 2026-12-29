--!nonstrict
-- A simulated player of the kingdom, from birth on: follows the requests, digs, paints, builds, raises homes, mends, and walks
-- to where things are. Tests and tuning use it. local play = require("./kingdom_bot")(h)
return function(h)
	-- Someone who keeps every caravan on the road, with whatever they can spare, to whoever pays most a minute
	local function trade(state)
		local Trade = h.load("Sim/Trade")
		local Config = h.load("Config/TradeConfig")
		if #state.Trade.Caravans >= Trade.MostCaravans(state) or not Trade.CanTrade(state) then
			return
		end
		local realmOf, goodOf, best = nil, nil, 0
		for realm, market in Config.Markets do
			Trade.Meet(state, realm)
			if Trade.Shut(state, realm) == nil then
				for _, good in market.Wants do
					local offer = Trade.Offer(state, realm, good, 0, 0)
					local pace = offer.Pay / offer.Seconds
					if pace > best and offer.Amount >= offer.Full and state.Goods[good] > state.Limits[good] * 0.8 then
						realmOf, goodOf, best = realm, good, pace
					end
				end
			end
		end
		if realmOf then
			Trade.Send(state, realmOf, goodOf, "Coins", false, 0, 0)
		end
	end

	local Carve = h.load("Carve")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Unlocks = h.load("Unlocks")
	local Grid = h.load("Grid")
	local TownConfig = h.load("Config/TownConfig")
	local CityConfig = h.load("Config/CityConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local GridConfig = h.load("Config/GridConfig")
	local PeopleConfig = h.load("Config/PeopleConfig")
	local KingdomRequestConfig = h.load("Config/KingdomRequestConfig")
	local WorldConfig = h.load("Config/WorldConfig")
	local DT = TownConfig.StepSeconds
	local RANKS = PeopleConfig.Order

	local lake, rain, peak = WorldConfig.Lake.Center, WorldConfig.RainValley.Center, WorldConfig.Mountain.Center
	local moss = WorldConfig.OldMoss.Position
	local stair = h.load("Config/DeepConfig").Door.Position
	-- What a new golem mines in a minute on the first level, from deep_sim_test
	local HAUL = { Stone = 25, Coal = 17, Ore = 7 }
	local SPOTS = {
		Meadow = { X = 0, Z = 0 },
		RainValley = { X = rain.X, Z = rain.Z },
		Lake = { X = lake.X, Z = lake.Z },
		Mountain = { X = peak.X, Z = peak.Z },
		Grove = { X = WorldConfig.Groves[1].X, Z = WorldConfig.Groves[1].Z },
		Outcrop = { X = WorldConfig.Outcrops[1].X, Z = WorldConfig.Outcrops[1].Z },
		OldMoss = { X = moss.X, Z = moss.Z },
		DeepStair = { X = stair.X, Z = stair.Z },
	}
	-- What makes each good and serves each need
	local MAKERS = {}
	for kind, config in CityConfig do
		local id = if config.Makes then config.Makes.Good else config.Serves
		if id then
			MAKERS[id] = MAKERS[id] or {}
			table.insert(MAKERS[id], kind)
		end
	end
	for _, list in MAKERS do
		table.sort(list, function(a, b)
			return CityConfig[a].Order > CityConfig[b].Order
		end)
	end
	MAKERS.Water = { "DripWell", "RainBarrel" }

	local function isNight(clock)
		return clock % WorldConfig.DaySeconds > WorldConfig.DaySeconds * (1 - WorldConfig.NightShare)
	end

	-- The cells to paint so that `id` is joined to the town; nil when there is no way
	local function joinCells(state, id)
		if not state.Open[id] or Grid.Reached(state)[id] then
			return nil
		end
		for _, way in GridConfig.Ways do
			for _, side in { { "A", "B" }, { "B", "A" } } do
				local from, to = way[side[1]], way[side[2]]
				if to == id and Grid.Reached(state)[from] then
					local goal = Grid.Cell(from, way["Column" .. side[1]], way["Row" .. side[1]])
					local deck = GridConfig.Grids[from].Kind == "Deck"
					local cavern = Grid.Shape(from).Cavern
					-- "Cavern": dig the rock on the way, then lay the road (paintWay)
					local tool = if cavern then "Cavern" elseif deck then "Road" else "Dig"
					local owner = Grid.Owner(from, state.Buildings)
					local back = { [goal] = 0 }
					local queue, head = { goal }, 1
					while head <= #queue do
						local cell = queue[head]
						head += 1
						if
							cell ~= goal
							and Grid.Walkable(state, from, cell)
							and Grid.Path(
								state,
								"Chest",
								Grid.Cell("Chest", GridConfig.Heart.Left, GridConfig.Heart.Bottom),
								from,
								cell
							)
						then
							local cells = {}
							local at = back[cell]
							while at ~= 0 do
								table.insert(cells, at)
								at = back[at]
							end
							return cells, from, tool
						end
						local column, row = Grid.At(from, cell)
						for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local x, y = column + step[1], row + step[2]
							if Grid.Within(from, x, y) then
								local next = Grid.Cell(from, x, y)
								local ok
								if deck then
									ok = Grid.Walkable(state, from, next) or Grid.CanPaint(state, from, next, "Road")
								elseif cavern then
									local ground = string.sub(state.Land[from].Cells, next, next)
									ok = Grid.Walkable(state, from, next)
										or (
											owner[next] == nil
											and not Grid.IsHeart(from, next)
											and (ground == "0" or ground == "." or ground == "w")
										)
								else
									local over = y < GridConfig.Grids[from].Rows and owner[Grid.Cell(from, x, y + 1)]
									ok = Grid.Walkable(state, from, next) or not over or CityConfig[over.Kind].Decor
								end
								if ok and back[next] == nil then
									back[next] = cell
									table.insert(queue, next)
								end
							end
						end
					end
				end
			end
		end
		return nil
	end

	-- Lays a timber floor over the pools among these cells of a cavern: a spring was in the way
	local function dry(state, id, cells)
		local wet = {}
		for _, cell in cells do
			if string.sub(state.Land[id].Cells, cell, cell) == "w" then
				table.insert(wet, cell)
			end
		end
		if #wet > 0 then
			KingdomSim.Paint(state, id, wet, "Floor")
		end
	end

	-- Draws strokes of the smallest brush over these cells, one for every row of cells side by side: digs or raises them in
	-- a cavern (CARVING.md). Returns how many cells of marks are new.
	local function brush(state, id, cells, tool)
		local count = 0
		local points = {}
		local function draw()
			if #points > 0 then
				count += KingdomSim.Carve(state, id, tool, points, 1) / 4
			end
			points = {}
		end
		for index, cell in cells do
			local column, row = Grid.At(id, cell)
			local before = if index > 1 then cells[index - 1] else cell
			local x, y = Grid.At(id, before)
			if math.abs(column - x) + math.abs(row - y) ~= 1 or #points >= 40 then
				draw()
			end
			table.insert(points, { X = column - 0.5, Y = row - 0.5 })
		end
		draw()
		return count
	end

	-- Marks rock to be dug, in a cavern with the brush
	local function dig(state, id, cells)
		return if Grid.Shape(id).Cavern
			then brush(state, id, cells, "Dig")
			else KingdomSim.Paint(state, id, cells, "Dig")
	end

	-- Raises the ceiling where it hangs too low for a building of this kind and level. Returns whether anything is new.
	local function lift(state, id, kind, level, plot, turn)
		if not Grid.Shape(id).Cavern then
			return false
		end
		local land, low = state.Land[id], {}
		for _, cell in Grid.Footprint(id, kind, plot, turn) do
			if Carve.CeilingAt(id, Carve.Rock(id, land), cell) < Carve.Tall(kind, level) then
				table.insert(low, cell)
			end
		end
		return brush(state, id, low, "Raise") > 0
	end

	-- Gives a building its next level, or room for it
	local function rise(state, b)
		local done, reason = KingdomSim.Rise(state, b.Id)
		if not done and reason and string.find(reason, "ceiling") then
			lift(state, b.Grid, b.Kind, b.Level + 1, b.Plot, b.Turn)
		end
		return done, reason
	end

	-- Paints what joinCells found. In a cavern: marks the rock on the way, and lays the road where the floor is open.
	local function paintWay(state, id, cells, tool)
		if tool ~= "Cavern" then
			return KingdomSim.Paint(state, id, cells, tool)
		end
		local marked = dig(state, id, cells)
		dry(state, id, cells)
		return marked + KingdomSim.Paint(state, id, cells, "Road")
	end

	-- `lazy`: looks at the town every half minute, never fetches anything by hand, never mends. `jumpEvery`/`jump`: hard landings.
	-- `absent`: does nothing at all. `state`: carry on with this one. `minutes`: until the clock says so.
	local function play(options)
		local state = options.state or KingdomSim.new(1, "Bot")
		local bot = { X = 0, Z = 0, Still = 0, Place = "Meadow", Think = 5 }
		local nextJump = if options.jumpEvery then state.Clock + options.jumpEvery else math.huge
		local log = {
			State = state,
			News = {},
			Requests = {},
			Ranks = {},
			Built = {},
			Unlocks = {},
			Poor = 0,
			Low = 1,
			Broken = 0,
			People = {},
			Seconds = 0,
			Steps = 0,
			Worst = 0,
		}

		local function news(text)
			table.insert(log.News, { state.Clock, text })
		end

		local function count(kind)
			local n = 0
			for _, b in state.Buildings do
				n += if b.Kind == kind then 1 else 0
			end
			return n
		end
		-- Rooms that are being dug, by grid: what will stand there
		local rooms = {}

		local function free(rank)
			return state.Workers[rank].Free
		end
		local asked -- the building they are waiting for
		local streets = {}
		local saving, kept -- a good that is kept for the building they are waiting for
		local need -- the good that the last wish lacked
		local why

		-- Takes down a small house, or one too many of something, where that makes room
		local function makeRoom(kind, only)
			if kind == "Storehouse" or CityConfig[kind].Decor then
				return false
			end
			local others = table.clone(state.Buildings)
			table.sort(others, function(a, b)
				local first, second = a.Kind == "House" and a.Level or 9, b.Kind == "House" and b.Level or 9
				return if first == second then a.Id > b.Id else first < second
			end)
			for _, b in others do
				local config = CityConfig[b.Kind]
				local spare = (b.Kind == "House" and b.Level == 1 and kind ~= "House" and free("Settlers") >= 5)
					or (
						count(b.Kind) > 1
						and config.Group ~= "Homes"
						and (b.Lacks == "Room" or b.Lacks == "Workers" or kind == asked)
					)
				if
					spare
					and (only == nil or only == b.Grid)
					and (CityConfig[kind].Place ~= "Cave" or GridConfig.Grids[b.Grid].Kind ~= "Deck")
					and (CityConfig[kind].Place ~= "Deck" or GridConfig.Grids[b.Grid].Kind == "Deck")
				then
					local index = table.find(state.Buildings, b)
					table.remove(state.Buildings, index)
					local plot = Grid.FindRoom(state, b.Grid, kind)
					table.insert(state.Buildings, index, b)
					if plot then
						KingdomSim.Remove(state, b.Id)
						news(`- {config.Name} for {kind}`)
						return true
					end
				end
			end
			return false
		end

		-- Where the moat of a Keep at x, y lies. Water stays in the valleys: a hill that the castle stands on, or that
		-- reaches up to its walls, is taken in whole, and the moat runs round its foot. On level ground it is a ring five
		-- cells from the Keep.
		local function moatRound(id, x, y)
			local inside, queue = {}, {}
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				if math.max(math.abs(column - x), math.abs(row - y)) <= 4 then
					inside[cell] = true
					table.insert(queue, cell)
				end
			end
			local function beside(cell, each)
				local column, row = Grid.At(id, cell)
				for c = column - 1, column + 1 do
					for r = row - 1, row + 1 do
						if Grid.Within(id, c, r) then
							each(Grid.Cell(id, c, r))
						end
					end
				end
			end
			local at = 1
			while queue[at] do
				beside(queue[at], function(cell)
					if not inside[cell] and Grid.OnHill(id, cell) then
						inside[cell] = true
						table.insert(queue, cell)
					end
				end)
				at += 1
			end
			local ring = {}
			for cell = 1, Grid.Count(id) do
				local touches = false
				beside(cell, function(other)
					touches = touches or inside[other] == true
				end)
				if touches and not inside[cell] then
					table.insert(ring, cell)
				end
			end
			return ring
		end

		-- The Keep with room for walls and a moat round it: on the crown's summit, or on the back slope of a shoulder that is
		-- cleared for it, away from the high street over the top.
		local function raiseKeep()
			local id = if Grid.Reached(state).Crown then "Crown" else "RightShoulder"
			local x, y = if id == "Crown" then 18 else 21, if id == "Crown" then 18 else 26
			local owner = Grid.Owner(id, state.Buildings)
			local gone = {}
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				local b = owner[cell]
				if math.max(math.abs(column - x), math.abs(row - y)) <= 5 and b and not gone[b.Id] then
					gone[b.Id] = true
					KingdomSim.Remove(state, b.Id)
				end
			end
			local cells = {}
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				if math.max(math.abs(column - x), math.abs(row - y)) <= 3 then
					table.insert(cells, cell)
				end
			end
			KingdomSim.Paint(state, id, cells, "Clear")
			local plot = Grid.Cell(id, x, y)
			for turn = 0, 3 do
				local copy = turn
				if KingdomSim.CanBuild(state, "Keep", id, plot, copy) and #Grid.Front(id, "Keep", plot, copy) > 0 then
					-- Its door at a road: the way comes in from the side on a shoulder, from behind on the crown
					if (id == "Crown" and turn == 2) or (id ~= "Crown" and turn == 1) then
						local done, reason = KingdomSim.Build(state, "Keep", id, plot, copy)
						if done then
							local road = {}
							for step = 4, 11 do
								local column = if id == "Crown" then x else x - step
								local row = if id == "Crown" then y + step else y
								if Grid.Within(id, column, row) then
									table.insert(road, Grid.Cell(id, column, row))
								end
							end
							if id ~= "Crown" then
								-- And on to the way into the chest
								local way = Grid.Cell(id, 6, 18)
								for row = y - 1, 18, -1 do
									table.insert(road, Grid.Cell(id, x - 11, row))
								end
								for column = x - 12, 6, -1 do
									table.insert(road, Grid.Cell(id, column, 18))
								end
								assert(Grid.IsWay(id, way), "the way of the right shoulder moved")
							end
							KingdomSim.Paint(state, id, road, "Road")
							-- Water keeps the ground of the walls free until there are bricks; on a smooth hill a lane does
							local ring, lane = {}, {}
							for cell = 1, Grid.Count(id) do
								local column, row = Grid.At(id, cell)
								local far = math.max(math.abs(column - x), math.abs(row - y))
								if
									(far == 4 or far == 5)
									and Grid.Leaves("Road") ~= string.sub(state.Land[id].Cells, cell, cell)
								then
									table.insert(if Grid.OnHill(id, cell) then lane else ring, cell)
								end
							end
							KingdomSim.Paint(state, id, ring, "Water")
							for index = #lane, 1, -1 do
								local column, row = Grid.At(id, lane[index])
								if math.max(math.abs(column - x), math.abs(row - y)) ~= 4 then
									table.remove(lane, index)
								end
							end
							KingdomSim.Paint(state, id, lane, "Road")
							news(`+ Keep on {id}, {#gone} away`)
							return 20
						end
						why = `Keep: {reason}`
					end
				end
			end
			return nil
		end

		-- Builds one, with the tunnels and roads it takes. Returns seconds it took, or nil.
		local function build(kind, only)
			local config = CityConfig[kind]
			if state.MostPeople < config.People then
				return nil
			end
			if kept and kept ~= kind and saving then
				local goods, coins = KingdomSim.CostOf(state, kind)
				if goods[saving] or (saving == "Coins" and coins > state.Coins * 0.1) then
					return nil
				end
			end
			local allowed, reason = KingdomSim.CanAfford(state, kind)
			if not allowed then
				why = `{kind}: {reason}`
				local cost, coins = KingdomSim.CostOf(state, kind)
				for good, amount in cost do
					if state.Goods[good] < amount then
						need = need or good
					end
				end
				if state.Coins < coins then
					need = need or "Coins"
				end
				return nil
			end
			if kind == "Keep" then
				return raiseKeep()
			end
			for _, room in rooms do
				if room.Kind == kind then
					return nil -- it is on its way
				end
			end
			local best
			for _, id in Grid.Ids do
				if state.Open[id] and Grid.Reached(state)[id] and not rooms[id] and (only == nil or only == id) then
					local plot, turn, cells, rock = Grid.FindRoom(state, id, kind)
					-- Rich rock is for mines; daylight is for fields
					local deck = GridConfig.Grids[id].Kind == "Deck"
					local cost = #cells
						+ (if rock then #rock * 2 else 0)
						+ (if deck and config.Place ~= "Deck" and kind ~= "House" then 25 else 0)
						+ (if not deck and kind == "House" and state.MostPeople > 12 then 30 else 0)
						- (KingdomSim.Bonus(kind, id) - 1) * 40
						+ (
							if not deck
									and KingdomSim.Bonus(kind, id) == 1
									and id ~= "Chest"
									and id ~= "Skull"
								then 45
								else 0
						)
					if plot and (best == nil or cost < best[5]) then
						best = { id, plot, turn, cells, cost, deck, rock }
					end
				end
			end
			if best == nil and kind == "FishingDock" then
				-- A pond beside free ground
				for _, id in Grid.Ids do
					local plot, turn, cells = Grid.FindRoom(state, id, "RainBarrel")
					if plot and Grid.Reached(state)[id] then
						KingdomSim.Paint(state, id, cells, "Road")
						local column, row = Grid.At(id, plot)
						local wet = {}
						for step = -1, 1 do
							for _, spot in
								{
									{ column + step, row - 2 },
									{ column + step, row + 2 },
									{ column - 2, row + step },
									{ column + 2, row + step },
								}
							do
								if Grid.Within(id, spot[1], spot[2]) then
									local cell = Grid.Cell(id, spot[1], spot[2])
									if string.sub(state.Land[id].Cells, cell, cell) == "." then
										table.insert(wet, cell)
									end
								end
							end
						end
						local door = Grid.Front(id, kind, plot, turn)
						for index = #wet, 1, -1 do
							if table.find(door, wet[index]) then
								table.remove(wet, index)
							end
						end
						KingdomSim.Paint(state, id, wet, "Water")
						if KingdomSim.Build(state, kind, id, plot, turn) then
							news("+ Fishing Dock")
							return 14
						end
					end
				end
			end
			if best == nil and makeRoom(kind, only) then
				return 6
			end
			if best == nil then
				why = `{kind}: no room`
				log.NoRoom = (log.NoRoom or 0) + 1
				return nil, true
			end
			local id, plot, turn, cells, _, deck, rock = table.unpack(best, 1, 7)
			if rock then
				-- A cavern: the rock goes first, then the road is laid and the house built (see `rooms` in wishes)
				if #rock > 0 then
					dig(state, id, rock)
					rooms[id] =
						{ Kind = kind, Plot = plot, Turn = turn, Cells = rock, Roads = cells, Since = state.Clock }
					return 4 + #rock * 0.25
				end
				KingdomSim.Paint(state, id, cells, "Road")
			elseif #cells > 0 then
				KingdomSim.Paint(state, id, cells, if deck then "Road" else "Dig")
				if not deck then
					rooms[id] = { Kind = kind, Plot = plot, Turn = turn, Cells = cells, Since = state.Clock }
					return 4 + #cells * 0.25
				end
			end
			local done, problem = KingdomSim.Build(state, kind, id, plot, turn)
			if not done and problem and string.find(problem, "ceiling") then
				-- The place waits as one that is dug does
				lift(state, id, kind, 1, plot, turn)
				rooms[id] = { Kind = kind, Plot = plot, Turn = turn, Cells = {}, Roads = {}, Since = state.Clock }
				return 4
			end
			if not done then
				why = `{kind}: {problem}`
				need = need or "Wood"
				return nil
			end
			news(`+ {config.Name}`)
			return 9 + #cells * 0.25
		end

		-- One more maker of a good, or what those that stand lack
		local hands = {} -- ranks that are needed
		local function supply(good, depth, most)
			if depth > 4 then
				return nil
			end
			for _, kind in MAKERS[good] or {} do
				local config = CityConfig[kind]
				if state.MostPeople < config.People then
					continue
				end
				local fine = true
				for _, b in state.Buildings do
					if b.Kind == kind and b.Work < 0.75 then
						if b.Progress < 1 or b.Lacks == "Room" or b.Lacks == "Road" then
							return nil
						elseif b.Lacks == "Workers" then
							hands[config.Tier] = true
							return nil
						elseif b.Lacks and GoodsConfig[b.Lacks] then
							local took = supply(b.Lacks, depth + 1)
							if took then
								return took
							end
							fine = false
						end
					end
				end
				if fine and count(kind) < math.min(most or 99, 1 + KingdomSim.People(state) // 25) then
					if free(config.Tier) < config.Workers then
						hands[config.Tier] = true
						return nil
					end
					return build(kind)
				end
			end
			return nil
		end

		local function wishes(): (number?, string?)
			need, why, saving, kept = nil, nil, nil, nil
			local wanted = table.clone(hands) -- from the last look
			table.clear(hands)
			if not options.lazy then
				for _, b in state.Buildings do
					if b.Health < 0.6 and KingdomSim.Repair(state, b.Id) then
						return 2
					end
				end
			end
			for id, room in rooms do
				local done, reason = false, nil
				if room.Roads then
					-- A cavern: once all of it is dug, timber over any pool, then the road to the door
					local open = true
					for _, cell in room.Cells do
						open = open and string.sub(state.Land[id].Cells, cell, cell) ~= "0"
					end
					if open then
						dry(state, id, room.Cells)
						KingdomSim.Paint(state, id, room.Roads, "Road")
					end
				end
				if Grid.Fits(state, id, room.Kind, room.Plot, room.Turn) then
					done, reason = KingdomSim.Build(state, room.Kind, id, room.Plot, room.Turn)
				elseif lift(state, id, room.Kind, 1, room.Plot, room.Turn) then
					return 3
				end
				if done or state.Clock > room.Since + 400 then
					rooms[id] = nil
					if done then
						news(`+ {CityConfig[room.Kind].Name}`)
						return 5
					end
					log.Lost = (log.Lost or 0) + 1
					KingdomSim.Paint(state, id, room.Cells, "Unmark")
				end
				why = why or reason
			end
			local request = state.Request and KingdomRequestConfig[state.Request.Kind]
			local goal, argument = "", ""
			if request then
				goal, argument = string.match(request.Goal, "^(%a+):?(%w*)$")
			end

			-- Homes that ask to rise, as long as enough hands are left for the simple work
			for _, b in state.Buildings do
				local from = RANKS[b.Level]
				if b.Kind == "House" and (b.Rise or 0) > 0.99 and b.Rise < 1 and KingdomSim.LowRoof(state, b) then
					-- They would like to grow, and the ceiling is in the way
					if lift(state, b.Grid, b.Kind, b.Level + 1, b.Plot, b.Turn) then
						news("raises the roof")
						return 3
					end
				end
				if b.Kind == "House" and (b.Rise or 0) >= 1 then
					local to = RANKS[b.Level + 1]
					local spare = free(from) - PeopleConfig.Ranks[from].PerHouse
					local cost = KingdomSim.RiseCost(state, b.Id)
					local kept = false -- for what they are waiting for
					if goal == "Rose" and argument ~= to then
						local before = RANKS[(table.find(RANKS, argument) or 2) - 1]
						for good in PeopleConfig.Ranks[before].Rise.Cost do
							kept = kept or cost[good] ~= nil
						end
					end
					if goal == "Build" and count(argument) < request.Amount then
						local goods, coins = KingdomSim.CostOf(state, argument)
						kept = state.Coins < coins + select(2, KingdomSim.RiseCost(state, b.Id))
						for good, amount in goods do
							kept = kept or (cost[good] ~= nil and state.Goods[good] < amount + cost[good])
						end
					end
					if goal == "Keep" or goal == "Castle" then
						for _, keep in state.Buildings do
							if keep.Kind == "Keep" then
								local goods, coins = KingdomSim.RiseCost(state, keep.Id)
								kept = state.Coins < coins + select(2, KingdomSim.RiseCost(state, b.Id))
								for good, amount in goods or {} do
									kept = kept or (cost[good] ~= nil and state.Goods[good] < amount + cost[good])
								end
							end
						end
					end
					if
						(goal == "Rose" and not kept)
						or (
							spare >= 0
							and not kept
							and (
								free(to) < 3
								or wanted[to]
								or goal == "People"
								or goal == "Rank"
								or (state.Coins > 1500 and spare >= 10)
							)
						)
					then
						local done, reason = rise(state, b)
						if done then
							news(`{from} house rises`)
							return 3
						end
						why = why or `rise: {reason}`
						for good, amount in cost do
							if state.Goods[good] < amount then
								need = need or good
							end
						end
					end
				end
			end

			-- Whoever is back unpacks at once
			for _, party in state.Expeditions do
				if party.Left <= 0 then
					-- What the stores have no room for stays packed: nobody taps for each new gap
					local done, full = KingdomSim.Unpack(state, party.Id)
					if done and full == nil then
						news("unpacked")
						return 3
					end
				end
			end
			if goal == "Sent" then
				for _, place in { "Wood", "Meadow" } do
					if KingdomSim.Send(state, place, 2, 1800) then
						news(`party to {place}`)
						return 4
					end
				end
			elseif
				goal == "Power"
				and (
					KingdomSim.BuyPower(state, "Skin")
					or KingdomSim.BuyPower(state, "Pick")
					or KingdomSim.BuyPower(state, "Bag")
				)
			then
				news("stronger")
				return 4
			elseif goal == "Traded" then
				for _, good in h.load("Config/TradeConfig").Markets.Harrowmead.Wants do
					if h.load("Sim/Trade").Send(state, "Harrowmead", good, "Coins", false, 0, 0) then
						news(`caravan with {good}`)
						return 5
					end
				end
			elseif goal == "Fought" then
				-- A round, there and back, while the town waits
				state.Totals.Fights += 1
				news("a round on Battle Isle")
				return 5
			elseif goal == "Packed" and KingdomSim.PackMass(state, "Belly", true) then
				news("rock on the belly")
				return 4
			elseif goal == "Army" then
				local done, reason = KingdomSim.Train(state, "Spears")
				if done then
					news("a soldier")
					return 3
				end
				why = why or `soldier: {reason}`
				local full = count("Barracks") * CityConfig.Barracks.Soldiers < request.Amount
				local took = full and build("Barracks")
				if took then
					return took
				end
			elseif goal == "Wonder" then
				for kind, config in CityConfig do
					if config.Culture and build(kind) then
						return 6
					end
				end
			end

			-- Don't spend on other things what they are waiting for
			saving = goal == "Rose" and need

			if (goal == "Mark" or goal == "Dig") and KingdomSim.MarkCount(state) < 60 then
				-- Wide halls under the heart
				local heart = GridConfig.Heart
				local cells, wanted = {}, math.min(request.Amount * (1 - state.Request.Progress) + 1, 100)
				for row = heart.Bottom - 1, 2, -1 do
					for column = heart.Left - 14, heart.Right + 14 do
						local cell = Grid.Cell("Chest", column, row)
						if #cells < wanted and KingdomSim.CanPaint(state, "Chest", cell, "Dig") then
							table.insert(cells, cell)
						end
					end
				end
				if #cells > 0 and dig(state, "Chest", cells) > 0 then
					return 4
				end
			elseif goal == "Floor" then
				local cells = {}
				for cell = 1, Grid.Count("Chest") do
					if #cells < request.Amount and KingdomSim.CanPaint(state, "Chest", cell, "Floor") then
						table.insert(cells, cell)
					end
				end
				if KingdomSim.Paint(state, "Chest", cells, "Floor") > 0 then
					return 4
				end
			elseif goal == "Storey" then
				local low = KingdomSim.LowForStorey(state, argument)
				local raising = state.Raising and state.Raising.Chest
				if #low > 0 and (raising == nil or #raising == 0) then
					local places = {}
					for _, cell in low do
						local column, row = Grid.At("Chest", cell)
						table.insert(places, { X = column - 0.5, Y = row - 0.5 })
					end
					if KingdomSim.Carve(state, "Chest", "Raise", places, 1) > 0 then
						return 4
					end
				elseif KingdomSim.CanOpenStorey(state, argument) then
					KingdomSim.OpenStorey(state, argument)
					return 4
				end
			elseif goal == "Join" then
				local cells, id, tool = joinCells(state, argument)
				if cells and paintWay(state, id, cells, tool) > 0 then
					return 2 + #cells * 0.25
				end
			elseif goal == "Road" then
				-- Along the length of the shoulder
				local cells = {}
				for column = 24, 6, -1 do
					table.insert(cells, Grid.Cell("LeftShoulder", column, 18))
				end
				if KingdomSim.Paint(state, "LeftShoulder", cells, "Road") > 0 then
					return 5
				end
			elseif goal == "Water" then
				for _, id in { "RightShoulder", "LeftShoulder", "Back" } do
					if state.Open[id] and Grid.Reached(state)[id] then
						local owner = Grid.Owner(id, state.Buildings)
						local cells = {}
						for cell = 1, Grid.Count(id) do
							local column, row = Grid.At(id, cell)
							if (column <= 3 or column >= 28) and row <= 9 and owner[cell] == nil then
								table.insert(cells, cell)
							end
						end
						if KingdomSim.Paint(state, id, { table.unpack(cells, 1, 8) }, "Water") >= 6 then
							return 4
						end
					end
				end
			elseif goal == "Walls" or goal == "Moat" then
				for _, b in state.Buildings do
					if b.Kind == "Keep" then
						local column, row = Grid.At(b.Grid, b.Plot)
						local cells = {}
						local moat = if goal == "Moat" then moatRound(b.Grid, column, row) else nil
						for cell = 1, Grid.Count(b.Grid) do
							local x, y = Grid.At(b.Grid, cell)
							-- Where the road to the Keep goes through stays a gate or a bridge
							local crosses = (x == column or y == row)
								and string.sub(state.Land[b.Grid].Cells, cell, cell) == "r"
							local there = if moat
								then table.find(moat, cell) ~= nil
								else math.max(math.abs(x - column), math.abs(y - row)) == 4
							if there and not crosses then
								table.insert(cells, cell)
							end
						end
						if KingdomSim.Paint(state, b.Grid, cells, if goal == "Walls" then "Wall" else "Water") > 0 then
							return 8
						end
					end
				end
			elseif goal == "Build" and count(argument) < request.Amount then
				asked = argument
				local took = build(argument)
				asked = nil
				if took then
					return took
				end
				-- More of what it lacks
				took = need and need ~= "Coins" and supply(need, 0)
				if took then
					return took
				end
				saving, kept = need, argument
			elseif goal == "Raised" then
				for _, b in state.Buildings do
					if b.Kind == argument and b.Level < request.Amount and rise(state, b) then
						news(`{argument} level {b.Level}`)
						return 4
					end
				end
			elseif goal == "Keep" or goal == "Castle" then
				for _, b in state.Buildings do
					if b.Kind == "Keep" and rise(state, b) then
						news("Keep rises")
						return 4
					elseif b.Kind == "Keep" then
						for good, amount in KingdomSim.RiseCost(state, b.Id) or {} do
							local took = state.Goods[good] < amount and supply(good, 0)
							if took then
								return took
							end
						end
					end
				end
			end

			-- New land
			for _, id in Grid.Ids do
				local cells, from, tool = joinCells(state, id)
				if cells and (goal == "Join" or KingdomSim.MarkCount(state) < 40) then
					if paintWay(state, from, cells, tool) > 0 then
						return 2 + #cells * 0.25
					end
				end
			end

			-- Streets first, houses later
			for _, id in { "LeftShoulder", "RightShoulder", "Back" } do
				if Grid.Reached(state)[id] and not streets[id] and state.Goods.Wood > 16 and goal ~= "Road" then
					streets[id] = true
					local cells = {}
					for cell = 1, Grid.Count(id) do
						local column, row = Grid.At(id, cell)
						local street = if id == "Back"
							then row == 3 or row == 9 or (column == 22 and row < 12)
							else ((row == 10 or row == 18 or row == 26) and column > 3 and column < 28)
								or (column == 15 and row > 3 and row < 32)
						if street then
							table.insert(cells, cell)
						end
					end
					if KingdomSim.Paint(state, id, cells, "Road") > 0 then
						return 5
					end
				end
			end

			-- What people miss, the most basic first
			for _, rank in RANKS do
				for _, id in { "Water", "Food" } do
					local met = state.Needs[rank][id]
					local good = if id == "Food" then "Mushrooms" else id
					local rate = state.Rates[good]
					if
						met
						and (met < 0.95 or (rate.In < rate.Out * 1.15 and state.Goods[good] < state.Limits[good] * 0.6))
					then
						local took = supply(good, 0)
						if took then
							return took
						end
					end
				end
			end
			for _, rank in RANKS do
				-- In an order of its own: the table's may be another one each time
				local needs = {}
				for id in state.Needs[rank] do
					table.insert(needs, id)
				end
				table.sort(needs)
				for _, id in needs do
					local met = state.Needs[rank][id]
					if met < 0.95 and id ~= "Water" and id ~= "Food" then
						local took
						if GoodsConfig[id] then
							took = supply(id, 0)
						else
							local waiting = false
							for _, b in state.Buildings do
								waiting = waiting or (b.Kind == id and (b.Progress < 1 or b.Work < 0.5))
							end
							-- Another one only when a good share of the homes is too far away
							if not waiting and count(id) < 1 + count("House") // 8 and met < 0.8 then
								took = build(id)
							end
						end
						if took then
							return took
						end
					end
				end
			end

			-- What building and rising use
			for _, good in { "Wood", "Stone", "Planks", "Clay", "Bricks", "Iron", "Tools", "Gems", "Jewels" } do
				local rate = state.Rates[good]
				local least = if good == "Wood" then 7 elseif good == "Stone" then 4 else 2
				if
					state.Goods[good] < state.Limits[good] * 0.4
					and rate.In - rate.Out < least
					and count("Sawmill") > 0
				then
					local took = supply(good, 0, 1 + KingdomSim.People(state) // 60)
					if took then
						return took
					end
				end
			end

			-- A full purse goes into finer buildings, the Keep first
			if state.Coins > 2500 and not ({ Keep = true, Castle = true, Rose = true, Rank = true })[goal] then
				for _, wanted in
					{
						"Keep",
						"Market",
						"School",
						"Tavern",
						"Bathhouse",
						"EchoHall",
						"Storehouse",
						"Watchtower",
						"Gatehouse",
						"Barracks",
					}
				do
					for _, b in state.Buildings do
						local _, coins = KingdomSim.RiseCost(state, b.Id)
						if b.Kind == wanted and coins > 0 and coins < state.Coins * 0.7 and rise(state, b) then
							news(`{wanted} level {b.Level}`)
							return 4
						end
					end
				end
			end

			-- Room for more people
			local beds, people = 0, 0
			for _, rank in RANKS do
				beds += state.Homes[rank]
				people += state.People[rank]
			end
			local waiting = false
			for _, b in state.Buildings do
				waiting = waiting or (b.Kind == "House" and b.Progress < 1)
			end
			-- Hands for the simple work, or as many as they ask for
			local few = hands.Settlers or free("Settlers") < 4
			if beds - people < math.max(3, people * 0.08) and not waiting and (few or goal == "People") then
				local took = build("House")
				if took then
					return took
				end
			end
			for _, good in { "Wood", "Planks", "Bricks" } do
				if state.Goods[good] > state.Limits[good] * 0.9 and count("Storehouse") < 1 + people // 50 then
					local took = build("Storehouse")
					if took then
						return took
					end
				end
			end
			return nil
		end

		local function plan(): (string?, number)
			local took = wishes()
			if took then
				return nil, took + (if options.lazy then 30 else 7)
			end
			if options.lazy then
				return nil, 30
			end
			local request = state.Request and KingdomRequestConfig[state.Request.Kind]
			-- A while below, then a while at home: nothing grows without the sun
			if request and request.Place == "DeepStair" and state.Clock % 900 < 400 then
				return "DeepStair", if request.Goal == "Deep" and request.Amount > 1 then 120 else 45
			elseif request and request.Place and request.Place ~= "DeepStair" then
				return request.Place, 8
			elseif request and request.Goal == "Rest" then
				return bot.Place, 14
			elseif request and request.Goal == "Feel:Speed" then
				return "Run", 8
			elseif need == "Wood" then
				return "Grove", 10
			elseif need == "Stone" then
				return "Outcrop", 10
			elseif state.Goods.Water < 10 and state.Clock > 120 and Unlocks.IsRegionOpen(state, "Fen") then
				return "RainValley", 12
			end
			return "Meadow", 5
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
					local place, seconds = plan()
					bot.Place, bot.Think = place or bot.Place, seconds
				end
				local goal = SPOTS[bot.Place]
				local dx, dz = 0, 0
				if goal then
					dx, dz = goal.X - bot.X, goal.Z - bot.Z
				end
				local distance = math.sqrt(dx * dx + dz * dz)
				if bot.Place == "Run" then
					s.Speed, bot.Still = 0.9, 0
				elseif distance > 20 then
					local step = math.min(distance, WorldConfig.RunSpeed * WorldConfig.StrollShare * 0.75 * DT)
					bot.X += dx / distance * step
					bot.Z += dz / distance * step
					bot.Think += DT
					bot.Still = 0
					s.Speed = 0.75
				else
					bot.Still += DT
					if bot.Place == "DeepStair" then
						bot.Below = (bot.Below or 0) + DT
						bot.Still, s.Speed = 0, 0.5
						local goods, pieces = {}, 0
						for good, amount in HAUL do
							goods[good] = amount * DT / 60
							pieces += goods[good]
						end
						KingdomSim.Deposit(state, goods)
						KingdomSim.CountDeep(state, { Mined = pieces, Deepest = math.min(5, 1 + bot.Below // 200) })
					end
					s.Rain = if bot.Place == "RainValley" then 0.8 else 0
					s.Cold = if bot.Place == "Mountain" then 0.8 else 0
					s.Submerged = if bot.Place == "Lake" then 0.7 else 0
					s.Friend = bot.Place == "OldMoss" and bot.Still > WorldConfig.BridgeStillSeconds
					s.Gathering = if bot.Place == "Grove" then "Wood" elseif bot.Place == "Outcrop" then "Ore" else nil
				end
				if state.Clock >= nextJump then
					nextJump = state.Clock + options.jumpEvery
					s.Impact, bot.Still = options.jump, 0
				end
			end
			s.StillSeconds = bot.Still
			s.Sun = if s.Night or s.Rain > 0 or (bot.Place == "DeepStair" and s.Speed == 0.5) then 0 else 0.9

			local most = state.MostPeople
			local begun = os.clock()
			if options.trade and state.Clock % 5 < DT then
				trade(state)
			end
			local events = KingdomSim.Step(state, s, DT)
			for _, event in events do
				if event.Kind == "CaravanBack" then
					log.Traded = (log.Traded or 0) + event.Amount
				end
			end
			local took = os.clock() - begun
			log.Seconds += took
			log.Steps += 1
			log.Worst = math.max(log.Worst, took)
			for _, event in events do
				if event.Kind == "RankUp" then
					log.Ranks[event.Id] = state.Clock / 60
					news(`FIRST {string.upper(event.Id)}`)
				elseif event.Kind == "DistrictUnlocked" then
					log.Unlocks[event.Grid] = state.Clock / 60
					news(`land: {event.Grid}`)
				elseif event.Kind == "TierUp" then
					news(`tier {event.Amount}`)
				elseif event.Kind == "Resident" then
					news(`{event.Id} moves in`)
				elseif event.Kind == "CastleUp" then
					news(`castle {event.Amount}`)
				elseif event.Kind == "RequestDone" then
					table.insert(log.Requests, state.Clock)
					news(`done: {event.Id}`)
				elseif event.Kind == "Broken" then
					log.Broken += 1
				elseif event.Kind == "Built" then
					for _, b in state.Buildings do
						if b.Id == event.BuildingId and log.Built[b.Kind] == nil then
							log.Built[b.Kind] = state.Clock / 60
						end
					end
				end
			end
			if state.MostPeople > most then
				for kind, config in CityConfig do
					if config.People > most and config.People <= state.MostPeople then
						news(`can build {kind}`)
					end
				end
			end
			log.Low = math.min(log.Low, state.Mood)
			log.Poor += if state.Coins < 5 then DT else 0
			if state.Clock % 60 < DT then
				local people = KingdomSim.People(state)
				table.insert(log.People, people)
				if options.show and state.Clock % (options.every or 300) < DT then
					local g, p = state.Goods, state.People
					print(
						string.format(
							"%4.0f min  people %3d (%d/%d/%d/%d) mood %.2f coins %d (%+.1f)  b %d  free %d/%d/%d  %s | %s",
							state.Clock / 60,
							people,
							p.Settlers,
							p.Crafters,
							p.Guildfolk,
							p.Courtiers,
							state.Mood,
							state.Coins,
							state.CoinsPerMinute,
							#state.Buildings,
							state.Workers.Settlers.Free,
							state.Workers.Crafters.Free,
							state.Workers.Guildfolk.Free,
							state.Request and state.Request.Kind or "-",
							why or ""
						)
					)
					local line = "      "
					for _, good in
						{
							"Water",
							"Mushrooms",
							"Wood",
							"Stone",
							"Planks",
							"Bricks",
							"Bread",
							"Cloth",
							"Soap",
							"Iron",
							"Tools",
							"Stew",
							"Ale",
							"Gems",
							"Jewels",
						}
					do
						line ..= string.format("%s %d ", string.sub(good, 1, 4), g[good])
					end
					print(line)
					for level, rank in RANKS do
						if p[rank] >= 1 then
							local lacks = ""
							for id, met in state.Needs[rank] do
								lacks ..= if met < 0.9 then string.format("%s %.1f ", id, met) else ""
							end
							if lacks ~= "" then
								print(`        {level} misses {lacks}`)
							end
						end
					end
				end
			end
		end
		if options.map then
			local kinds, line = {}, "  "
			for _, b in state.Buildings do
				kinds[b.Kind] = (kinds[b.Kind] or 0) + 1
			end
			for kind, number in kinds do
				line ..= `{kind} {number}, `
			end
			print(line)
			for _, b in state.Buildings do
				if b.Work < 0.5 and b.Lacks and b.Kind ~= "House" then
					print(`    {b.Kind} in {b.Grid} works {b.Work}, lacks {b.Lacks}`)
				end
			end
			for _, id in Grid.Ids do
				if state.Open[id] then
					print(`  {id}{if Grid.Reached(state)[id] then "" else " (not joined)"}`)
					local config, owner = GridConfig.Grids[id], Grid.Owner(id, state.Buildings)
					for index = 1, config.Rows do
						local row = if config.Kind == "Cave" then config.Rows + 1 - index else index
						local line = "    "
						for column = 1, config.Columns do
							local cell = Grid.Cell(id, column, row)
							local b = owner[cell]
							local ground = string.sub(state.Land[id].Cells, cell, cell)
							line ..= if b
								then (if b.Kind == "House" then tostring(b.Level) else string.sub(b.Kind, 1, 1))
								elseif config.Kind == "Cave" then (if ground == "1"
									then " "
									elseif ground == "2" then "_"
									else ":")
								elseif ground == "r" then "="
								else ground
						end
						print(line)
					end
				end
			end
		end
		return log
	end

	return play
end
