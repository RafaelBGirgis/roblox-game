--!strict
-- Makes a floor of the endless depths out of the five areas (Deep/Endless has the numbers). The same number gives the same
-- floor on the server and on every client; only its ways change with the day, like those of the levels.
--
-- Five floors make a block. In each block every area comes once, no goal, twist or colour comes twice, and the last floor
-- belongs to two guardians.
local Endless = require(script.Parent.Endless)
local Rooms = require(script.Parent.Rooms)
local Types = require(script.Parent.DeepTypes)

type Level = Types.Level
export type Source = { Levels: { Level }, Mobs: { [string]: Types.MobKind } }

local BLOCK = Endless.Block
local GOALS: { Types.GoalKind } = { "Hunt", "Dig", "Seals", "Waves", "Guardian" }

local Floors = {}

local function copy(thing: any): any
	if type(thing) ~= "table" then
		return thing
	end
	local twin: { [any]: any } = {}
	for key, value in thing do
		twin[key] = copy(value)
	end
	return twin
end

local function mix(a: Color3, b: Color3, share: number): Color3
	return Color3.new(a.R + (b.R - a.R) * share, a.G + (b.G - a.G) * share, a.B + (b.B - a.B) * share)
end

-- The numbers from 1 to `count` in an order of their own for every seed.
local function shuffled(count: number, seed: number): { number }
	local state = (seed * 7919 + 104729) % 2147483646 + 1
	local list: { number } = {}
	for number = 1, count do
		for _ = 1, 3 do
			state = state * 48271 % 2147483647
		end
		table.insert(list, state % number + 1, number)
	end
	return list
end

-- One order for each block; the first of it is never the one that the block before ended with.
local function order(count: number, block: number, salt: number): { number }
	local list = shuffled(count, block * 13 + salt)
	if block > 0 and list[1] == shuffled(count, (block - 1) * 13 + salt)[BLOCK] then
		-- That place stays as it is, or this rule would have to look back for ever
		list[1], list[2] = list[2], list[1]
	end
	return list
end

