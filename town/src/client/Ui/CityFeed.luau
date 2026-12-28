--!strict
-- From the kingdom's state to what the screens draw: cards, the thing in hand, a stroke, a building, the map, the sheet.
-- Pure; CityController and HudController pass the results on to the views.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Core = require(Shared.Sim.Kingdom.Core)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local MassConfig = require(Shared.Config.MassConfig)
local PeopleConfig = require(Shared.Config.PeopleConfig)
local TownConfig = require(Shared.Config.TownConfig)

local CityBuildView = require(script.Parent.CityBuildView)
local CityFloors = require(script.Parent.CityFloors)
local CitySheet = require(script.Parent.CitySheet)
local CityWords = require(script.Parent.CityWords)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId

local CityFeed = {}

function CityFeed.Card(state: State, kind: string, grid: GridId, wanted: string?): CityBuildView.Card
	local config = CityConfig[kind]
	local locked = CityWords.Most(state) < config.People
	local elsewhere = CityWords.PlaceReason(kind, grid)
	local wonder = CityWords.Wonder(state, kind)
	local text = config.Description
	if kind == "House" then
		text = `A home for {PeopleConfig.Ranks.Settlers.PerHouse}. It rises when they have all they need.`
	end
	return {
		Kind = kind,
		Name = config.Name,
		Text = text,
		Flow = CityWords.Flow(kind),
		Workers = CityWords.WorkerText(kind),
		Cost = CityWords.KindCost(state, kind),
		Reason = if locked
			then `Opens at {config.People} people`
			else CityWords.Blocked(state, kind) or (if elsewhere
				then (if config.Place == "Cave"
					then "Stands inside you. Tap to go there."
					else "Stands in the open. Tap to go there.")
				else nil),
		Locked = locked,
		Elsewhere = elsewhere ~= nil,
		Wanted = kind == wanted,
		Progress = if not locked and wonder < 1 then wonder else nil,
	}
end

function CityFeed.Cards(state: State, group: CityWords.Group, grid: GridId, wanted: string?): { CityBuildView.Card }
	local cards = {}
	for _, kind in CityWords.Kinds(state, group, grid) do
		local card = CityFeed.Card(state, kind, grid, wanted)
		if card.Wanted then
			table.insert(cards, 1, card)
		else
			table.insert(cards, card)
		end
	end
	return cards
end

-- The people's request as the slim line of the city view shows it: a picture, and what it is in two or three words.
-- `Kind` is a building's, for a picture of its model; else the name of an icon.
function CityFeed.Asked(state: State, goal: CityWords.Goal): CityBuildView.Asked
	local kind, tool = goal.Kind, goal.Tool
	local building = if goal.Building then CityWords.Building(state, goal.Building) else nil
	if building and goal.Sheet then
		local wanted = if goal.Sheet == "Soldiers" then "soldiers" else "a trip"
		return { Kind = building.Kind, Icon = "People", Text = `Wanted: {wanted}` }
	elseif building then
		return { Kind = building.Kind, Icon = "Up", Text = `Wanted: a better {CityConfig[building.Kind].Name}` }
	elseif kind then
		return { Kind = kind, Icon = "House", Text = `Wanted: {CityConfig[kind].Name}` }
	elseif goal.Floor then
		return { Icon = "Up", Text = "Wanted: Stairs" }
	elseif tool then
		local info = CityWords.ToolInfo[tool]
		if goal.Way then
			local left = if goal.Cells then #goal.Cells else 0
			return { Icon = info.Icon, Text = if left == 0 then "Being dug" else `{info.Name}: {left} more` }
		end
		return { Icon = info.Icon, Text = `Wanted: {info.Name}` }
	end
	local icon = if goal.Page == "Goods" then "Chest" elseif goal.Page == "Castle" then "Wonder" else "People"
	return { Icon = icon, Text = goal.Text }
end

-- What a stroke is about. `cells` is how many were painted in it so far.
function CityFeed.Paint(
	state: State,
	tool: KingdomTypes.Tool,
	cells: number,
	problem: string?,
	touch: boolean,
	brush: CityBuildView.Brush,
	round: boolean?, -- the free brush of a cavern
	grid: KingdomTypes.GridId?
): CityBuildView.Paint
	local info = CityWords.ToolInfo[tool]
	local each = KingdomSim.PaintCost(tool, grid)
	local storey = grid ~= nil and CityFloors.IsStorey(grid)
	return {
		Tool = tool,
		Title = info.Name,
		Text = if storey then CityWords.StoreyText[tool] or info.Text else info.Text,
		Now = if cells > 0 then CityWords.Stroke(tool, cells) else nil,
		Cost = CityWords.Cost(state, CityWords.StrokeCost(each, math.max(1, cells)), 0),
		Problem = problem,
		Tip = if touch
			then "Two fingers move and zoom the view."
			else "Scroll to zoom. The right button or W A S D move the view.",
		Brush = brush,
		Digging = if tool == "Dig"
				or tool == "Raise"
				or tool == "Unmark"
			then CityWords.Digging(state)
			elseif storey and grid then CityWords.Laying(state, grid)
			else nil,
		Round = round,
	}
end

local function inspectText(state: State, building: Building): string
	local config = CityConfig[building.Kind]
	if building.Kind == "House" then
		return "Everybody here has what they need."
	elseif config.Serves then
		local homes = 0
		for id in Grid.Near(state, building.Id, (config.Range or 0) * Core.Worth(building)) do
			local near = CityWords.Building(state, id)
			homes += if near and near.Kind == "House" then 1 else 0
		end
		return `{config.Description} {if homes == 1 then "1 home" else `{homes} homes`} in reach, along the dots.`
	elseif building.Health < 0.7 then
		return "A bit cracked. " .. config.Description
	elseif config.Stock then
		return `Room for up to {math.floor(config.Stock * Core.Worth(building))} more of every good.`
	elseif building.Kind == "Keep" then
		return `Castle rank {state.Castle.Rank}. {config.Description}`
	end
	return config.Description
