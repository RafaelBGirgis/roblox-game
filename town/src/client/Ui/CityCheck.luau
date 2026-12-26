--!strict
-- Seeing whether a town works: a sign for every building of a district with its three worst kinds of problems (check mode), and
-- what a place is worth before anything stands there: the homes a service would reach, the services that would reach a
-- house. The rules answer (CityRules.Cover and Around); here it is put into words, and asked no more often than
-- CityUiConfig.CoverEvery.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local TownConfig = require(Shared.Config.TownConfig)

local CityMarks = require(script.Parent.CityMarks)
local CityRules = require(script.Parent.CityRules)
local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId

export type Sign = { Building: Building, Look: CityMarks.Look, Icon: string? }
-- `Ids`: all the buildings with this same trouble, the worst first; `Id` is the first of them
export type Problem = {
	Id: number,
	Name: string, -- "House", or "3 Houses"
	Text: string,
	Icon: string,
	Look: CityMarks.Look,
	Ids: { number }?,
}
export type Service = { Id: string, Name: string, Icon: string, On: boolean }
export type Report = { Signs: { Sign }, Problems: { Problem }, Text: string }
type Found = { Problem: Problem, Weight: number, Work: number }

local CityCheck = {}

local BRIEF: { [string]: { Text: string, Icon: string } } = {
	Workers = { Text = "No workers", Icon = "Person" },
	Weather = { Text = "Bad weather", Icon = "Outside" },
	Room = { Text = "Stores full", Icon = "Chest" },
	Food = { Text = "Needs food", Icon = "Mushrooms" },
	Coins = { Text = "No coins", Icon = "Coins" },
	Mood = { Text = "Unhappy", Icon = "People" },
	Shore = { Text = "Needs water", Icon = "Water" },
}

local function plural(count: number, one: string, many: string): string
	return if count == 1 then `1 {one}` else `{count} {many}`
end

-- "3 Houses", "2 Bakeries", "2 Barracks".
function CityCheck.Many(name: string, count: number): string
	if count == 1 then
		return name
	end
	local ending = string.sub(name, -2)
	local many = if string.sub(name, -1) == "s"
		then name
		elseif ending == "ch" or ending == "sh" or string.sub(name, -1) == "x" then name .. "es"
		elseif string.match(name, "[^aeiou]y$") then string.sub(name, 1, -2) .. "ies"
		else name .. "s"
	return `{count} {many}`
end

