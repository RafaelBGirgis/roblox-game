--!strict
-- What the map says about a region: what it is good for, the places found there, its deeds, its hamlet, its runes,
-- and whether it has its gold star. Words and numbers only, so it is checked without Roblox (tests/map_ui).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeedConfig = require(Shared.Config.DeedConfig)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local HamletConfig = require(Shared.Config.HamletConfig)
local HamletRules = require(Shared.HamletRules)
local Land = require(Shared.World.Land)
local MomentConfig = require(Shared.Config.MomentConfig)
local MomentRules = require(Shared.MomentRules)
local RegionConfig = require(Shared.Config.RegionConfig)
local RuneConfig = require(Shared.Config.RuneConfig)
local Unlocks = require(Shared.Unlocks)
local WorldConfig = require(Shared.Config.WorldConfig)

local MapGuide = {}

-- What this player's machine has seen of the deeds since joining: DeedService keeps its waits for as long as that.
export type Deeds = { Going: string?, Until: { [string]: number } }
export type Moment = {
	Region: string,
	Name: string,
	Running: boolean,
	Seconds: number, -- left of it, or until it begins
}

local STAGES = { "a camp", "a few homes", "a village", "a small town" } -- stage 0 first
local LETTER = 0.54 -- of the text's size: how wide a letter is, on average and a little more
local LINE = 0.98 -- of the text's size: how high a line is

MapGuide.Regions = DeedConfig.Regions :: { string }

local function byOrder(a: string, b: string): boolean
	return DiscoveryConfig[a].Order < DiscoveryConfig[b].Order
end

local places: { [string]: { string } } = {}
local runes: { [string]: { string } } = {}
for id, place in DiscoveryConfig do
	local list = if place.Deed then runes else places
	list[place.Region] = list[place.Region] or {}
	table.insert(list[place.Region], id)
end
for _, list in places do
	table.sort(list, byOrder)
end

local goods: { [string]: { string } } = {}
for _, gather in WorldConfig.Gathers do
	local region = Land.RegionAt(gather.At.X, gather.At.Z)
	local good = GoodsConfig[gather.Good]
	if region and good then
		goods[region] = goods[region] or {}
		if not table.find(goods[region], string.lower(good.Name)) then
			table.insert(goods[region], string.lower(good.Name))
		end
	end
end

local deeds: { [string]: { DeedConfig.Deed } } = {}
for _, deed in DeedConfig.List do
	local region = DeedConfig.RegionOf[deed.Id]
	deeds[region] = deeds[region] or {}
	table.insert(deeds[region], deed)
end

-- "wood, ore and gems"
local function listed(words: { string }): string
	if #words <= 1 then
		return words[1] or ""
	end
	return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

local function isFound(state: any, id: string): boolean
	local found: any = if type(state) == "table" then state.Discoveries else nil
	return type(found) == "table" and found[id] == true
end

local function helped(state: any): { [string]: number }?
	local counts: any = if type(state) == "table" then state.Helped else nil
	return if type(counts) == "table" then counts :: { [string]: number } else nil
end

-- The places to find in a region, its waystone too; no runes.
function MapGuide.Places(region: string): { string }
	return places[region] or {}
end

function MapGuide.DeedsOf(region: string): { DeedConfig.Deed }
	return deeds[region] or {}
end

-- How many of them are found, and how many there are.
function MapGuide.Found(state: any, region: string): (number, number)
	local found = 0
	for _, id in MapGuide.Places(region) do
		if isFound(state, id) then
			found += 1
		end
	end
	return found, #MapGuide.Places(region)
end

function MapGuide.Stage(state: any, region: string): number
	return HamletRules.StageOf(helped(state), region)
end

-- A gold star: every place found, and the hamlet a small town.
function MapGuide.HasStar(state: any, region: string): boolean
	local found, all = MapGuide.Found(state, region)
	return all > 0 and found == all and MapGuide.Stage(state, region) >= HamletRules.TopStage
end

function MapGuide.Stars(state: any): (number, number)
	local stars = 0
	for _, region in MapGuide.Regions do
		if MapGuide.HasStar(state, region) then
			stars += 1
		end
	end
	return stars, #MapGuide.Regions
end

