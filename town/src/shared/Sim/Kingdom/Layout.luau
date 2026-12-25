--!strict
-- What follows from where things stand: who is in reach of which service, who gets workers first, and the castle's ring.
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local Grid = require(script.Parent.Parent.Parent.Grid)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type Building = KingdomTypes.Building

local KINGDOM = TownConfig.Kingdom

local Layout = {}

-- Water and food first, then what homes need nearby, then all the rest in the order it was built.
local function priority(kind: string): number
	local config = CityConfig[kind]
	local good = if config.Makes then config.Makes.Good else nil
	if good == "Water" or good == "Mushrooms" or good == "Fish" then
		return 1
	elseif config.Serves == "Market" then
		return 2
	elseif good == "Wood" then
		return 3
	end
	return 4
end

-- How far a ring round the Keep is closed. `closes` says which cells people can't pass. Spreads from the Keep; if it gets
-- to the edge of the deck, the ring is open, and its share is that of the directions in which something stands.
local function ring(id: any, inside: { [number]: boolean }, middle: number, closes: { [number]: boolean }): number
	local columns = Grid.Of(id).Columns
	local rows = Grid.Of(id).Rows
	local start = Grid.Start(id)
	local seen = table.clone(inside)
	local queue: { number } = {}
	for cell in inside do
		table.insert(queue, cell)
	end
	local leaks = false
	local index = 1
	while index <= #queue and not leaks do
		local column, row = Grid.At(id, queue[index])
		index += 1
		for side = 1, 4 do
			local x = column + (if side == 1 then 1 elseif side == 2 then -1 else 0)
			local y = row + (if side == 3 then 1 elseif side == 4 then -1 else 0)
			local cell = (y - 1) * columns + x
			if x < 1 or x > columns or y < 1 or y > rows or string.sub(start, cell, cell) == "x" then
				leaks = true
			elseif not seen[cell] and not closes[cell] then
				seen[cell] = true
				table.insert(queue, cell)
			end
		end
	end
	if not leaks then
		return 1
	end
	local hits = 0
	local column, row = Grid.At(id, middle)
	for ray = 1, KINGDOM.CastleRays do
		local angle = ray / KINGDOM.CastleRays * math.pi * 2
		local dx, dy = math.cos(angle), math.sin(angle)
		for step = 2, (columns + rows) * 2 do
			local x, y = math.round(column + dx * step / 2), math.round(row + dy * step / 2)
			if x < 1 or x > columns or y < 1 or y > rows then
				break
			end
			if closes[(y - 1) * columns + x] then
				hits += 1
				break
			end
		end
	end
	return math.min(0.95, math.floor(hits / KINGDOM.CastleRays * 100) / 100)
end

-- Walls and Moat round the Keep, 0..1 each
local function castle(state: KingdomState): (number, number)
	local keep: Building? = nil
	for _, building in state.Buildings do
		if building.Kind == "Keep" and Core.Finished(building) then
			keep = building
		end
	end
	if keep == nil or Grid.Of(keep.Grid).Kind ~= "Deck" then
		return 0, 0
	end
	local id = keep.Grid
	local cells = state.Land[id].Cells
	local columns = Grid.Of(id).Columns
	local walls: { [number]: boolean } = {}
	local moat: { [number]: boolean } = {}
	for cell = 1, #cells do
		local character = string.sub(cells, cell, cell)
		if character == "#" then
			walls[cell] = true
		elseif character == "w" then
			moat[cell] = true
		end
	end
	for _, building in state.Buildings do
		if building.Grid == id and (building.Kind == "Gatehouse" or building.Kind == "Watchtower") then
			for _, cell in Grid.Footprint(id, building.Kind, building.Plot, building.Turn) do
				walls[cell] = true
			end
		end
	end
	-- Where a road goes through, with wall or water on both sides, stands an open gate or a bridge: the ring is closed there
	for cell = 1, #cells do
		if string.sub(cells, cell, cell) == "r" then
			local column = Grid.At(id, cell)
			for _, closed in { walls, moat } do
				local across = column > 1 and column < columns and closed[cell - 1] and closed[cell + 1]
				local along = closed[cell - columns] and closed[cell + columns]
				if across or along then
					closed[cell] = true
				end
			end
		end
	end
	local inside: { [number]: boolean } = {}
	for _, cell in Grid.Footprint(id, "Keep", keep.Plot, keep.Turn) do
		inside[cell] = true
	end
	return ring(id, inside, keep.Plot, walls), ring(id, inside, keep.Plot, moat)
end

-- Every house gets the list of services that reach it.
local function spread(state: KingdomState, layout: Core.Layout)
	local near: { [number]: { [string]: { Building } } } = {}
	for _, building in state.Buildings do
		if building.Kind == "House" then
			near[building.Id] = {}
		end
	end
	for _, building in state.Buildings do
		local serves = CityConfig[building.Kind].Serves
		local around = layout.Around[building.Id]
		if serves and around then
			for id in around do
				local home = near[id]
				if home then
					local list = home[serves] or {}
					home[serves] = list
					table.insert(list, building)
				end
			end
		end
	end
	layout.Near = near
end

