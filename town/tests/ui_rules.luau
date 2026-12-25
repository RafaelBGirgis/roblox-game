-- The rules of city planning for the tests of the screens (KINGDOM.md, "City planning"). The real ones are in
-- Sim/KingdomSim and TownConfig; while they are not joined yet, a small honest stand-in is put in their place here, and only
-- for what is missing: with the real rules there, this file changes nothing and can go.
--     local Rules = require("./ui_rules")(Loader)   -- before anything else is loaded; Rules.StandIn says which it is
return function(Loader: any)
	local SIM, TOWN = "src/shared/Sim/KingdomSim.luau", "src/shared/Config/TownConfig.luau"
	local Sim = Loader.Require(SIM)
	local TownConfig = Loader.Require(TOWN)
	local Grid = Loader.Require("src/shared/Grid.luau")
	local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
	local Core = Loader.Require("src/shared/Sim/Kingdom/Core.luau")

	local planning = TownConfig.Kingdom.Planning
	local standIn = false
	if planning == nil then
		planning = { MostPlans = 60, MostRow = 12 }
		local copy = table.clone(TownConfig)
		copy.Kingdom = table.clone(TownConfig.Kingdom)
		copy.Kingdom.Planning = planning
		Loader.Replace(TOWN, copy)
		standIn = true
	end
	if Sim.Plan ~= nil then
		return { Sim = Sim, StandIn = standIn, Planning = planning }
	end

	local rules = table.clone(Sim)
	local function site(id, kind, grid, plot, turn, progress)
		return {
			Id = id,
			Kind = kind,
			Grid = grid,
			Plot = plot,
			Turn = turn,
			Level = 1,
			Health = 1,
			Progress = progress,
			Work = 0,
		}
	end
	-- The state with its plans standing as sites, and without one building
	local function seen(state, without)
		local copy = table.clone(state)
		copy.Buildings = {}
		for _, building in state.Buildings do
			if building.Id ~= without then
				table.insert(copy.Buildings, building)
			end
		end
		for _, plan in state.Plans or {} do
			table.insert(copy.Buildings, site(-plan.Id, plan.Kind, plan.Grid, plan.Plot, plan.Turn, 0))
		end
		return copy
	end

	function rules.CanPlan(state, kind, grid, plot, turn)
		local config = CityConfig[kind]
		if config == nil or not Grid.IsCell(grid, plot) or not (turn >= 0 and turn <= 3 and turn % 1 == 0) then
			return false, "We can't build that there."
		end
		local all = seen(state)
		local fits, problem = Grid.Fits(all, grid, kind, plot, turn)
		if not fits then
			return false, problem or "We can't build that there."
		elseif state.MostPeople < config.People then
			return false, `We need {config.People} people to build that.`
		end
		local _, total = Core.Count(all, kind)
		if config.OnlyOne and total > 0 then
			return false, `One {config.Name} is plenty.`
		elseif config.Culture and Core.CultureProgress(state, kind) < 1 then
			return false, `The {config.Name} is still far off.`
		end
		return true, nil
	end

	function rules.Plan(state, kind, grid, plots, turn, now)
		local built, planned, reason = 0, 0, nil
		for index, plot in plots do
			if index > planning.MostRow then
				break
			end
			local ok, why = rules.CanPlan(state, kind, grid, plot, turn)
			if not ok then
				reason = reason or why
			elseif now and Sim.CanAfford(state, kind) and Sim.Build(state, kind, grid, plot, turn) then
				built += 1
			elseif #(state.Plans or {}) >= planning.MostPlans then
				reason = reason or "That is plenty of plans."
			else
				state.Plans = state.Plans or {}
				local deck = Grid.Of(grid).Kind == "Deck"
				table.insert(state.Plans, {
					Id = state.NextId,
					Kind = kind,
					Grid = grid,
					Plot = plot,
					Turn = if deck then turn else 0,
				})
				state.NextId += 1
				planned += 1
			end
		end
		return built, planned, reason
	end

	function rules.Unplan(state, ids)
		local count = 0
		for index = #(state.Plans or {}), 1, -1 do
			if ids == nil or table.find(ids, state.Plans[index].Id) then
				table.remove(state.Plans, index)
				count += 1
			end
		end
		return count
	end

	function rules.SetPlansWait(state, wait)
		state.PlansWait = if wait then true else nil
	end

	function rules.CanMove(state, id, grid, plot, turn)
		local building = Core.Find(state, id)
		if building == nil then
			return false, "Nothing stands here."
		elseif not Grid.IsCell(grid, plot) or not (turn >= 0 and turn <= 3 and turn % 1 == 0) then
			return false, "It can't go there."
		end
		local fits, problem = Grid.Fits(seen(state, id), grid, building.Kind, plot, turn)
		return fits, if fits then nil else problem or "It can't go there."
	end

	function rules.Move(state, id, grid, plot, turn)
		local ok, why = rules.CanMove(state, id, grid, plot, turn)
		if not ok then
			return false, why
		end
		local building = Core.Find(state, id)
		building.Grid, building.Plot = grid, plot
		building.Turn = if Grid.Of(grid).Kind == "Deck" then turn else 0
		return true, nil
	end

	local function serves(building)
		local config = CityConfig[building.Kind]
		return if config.Serves and config.Range and building.Progress >= 1 then config else nil
	end

	function rules.Cover(state, kind, grid, plot, turn)
		local config = CityConfig[kind]
		local cover = { Homes = {}, Fresh = 0 }
		if config == nil or config.Serves == nil or config.Range == nil then
			return cover
		end
		local had = {}
		for _, building in state.Buildings do
			local other = serves(building)
			if other and other.Serves == config.Serves and building.Id > 0 then
				for id in Grid.Near(state, building.Id, other.Range * Core.Worth(building)) do
					had[id] = true
				end
			end
		end
		local with = table.clone(state)
		with.Buildings = table.clone(state.Buildings)
		table.insert(with.Buildings, site(-9e6, kind, grid, plot, turn, 1))
		for id in Grid.Near(with, -9e6, config.Range) do
			local home = Core.Find(state, id)
			if home and home.Kind == "House" and home.Id > 0 then
				table.insert(cover.Homes, id)
				cover.Fresh += if had[id] then 0 else 1
			end
		end
		table.sort(cover.Homes)
		return cover
	end

	function rules.Around(state, grid, plot, turn)
		local with = table.clone(state)
		with.Buildings = table.clone(state.Buildings)
		table.insert(with.Buildings, site(-9e6, "House", grid, plot, turn, 1))
		local around = {}
		for _, building in state.Buildings do
			local config = serves(building)
			if config and Grid.Near(with, building.Id, config.Range * Core.Worth(building))[-9e6] then
				around[config.Serves] = true
			end
		end
		return around
	end

	Loader.Replace(SIM, rules)
	return { Sim = rules, StandIn = true, Planning = planning }
end
