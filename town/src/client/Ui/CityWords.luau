--!strict
-- What the kingdom's screens say and when they say it, worked out from the state alone. No instances, no services
-- besides the shared configs, so all of it is tested outside Roblox.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityCarve = require(script.Parent.CityCarve)
local CityConfig = require(Shared.Config.CityConfig)
local CityGap = require(script.Parent.CityGap)
local CityLand = require(script.Parent.CityLand)
local CityReach = require(script.Parent.CityReach)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local GridConfig = require(Shared.Config.GridConfig)
local Core = require(Shared.Sim.Kingdom.Core)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local PeopleConfig = require(Shared.Config.PeopleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local UiConfig = require(Shared.Config.UiConfig)
local Unlocks = require(Shared.Unlocks)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type Rank = KingdomTypes.Rank
type Tool = KingdomTypes.Tool

export type Trend = "Rising" | "Falling" | "Steady"
export type Chip = { Good: string, Amount: number, Limit: number, Trend: Trend, Low: boolean, Full: boolean }
export type Line = {
	Good: string,
	Name: string,
	Hint: string,
	Amount: number,
	Limit: number,
	In: number,
	Out: number,
	Trend: Trend,
	Low: boolean,
}
export type CostPart = { Good: string, Amount: number, Have: number, Short: boolean }
export type Need = { Id: string, Name: string, Icon: string, Met: number, Service: boolean }
export type RankInfo = {
	Id: Rank,
	Name: string,
	People: number,
	Beds: number,
	Free: number,
	Wanted: number, -- workers still missing
	Needs: { Need },
	Next: string?, -- how the first of them get here
}
export type Warning = { Key: string, Text: string, Icon: string, Building: number?, Good: string? }
export type Group = "Homes" | "Raw" | "Workshops" | "Services" | "Defence" | "Kingdom" | "Small"

local CityWords = {}
local NEARLY = 0.95 -- a house that waits for its ceiling stands just below a whole Rise (Kingdom/Life)

CityWords.Groups = {
	{ Id = "Homes", Name = "Homes", Icon = "House" },
	{ Id = "Raw", Name = "Gather", Icon = "Raw" },
	{ Id = "Workshops", Name = "Make", Icon = "Workshop" },
	{ Id = "Services", Name = "Serve", Icon = "Service" },
	{ Id = "Defence", Name = "Guard", Icon = "Shield" },
	{ Id = "Kingdom", Name = "Wonder", Icon = "Wonder" },
	{ Id = "Small", Name = "Decor", Icon = "Decor" },
} :: { { Id: Group, Name: string, Icon: string } }

CityWords.ToolInfo = {
	Dig = { Name = "Dig", Icon = "Dig", Text = "Drag over the rock. Your people come and dig it out.", Undo = "Unmark" },
	Raise = {
		Name = "Ceiling",
		Icon = "Raise",
		Text = "Drag under a low ceiling. Your people raise it, for tall buildings.",
		Undo = "",
	},
	Unmark = { Name = "Unmark", Icon = "Unmark", Text = "Drag over rock that shall stay after all.", Undo = "Dig" },
	Fill = { Name = "Fill", Icon = "Fill", Text = "Dug too much? Drag to put the rock back at once.", Undo = "Dig" },
	Floor = {
		Name = "Floor",
		Icon = "Floor",
		Text = "Drag a floor across a high cave, and build a level on it.",
		Undo = "Clear",
	},
	Road = {
		Name = "Road",
		Icon = "Road",
		Text = "Drag to lay a road. It only has to touch a building.",
		Undo = "Clear",
	},
	Water = { Name = "Water", Icon = "River", Text = "Drag a river, a pond or a moat. Water is free.", Undo = "Clear" },
	Wall = { Name = "Wall", Icon = "Wall", Text = "Drag a castle wall. Leave room for a gatehouse.", Undo = "Clear" },
	Clear = {
		Name = "Clear",
		Icon = "Clear",
		Text = "Drag over roads, water, walls or floors to take them away.",
		Undo = "",
	},
} :: { [string]: { Name: string, Icon: string, Text: string, Undo: string } }

local GOOD_ORDER: { string } = {}
for id in GoodsConfig do
	table.insert(GOOD_ORDER, id)
end
table.sort(GOOD_ORDER, function(a, b)
	return GoodsConfig[a].Order < GoodsConfig[b].Order
end)
CityWords.GoodOrder = GOOD_ORDER

local KIND_ORDER: { string } = {}
for kind in CityConfig do
	table.insert(KIND_ORDER, kind)
end
table.sort(KIND_ORDER, function(a, b)
	return CityConfig[a].Order < CityConfig[b].Order
end)
CityWords.KindOrder = KIND_ORDER

local GRID_ORDER: { GridId } = {}
for id, grid in GridConfig.Grids do
	-- The floors of a cave belong to it, and the lower shelves of packed rock to the first: Ui/CityFloors leads from one to
	-- the other
	if (grid :: any).Kind ~= "Storey" and (grid.Pack == nil or grid.Roof == nil) then
		table.insert(GRID_ORDER, id)
	end
end
table.sort(GRID_ORDER, function(a, b)
	return GridConfig.Grids[a].Order < GridConfig.Grids[b].Order
end)
CityWords.GridOrder = GRID_ORDER

-- Numbers -----------------------------------------------------------------------------------------

-- 1234 → "1.2k": four letters at most, for chips.
function CityWords.Number(value: number): string
	value = math.floor(value + 1e-6)
	if math.abs(value) < 1000 then
		return tostring(value)
	elseif math.abs(value) < 10000 then
		local tenths = math.floor(value / 100)
		return if tenths % 10 == 0 then `{tenths // 10}k` else `{tenths // 10}.{tenths % 10}k`
	end
	return `{value // 1000}k`
end

-- A rate per minute: "4", "0.5".
function CityWords.Rate(value: number): string
	if math.abs(value) >= 100 then
		return CityWords.Number(math.abs(value) + 0.5)
	end
	local tenths = math.floor(math.abs(value) * 10 + 0.5)
	return if tenths % 10 == 0 then tostring(tenths // 10) else `{tenths // 10}.{tenths % 10}`
end

local function plural(count: number, one: string, many: string): string
	return if count == 1 then `1 {one}` else `{count} {many}`
end

function CityWords.GoodName(id: string): string
	local good = GoodsConfig[id]
	return if good then good.Name elseif id == "Food" then "Mushrooms or fish" else id
end

-- For the middle of a sentence.
local function lower(id: string): string
	return string.lower(CityWords.GoodName(id))
end

local function list(words: { string }): string
	if #words <= 1 then
		return words[1] or ""
	end
	return `{table.concat(words, ", ", 1, #words - 1)} and {words[#words]}`
end

-- The town ----------------------------------------------------------------------------------------

function CityWords.People(state: State): number
	local sum = 0
	for _, count in state.People do
		sum += count
	end
	return math.floor(sum + 1e-6)
end

function CityWords.Beds(state: State): number
	local sum = 0
	for _, count in state.Homes do
		sum += count
	end
	return math.floor(sum + 1e-6)
end

-- What decides about things that unlock.
function CityWords.Most(state: State): number
	return math.max(math.floor(state.MostPeople or 0), CityWords.People(state))
end

function CityWords.Building(state: State, id: number): Building?
	for _, building in state.Buildings do
		if building.Id == id then
			return building
		end
	end
	return nil
end

function CityWords.Has(state: State, kind: string): boolean
	for _, building in state.Buildings do
		if building.Kind == kind then
			return true
		end
	end
	return false
end

function CityWords.IsCave(grid: GridId): boolean
	return GridConfig.Grids[grid].Kind == "Cave"
end

-- Inside the golem: a cave, a cavern or a floor over one.
function CityWords.IsInside(grid: GridId): boolean
	return GridConfig.Grids[grid].Kind ~= "Deck"
end

-- A cave or a cavern: rock that people dig.
function CityWords.IsRock(grid: GridId): boolean
	return CityWords.IsInside(grid) and (GridConfig.Grids[grid] :: any).Kind ~= "Storey"
end

-- Goods -------------------------------------------------------------------------------------------

function CityWords.Trend(state: State, good: string): Trend
	local rate = state.Rates[good]
	local net = if rate then rate.In - rate.Out else 0
	return if net > CityUiConfig.FlatRate then "Rising" elseif net < -CityUiConfig.FlatRate then "Falling" else "Steady"
end

local function stock(state: State, good: string): (number, number)
	return state.Goods[good] or 0, state.Limits[good] or GoodsConfig[good].Limit
end

-- Which goods this town needs to keep going: what its people want and what its buildings work with.
function CityWords.Needed(state: State): { [string]: boolean }
	local needed: { [string]: boolean } = {}
	for rank, info in PeopleConfig.Ranks do
		if (state.People[rank :: Rank] or 0) >= 1 then
			-- Once the sim has said what they ask for, only that counts: nobody asks for what can't be made yet
			local asked = state.Needs[rank :: Rank] or {}
			for good in if next(asked) then asked else info.Goods do
				if GoodsConfig[good] then
					needed[good] = true
				end
			end
		end
	end
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		for good in if config and config.Uses then config.Uses else {} do
			needed[good] = true
		end
	end
	return needed
end

-- Goods the player has met: held, made, used or asked for. The others stay out of sight.
function CityWords.Known(state: State): { [string]: boolean }
	local known = CityWords.Needed(state)
	known.Water, known.Wood = true, true
	for good in GoodsConfig do
		if (state.Goods[good] or 0) >= 1 then
			known[good] = true
		end
	end
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config and config.Makes then
			known[config.Makes.Good] = true
		end
	end
	return known
end

-- Whether a stock that somebody needs is running out.
function CityWords.IsLow(state: State, good: string, needed: { [string]: boolean }): boolean
	if not needed[good] then
		return false
	end
	local amount, limit = stock(state, good)
	local rate = state.Rates[good]
	local net = if rate then rate.In - rate.Out else 0
	if net > CityUiConfig.FlatRate and amount >= 1 then
		return false -- it is on its way up
	end
	return amount < math.max(1, limit * CityUiConfig.LowShare * 0.5)
		or (net < -CityUiConfig.FlatRate and amount / -net < CityUiConfig.EmptyMinutes)
end

local function chip(state: State, good: string, needed: { [string]: boolean }): Chip
	if good == "Coins" then
		return {
			Good = "Coins",
			Amount = state.Coins,
			Limit = 0,
			Trend = if state.CoinsPerMinute > CityUiConfig.FlatRate
				then "Rising"
				elseif state.CoinsPerMinute < -CityUiConfig.FlatRate then "Falling"
				else "Steady",
			Low = state.Coins < 1 and state.CoinsPerMinute < 0,
			Full = false,
		}
	end
	local amount, limit = stock(state, good)
	return {
		Good = good,
		Amount = amount,
		Limit = limit,
		Trend = CityWords.Trend(state, good),
		Low = CityWords.IsLow(state, good, needed),
		Full = amount >= limit - 0.5,
	}
end

-- The few goods worth a place in the bar, coins first: what the thing in hand costs, what is running out, what people
-- live on, what everything is built from.
function CityWords.Bar(state: State, count: number, focus: { string }?): { Chip }
	local needed, known = CityWords.Needed(state), CityWords.Known(state)
	local score: { [string]: number } = {}
	local basics =
		{ Water = 40, Wood = 38, Mushrooms = 30, Fish = 20, Stone = 18, Planks = 34, Bricks = 26, Bread = 24 }
	local young = CityWords.Most(state) < CityUiConfig.AllGoodsFrom
	for _, good in GOOD_ORDER do
		local early = good == "Water" or good == "Wood" or good == "Mushrooms" or needed[good]
		if known[good] and (early or not young) then
			score[good] = ((basics :: any)[good] or 10) - GoodsConfig[good].Order * 0.01
			if CityWords.IsLow(state, good, needed) then
				score[good] += 100
			end
		end
	end
	for index, good in focus or {} do
		if GoodsConfig[good] then
			score[good] = 1000 - index
		end
	end
	local best: { string } = {}
	for good in score do
		table.insert(best, good)
	end
	table.sort(best, function(a, b)
		return score[a] > score[b]
	end)
	local chips: { Chip } = {}
	local coins = state.Coins >= 1 or state.CoinsPerMinute ~= 0
	if coins then
		table.insert(chips, chip(state, "Coins", needed))
	end
	local kept: { string } = {}
	for index = 1, math.min(#best, count - #chips) do
		kept[index] = best[index]
	end
	-- Always in the same order, so that a chip does not jump about
	table.sort(kept, function(a, b)
		return GoodsConfig[a].Order < GoodsConfig[b].Order
	end)
	for _, good in kept do
		table.insert(chips, chip(state, good, needed))
	end
	return chips
end

function CityWords.Ledger(state: State): { Line }
	local needed, known = CityWords.Needed(state), CityWords.Known(state)
	local lines: { Line } = {}
	for _, good in GOOD_ORDER do
		if known[good] then
			local amount, limit = stock(state, good)
			local rate = state.Rates[good]
			table.insert(lines, {
				Good = good,
				Name = GoodsConfig[good].Name,
				Hint = GoodsConfig[good].Hint,
				Amount = amount,
				Limit = limit,
				In = if rate then rate.In else 0,
				Out = if rate then rate.Out else 0,
				Trend = CityWords.Trend(state, good),
				Low = CityWords.IsLow(state, good, needed),
			})
		end
	end
	return lines
end

-- Costs -------------------------------------------------------------------------------------------

-- What a building or a stroke costs against what there is; goods in their usual order, coins last.
function CityWords.Cost(state: State, goods: { [string]: number }, coins: number): { CostPart }
	local parts: { CostPart } = {}
	for _, good in GOOD_ORDER do
		local amount = goods[good]
		if amount and amount > 0 then
			local have = state.Goods[good] or 0
			table.insert(parts, { Good = good, Amount = amount, Have = have, Short = have + 1e-6 < amount })
		end
	end
	if coins > 0 then
		table.insert(parts, { Good = "Coins", Amount = coins, Have = state.Coins, Short = state.Coins + 1e-6 < coins })
	end
	return parts
end

-- What a building of this kind costs this town.
function CityWords.KindCost(state: State, kind: string): { CostPart }
	return CityWords.Cost(state, KingdomSim.CostOf(state, kind))
end

-- "We need 4 more wood and 10 more coins.", or nil when there is enough.
function CityWords.Missing(parts: { CostPart }): string?
	local words = {}
	for _, part in parts do
		if part.Short then
			table.insert(words, Core.More(part.Good, part.Amount - part.Have))
		end
	end
	return if #words > 0 then `We need {list(words)}.` else nil
end

-- A kind of building that makes a good and can be built here now; nil when there is none, or when the town has one.
local function makerOf(state: State, good: string): string?
	local maker: string? = nil
	for _, kind in KIND_ORDER do
		local makes = CityConfig[kind].Makes
		if makes and makes.Good == good then
			if CityWords.Has(state, kind) then
				return nil
			elseif maker == nil and CityWords.Barred(state, kind) == nil then
				maker = kind
			end
		end
	end
	return maker
end

-- The same, or which building to put up first, for a good that nobody makes here yet. Short: the price stands beside it.
function CityWords.MissingFor(state: State, parts: { CostPart }): string?
	local missing = CityWords.Missing(parts)
	for _, part in parts do
		local maker = if missing and part.Short then makerOf(state, part.Good) else nil
		if maker then
			return `First a {CityConfig[maker].Name}, for {lower(part.Good)}.`
		end
	end
	return missing
end

-- `each` is what a cell of road or wall costs.
function CityWords.StrokeCost(each: { [string]: number }?, cells: number): { [string]: number }
	local cost: { [string]: number } = {}
	for good, amount in each or {} do
		cost[good] = amount * cells
	end
	return cost
end

-- "9 s", "2 min": about, so in steps that do not flicker.
function CityWords.Seconds(seconds: number): string
	if seconds < 10 then
		return `{math.max(1, math.ceil(seconds))} s`
	elseif seconds < 100 then
		return `{math.ceil(seconds / 5) * 5} s`
	elseif seconds < 5400 then
		return `{math.ceil(seconds / 60)} min`
	end
	return `{math.ceil(seconds / 3600)} hours`
end

-- What helps with marked rock that is out of reach, in a sentence.
local function helps(count: CityReach.Count): string
	if count.Far > 0 then
		return "Dig a way from a room." .. (if count.Floor then ` A floor under the {count.Floor} helps too.` else "")
	elseif count.Floor then
		return `Put a floor under the {count.Floor} first.`
	end
	return count.Why or "That rock has to stay."
end

-- About marked rock that nobody can get to, all of what was counted: "Nobody can get to these 12 squares yet. Dig a
-- way from a room." nil when some of it can be reached, or nothing is marked.
function CityWords.OutOfReach(count: CityReach.Count): string?
	if count.Stuck == 0 or count.Stuck < count.Marks then
		return nil
	end
	local these = if count.Stuck == 1 then "this square" else `these {count.Stuck} squares`
	return `Nobody can get to {these} yet. {helps(count)}`
end

-- The same about the cells of a stroke that just ended, as the land and the marks are now.
function CityWords.StrokeOutOfReach(state: State, grid: GridId, cells: { number }): string?
	return CityWords.OutOfReach(CityReach.Count(state, grid, cells))
end

-- What is still to be dug: "34 squares left, about 40 s". Only what the people can get to counts for the time; the
-- rest is named for what it is. nil when nothing is marked.
function CityWords.Digging(state: State): string?
	local count = CityReach.Count(state)
	if count.Marks == 0 then
		local nooks = 0
		for _, list in (state.Raising or {}) :: { [string]: { number } } do
			nooks += #list
		end
		return if nooks > 0 then `{plural(math.ceil(nooks / 4), "square", "squares")} of ceiling to raise` else nil
	end
	local stuck = CityWords.OutOfReach(count)
	if stuck then
		return stuck
	end
	local left = count.Marks - count.Stuck
	local rate = state.DigRate
	local squares = plural(left, "square", "squares")
	local more = if count.Stuck > 0 then ` Nobody can get to {count.Stuck} more yet.` else ""
	local text = if rate and rate <= 0.001
		then `{squares} left, but nobody is free to dig`
		elseif rate then `{squares} left, about {CityWords.Seconds(left / rate)}`
		else `{squares} left`
	return if more ~= "" then `{text}.{more}` else text
end

-- What is still to be laid of a storey's floor
function CityWords.Laying(state: State, grid: GridId): string?
	local list = if state.Marks then state.Marks[grid] else nil
	if list == nil or #list == 0 then
		return nil
	end
	local text = `{plural(#list, "square", "squares")} of floor to lay`
	return if (state.Goods.Wood or 0) < 1 then `{text}, but we have no wood` else text
end

-- What the tools do on a floor over a cavern, where that is not the same as below
CityWords.StoreyText = {
	Floor = "Drag on from the stairs. Your people lay the floor.",
	Clear = "Drag over a road or an empty floor to take it away.",
} :: { [string]: string }

-- The words beside a stroke: "12 cells of road" and what is missing for it.
function CityWords.Stroke(tool: Tool, cells: number): string
	if tool == "Dig" then
		return `{plural(cells, "square", "squares")} to dig`
	elseif tool == "Raise" then
		return `{plural(cells, "square", "squares")} of ceiling to raise`
	elseif tool == "Fill" then
		return `Filling {plural(cells, "square", "squares")}`
	elseif tool == "Clear" then
		return `Clearing {plural(cells, "square", "squares")}`
	elseif tool == "Unmark" then
		return `{plural(cells, "square", "squares")} stay rock`
	end
	return `{plural(cells, "piece", "pieces")} of {string.lower(CityWords.ToolInfo[tool].Name)}`
end

-- Building ----------------------------------------------------------------------------------------

-- Where a kind can stand at all, or nil when it can stand on this grid.
function CityWords.PlaceReason(kind: string, grid: GridId): string?
	local config = CityConfig[kind]
	local inside = CityWords.IsInside(grid)
	if config.Place == "Cave" and not inside then
		return `The {config.Name} has to stand inside you.`
	elseif config.Place == "Deck" and inside then
		return `The {config.Name} needs the open sky.`
	end
	return nil
end

-- How near the people are to a wonder, 0..1; 1 for ordinary buildings.
function CityWords.Wonder(state: State, kind: string): number
	local config = CityConfig[kind]
	if config.Culture == nil then
		return 1
	end
	return math.clamp((state.Culture[config.Culture] or 0) / math.max(1, config.CulturePoints or 1), 0, 1)
end

-- Why a kind can't be built or planned, whatever it costs: too few people yet, one is enough, or a wonder still far off.
function CityWords.Barred(state: State, kind: string): string?
	local config = CityConfig[kind]
	local most = CityWords.Most(state)
	if most < config.People then
		return `Opens at {config.People} people. You had {most}.`
	elseif config.OnlyOne and CityWords.Has(state, kind) then
		return `You have a {config.Name}. One is enough!`
	elseif config.Culture and CityWords.Wonder(state, kind) < 1 then
		return `{math.floor(CityWords.Wonder(state, kind) * 100)}% there. {UiConfig.Cultures[config.Culture].How}`
	end
	return nil
end

-- Why a kind can't be built yet, whatever the place. nil when only a place is missing.
function CityWords.Blocked(state: State, kind: string): string?
	local barred = CityWords.Barred(state, kind)
	if barred then
		return barred
	end
	local parts = CityWords.KindCost(state, kind)
	for _, part in parts do
		local limit = state.Limits[part.Good]
		if part.Short and limit and limit < part.Amount then
			return `{part.Amount} {lower(part.Good)} are too much for our stores. Build a storehouse.`
		end
	end
	return CityWords.Missing(parts)
end

-- The cards of a group for a grid: what can stand here first, then what stands elsewhere, then a look at what comes.
function CityWords.Kinds(state: State, group: Group, grid: GridId): { string }
	local most = CityWords.Most(state)
	local here, elsewhere, later = {}, {}, {}
	for _, kind in KIND_ORDER do
		local config = CityConfig[kind]
		if config.Group == group then
			if config.People > most then
				if #later < CityUiConfig.LockedShown then
					table.insert(later, kind)
				end
			elseif CityWords.PlaceReason(kind, grid) == nil then
				table.insert(here, kind)
			elseif group ~= "Small" then
				table.insert(elsewhere, kind)
			end
		end
	end
	table.move(elsewhere, 1, #elsewhere, #here + 1, here)
	table.move(later, 1, #later, #here + 1, here)
	return here
end

-- The groups with something in them that can be built, or could be soon.
function CityWords.OpenGroups(state: State): { [string]: boolean }
	local most = CityWords.Most(state)
	local open: { [string]: boolean } = {}
	for _, config in CityConfig do
		if config.People <= most or config.People <= most * 1.25 then
			open[config.Group] = true
		end
	end
	return open
end

function CityWords.Tools(state: State, grid: GridId): { Tool }
	if CityWords.IsCave(grid) then
		return { "Dig", "Unmark", "Fill", "Floor", "Clear" }
	elseif (GridConfig.Grids[grid] :: any).Kind == "Storey" then
		return { "Floor", "Road", "Clear" }
	elseif CityWords.IsRock(grid) then
		-- "Fill" rubs out marks as well, so there is no key for that
		return if CityWords.Most(state) >= CityUiConfig.RaiseFrom or state.Raising
			then { "Dig", "Raise", "Fill", "Road", "Clear" }
			else { "Dig", "Fill", "Road", "Clear" }
	end
	local most = CityWords.Most(state)
	local tools: { Tool } = { "Road" }
	if most >= CityUiConfig.WaterFrom then
		table.insert(tools, "Water" :: Tool)
	end
	if most >= CityUiConfig.WallFrom then
		table.insert(tools, "Wall" :: Tool)
	end
	table.insert(tools, "Clear" :: Tool)
	return tools
end

-- What a building does, in goods per minute: { "Wood", 6 } → { "Planks", 4 }.
export type Flow = { From: { { Good: string, Rate: number } }, To: { Good: string, Rate: number }? }
function CityWords.Flow(kind: string, work: number?): Flow
	local config, share = CityConfig[kind], work or 1
	local from = {}
	local uses: { [string]: number } = config.Uses or {}
	for _, good in GOOD_ORDER do
		if uses[good] then
			table.insert(from, { Good = good, Rate = uses[good] * share })
		end
	end
	local makes = config.Makes
	return { From = from, To = if makes then { Good = makes.Good, Rate = makes.PerMinute * share } else nil }
end

function CityWords.WorkerText(kind: string): string?
	local config = CityConfig[kind]
	if config.Workers <= 0 or config.Tier == nil then
		return nil
	end
	local name = PeopleConfig.Ranks[config.Tier].Name
	return `{config.Workers} {if config.Workers == 1 then (string.gsub(name, "s$", "")) else name}`
end

local WEATHER: { [string]: string } = {
	Sun = "It needs sun. Take a walk where the sky is clear.",
	Rain = "It needs rain. Stand under a cloud.",
	Wind = "No wind up here. Run about, or climb the mountain.",
	Motion = "It only turns while you move. Go for a run!",
	Heart = "Your heart beats too slowly for the fire. Run!",
	Dark = "It is too bright here.",
	Water = "It needs painted water right beside it.",
}

-- Where goods are carried from, by a name the town has: a new one has no storehouse yet.
local function root(state: State?): string
	return if state and CityWords.Has(state, "Storehouse") then "your heart or a storehouse" else "your heart"
end

-- The main reason why a building does not work as well as it could, in plain words. nil when nothing is wrong. With the
-- kingdom, a building without a road hears what is really missing and where (Ui/CityGap).
function CityWords.Lacks(building: Building, state: State?): string?
	local config, lacks = CityConfig[building.Kind], building.Lacks
	if building.Progress < 1 then
		return "Your people are still building this."
	elseif building.Health < TownConfig.BrokenBelow or lacks == "Repair" then
		return "It is broken and stands still. Repair it!"
	elseif lacks == nil then
		return nil
	elseif lacks == "Road" then
		local gap = if state then CityGap.Find(state, building) else nil
		if gap then
			return CityGap.Words(building, gap)
		end
		return if CityWords.IsCave(building.Grid)
			then `No tunnel leads here from {root(state)}. Dig one.`
			else `No road leads here from {root(state)}. Draw one.`
	elseif lacks == "Workers" then
		local rank = if config.Tier then PeopleConfig.Ranks[config.Tier].Name else "People"
		return `Not enough {rank} to work here. Build or raise homes.`
	elseif lacks == "Weather" then
		local from = if config.Makes then config.Makes.From else nil
		return (if from then WEATHER[from] else nil) or "The weather is wrong for it."
	elseif lacks == "Room" then
		local good = if config.Makes then lower(config.Makes.Good) else "goods"
		return `No room for more {good}. Use some, or build a storehouse.`
	elseif lacks == "Food" then
		return "It waits for mushrooms or fish."
	elseif lacks == "Coins" then
		return "We can't pay for its upkeep. Homes with happy people bring coins."
	elseif lacks == "Mood" then
		return "The people who work here are unhappy. See what they need."
	elseif lacks == "Shore" then
		return "It needs more painted water right beside it."
	elseif GoodsConfig[lacks] then
		return `It waits for {lower(lacks)}. From: {string.lower(string.sub(GoodsConfig[lacks].Hint, 1, 1))}{string.sub(
			GoodsConfig[lacks].Hint,
			2
		)}.`
	end
	return "Something is missing here."
end

-- "Works at 60%", for the card's bar.
function CityWords.Work(building: Building): string
	if building.Progress < 1 then
		return `Being built: {math.floor(building.Progress * 100)}%`
	elseif building.Health < TownConfig.BrokenBelow then
		return "Broken"
	end
	local share = math.floor(building.Work * 100 + 0.5)
	return if share >= 100
		then "Working at full speed"
		elseif share <= 0 then "Standing still"
		else `Working at {share}%`
end

-- People ------------------------------------------------------------------------------------------

local function serviceName(id: string): string
	local config = CityConfig[id]
	return if config then config.Name else id
end

local SERVICE_ICONS: { [string]: string } = {
	Market = "Service",
	Tavern = "Ale",
	School = "Book",
	Bathhouse = "Drain",
	EchoHall = "Music",
	Keep = "Castle",
}

-- A service's name and picture, by what it serves (CityConfig's Serves).
function CityWords.Service(id: string): (string, string)
	return serviceName(id), SERVICE_ICONS[id] or "Service"
end

function CityWords.NeedsOf(state: State, rank: Rank): { Need }
	local config = PeopleConfig.Ranks[rank]
	local met = state.Needs[rank] or {}
	local asked = next(met) ~= nil -- people don't ask for what nobody can build yet
	local needs: { Need } = {}
	local function add(id: string, name: string, icon: string, service: boolean)
		if asked and met[id] == nil then
			return
		end
		table.insert(
			needs,
			{ Id = id, Name = name, Icon = icon, Met = math.clamp(met[id] or 0, 0, 1), Service = service }
		)
	end
	if config.Goods.Food then
		add("Food", "Mushrooms or fish", "Mushrooms", false)
	end
	for _, good in GOOD_ORDER do
		if config.Goods[good] then
			add(good, GoodsConfig[good].Name, good, false)
		end
	end
	for _, service in config.Services do
		add(service, serviceName(service), SERVICE_ICONS[service] or "Service", true)
	end
	return needs
end

function CityWords.Ranks(state: State): { RankInfo }
	local infos: { RankInfo } = {}
	local before: string? = nil
	for _, id in PeopleConfig.Order do
		local config = PeopleConfig.Ranks[id]
		local people = math.floor((state.People[id :: Rank] or 0) + 1e-6)
		local workers = state.Workers[id :: Rank]
		table.insert(infos, {
			Id = id :: Rank,
			Name = config.Name,
			People = people,
			Beds = math.floor((state.Homes[id :: Rank] or 0) + 1e-6),
			Free = if workers then math.floor(workers.Free + 1e-6) else 0,
			Wanted = if workers then math.max(0, math.ceil(workers.Needed - 1e-6)) else 0,
			Needs = CityWords.NeedsOf(state, id :: Rank),
			Next = if people < 1 and before then `Raise a home of {before} to bring the first {config.Name}.` else nil,
		})
		before = config.Name
		if people < 1 then
			break -- one look ahead is enough
		end
	end
	return infos
end

-- The line on top of the people page: what would help most.
function CityWords.PeopleTip(state: State): string
	local people, beds = CityWords.People(state), CityWords.Beds(state)
	if beds <= people then
		return "Every bed is taken. Build another home!"
	end
	for _, rank in CityWords.Ranks(state) do
		if rank.People >= 1 then
			for _, need in rank.Needs do
				if need.Met < 0.35 then
					return if need.Service
						then `{rank.Name} would love a {need.Name} near their homes.`
						else `{rank.Name} need {string.lower(need.Name)}.`
				end
			end
			if rank.Wanted > 0 then
				return `{plural(rank.Wanted, "job waits", "jobs wait")} for {rank.Name}.`
			end
		end
	end
	return "Your people have what they need. Raise a home!"
end

-- What a house says about going up a level.
-- `Roof`: it is ready but for the ceiling of this cavern, and the key raises that.
export type Rise = { Can: boolean, Text: string, Cost: { CostPart }, Level: number, Roof: GridId? }?
local function riseOf(state: State, building: Building): Rise
	if building.Progress < 1 then
		return nil
	end
	local config = CityConfig[building.Kind]
	if config.Levels then
		-- The Keep: stone upon stone
		local following = config.Levels[building.Level]
		if following == nil then
			return nil
		end
		local most = CityWords.Most(state)
		local cost = CityWords.Cost(state, following.Cost, following.Coins)
		local missing = if most < following.People
			then `Grows further at {following.People} people. You had {most}.`
			elseif building.Health < TownConfig.BrokenBelow then "It needs mending first."
			else CityWords.Missing(cost)
		return {
			Can = missing == nil,
			Text = missing or `Ready to grow taller!`,
			Cost = cost,
			Level = building.Level + 1,
		}
	elseif building.Kind ~= "House" then
		return nil
	end
	local rank = PeopleConfig.Ranks[PeopleConfig.Order[building.Level]]
	local above = PeopleConfig.Ranks[PeopleConfig.Order[building.Level + 1] or ""]
	if rank == nil or above == nil or rank.Rise == nil then
		return nil
	end
	local share = building.Rise or 0
	local cost = CityWords.Cost(state, rank.Rise.Cost, rank.Rise.Coins)
	if share < 1 then
		return {
			Can = false,
			Text = if share > 0.01
				then `{math.floor(share * 100)}% on the way to {above.Name}`
				elseif #KingdomSim.Missing(state, building.Id) == 0 then `Soon they can become {above.Name}.`
				else `Give them all they need and they become {above.Name}.`,
			Cost = cost,
			Level = building.Level + 1,
		}
	end
	local missing = CityWords.MissingFor(state, cost)
	return {
		Can = missing == nil,
		Text = missing or `Ready to become {above.Name}!`,
		Cost = cost,
		Level = building.Level + 1,
	}
end

-- Whether a house that waits to go up can have what that costs: it is there, or somebody here makes what is short. Before
-- that a sign over every house would ask for what nobody can do yet.
function CityWords.InReach(state: State, building: Building): boolean
	local rise = CityWords.Rise(state, building)
	if rise == nil or rise.Can then
		return rise ~= nil
	end
	for _, part in rise.Cost do
		if part.Short and part.Good ~= "Coins" and makerOf(state, part.Good) then
			return false
		end
	end
	return rise.Roof == nil and #rise.Cost > 0
end

-- Whether the ceiling is what keeps a building from its next level: why, whether people raise it already, and the cavern
-- where that can be done; nil when raising it doesn't help.
function CityWords.LowRoof(state: State, building: Building): (string?, boolean, GridId?)
	if building.Progress < 1 or (building.Kind == "House" and (building.Rise or 0) < NEARLY) then
		return nil, false, nil
	end
	local why = KingdomSim.LowRoof(state, building)
	if why == nil then
		return nil, false, nil
	end
	local cavern, waits =
		CityCarve.Lifting(state, building.Grid, building.Kind, building.Plot, building.Turn, building.Level + 1)
	return why, waits, cavern
end

function CityWords.Rise(state: State, building: Building): Rise
	local rise = riseOf(state, building)
	if rise and (rise.Can or building.Kind == "House") then
		local low, waits, cavern = CityWords.LowRoof(state, building)
		if low then
			return {
				Can = cavern ~= nil and not waits,
				Text = if cavern == nil
					then low
					elseif waits then "Your people are raising the ceiling."
					else "It needs a higher ceiling to grow.",
				Cost = {},
				Level = rise.Level,
				Roof = cavern,
			}
		end
	end
	return rise
end

-- A whole number as it is, anything else with one place: "3", "4.5".
local function plain(value: number): string
	return if math.abs(value - math.round(value)) < 0.05
		then tostring(math.round(value))
		else string.format("%.1f", value)
end

-- Which level a building has, of how many, and what the next one gives: only what the rules change for its kind.
-- nil for a kind that never rises. Next is nil at the top.
-- Brief says the same in a few words, for a card with a lot on it on a small screen (a Keep's).
export type Grade = { Level: number, Of: number, Text: string, Next: string?, Brief: string? }
function CityWords.Grade(building: Building): Grade?
	local config = CityConfig[building.Kind]
	local top = if building.Kind == "House" then #PeopleConfig.Order elseif config.Levels then #config.Levels + 1 else 1
	if top <= 1 then
		return nil
	end
	local level = math.clamp(building.Level, 1, top)
	local grade: Grade = { Level = level, Of = top, Text = `Level {level} of {top}`, Next = nil }
	if level >= top then
		return grade
	end
	local gains: { string }, brief: { string } = {}, {}
	if building.Kind == "House" then
		local rank = PeopleConfig.Ranks[PeopleConfig.Order[level]]
		local above = PeopleConfig.Ranks[PeopleConfig.Order[level + 1]]
		local more = above.PerHouse - rank.PerHouse
		local text = `a home for {above.PerHouse} {above.Name}`
		if more > 0 then
			text ..= `, {plural(more, "more person", "more people")}`
		end
		table.insert(gains, text .. ".")
	else
		-- The same building one level up, asked the way the rules ask
		local higher = table.clone(building)
		higher.Level = level + 1
		local now, after = Core.Worth(building), Core.Worth(higher)
		if config.Stock then
			local more = config.Stock * (after - now)
			table.insert(gains, `stores hold up to {plain(more)} more of each good.`)
			table.insert(brief, `stores +{plain(more)}`)
		end
		if config.Serves and config.Range then
			local more = config.Range * (after - now)
			table.insert(gains, `reaches {plain(more)} {if more == 1 then "step" else "steps"} further.`)
			table.insert(brief, `reach +{plain(more)}`)
		end
		if config.Soldiers then
			local more = math.floor(config.Soldiers * after) - math.floor(config.Soldiers * now)
			table.insert(gains, `room for {plural(more, "more soldier", "more soldiers")}.`)
			table.insert(brief, `soldiers +{more}`)
		elseif config.Defence then
			-- Barracks never shoot, so their Defence is not counted
			table.insert(gains, `arrows hit {plain(config.Defence * after)}, not {plain(config.Defence * now)}.`)
			table.insert(brief, `arrows hit {plain(config.Defence * after)}`)
		end
		if building.Kind == "Keep" and level + 1 == TownConfig.Kingdom.CastleKeepLevel then
			table.insert(gains, "castle rank +1.")
			table.insert(brief, "castle rank +1")
		end
		if config.Upkeep > 0 then
			-- Upkeep is paid once for every level
			table.insert(gains, `upkeep +{plain(config.Upkeep)} a minute.`)
			table.insert(brief, `upkeep +{plain(config.Upkeep)}`)
		end
	end
	if #gains == 0 then
		return grade
	end
	for index, gain in gains do
		gains[index] = if index == 1 then gain else string.upper(string.sub(gain, 1, 1)) .. string.sub(gain, 2)
	end
	grade.Next = "Next: " .. table.concat(gains, " ")
	grade.Brief = if #brief > 0 then `Next: {table.concat(brief, ", ")}.` else nil
	return grade
end

function CityWords.HouseRank(building: Building): Rank
	return (PeopleConfig.Order[math.clamp(building.Level, 1, #PeopleConfig.Order)] or "Settlers") :: Rank
end

-- The castle --------------------------------------------------------------------------------------

export type Step = { Text: string, Done: boolean, Share: number? }
CityWords.CastleNames = { "A Keep", "A Hold", "A Fortress", "A Castle", "A Royal Castle" }

function CityWords.Castle(state: State): (string, { Step })
	local rules = TownConfig.Kingdom
	local keep, gate, towers = 0, false, 0
	for _, building in state.Buildings do
		if building.Progress >= 1 then
			if building.Kind == "Keep" then
				keep = math.max(keep, building.Level)
			end
			gate = gate or building.Kind == "Gatehouse"
			towers += if building.Kind == "Watchtower" then 1 else 0
		end
	end
	local castle, need = state.Castle, rules.CastleTowers
	local name = if castle.Rank < 1
		then (if keep > 0 then "A lonely Keep" else "No castle yet")
		else CityWords.CastleNames[math.min(castle.Rank, 5)]
	return name,
		{
			{ Text = "A Keep in the middle", Done = keep > 0 },
			{ Text = "A closed ring of walls", Done = castle.Walls >= 0.99, Share = castle.Walls },
			{ Text = "Water all around it: a moat", Done = castle.Moat >= 0.99, Share = castle.Moat },
			{
				Text = `A Gatehouse and {need} Watchtowers`,
				Done = gate and towers >= need,
				Share = ((if gate then 1 else 0) + math.min(towers, need)) / (1 + need),
			},
			{
				Text = `The Keep at level {rules.CastleKeepLevel}`,
				Done = keep >= rules.CastleKeepLevel,
				Share = math.min(1, keep / rules.CastleKeepLevel),
			},
		}
end

function CityWords.ShowsCastle(state: State): boolean
	return CityWords.Most(state) >= CityUiConfig.CastleFrom or CityWords.Has(state, "Keep")
end

-- Warnings ----------------------------------------------------------------------------------------

-- The one thing that is wrong and matters most, or nil. Small troubles are only shown on the building itself.
function CityWords.Warning(state: State): Warning?
	if state.Flood > TownConfig.FloodDamageAbove then
		return { Key = "Flood", Text = "The flood breaks homes! Get out of the rain!", Icon = "Drain" }
	end
	local needed = CityWords.Needed(state)
	if CityWords.People(state) >= 1 then
		if CityWords.IsLow(state, "Water", needed) then
			return {
				Key = "Water",
				Text = if CityWords.Has(state, "RainBarrel") and Unlocks.IsRegionOpen(state, "Fen")
					then "We're thirsty! Stand under a rain cloud."
					elseif CityWords.Has(state, "DripWell") then "We're thirsty! Another well would help."
					else "We're thirsty! Dig a drip well in.",
				Icon = "Water",
				Good = "Water",
			}
		end
		local mushrooms, fish = state.Goods.Mushrooms or 0, state.Goods.Fish or 0
		local more = if mushrooms >= fish then "Mushrooms" else "Fish"
		if CityWords.IsLow(state, more, { [more] = true }) then
			return {
				Key = "Food",
				Text = if CityWords.Has(state, "MushroomCellar")
					then "We're hungry! Another mushroom cellar?"
					else "We're hungry! Build a mushroom cellar.",
				Icon = "Mushrooms",
				Good = more,
			}
		end
	end
	local broken, brokenId, cut, cutId = 0, nil :: number?, 0, nil :: number?
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if building.Progress >= 1 and config and not config.Decor then
			if building.Health < TownConfig.BrokenBelow then
				broken += 1
				brokenId = brokenId or building.Id
			elseif building.Lacks == "Road" then
				cut += 1
				cutId = cutId or building.Id
			end
		end
	end
	if broken > 0 then
		return {
			Key = "Broken",
			Text = `{plural(broken, "building is", "buildings are")} broken. Repair!`,
			Icon = "Hammer",
			Building = brokenId,
		}
	elseif cut >= CityUiConfig.WarnCutOff then
		local first = if cutId then CityWords.Building(state, cutId) else nil
		local gap = if first then CityGap.Find(state, first) else nil
		return {
			Key = "Road",
			Text = if gap
				then `{plural(cut, "building is", "buildings are")} cut off. {CityGap.Brief(gap)}.`
				else `{plural(cut, "building has", "buildings have")} no way to {root(state)}.`,
			Icon = "Road",
			Building = cutId,
		}
	elseif state.Flood > 0.15 then
		return { Key = "Wet", Text = "Streets are flooding. Leave the rain for a bit.", Icon = "Drain" }
	end
	return nil
end

-- Requests ----------------------------------------------------------------------------------------

export type Goal = {
	Text: string,
	Counted: string?, -- "3 of 9"
	Share: number,
	Kind: string?, -- to be built
	Tool: Tool?, -- to be painted with
	Building: number?, -- to be looked at
	Grid: GridId?, -- where, if they said so or there is only one sensible place
	Cell: number?, -- a way to dig or draw to, or where stairs will stand
	Cells: { number }?, -- what has to be dug or drawn next for a way into a district; empty while it is being dug
	Way: string?, -- the same in a sentence
	Step: string?, -- which step of that way it is: another one means that the last is done
	Floor: GridId?, -- to be reached by new stairs
	Place: string?, -- in the world
	Page: ("Goods" | "People" | "Castle")?, -- of the kingdom sheet, when there is nothing to show in the world
	Sheet: Sheet?, -- the building's own sheet: that is where it is done
}

-- Buildings with a sheet of their own, which a tap on them opens. Battle Isle and the golem's shape in the book have no building.
export type Sheet = "Expeditions" | "Soldiers" | "Trade" | "Battle" | "Shape"
local SHEETS: { [string]: Sheet } = { WayfarersHall = "Expeditions", Barracks = "Soldiers", Market = "Trade" }

-- The sheet of a building that stands and works; a broken one shows its card, to be mended.
function CityWords.SheetOf(building: Building): Sheet?
	return if building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow then SHEETS[building.Kind] else nil
end

-- Whether the kingdom has a building whose sheet this is.
function CityWords.HasSheet(state: State, sheet: Sheet): boolean
	for _, building in state.Buildings do
		if CityWords.SheetOf(building) == sheet then
			return true
		end
	end
	return false
end

-- The way through the game -------------------------------------------------------------------------

export type PathStep = {
	Id: string,
	Name: string,
	Text: string,
	Icon: string,
	Open: boolean,
	Next: boolean, -- the first that is still shut
	Numbers: string, -- "12 of 18", or "52 people" for those further on
	Share: number,
}

-- Everything that opens, and a line above it: what is still shut first, in order, then what is open, the latest first.
function CityWords.Path(state: State): ({ PathStep }, string)
	local most = CityWords.Most(state)
	local coming, share = Unlocks.Next(state)
	local path: { PathStep } = {}
	local open: { PathStep } = {}
	for _, step in Unlocks.List do
		local isNext = step == coming
		local isOpen = Unlocks.IsOpen(state, step.Id)
		local line: PathStep = {
			Id = step.Id,
			Name = step.Name,
			Text = step.Text,
			Icon = step.Icon,
			Open = isOpen,
			Next = isNext,
			Numbers = if isNext then `{most} of {step.People}` else `{step.People} people`,
			Share = if isNext then share else 0,
		}
		if isOpen then
			table.insert(open, 1, line)
		else
			table.insert(path, line)
		end
	end
	table.move(open, 1, #open, #path + 1, path)
	if coming == nil then
		return path, "Everything is open. The whole world is yours!"
	end
	local need = math.max(1, coming.People - most)
	return path,
		`{need} more {if need == 1 then "person" else "people"} until {coming.Name} opens. Build houses to grow.`
end

-- How far it is to the next thing that opens; nil when everything is open.
function CityWords.Growth(state: State): number?
	local step, share = Unlocks.Next(state)
	return if step then share else nil
end

-- Whether a key for the Deep is any use yet.
function CityWords.ShowsDeep(state: State): boolean
	return Unlocks.IsOpen(state, "Deep")
end

local function firstGrid(state: State, fits: (GridId) -> boolean): GridId?
	for _, id in GRID_ORDER do
		if state.Open[id] and fits(id) then
			return id
		end
	end
	return nil
end

local function find(state: State, fits: (Building) -> boolean): Building?
	for _, building in state.Buildings do
		if fits(building) then
			return building
		end
	end
	return nil
end

-- The house whose people wait to go up a rank, or the one that is nearest to it.
function CityWords.Riser(state: State, level: number?): Building?
	local best: Building? = nil
	for _, building in state.Buildings do
		if
			building.Kind == "House"
			and building.Progress >= 1
			and building.Level < 4
			and (level == nil or building.Level == level)
			and (best == nil or (building.Rise or 0) > (best.Rise or 0))
		then
			best = building
		end
	end
	return best
end

-- The wonder to build next: of those that aren't there yet, the one their way of living has come closest to.
local function nextWonder(state: State): string?
	local best: string?, most = nil, -1
	for _, kind in KIND_ORDER do
		if CityConfig[kind].Culture and not CityWords.Has(state, kind) then
			local near = CityWords.Wonder(state, kind) + (if CityWords.Blocked(state, kind) == nil then 1 else 0)
			if near > most then
				best, most = kind, near
			end
		end
	end
	return best
end

-- What the people ask for, and where "Show me" leads. `config` is the entry of KingdomRequestConfig.
function CityWords.Goal(state: State, config: any): Goal?
	local request = state.Request
	if request == nil or config == nil then
		return nil
	end
	local first, second = string.match(config.Goal, "^(%w+):?(%w*)$")
	local verb, what = first or "", second or ""
	local grid: GridId? = config.Grid
	if grid and (GridConfig.Grids[grid] == nil or not state.Open[grid]) then
		grid = nil
	end
	local kind: string?, tool: Tool?, building: Building?, cell: number? = nil, nil, nil, nil
	local page: ("Goods" | "People" | "Castle")? = nil
	local sheet: Sheet?, floor: GridId? = nil, nil
	local cells: { number }?, words: string?, step: string? = nil, nil, nil
	if verb == "Build" and CityConfig[what] then
		kind = what
	elseif verb == "People" then
		kind = "House"
	elseif verb == "Wonder" then
		kind = nextWonder(state)
	elseif verb == "Mark" then
		tool = "Dig"
	elseif verb == "Raised" and CityConfig[what] then
		for _, each in state.Buildings do
			if each.Kind == what and each.Progress >= 1 and (building == nil or each.Level > building.Level) then
				building = each
			end
		end
		if building == nil then
			kind = what
		end
	elseif verb == "Rose" or verb == "Rank" then
		local level = (table.find(PeopleConfig.Order, what) or 2) - 1
		building = CityWords.Riser(state, level) or CityWords.Riser(state)
		page = "People"
	elseif verb == "Join" then
		-- One step at a time, from where people can walk now: a tunnel, then a road, or a square that was left out
		local gap = if GridConfig.Grids[what :: GridId] then CityGap.Way(state, what :: GridId) else nil
		if gap then
			grid, tool, cell = gap.Grid, gap.Tool, gap.Cells[#gap.Cells]
			local marked = if gap.Tool == "Dig" then CityLand.Set(state, gap.Grid) else {}
			local left: { number } = {}
			for _, each in gap.Cells do
				if not marked[each] then
					table.insert(left, each)
				end
			end
			cells, words = left, CityGap.WayWords(gap, #left)
			step = `{gap.Grid} {gap.Tool} {gap.Next}`
		elseif grid then
			tool = if CityWords.IsRock(grid) then "Dig" else "Road"
		end
	elseif verb == "Storey" then
		-- With the brush for ceilings in hand they are shown in colours: that is what is missing most of the time
		tool = "Raise"
		if GridConfig.Grids[what :: GridId] then
			floor = what :: GridId
			cell = select(2, KingdomSim.LowForStorey(state, what :: GridId))
		end
	elseif verb == "Walls" or verb == "Moat" or verb == "Keep" then
		building = find(state, function(each)
			return each.Kind == "Keep"
		end)
		page = "Castle"
		if building and verb ~= "Keep" then
			grid, tool, building = building.Grid, if verb == "Walls" then "Wall" else "Water", nil
		end
	elseif verb == "Castle" then
		page = "Castle"
	elseif verb == "Sent" or verb == "Army" then
		local wanted = if verb == "Sent" then "WayfarersHall" else "Barracks"
		building = find(state, function(each)
			return each.Kind == wanted
		end)
		if building == nil then
			kind = wanted
		else
			sheet = CityWords.SheetOf(building)
		end
	elseif verb == "Traded" then
		sheet = "Trade"
	elseif verb == "Fought" then
		sheet = "Battle"
	elseif verb == "Packed" then
		sheet = "Shape"
	elseif (verb == "Have" or verb == "Gain") and config.Place == nil then
		page = "Goods"
	elseif verb and CityWords.ToolInfo[verb] then
		tool = verb :: Tool
	end
	if building then
		grid = building.Grid
	end
	if grid and kind and CityWords.PlaceReason(kind, grid) then
		grid = nil
	end
	if grid == nil and kind then
		local wanted = kind
		grid = firstGrid(state, function(id)
			return CityWords.PlaceReason(wanted, id) == nil
		end)
	elseif grid == nil and tool then
		local digs = tool == "Dig" or tool == "Fill"
		grid = firstGrid(state, function(id)
			return CityWords.IsRock(id) == digs
		end)
	end
	local amount = config.Amount or 1
	return {
		Text = config.Text,
		Counted = if amount > 1
				and verb ~= "Feel"
				and verb ~= "Friend"
				and verb ~= "Rest"
			then `{math.floor(request.Progress * amount + 0.01)} of {math.floor(amount)}`
			else nil,
		Share = math.clamp(request.Progress, 0, 1),
		Kind = kind,
		Tool = tool,
		Building = if building then building.Id else nil,
		Grid = grid,
		Cell = cell,
		Cells = cells,
		Way = words,
		Step = step,
		Floor = floor,
		Place = config.Place,
		Page = page,
		Sheet = sheet,
	}
end

-- Whether there is anything to show for it; for "hold still" and "run faster" there is not.
function CityWords.Leads(goal: Goal): boolean
	return (goal.Kind or goal.Tool or goal.Building or goal.Place or goal.Page or goal.Sheet) ~= nil
end

return CityWords
