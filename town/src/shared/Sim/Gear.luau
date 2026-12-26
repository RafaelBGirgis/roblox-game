--!strict
-- What the heroes of a town have found in the mine and what they wear (DEEP.md, "Gear"). Pure functions on KingdomState:
-- `Gear` counts how often each piece was found, `Worn` says who wears it. There is one of each piece, so only one hero can.
local Shared = script.Parent.Parent
local Endless = require(script.Parent.Endless)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local GearConfig = require(Shared.Config.GearConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local PartyConfig = require(Shared.Config.PartyConfig)

type KingdomState = KingdomTypes.KingdomState
type Gift = PartyConfig.Gift

local Gear = {}

-- 0 is not found yet.
function Gear.GradeOf(count: number): number
	local grade = 0
	for index, need in GearConfig.Grades do
		if count >= need then
			grade = index
		end
	end
	return grade
end

function Gear.Count(state: KingdomState, id: string): number
	local all = state.Gear
	return if all then all[id] or 0 else 0
end

function Gear.Grade(state: KingdomState, id: string): number
	return Gear.GradeOf(Gear.Count(state, id))
end

-- How often it must still be found for the next grade; nil when it can't get better.
function Gear.ToNext(count: number): number?
	local need = GearConfig.Grades[Gear.GradeOf(count) + 1]
	return if need then need - count else nil
end

local function worth(grade: number): number
	return if grade > 0 then 1 + GearConfig.PerGrade * (grade - 1) else 0
end

-- What a piece gives at a grade.
function Gear.PieceGift(id: string, grade: number): Gift
	local gift = {}
	for key, share in GearConfig.Pieces[id].Gift :: { [string]: number } do
		gift[key] = share * worth(grade)
	end
	return gift :: any
end

-- The same in words, for a line on the screen.
function Gear.Words(id: string, grade: number): string
	local gift = Gear.PieceGift(id, grade) :: { [string]: number }
	local parts = {}
	for _, key in GearConfig.WordOrder do
		if gift[key] then
			local number = tostring(math.floor(gift[key] * 100 + 0.5))
			table.insert(parts, (string.gsub((GearConfig.Words :: any)[key], "{n}", number)))
		end
	end
	local text = table.concat(parts, ", ")
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

function Gear.WornBy(state: KingdomState, id: string): string?
	local slot = GearConfig.Pieces[id].Slot
	for hero, worn in state.Worn or {} do
		if worn[slot] == id then
			return hero
		end
	end
	return nil
end

-- What a hero gives their party: their own gift with everything they wear, and the marks of the endless depths.
function Gear.GiftOf(state: KingdomState, hero: string): Gift
	local sum = table.clone(PartyConfig.Heroes[hero].Gift) :: { [string]: number }
	local worn: { [string]: string } = (state.Worn or {})[hero] or {}
	for _, id in worn do
		for key, share in Gear.PieceGift(id, Gear.Grade(state, id)) :: { [string]: number } do
			sum[key] = (sum[key] or 0) + share
		end
	end
	local marks = Endless.Marks(state.Totals.Depth or 0)
	for key, share in if marks > 0 then EndlessConfig.Mark :: { [string]: number } else {} do
		sum[key] = (sum[key] or 0) + share * marks
	end
	for key, most in GearConfig.Most :: { [string]: number } do
		if sum[key] then
			sum[key] = math.min(most, sum[key])
		end
	end
	return sum :: any
end

-- How much of a legend a hero is, 0..3: by their level, and at last by wearing something of every kind.
function Gear.Rank(state: KingdomState, hero: string, level: number): number
	local ranks = GearConfig.Ranks
	if level < ranks.Known then
		return 0
	elseif level < ranks.Great then
		return 1
	end
	local worn: { [string]: string } = (state.Worn or {})[hero] or {}
	for _, slot in GearConfig.Slots do
		if worn[slot] == nil then
			return 2
		end
	end
	return 3
end

function Gear.Strength(state: KingdomState, hero: string): number
	local sum = 0
	local worn: { [string]: string } = (state.Worn or {})[hero] or {}
	for _, id in worn do
		sum += GearConfig.Pieces[id].Level * GearConfig.Strength * worth(Gear.Grade(state, id))
	end
	return sum
end

local function isAway(state: KingdomState, hero: string): boolean
	for _, party in state.Expeditions do
		if party.Hero == hero and party.Left > 0 then
			return true
		end
	end
	return false
end

local function putOn(state: KingdomState, hero: string, id: string?, slot: string)
	local all: { [string]: { [string]: string } } = state.Worn or {}
	local worn: { [string]: string } = all[hero] or {}
	worn[slot] = id :: any
	all[hero] = (if next(worn) then worn else nil) :: any
	state.Worn = if next(all) then all else nil
end

-- Gives a piece to a hero, from whoever wears it now; a piece they wear already comes off.
function Gear.Wear(state: KingdomState, hero: string, id: string): (boolean, string?)
	local piece = GearConfig.Pieces[id]
	if piece == nil or PartyConfig.Heroes[hero] == nil then
		return false, "Nobody knows that."
	elseif Gear.Count(state, id) == 0 then
		return false, "Nobody has found that yet."
	end
	local by = Gear.WornBy(state, id)
	for _, one in { hero, by or hero } do
		if isAway(state, one) then
			return false, `{InsideConfig.Heroes[one].Name} is in the mine.`
		end
	end
	if by then
		putOn(state, by, nil, piece.Slot)
	end
	if by ~= hero then
		putOn(state, hero, id, piece.Slot)
	end
	return true, nil
end

-- What the guardian, the secret room or the first coffer of a level leaves for the hero who was there, or nil. `day` counts the mine's days;
-- the rolls are 0..1. Of two pieces the one found less often comes first. A hero with an empty hand takes it at once.
function Gear.Find(
	state: KingdomState,
	level: number,
	source: GearConfig.Source,
	day: number,
	hero: string,
	again: number,
	which: number
): string?
	-- Two bits for a level, and behind those of all levels one for its coffers
	local place = if source == "Room"
		then #PartyConfig.Depths * 2 + level - 1
		else (level - 1) * 2 + (if source == "Guardian" then 0 else 1)
	local bit = bit32.lshift(1, place)
	local spoils = state.Spoils
	local bits = if spoils and spoils.Day == day then spoils.Bits else 0
	if bit32.btest(bits, bit) and (source ~= "Guardian" or again >= GearConfig.Again) then
		return nil
	end
	local list: { string } = {}
	local least = math.huge
	for id, piece in GearConfig.Pieces do
		if piece.Level == level and (piece.Slot == "Rune") == (source == "Nook") then
			local count = Gear.Count(state, id)
			if count < least then
				list, least = { id }, count
			elseif count == least then
				table.insert(list, id)
			end
		end
	end
	if #list == 0 then
		return nil
	end
	table.sort(list)
	local id = list[math.min(#list, math.floor(which * #list) + 1)]
	state.Spoils = { Day = day, Bits = bit32.bor(bits, bit) }
	local all = state.Gear or {}
	all[id] = (all[id] or 0) + 1
	state.Gear = all
	local slot: string = GearConfig.Pieces[id].Slot
	local wardrobe: { [string]: { [string]: string } } = state.Worn or {}
	local worn = wardrobe[hero]
	if Gear.WornBy(state, id) == nil and (worn == nil or worn[slot] == nil) then
		putOn(state, hero, id, slot)
	end
	return id
end

return Gear