end

function CityFeed.Inspect(state: State, building: Building, repairWood: number?, sure: boolean): CityBuildView.Inspect
	local config = CityConfig[building.Kind]
	local broken = building.Progress >= 1 and building.Health < TownConfig.BrokenBelow
	local lacks = CityWords.Lacks(building, state)
	local rise = CityWords.Rise(state, building)
	local grade = CityWords.Grade(building)
	local repeats = false
	local title, work, share = config.Name, CityWords.Work(building), building.Work
	local needs: { CityWords.Need }? = nil
	if building.Progress < 1 then
		share = building.Progress
	elseif building.Kind == "House" then
		local rank = CityWords.HouseRank(building)
		title = `House of {PeopleConfig.Ranks[rank].Name}`
		local found = CityWords.NeedsOf(state, rank)
		-- Services reach some houses and not others
		local missing = KingdomSim.Missing(state, building.Id)
		for _, need in found do
			if need.Service then
				need.Met = if table.find(missing, need.Id) then 0 else 1
			end
		end
		needs = found
		local short = {}
		for _, need in found do
			if need.Met < 0.9 then
				table.insert(short, if need.Id == "Food" then "food" else string.lower(need.Name))
			end
		end
		if not broken then
			local met = #found - #short
			work, share = `{met} of {#found} needs met`, met / math.max(1, #found)
			if lacks == nil and #short > 0 then
				lacks = `They need more: {table.concat(short, ", ")}.`
				repeats = true
			end
		end
	elseif config.Workers <= 0 and config.Makes == nil and not broken then
		work, share = if lacks then "Not in use" else "All is well", if lacks then 0 else 1
	end
	return {
		Title = title,
		Work = work,
		Share = share,
		Broken = broken,
		Lacks = lacks,
		Text = inspectText(state, building),
		-- Standing still it says what it could do
		Flow = CityWords.Flow(
			building.Kind,
			if building.Progress < 1 or building.Work <= 0.01 then 1 else building.Work
		),
		Workers = CityWords.WorkerText(building.Kind),
		Needs = needs,
		Repair = if repairWood and repairWood > 0 then CityWords.Cost(state, { Wood = repairWood }, 0) else nil,
		Rise = if rise then { Can = rise.Can, Text = rise.Text, Cost = rise.Cost } else nil,
		Level = if grade then grade.Text else nil,
		Next = if grade then grade.Next else nil,
		NextBrief = if grade then grade.Brief else nil,
		Repeats = repeats,
		Remove = if sure then "Really?\nTap again" else "Remove",
		CanRemove = building.Id > 0,
		CanMove = building.Id > 0, -- free, and at any time: a site too
	}
end

-- What a full repair costs in wood, or nil when there is nothing worth repairing.
function CityFeed.RepairWood(state: State, building: Building): number?
	return if building.Health > 0.99 then nil else KingdomSim.RepairCost(state, building.Id)
end

-- The floors of a cave for the golem cut open: always at least its ground
local function floorsOf(state: State, id: GridId, here: GridId?): { CityFloors.Floor }
	local at: GridId = if here and CityFloors.Ground(here) == id then here else id
	local list = CityFloors.List(state, at)
	if CityFloors.IsShelf(id) and #list > 1 then
		-- The key with the name stands last and is the first shelf; the others go on from it
		table.sort(list, function(a: CityFloors.Floor, b: CityFloors.Floor)
			return a.Number > b.Number
		end)
	end
	if #list == 0 then
		local ground: CityFloors.Floor = { Id = id, Number = 1, Look = "Open", Text = "", Can = true }
		list = { ground }
	end
	for _, floor in list do
		if floor.Look == "Here" and floor.Id ~= here then
			floor.Look = "Open"
		elseif floor.Id == here then
			floor.Look = "Here"
		end
	end
	return list
end

function CityFeed.Places(state: State, goal: CityWords.Goal?, here: GridId?): { CityBuildView.Place }
	local alerts: { [string]: boolean } = {}
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if building.Progress >= 1 and not config.Decor then
			if building.Health < TownConfig.BrokenBelow or building.Lacks == "Road" then
				alerts[CityFloors.Ground(building.Grid)] = true
			end
		end
	end
	local list = {}
	for _, id in CityWords.GridOrder do
		local grid = GridConfig.Grids[id]
		if grid.Pack and not state.Open[id] then
			continue -- comes with the rock
		end
		table.insert(list, {
			Id = id :: string,
			Name = if grid.Pack then MassConfig.Parts[grid.Pack.Part].Shelves or grid.Name else grid.Name,
			Open = state.Open[id] == true,
			People = grid.People,
			Alert = alerts[id] == true,
			Wanted = goal ~= nil and goal.Grid ~= nil and CityFloors.Ground(goal.Grid) == id,
			Floors = floorsOf(state, id, here),
		})
	end
	return list
end

function CityFeed.Sheet(state: State): CitySheet.Data
	local name, steps = CityWords.Castle(state)
	local path, pathTip = CityWords.Path(state)
	return {
		Coins = state.Coins,
		CoinsPerMinute = state.CoinsPerMinute,
		Lines = CityWords.Ledger(state),
		Ranks = CityWords.Ranks(state),
		Tip = CityWords.PeopleTip(state),
		CastleName = name,
		CastleRank = state.Castle.Rank,
		CastleSteps = steps,
		ShowCastle = CityWords.ShowsCastle(state),
		Path = path,
		PathTip = pathTip,
	}
end

return CityFeed