-- The goals of a block's first four floors. Landmarks lie before and behind them, so a single guardian is never next to one.
-- The first block shows all the other goals: its guardians are those of its landmark.
local function goalsOf(block: number): { number }
	local guardian = #GOALS
	local list = shuffled(#GOALS, block * 13 + 2)
	if block == 0 then
		local at = table.find(list, guardian) :: number
		list[at], list[BLOCK] = list[BLOCK], guardian
		return list
	end
	if list[BLOCK - 1] == guardian then
		list[BLOCK - 1], list[BLOCK] = list[BLOCK], list[BLOCK - 1]
	elseif list[1] == guardian then
		list[1], list[2] = list[2], list[1]
	end
	return list
end

-- How much of a goal the floor at this depth asks for.
local function grown(rule: { First: number, Every: number, Most: number }, depth: number): number
	return math.min(rule.Most, rule.First + (depth - 1) // rule.Every)
end

-- What lives in an area and nowhere else, its guardian aside.
local function natives(source: Source, number: number): { string }
	local list: { string } = {}
	for _, entry in source.Levels[number].Mobs do
		local shared = 0
		for _, other in source.Levels do
			for _, one in other.Mobs do
				shared += if one.Kind == entry.Kind then 1 else 0
			end
		end
		if shared == 1 then
			table.insert(list, entry.Kind)
		end
	end
	return list
end

-- `number` counts on from the levels: the first floor is the one after the last of them.
function Floors.Make(source: Source, number: number): Level
	local levels = #source.Levels
	local hardest = source.Levels[levels]
	local depth = number - levels
	local block, place = (depth - 1) // BLOCK, (depth - 1) % BLOCK + 1
	local areas = order(levels, block, 1)
	local area = areas[place]
	local landmark = place == BLOCK
	local goal: Types.GoalKind = if landmark then "Guardian" else GOALS[goalsOf(block)[place]]
	local tint = Endless.Tints[order(#Endless.Tints, block, 3)[place]]
	local twist: Endless.Twist = if landmark
		then { Text = Endless.Keepers }
		else Endless.Twists[shuffled(#Endless.Twists, block * 13 + 4)[place]]

	local floor: Level = copy(source.Levels[area])
	floor.Area = area
	floor.Name = `{tint.Name} {Endless.Nouns[area]}`
	floor.Text = twist.Text
	floor.Shape = copy(Endless.Shapes[shuffled(#Endless.Shapes, number * 17 + 5)[1]])
	floor.Rooms = (floor.Shape :: any).Rooms

	-- Colours
	local share = Endless.TintShare
	floor.Rock = mix(floor.Rock, tint.Rock, share)
	floor.Floor = mix(floor.Floor, tint.Rock, share)
	floor.Glow = tint.Glow
	floor.Fog = mix(floor.Fog, mix(tint.Rock, Color3.new(0, 0, 0), 0.75), share)
	floor.Ambient = mix(floor.Ambient, tint.Glow, Endless.LightShare)
	floor.Sight = math.min(floor.Sight, 270) * (twist.Sight or 1)

	-- How hard, and what it is worth
	floor.Tough = hardest.Tough * Endless.Tough ^ depth * (twist.Tough or 1)
	floor.Fierce = hardest.Fierce * Endless.Fierce ^ depth * (twist.Fierce or 1)
	floor.Loot = math.min(Endless.Loot.Most, 1 + Endless.Loot.Each * depth)
	floor.Crowd, floor.Haste = twist.Crowd, twist.Haste
	local veins: { [string]: number } = {}
	for kind, count in Endless.Veins :: { [string]: number } do
		veins[kind] = math.floor(count * (twist.Veins or 1) + 0.5)
	end
	floor.Veins = veins
	floor.Hidden = Endless.Hidden + (twist.Hidden or 0)

	-- Those of the area are awake sooner than above, and there are guests from others
	for _, entry in floor.Mobs do
		entry.From = math.max(0, entry.From - 2)
	end
	local guests: { number } = if twist.Guests then areas else { areas[place % BLOCK + 1] }
	floor.Sets = { area }
	for _, guest in guests do
		if guest ~= area then
			table.insert(floor.Sets :: { number }, guest)
			for _, kind in natives(source, guest) do
				table.insert(floor.Mobs, { Kind = kind, Share = if twist.Guests then 0.5 else 0.35, From = 1 })
			end
		end
	end

	-- Dangers
	for _, hazard in floor.Hazards do
		if hazard.Where == "Golem" then
			local often = twist.Falls or 1
			hazard.Every = { hazard.Every[1] / often, hazard.Every[2] / often }
		else
			hazard.Count = math.floor(hazard.Count * (twist.Traps or 1) + 0.5)
		end
	end

	-- The special rooms as on the last level
	for kind, site in Rooms.Sites(levels) do
		floor.Sites[kind] = site
	end

	-- What opens the shaft
	floor.Boss, floor.Guardians = nil, nil
	if goal == "Guardian" then
		local kinds: { string } = { source.Levels[area].Boss :: string }
		if landmark then
			local second = areas[1]
			table.insert(kinds, source.Levels[second].Boss :: string)
			if table.find(floor.Sets :: { number }, second) == nil then
				table.insert(floor.Sets :: { number }, second)
			end
		end
		floor.Boss, floor.Guardians = kinds[1], kinds
		floor.BossHealth = Endless.BossHealth * Endless.Tough ^ depth * (if landmark then Endless.Pair else 1)
		floor.ArenaRadius = hardest.ArenaRadius
		floor.Goal = { Kind = goal, Need = #kinds }
	elseif goal == "Waves" then
		local coffer = floor.Sites.RoomGuarded
		coffer.Does.Waves = grown(Endless.Goals.Waves :: any, depth)
		floor.Sites.RoomTrapped = nil -- of the special rooms two are laid: so this one is always there
		floor.Goal = { Kind = goal, Need = 1 }
	elseif goal == "Seals" then
		local need = grown(Endless.Goals.Seals :: any, depth)
		local wakes: { string } = {}
		for index = 1, 3 do
			wakes[index] = floor.Mobs[(index - 1) % #floor.Mobs + 1].Kind
		end
		floor.Sites[Endless.Seal] = {
			Name = "Rune Seal",
			Text = "The seal breaks, and something wakes.",
			Where = "Hall",
			Count = need,
			Size = 11,
			Toughness = 200,
			Does = { Kind = "Wake", Kinds = wakes },
		}
		floor.Goal = { Kind = goal, Need = need }
	else
		local need = grown((Endless.Goals :: any)[goal], depth)
		if goal == "Hunt" then
			need = math.floor(need * (twist.Crowd or 1) + 0.5)
			floor.Haste = (floor.Haste or 1) * Endless.HuntHaste -- nobody wants to wait for them
			floor.Eager = Endless.HuntEager
		elseif goal == "Dig" then
			-- Enough for a pick that nobody has sharpened: the others are harder, and what is broken takes minutes to grow back
			veins.Ore = math.max(veins.Ore, need + Endless.Goals.Dig.Spare)
		end
		floor.Goal = { Kind = goal, Need = need }
	end
	return floor
end

return table.freeze(Floors)