-- "28 herbs and 10 clay"
function MapGuide.Pay(deed: DeedConfig.Deed, times: number): string
	local keys: { string } = {}
	for key in deed.Reward do
		table.insert(keys, key)
	end
	table.sort(keys, function(a: string, b: string): boolean
		return if deed.Reward[a] ~= deed.Reward[b] then deed.Reward[a] > deed.Reward[b] else a < b
	end)
	local words: { string } = {}
	for _, key in keys do
		local good = GoodsConfig[key]
		table.insert(words, `{deed.Reward[key] * times} {string.lower(if good then good.Name else key)}`)
	end
	return listed(words)
end

local function minutes(seconds: number): string
	return if seconds < 90 then `{math.max(1, math.ceil(seconds))} s` else `{math.ceil(seconds / 60)} min`
end

-- Whether it can be done now, as far as this machine knows.
function MapGuide.Ready(deed: DeedConfig.Deed, seen: Deeds, now: number): string
	local wait = (seen.Until[deed.Id] or 0) - now
	if seen.Going == deed.Id then
		return "You are at it now."
	elseif wait > 0 then
		return `Again in {minutes(wait)}.`
	elseif deed.Steps[1].NightOnly then
		return "Begins only at night."
	end
	return "Can be done now."
end

-- The moment that is on, or the next one. `now` is what MomentRules.At gives (or MomentController.Now).
function MapGuide.Moment(now: any): Moment?
	if type(now) ~= "table" then
		return nil
	end
	local on: any, after: any = now.Moment, now.Next
	local regions = RegionConfig.Regions :: { [string]: RegionConfig.Region }
	if type(on) == "table" and type(on.Region) == "string" and regions[on.Region] then
		return { Region = on.Region, Name = tostring(on.Name), Running = true, Seconds = tonumber(now.Left) or 0 }
	elseif type(after) == "table" and type(after.Region) == "string" and regions[after.Region] then
		return {
			Region = after.Region,
			Name = tostring(after.Name),
			Running = false,
			Seconds = tonumber(now.NextIn) or 0,
		}
	end
	return nil
end

function MapGuide.MomentText(moment: Moment): string
	local name = RegionConfig.Regions[moment.Region :: RegionConfig.RegionId].Name
	if moment.Running then
		local pay = MomentRules.Times(MomentConfig.Reward)
		return `Now: {moment.Name}, {name}. Deeds there pay {pay} for {MomentRules.Clock(moment.Seconds)}.`
	end
	return `Next: {moment.Name}, {name}, in {MomentRules.Clock(moment.Seconds)}.`
end

-- For a line with little room; only while it is on.
function MapGuide.MomentShort(moment: Moment): string
	local name = RegionConfig.Regions[moment.Region :: RegionConfig.RegionId].Name
	return `Now: {moment.Name}, {name}, {MomentRules.Clock(moment.Seconds)}`
end

function MapGuide.DeedText(deed: DeedConfig.Deed, seen: Deeds, now: number, moment: Moment?): string
	local region = DeedConfig.RegionOf[deed.Id]
	local double = moment ~= nil and moment.Running and moment.Region == region
	local pay = MapGuide.Pay(deed, if double then MomentConfig.Reward else 1)
	return `Pays {pay}{if double then " (double now)" else ""}. {MapGuide.Ready(deed, seen, now)}`
end