-- Quick while nothing changed: Grid keeps what it found out, and gives the same table again.
function Layout.Of(state: KingdomState): Core.Layout
	local memory = Core.Memory(state)
	local reach = Grid.Reach(state)
	local kept = memory.Layout
	if kept and kept.Reach == reach then
		return kept
	end
	local crews: { Building } = {}
	local shore: { [number]: number } = {}
	local around: { [number]: { [number]: number } } = {}
	local stale: { Building } = {}
	local unseen: { [number]: number } = {}
	for _, building in state.Buildings do
		if CityConfig[building.Kind].Workers > 0 then
			table.insert(crews, building)
		end
	end
	table.sort(crews, function(a: Building, b: Building): boolean
		local first, second = priority(a.Kind), priority(b.Kind)
		return if first == second then a.Id < b.Id else first < second
	end)
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config.Serves and config.Range and reach[building.Id] then
			local before = if kept then kept.Around[building.Id] else nil
			if before then
				around[building.Id] = before
				-- Whoever waited already stays at the end, where the next look is taken from
				local waited = kept and table.find(kept.Stale, building)
				table.insert(stale, if waited then #stale + 1 else 1, building)
			else
				unseen[building.Id] = config.Range * Core.Worth(building)
			end
		end
		if config.Makes and config.Makes.From == "Water" then
			local wet = Grid.Beside(state, building.Grid, building.Kind, building.Plot, building.Turn, "w")
			shore[building.Id] = math.min(1, wet / KINGDOM.DockCells)
		end
	end
	for id, near in Grid.NearAll(state, unseen) do
		around[id] = near
	end
	local walls, moat = castle(state)
	local wallCells = 0
	for _, id in Grid.Ids do
		if Grid.Of(id).Kind == "Deck" then
			local _, count = string.gsub(state.Land[id].Cells, "#", "")
			wallCells += count
		end
	end
	local made: Core.Layout = {
		Reach = reach,
		Crews = crews,
		Near = {},
		Shore = shore,
		Around = around,
		Stale = stale,
		Walls = walls,
		WallCells = wallCells,
		Moat = moat,
	}
	spread(state, made)
	memory.Layout = made
	return made
end

-- Once a step: a few services look anew whom they reach, so that one stroke of road never holds up the server.
function Layout.Refresh(state: KingdomState)
	local layout = Layout.Of(state)
	if #layout.Stale == 0 then
		return
	end
	local ranges: { [number]: number } = {}
	for _ = 1, KINGDOM.LooksPerStep do
		local building = table.remove(layout.Stale)
		if building then
			ranges[building.Id] = (CityConfig[building.Kind].Range or 0) * Core.Worth(building)
		end
	end
	for id, near in Grid.NearAll(state, ranges) do
		layout.Around[id] = near
	end
	spread(state, layout)
end

-- For what Grid does not look at, such as a Keep that was just finished
function Layout.Forget(state: KingdomState)
	Core.Memory(state).Layout = nil
end

-- A building was put somewhere else. Grid sees that by itself, but whom each service reached is kept here until the
-- service looks again, a few of them a step: so the one that moved is looked up at once, from where it stands now. Nothing
-- is forgotten that is still true, because looking everything up again takes far too long for a full town.
function Layout.Moved(state: KingdomState, moved: Building)
	local kept = Core.Memory(state).Layout
	if kept == nil then
		return
	end
	kept.Around[moved.Id] = nil -- a service that moved is new to Layout.Of, which looks for it then
	local far = -1
	for _, building in state.Buildings do
		if kept.Around[building.Id] then
			far = math.max(far, (CityConfig[building.Kind].Range or 0) * Core.Worth(building))
		end
	end
	if far < 0 then
		return
	end
	local near = Grid.NearFrom(state, moved.Grid, moved.Kind, moved.Plot, moved.Turn, far)
	for _, building in state.Buildings do
		local reached = kept.Around[building.Id]
		if reached then
			local steps = near[building.Id]
			local range = (CityConfig[building.Kind].Range or 0) * Core.Worth(building)
			-- As far as Grid.Near looks: whole steps, and the last one begun counts
			local now = if steps and steps <= math.ceil(range) then steps else nil
			if reached[moved.Id] ~= now then
				local changed = table.clone(reached) -- what Grid gave is frozen
				changed[moved.Id] = now
				kept.Around[building.Id] = changed
			end
		end
	end
end

-- The castle now: a rank for the Keep, closed walls, a closed moat, a gate with towers, and a tall Keep.
function Layout.Castle(state: KingdomState): { Rank: number, Walls: number, Moat: number }
	local layout = Layout.Of(state)
	local level, gates, towers = 0, 0, 0
	local home: string? = nil
	for _, building in state.Buildings do
		if building.Kind == "Keep" and Core.Standing(building) then
			level, home = building.Level, building.Grid
		end
	end
	for _, building in state.Buildings do
		if building.Grid == home and Core.Standing(building) then
			gates += if building.Kind == "Gatehouse" then 1 else 0
			towers += if building.Kind == "Watchtower" then 1 else 0
		end
	end
	local rank = 0
	if level > 0 then
		rank = 1
			+ (if layout.Walls >= 1 then 1 else 0)
			+ (if layout.Moat >= 1 then 1 else 0)
			+ (if gates >= 1 and towers >= KINGDOM.CastleTowers then 1 else 0)
			+ (if level >= KINGDOM.CastleKeepLevel then 1 else 0)
	end
	return { Rank = rank, Walls = layout.Walls, Moat = layout.Moat }
end

return table.freeze(Layout)
