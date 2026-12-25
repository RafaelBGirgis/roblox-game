--!strict
-- Special rooms (DEEP.md, "Special rooms"): halls with something of their own on the way to the guardian. Every level has
-- some of them, others each day. They are sites and hazards like those of an area, made harder and richer with the depth.
local Types = require(script.Parent.DeepTypes)

-- Which of them a level has today is thrown with the dice of its map
local Rooms = {
	PerLevel = 2,
	Kinds = { "RoomGuarded", "RoomTrapped", "RoomShrine" },
	-- The plates around the trapped coffer: how many, how far from it, and the seconds from one to the next. They strike one
	-- after the other all the way round, so there is always a way in for those who look.
	Plates = { Count = 6, Far = 21, Apart = 0.75 },
	Hazard = "RunePlate",
}

-- What is in a coffer on a level: about as much as four veins
local LOOT: { { [string]: number } } = {
	{ Ore = 6, Coal = 8 },
	{ Ore = 10, Coal = 8, Gems = 1 },
	{ Ore = 12, Gems = 3 },
	{ Ore = 14, Gems = 5 },
	{ Ore = 16, Gems = 8 },
}

local STRIKE: Types.Attack = {
	Look = "RunePlate",
	Like = "Slam",
	Damage = 11,
	Warning = 1.1,
	Rest = 0,
	Range = 0,
	Radius = 10,
	Push = 30,
	Foes = 25,
}

function Rooms.Sites(level: number): { [string]: Types.Site }
	local hard = 40 + 25 * level
	return {
		RoomGuarded = {
			Name = "Guarded Coffer",
			Text = "The seal breaks. Its guards wake!",
			Where = "Room",
			Count = 1,
			Size = 14,
			Toughness = hard,
			Does = { Kind = "Fight", Waves = 2, Guards = { 2, 0.25 }, Loot = LOOT[level], Gear = true },
		},
		RoomTrapped = {
			Name = "Trapped Coffer",
			Text = "The coffer opens. Whoever set those runes wanted this kept.",
			Where = "Room",
			Count = 1,
			Size = 14,
			Toughness = hard * 2,
			Does = { Kind = "Loot", Loot = LOOT[level], Gear = true },
		},
		RoomShrine = {
			Name = "Old Rune Stone",
			Text = "The runes wake. You all strike harder for three minutes.",
			Where = "Room",
			Count = 1,
			Size = 11,
			Toughness = hard,
			Back = 420,
			Does = { Kind = "Bless", Radius = 90, Share = 0.3, Seconds = 180 },
		},
	}
end

-- Not laid by the count, as an area's are: DeepMap puts them around the coffer.
function Rooms.Plate(): Types.Hazard
	return {
		Name = Rooms.Hazard,
		Where = "Place",
		Count = 0,
		Every = { Rooms.Plates.Count * Rooms.Plates.Apart, Rooms.Plates.Count * Rooms.Plates.Apart },
		Attack = STRIKE,
	}
end

return Rooms