-- Everything about a region, in pieces that stay together on a page.
function MapGuide.Pieces(region: string, state: any, seen: Deeds, now: number, moment: Moment?): { string }
	local pieces: { string } = {}
	local hamlet = (HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet })[region]
	local found, all = MapGuide.Found(state, region)
	local stage = MapGuide.Stage(state, region)
	local done = HamletRules.Deeds(helped(state), region)

	local first: { string } = {}
	local step = Unlocks.OfRegion(region)
	local shut = step ~= nil and type(state) == "table" and not Unlocks.IsOpen(state, step.Id)
	if step and shut then
		table.insert(first, `Under the mist until {step.People} people live on you.`)
	end
	if MapGuide.HasStar(state, region) then
		table.insert(first, "Gold star! All found, all grown.")
	end
	if moment and moment.Running and moment.Region == region then
		table.insert(first, `{moment.Name}: deeds pay double for {MomentRules.Clock(moment.Seconds)}.`)
	end
	local good = goods[region]
	table.insert(first, if good then `Good for {listed(good)}.` else "Nothing to gather by hand here.")
	table.insert(first, `Places found: {found} of {all}.`)
	if hamlet then
		local left = HamletRules.Left(done)
		table.insert(
			first,
			if left > 0
				then `{hamlet.Name} is {STAGES[stage + 1]}. {left} more {if left == 1 then "deed" else "deeds"} here and it grows.`
				else `{hamlet.Name} is {STAGES[stage + 1]}, as big as it gets.`
		)
	end
	table.insert(pieces, table.concat(first, "\n"))

	local names: { string } = {}
	for _, id in MapGuide.Places(region) do
		if isFound(state, id) then
			table.insert(names, DiscoveryConfig[id].Name)
		end
	end
	if #names > 0 then
		table.insert(pieces, `Found: {listed(names)}.`)
	end
	for _, id in MapGuide.Places(region) do
		if not isFound(state, id) then
			table.insert(pieces, `Not found yet: {DiscoveryConfig[id].Hint}`)
		end
	end

	for _, deed in MapGuide.DeedsOf(region) do
		table.insert(
			pieces,
			`Deed, {deed.Name}: {if shut then deed.Hint else MapGuide.DeedText(deed, seen, now, moment)}`
		)
	end

	if hamlet and stage < HamletRules.TopStage then
		local share = math.round(HamletConfig.GatherPerStage * 100)
		table.insert(pieces, `Each time {hamlet.Name} grows, you gather {share}% more by hand here.`)
	end
	if not MapGuide.HasStar(state, region) and hamlet then
		table.insert(
			pieces,
			`Gold star: find every place here and make {hamlet.Name} {STAGES[HamletRules.TopStage + 1]}.`
		)
	end

	local list: { RuneConfig.Rune } = {}
	for _, rune in RuneConfig :: { [string]: RuneConfig.Rune } do
		local place = DiscoveryConfig[rune.Discovery]
		if place and place.Region == region then
			table.insert(list, rune)
		end
	end
	table.sort(list, function(a: RuneConfig.Rune, b: RuneConfig.Rune): boolean
		return a.Order < b.Order
	end)
	for _, rune in list do
		if isFound(state, rune.Discovery) then
			table.insert(pieces, `{rune.Name}: yours. {if rune.Ready then rune.Text else ""}`)
		else
			local from = ""
			for _, deed in MapGuide.DeedsOf(region) do
				if deed.Rune and RuneConfig[deed.Rune] == rune then
					from = ` Do the deed {deed.Name}.`
				end
			end
			table.insert(pieces, `{rune.Name}: not yours yet.{from}`)
		end
	end
	return pieces
end

-- The text as the lines it takes in a box this wide: words are not cut, so a little more than its letters.
function MapGuide.Wrap(text: string, width: number, size: number): { string }
	local most = math.max(8, math.floor(width / (size * LETTER)))
	local lines: { string } = {}
	for _, line in string.split(text, "\n") do
		local now = ""
		for _, word in string.split(line, " ") do
			if now ~= "" and #now + 1 + #word > most then
				table.insert(lines, now)
				now = ""
			end
			now = if now == "" then word else now .. " " .. word
			while #now > most do -- a word longer than a line
				table.insert(lines, string.sub(now, 1, most))
				now = string.sub(now, most + 1)
			end
		end
		table.insert(lines, now)
	end
	return lines
end

function MapGuide.Lines(text: string, width: number, size: number): number
	return #MapGuide.Wrap(text, width, size)
end

-- Pieces put on as few pages as they fit on, in their order. A piece too long for one page goes on over the next.
function MapGuide.Pages(pieces: { string }, width: number, height: number, size: number): { string }
	local room = math.max(2, math.floor(height / (size * LINE)))
	local pages: { string } = {}
	local page: { string } = {}
	local used = 0
	local function turn()
		if used > 0 then
			table.insert(pages, table.concat(page, "\n"))
			page, used = {}, 0
		end
	end
	for _, piece in pieces do
		local lines = MapGuide.Wrap(piece, width, size)
		if #lines <= room then
			if used + #lines > room then
				turn()
			end
			table.insert(page, piece)
			used += #lines
		else
			turn()
			for from = 1, #lines, room do
				local to = math.min(#lines, from + room - 1)
				table.insert(page, table.concat(lines, " ", from, to))
				used = to - from + 1
				if to < #lines then
					turn()
				end
			end
		end
	end
	turn()
	return pages
end

return MapGuide