-- The building a key of the line of problems leads to: the first of them, and pressed again the next one, round and
-- round. `last` is where it led before.
function CityCheck.Next(problem: Problem, last: number?): number
	local ids = problem.Ids
	local index = if ids and last then table.find(ids, last) else nil
	return if ids and index then ids[index % #ids + 1] else problem.Id
end

-- How one building does: its sign, how bad that is (0 = nothing wrong), and a few words for a key.
function CityCheck.Grade(building: Building): (CityMarks.Look, number, string, string)
	local config, lacks = CityConfig[building.Kind], building.Lacks
	if building.Progress < 1 then
		return "Site", 0, "Being built", "Hammer"
	elseif building.Health < TownConfig.BrokenBelow or lacks == "Repair" then
		return "Broken", 6, "Broken", "Alert"
	elseif lacks == nil or config.Decor then
		return "Fine", 0, "All is well", "Check"
	end
	local still = building.Work <= 0.01
	if lacks == "Road" then
		local cave = CityWords.IsCave(building.Grid)
		return "Stopped", 5, if cave then "No tunnel" else "No road", if cave then "Tunnel" else "Road"
	elseif GoodsConfig[lacks] then
		local name = string.lower(GoodsConfig[lacks].Name)
		return "Waiting", if still then 3 else 1, `Needs {name}`, if Icons.Exists(lacks) then lacks else "Alert"
	end
	local brief = BRIEF[lacks] or { Text = "Something is missing", Icon = "Alert" }
	if lacks == "Food" then
		return "Waiting", if still then 3 else 1, brief.Text, brief.Icon
	end
	return if still then "Stopped" else "Slow", if still then 4 else 2, brief.Text, brief.Icon
end

-- Every building of a district with its sign, the worst problems first in a line, and all of it in a sentence.
function CityCheck.Report(state: State, grid: GridId): Report
	local signs: { Sign } = {}
	local found: { Found } = {}
	local counts: { [string]: number } = {}
	local warning = CityWords.Warning(state)
	for _, building in state.Buildings do
		if building.Grid ~= grid or building.Id <= 0 then
			continue
		end
		local look, weight, text, icon = CityCheck.Grade(building)
		table.insert(signs, { Building = building, Look = look, Icon = icon })
		counts[look] = (counts[look] or 0) + 1
		if weight > 0 then
			-- What the whole kingdom is warned about comes first
			local loud = warning ~= nil and warning.Building == building.Id
			table.insert(found, {
				Problem = {
					Id = building.Id,
					Name = CityConfig[building.Kind].Name,
					Text = text,
					Icon = icon,
					Look = look,
				},
				Weight = weight + (if loud then 10 else 0),
				Work = building.Work,
			})
		end
	end
	table.sort(found, function(a: Found, b: Found): boolean
		if a.Weight ~= b.Weight then
			return a.Weight > b.Weight
		elseif a.Work ~= b.Work then
			return a.Work < b.Work
		end
		return a.Problem.Id < b.Problem.Id
	end)
	-- The same trouble at several buildings of a kind is one problem: the line shows different ones
	local problems: { Problem } = {}
	local known: { [string]: Problem } = {}
	for _, entry in found do
		local problem = entry.Problem
		local key = `{problem.Name}|{problem.Text}`
		local same = known[key]
		if same and same.Ids then
			table.insert(same.Ids, problem.Id)
		elseif #problems < CityUiConfig.ProblemsShown then
			problem.Ids = { problem.Id }
			known[key] = problem
			table.insert(problems, problem)
		end
	end
	for _, problem in problems do
		problem.Name = CityCheck.Many(problem.Name, if problem.Ids then #problem.Ids else 1)
	end
	local parts: { string } = {}
	for _, info in
		{
			{ "Fine", "fine", "fine" },
			{ "Slow", "slow", "slow" },
			{ "Waiting", "waits for goods", "wait for goods" },
			{ "Stopped", "stands still", "stand still" },
			{ "Broken", "broken", "broken" },
			{ "Site", "being built", "being built" },
		}
	do
		local count = counts[info[1]] or 0
		if count > 0 then
			table.insert(parts, plural(count, info[2], info[3]))
		end
	end
	local text = if #signs == 0
		then "Nothing stands here yet."
		elseif #found == 0 then `All is well here: {table.concat(parts, ", ")}.`
		else `{table.concat(parts, ", ")}.`
	text = string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	return { Signs = signs, Problems = problems, Text = text }
end

-- "Reaches 8 homes, 5 of them new."
function CityCheck.ReachText(cover: CityRules.Cover): string
	local homes = #cover.Homes
	if homes == 0 then
		return "Reaches no homes from here."
	elseif cover.Fresh <= 0 then
		return `Reaches {plural(homes, "home", "homes")}.`
	elseif cover.Fresh >= homes then
		return if homes == 1 then "Reaches 1 home, and it is new." else `Reaches {homes} homes, all of them new.`
	end
	return `Reaches {homes} homes, {cover.Fresh} of them new.`
end

-- The services there are by now, and which of them reach a house: `around` as CityRules.Around answers.
function CityCheck.Services(state: State, around: { [string]: boolean }): { Service }
	local most = CityWords.Most(state)
	local list: { Service } = {}
	local seen: { [string]: boolean } = {}
	for _, kind in CityWords.KindOrder do
		local config = CityConfig[kind]
		local serves = config.Serves
		if serves and config.Range and config.People <= most and not seen[serves] then
			seen[serves] = true
			local name, icon = CityWords.Service(serves)
			table.insert(list, { Id = serves, Name = name, Icon = icon, On = around[serves] == true })
		end
	end
	return list
end

-- Asks the rules what a place is worth, and not too often: while the thing in hand moves from cell to cell the last
-- answer stands for a moment.
function CityCheck.new()
	local check = {}
	local askedAt = -math.huge
	local coverFor, cover = "", nil :: CityRules.Cover?
	local aroundFor, around = "", nil :: { [string]: boolean }?
	local stale = { Cover = true, Around = true }
	check.Asked = 0 -- how often the rules were asked, for the tests

	-- The kingdom changed: the next answer is asked for anew.
	function check.Forget()
		stale.Cover, stale.Around = true, true
	end

	local function may(what: "Cover" | "Around", key: string, last: string, time: number): boolean
		if key == last and not stale[what] then
			return false
		elseif time - askedAt < CityUiConfig.CoverEvery then
			return false
		end
		askedAt, stale[what] = time, false
		check.Asked += 1
		return true
	end

	-- Returns the answer and whether it is a new one.
	function check.Cover(
		state: State,
		kind: string,
		grid: GridId,
		plot: number,
		turn: number,
		time: number,
		moving: number? -- the building in the hand, when it is moved
	): (CityRules.Cover?, boolean)
		local key = `{kind} {grid} {plot} {turn} {moving}`
		if may("Cover", key, coverFor, time) then
			coverFor, cover = key, CityRules.Cover(state, kind, grid, plot, turn, moving)
			return cover, true
		end
		return cover, false
	end

	function check.Around(
		state: State,
		grid: GridId,
		plot: number,
		turn: number,
		time: number
	): ({ [string]: boolean }?, boolean)
		local key = `{grid} {plot} {turn}`
		if may("Around", key, aroundFor, time) then
			aroundFor, around = key, CityRules.Around(state, grid, plot, turn)
			return around, true
		end
		return around, false
	end

	-- Nothing is in hand any more.
	function check.Drop()
		coverFor, cover, aroundFor, around = "", nil, "", nil
	end

	return check
end

return CityCheck
