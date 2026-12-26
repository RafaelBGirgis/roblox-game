--!strict
-- Grown-up kingdoms for golems without a player, built the way a player builds: with KingdomSim, on the ground that
-- Config/KingdomPlans lays out. Only the ground itself was dug long ago. Pure; `roll` gives 0..1.
local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local Carve = require(script.Parent.Parent.Carve)
local CarveConfig = require(script.Parent.Parent.Config.CarveConfig)
local CityConfig = require(script.Parent.Parent.Config.CityConfig)
local Cliffs = require(script.Parent.Parent.Cliffs)
local Core = require(script.Parent.Kingdom.Core)
local GolemConfig = require(script.Parent.Parent.Config.GolemConfig)
local Grid = require(script.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Config.GridConfig)
local LinkConfig = require(script.Parent.Parent.Config.LinkConfig)
local KingdomPlans = require(script.Parent.Parent.Config.KingdomPlans)
local KingdomSim = require(script.Parent.KingdomSim)
local KingdomTypes = require(script.Parent.Parent.KingdomTypes)
local MassConfig = require(script.Parent.Parent.Config.MassConfig)
local PeopleConfig = require(script.Parent.Parent.Config.PeopleConfig)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)
local ResidentConfig = require(script.Parent.Parent.Config.ResidentConfig)
local Shelves = require(script.Parent.Kingdom.Shelves)
local StoreyConfig = require(script.Parent.Parent.Config.StoreyConfig)
local TownConfig = require(script.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type GridId = KingdomTypes.GridId
-- `Suits`: what `suits` said of each kind; sites of the same sort share it.
type Site = { Grid: GridId, Lot: KingdomPlans.Lot, Suits: { [string]: number } }

local KingdomMaker = {}

local FINE_LINKS = 800 -- so many people have the best bridges
local PLENTY = 1e5
local STORES = { Least = 0.5, Most = 0.8 } -- how full the stores of an old kingdom are; full ones would stop the work
local MOSS_PEOPLE = 1200 -- as many have lived there; fewer do now
local FINISHED_PEOPLE = 3000 -- more than there are homes for, so that every house is as fine as it gets
local KEEP_MOST = 4
local FLOOR_WAYS = 11 -- a street across them at every so many columns, so that no stairwell cuts a street off
local FLOOR_STREETS = 7 -- a street at every so many rows of an upper floor: two rows of homes between them
local LEDGES = { "Homes", "Homes", "Garden", "Quarry" } -- on the cliffs, over and over
local HOUSE_FROM = { 0, 30, 110, 250 } -- people a kingdom has before it has houses of each level
local CALM = {
	Speed = 0,
	Impact = 0,
	Rain = 0,
	Sun = 0.6,
	Cold = 0,
	Submerged = 0,
	StillSeconds = 0,
	Night = false,
	Friend = false,
}

local LEGENDS = {
	"He sat down for one night. That was four hundred years ago.",
	"A bird asked him the time. He is still thinking about it.",
	"He sneezed in spring. We named the new valley after it.",
	"The great lantern was lit, and he smiled in his sleep.",
	"His heart beats once a minute. We set our clocks by it.",
}

local FINISHED_LEGENDS = {
	"We were two people and a tent once. Nobody believes us now.",
	"The last stone of the castle was laid at sunrise.",
	"There is a house on every ledge, and a lamp in every house.",
}

local kinds: { string } = {}
for kind in CityConfig do
	if BattleConfig.Weapons[kind] then
		table.insert(kinds, kind)
	end
end
table.sort(kinds, function(a: string, b: string)
	return CityConfig[a].Order < CityConfig[b].Order
end)

local function supply(state: KingdomState)
	for good in state.Goods do
		state.Goods[good] = PLENTY
	end
	state.Coins = PLENTY
end

-- A new kingdom in which as many people have lived as it takes for its land. `packed`: with all the rock that holds on it.
local function begin(townId: number, name: string, people: number, packed: boolean?): KingdomState
	local state = KingdomSim.new(townId, name)
	state.MostPeople = people
	for part in if packed then MassConfig.Parts else {} do
		state.Mass[part] = MassConfig.MostLevel
	end
	for _, id in Grid.Ids do
		if Grid.Earned(id, people, state.Mass) then
			state.Open[id] = true
		end
	end
	supply(state)
	return state
end

-- Digs or paints rectangles of one grid. All that is dug has been searched.
local function paint(state: KingdomState, id: GridId, strokes: { KingdomPlans.Stroke })
	local land, start = state.Land[id], Grid.Start(id)
	local cells, found = string.split(land.Cells, ""), string.split(land.Found, "")
	local cave = GridConfig.Grids[id].Kind ~= "Deck" -- or a cavern
	local cavern = Grid.Shape(id).Cavern
	for _, stroke in strokes do
		local leaves = Grid.Leaves(stroke.Tool, if cavern then id else nil)
		for row = stroke.Bottom, stroke.Top do
			for column = stroke.Left, stroke.Right do
				local cell = Grid.Cell(id, column, row)
				if cavern and (Grid.IsHeart(id, cell) or (stroke.Tool == "Dig" and cells[cell] ~= "0")) then
					continue -- a cavern's rock is dug once; what was laid on its floor since stays
				end
				if not Grid.IsWay(id, cell) and string.byte(start, cell) ~= string.byte("x") then
					cells[cell] = leaves
					found[cell] = if cave then "1" else found[cell]
				end
			end
		end
	end
	land.Cells, land.Found = table.concat(cells), table.concat(found)
end

-- Floors for the lots of a cave that have no rock below
local function layFloors(state: KingdomState, sites: { Site })
	for _, site in sites do
		local id, place = site.Grid, site.Lot
		if GridConfig.Grids[id].Kind == "Cave" and place.Row > 1 then
			local land, reach = state.Land[id], (place.W - 1) // 2
			for column = place.Column - reach, place.Column + reach do
				if Grid.IsDug(land.Cells, Grid.Cell(id, column, place.Row - 1)) then
					land.Cells = Grid.Set(land.Cells, Grid.Cell(id, column, place.Row), "2")
				end
			end
		end
	end
end

-- Lays out the stages up to `last` of every open grid and returns the ground for buildings, the oldest parts first.
local function layOut(state: KingdomState, last: number): { Site }
	local sites: { Site } = {}
	local sorts: { [string]: { [string]: number } } = {}
	for stage = 1, last do
		for _, id in Grid.Ids do
			local stages = KingdomPlans.Grids[id] -- none for the storeys of a cavern
			local plan = if stages then stages[stage] else nil
			if plan and state.Open[id] then
				local strokes: { KingdomPlans.Stroke } = {}
				for _, stroke in plan.Strokes do
					if stroke.For == nil or state.Open[stroke.For :: GridId] then
						table.insert(strokes, stroke)
					end
				end
				paint(state, id, strokes)
				for _, lot in plan.Lots do
					local sort = `{id} {lot.W} {lot.D} {lot.Water == true} {lot.Wall == true}`
					local known = sorts[sort] or {}
					sorts[sort] = known
					table.insert(sites, { Grid = id, Lot = lot, Suits = known })
				end
			end
		end
	end
	layFloors(state, sites)
	return sites
end

-- Bridges and stairs wherever a street leads to both ends.
local function joinTowns(state: KingdomState)
	local links: { [string]: number } = {}
	for link, config in LinkConfig.Links do
		if config.Own then
			continue
		end
		local joined = true
		for _, place in { Grid.LinkEnds(link) } do
			local cells = state.Land[place.Grid].Cells
			joined = joined and state.Open[place.Grid] == true and string.sub(cells, place.Cell, place.Cell) == "r"
		end
		if joined then
			links[link] = if state.MostPeople >= FINE_LINKS then #LinkConfig.Levels else 1
		end
	end
	state.Links = links
	Shelves.Join(state)
end

-- How many buildings bigger than a lantern the first stages have ground for.
local function groundFor(state: KingdomState, last: number): number
	local count = 0
	for id, plan in KingdomPlans.Grids do
		for stage = 1, math.min(last, #plan) do
			if state.Open[id :: GridId] then
				for _, lot in plan[stage].Lots do
					count += if lot.W > 1 then 1 else 0
				end
			end
		end
	end
	return count
end

local function judge(kind: string, site: Site): number
	local config, lot = CityConfig[kind], site.Lot
	local cave = GridConfig.Grids[site.Grid].Kind == "Cave"
	local cavern = Grid.Shape(site.Grid).Cavern
	if (config.Place == "Deck" and (cave or cavern)) or (config.Place == "Cave" and not (cave or cavern)) then
		return 0
	end
	local fit = config.Fit
	local shore = config.Makes ~= nil and config.Makes.From == "Water"
	if (lot.Water == true) ~= shore or (lot.Wall and kind ~= "Watchtower") or fit.W > lot.W then
		return 0
	elseif (fit.W == 1) ~= (lot.W == 1) then
		return 0
	elseif if cave then fit.H > lot.D else fit.D ~= lot.D then
		return 0
	end
	return if fit.W == lot.W and (lot.Wall or kind ~= "Watchtower") then 2 else 1
end

-- 0 when the kind can't stand there, else better for ground that is just big enough. A big kingdom asks this for every
-- house and every site, so each sort of site is judged only once.
local function suits(kind: string, site: Site): number
	local known = site.Suits[kind]
	if known == nil then
		known = judge(kind, site)
		site.Suits[kind] = known
	end
	return known
end

-- In a cavern: the ceiling as high as a building of this kind and level needs it
local function raise(state: KingdomState, id: GridId, kind: string, level: number, plot: number, turn: number)
	if Carve.Is(id) then
		local land = state.Land[id]
		local cells = Grid.Footprint(id, kind, plot, turn)
		land.Rock = Carve.Lift(id, Carve.Rock(id, land), cells, Carve.Tall(kind, level))
	end
end

-- Takes the ground it chose out of `sites`; false when there is none left for this kind.
local function build(state: KingdomState, kind: string, sites: { Site }, roll: (() -> number)?): boolean
	local best: { number }, score = {}, 1
	for index, site in sites do
		local suit = suits(kind, site)
		if suit > score then
			best, score = { index }, suit
		elseif suit == score then
			table.insert(best, index)
		end
	end
	if #best == 0 then
		return false
	end
	local pick = if roll then best[math.clamp(1 + math.floor(roll() * #best), 1, #best)] else best[1]
	local site = table.remove(sites, pick) :: Site
	supply(state)
	local lot = site.Lot
	local plot = Grid.Cell(site.Grid, lot.Column, lot.Row)
	raise(state, site.Grid, kind, 1, plot, lot.Turn)
	local built, reason = KingdomSim.Build(state, kind, site.Grid, plot, lot.Turn)
	assert(built, `{kind} in {site.Grid} at {lot.Column}, {lot.Row}: {reason}`)
	local building = state.Buildings[#state.Buildings]
	building.Progress = 1
	building.Work = 1
	return true
end

-- Gives every house a level, so that all jobs find people of their rank; houses that are left over become as fine as they
-- can until there are `people`. Then the people move in.
local function settle(state: KingdomState, people: number, rest: number)
	local jobs: { [string]: number }, open: { [string]: number } = {}, {}
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config.Tier then
			jobs[config.Tier] = (jobs[config.Tier] or 0) + config.Workers
			open[config.Tier] = jobs[config.Tier]
		end
	end
	local finest = 1
	for level, from in HOUSE_FROM do
		finest = if people >= from then level else finest
	end
	local living: { [string]: number } = state.People :: any
	for rank in living do
		living[rank] = 0
	end
	local beds = 0
	for _, house in state.Buildings do
		if house.Kind ~= "House" then
			continue
		end
		local level, most = if beds < people then finest else rest, 0
		for index = 1, finest do
			local rank = PeopleConfig.Order[index]
			local share = (open[rank] or 0) / math.max(1, jobs[rank] or 0)
			if share > most then
				level, most = index, share
			end
		end
		while
			level > 1
			and Carve.TooLow(house.Grid, state.Land[house.Grid], "House", level, house.Plot, house.Turn, state)
		do
			level -= 1
		end
		local rank = PeopleConfig.Order[level]
		local count = PeopleConfig.Ranks[rank].PerHouse
		house.Level = level
		house.Rise = nil
		open[rank] = math.max(0, (open[rank] or 0) - count)
		living[rank] += count
		beds += count
	end
	state.MostPeople = math.max(people, beds)
end

-- The stores of an old kingdom are never empty nor full.
function KingdomMaker.Provide(state: KingdomState)
	for good, limit in state.Limits do
		state.Goods[good] = math.clamp(state.Goods[good], limit * STORES.Least, limit * STORES.Most)
		local rate = state.Rates[good]
		if rate then
			rate.In = math.max(rate.In, rate.Out) -- what is handed to them comes in as well
		end
	end
	state.Coins = math.clamp(state.Coins, 200, 5000)
end

-- One step, so that work, needs and stores are counted; what it reports was long ago.
local function finish(state: KingdomState, legends: { string })
	for _, building in state.Buildings do
		raise(state, building.Grid, building.Kind, building.Level, building.Plot, building.Turn)
	end
	local people = table.clone(state.People)
	KingdomSim.Step(state, table.clone(CALM) :: any, TownConfig.StepSeconds)
	state.People = people
	state.Mood = 0.9
	state.Request = nil
	state.Legends = legends
	state.Coins = 1000
	KingdomMaker.Provide(state)
end

-- The people a kingdom with this many buildings usually has.
function KingdomMaker.PeopleFor(buildings: number): number
	return math.floor(buildings * 2 + buildings * buildings / 25 + 0.5)
end

-- A finished kingdom for a rival on Battle Isle, about as grown as a player's with this many buildings.
function KingdomMaker.Rival(townId: number, name: string, buildings: number, roll: () -> number): KingdomState
	local people = KingdomMaker.PeopleFor(buildings)
	local state = begin(townId, name, people)
	for index, tier in TownConfig.Kingdom.Tiers do
		if people >= tier.People then
			state.Tier = index
		end
	end
	local last = 1
	while last < KingdomPlans.Stages and groundFor(state, last) < buildings * 1.2 do
		last += 1
	end
	local sites = layOut(state, last)
	joinTowns(state)

	-- It has lived in one way or another, and may have built the wonder of it
	local wonders: { string } = {}
	for _, kind in kinds do
		if CityConfig[kind].Culture then
			table.insert(wonders, kind)
		end
	end
	local wonder = wonders[math.clamp(1 + math.floor(roll() * #wonders), 1, #wonders)]
	state.Culture[CityConfig[wonder].Culture :: string] = CityConfig[wonder].CulturePoints :: number

	local used: { [string]: number } = {}
	for index = 1, buildings do
		-- Every third is a home; the rest is anything, but not a third of the same
		local kind = "House"
		if index % 3 ~= 1 then
			local allowed: { string } = {}
			for _, option in kinds do
				local config = CityConfig[option]
				if
					option ~= "House"
					and config.Fit.W > 1
					and config.People <= people
					and (config.Culture == nil or option == wonder)
					and (used[option] or 0) < (if config.OnlyOne then 1 else 2 + buildings // 40)
				then
					for _, site in sites do
						if suits(option, site) > 0 then
							table.insert(allowed, option)
							break
						end
					end
				end
			end
			if #allowed > 0 then
				kind = allowed[math.clamp(1 + math.floor(roll() * #allowed), 1, #allowed)]
			end
		end
		if build(state, kind, sites, roll) then
			used[kind] = (used[kind] or 0) + 1
		end
	end
	if state.Open.Crown then
		build(state, "Gatehouse", sites)
	end
	for _ = 1, buildings // 12 do
		build(state, if people >= CityConfig.Watchtower.People and roll() < 0.5 then "Watchtower" else "Tree", sites)
	end

	local stones: { string } = {}
	for kind, config in GolemConfig.Kinds do
		if config.UnlockPopulation <= people then
			table.insert(stones, kind)
		end
	end
	table.sort(stones)
	state.Golem = stones[math.clamp(1 + math.floor(roll() * #stones), 1, #stones)]
	settle(state, people, 1)
	finish(state, {})
	return state
end

-- Digs out where the stairs to the upper floors go, before anything stands there, and keeps homes off it.
local function keepForStairs(state: KingdomState, sites: { Site })
	for _, storey in StoreyConfig.Storeys do
		local over, at = storey.Over :: GridId, storey.Stairs
		if not state.Open[over] then
			continue
		end
		local land = state.Land[over]
		if at.From == over then
			for column = math.min(at.Left, at.Landing.Left), math.max(at.Right, at.Landing.Right) do
				for row = at.Front, at.Back do
					local cell = Grid.Cell(over, column, row)
					if string.sub(land.Cells, cell, cell) == "0" then
						paint(state, over, { { Tool = "Dig", Left = column, Right = column, Bottom = row, Top = row } })
					end
				end
			end
		end
		for index = #sites, 1, -1 do
			local site = sites[index]
			local wide, deep = (site.Lot.W - 1) // 2, (site.Lot.D - 1) // 2
			local reach = math.max(wide, deep)
			local apart = site.Lot.Column + reach < at.Left
				or site.Lot.Column - reach > at.Right
				or site.Lot.Row + reach < at.Front
				or site.Lot.Row - reach > at.Back
			if site.Grid == over and at.From == over and not apart then
				table.remove(sites, index)
			end
		end
	end
end

-- Whether the stairs from this floor to the next one need any of these cells
local function isForStairs(id: GridId, cells: { number }): boolean
	for next, storey in StoreyConfig.Storeys do
		if storey.Stairs.From == id then
			for _, cell in cells do
				if Grid.IsWell(next :: any, cell) then
					return true
				end
			end
		end
	end
	return false
end

-- Floors over the caverns, as many as find room, with streets and homes on them. The buildings below stay as they are.
local function addFloors(state: KingdomState)
	for _, id in Grid.Ids do
		local over = GridConfig.Grids[id].Over
		if over == nil or not state.Open[over] then
			continue
		end
		local under = state.Land[over]
		local all: { number } = {}
		for cell = 1, Grid.Count(over) do
			table.insert(all, cell)
		end
		under.Rock = Carve.Lift(over, Carve.Rock(over, under), all, #CarveConfig.Ceilings)
		supply(state)
		if not KingdomSim.OpenStorey(state, id) then
			continue -- something stands where the stairs would go
		end
		local stairs = StoreyConfig.Storeys[id].Stairs
		local land, start = state.Land[id], Grid.Start(id)
		local cells = string.split(land.Cells, "")
		for cell in cells do
			local open = string.sub(start, cell, cell) == "x" and not Grid.IsHeart(over, cell)
			if open and Carve.CanFloor(state, id, cell) then
				local column, row = Grid.At(id, cell)
				local along = (row - stairs.Landing.Back) % FLOOR_STREETS == 0
				local across = (column - stairs.Landing.Left) % FLOOR_WAYS == 0
				local street = (along or across) and not isForStairs(id, { cell })
				cells[cell] = if street then "r" else "."
			end
		end
		land.Cells = table.concat(cells)
		for cell = 1, #cells do
			for turn = 0, 3 do
				-- Only at a street, so that everybody gets home
				local fits = Grid.BestTurn(state, id, "House", cell, turn) == turn
					and Grid.Beside(state, id, "House", cell, turn, "r") > 0
					and Grid.Fits(state, id, "House", cell, turn)
					and not isForStairs(id, Grid.Footprint(id, "House", cell, turn))
				if fits then
					supply(state)
					if KingdomSim.Build(state, "House", id, cell, turn) then
						local house = state.Buildings[#state.Buildings]
						house.Progress, house.Work = 1, 1
					end
					break
				end
			end
		end
	end
	local reach = Grid.Reach(state)
	for index = #state.Buildings, 1, -1 do
		local building = state.Buildings[index]
		if GridConfig.Grids[building.Grid].Over and not reach[building.Id] then
			table.remove(state.Buildings, index)
		end
	end
end

-- Everything there is, on all the land there is, with `floors` also over the caverns and on packed rock; `people` move into the homes.
local function grown(townId: number, name: string, tier: number, people: number, floors: boolean): KingdomState
	local state = begin(townId, name, people, floors)
	state.Tier = tier
	state.Culture.Rest = 300
	state.Culture.Rain = 210
	local sites = layOut(state, KingdomPlans.Stages)
	if floors then
		keepForStairs(state, sites)
	end
	joinTowns(state)
	for _, kind in KingdomPlans.OldMoss do
		assert(build(state, kind, sites), `no ground for {kind} on {name}`)
	end
	local more = true
	while more do
		more = false
		for _, kind in KingdomPlans.Rest do
			more = build(state, kind, sites) or more
		end
	end
	local planted = true
	while planted do -- until every corner has one
		planted = build(state, "Tree", sites)
	end
	if floors then
		addFloors(state)
	end
	settle(state, people, if floors then #HOUSE_FROM else 1)
	return state
end

local function raiseKeep(state: KingdomState, level: number)
	for _, building in state.Buildings do
		if building.Kind == "Keep" then
			building.Level = level
		end
	end
end

-- The kingdom on Old Moss: everything there is, a castle on his head included.
function KingdomMaker.OldMoss(townId: number, name: string, tier: number): KingdomState
	local state = grown(townId, name, tier, MOSS_PEOPLE, false)
	raiseKeep(state, 3)
	finish(state, table.clone(LEGENDS))
	return state
end

-- What a player's kingdom looks like when nothing is left to do: as Old Moss's, with the best castle, floors over the
-- caverns, rock packed as thick as it holds and a village on every ledge of it.
function KingdomMaker.Finished(townId: number, name: string): KingdomState
	local state = grown(townId, name, #TownConfig.Kingdom.Tiers, FINISHED_PEOPLE, true)
	raiseKeep(state, KEEP_MOST)
	for id, power in PowerConfig do
		state.Power[id] = power.MostLevel
	end
	for part in MassConfig.Parts do
		local settled: { string } = {}
		for ledge = 1, Cliffs.Open(part, MassConfig.MostLevel) do
			table.insert(settled, LEDGES[(ledge - 1) % #LEDGES + 1])
		end
		state.Cliffs[part] = if #settled > 0 then settled else nil
	end
	finish(state, table.clone(FINISHED_LEGENDS))
	for id in ResidentConfig do
		table.insert(state.Residents, id)
	end
	table.sort(state.Residents)
	Core.Memory(state).RequestWait = math.huge -- they have all they ever asked for
	return state
end

return table.freeze(KingdomMaker)
