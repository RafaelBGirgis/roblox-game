--!strict
-- What the golem is made of inside (INNER.md): the kind of rock in every cave cell, three layers that get harder and
-- richer away from a cave's entrance, hidden places of several cells, and the heart that grows. Shared/Inner reads it.
local GridConfig = require(script.Parent.GridConfig)

type GridId = GridConfig.GridId

export type RockId =
	"Heartstone"
	| "Greystone"
	| "Claybank"
	| "Rootrock"
	| "Ironrib"
	| "Flint"
	| "Coalseam"
	| "Oldslate"
	| "Chalk"
	| "Dreamquartz"
	| "Emberstone"

export type Rock = {
	Name: string,
	Says: string, -- one line for the planning screens
	Toil: number, -- times as long to dig as plain rock
	Gives: { [string]: number }, -- goods out of each cell that is dug for the first time, before the layer counts; on top of Stone
	Color: Color3,
	Glow: number?, -- 0..1: seams of it shine in the wall
	Order: number, -- its number in maps; never change one that is in use
}

local rgb = Color3.fromRGB
local Rocks: { [RockId]: Rock } = {
	Heartstone = {
		Name = "Heartstone",
		Says = "Warm and soft. Easy to dig.",
		Toil = 0.7,
		Gives = { Stone = 0.15 },
		Color = rgb(176, 122, 104),
		Order = 1,
	},
	Greystone = {
		Name = "Greystone",
		Says = "Plain, honest rock.",
		Toil = 1,
		Gives = { Stone = 0.2 },
		Color = rgb(128, 128, 134),
		Order = 2,
	},
	Claybank = {
		Name = "Claybank",
		Says = "Soft and sticky. Full of clay.",
		Toil = 0.6,
		Gives = { Clay = 0.5 },
		Color = rgb(190, 132, 86),
		Order = 3,
	},
	Rootrock = {
		Name = "Rootrock",
		Says = "Old roots run through it. Gives wood.",
		Toil = 0.8,
		Gives = { Wood = 0.4 },
		Color = rgb(112, 98, 70),
		Order = 4,
	},
	Ironrib = {
		Name = "Ironrib",
		Says = "Hard, with red ore in it.",
		Toil = 1.5,
		Gives = { Ore = 0.5 },
		Color = rgb(150, 92, 78),
		Order = 5,
	},
	Flint = {
		Name = "Flint",
		Says = "Tough and sharp. Good building stone.",
		Toil = 1.25,
		Gives = { Stone = 0.5 },
		Color = rgb(96, 104, 116),
		Order = 6,
	},
	Coalseam = {
		Name = "Coalseam",
		Says = "Black and crumbly. Full of coal.",
		Toil = 0.9,
		Gives = { Coal = 0.6 },
		Color = rgb(52, 50, 58),
		Order = 7,
	},
	Oldslate = {
		Name = "Oldslate",
		Says = "Very old and very hard.",
		Toil = 1.6,
		Gives = { Stone = 0.6 },
		Color = rgb(74, 84, 100),
		Order = 8,
	},
	Chalk = {
		Name = "Chalk",
		Says = "White and light. Digs like butter.",
		Toil = 0.6,
		Gives = { Stone = 0.1 },
		Color = rgb(214, 210, 196),
		Order = 9,
	},
	Dreamquartz = {
		Name = "Dreamquartz",
		Says = "Hard crystal. Sometimes a gem falls out.",
		Toil = 1.7,
		Gives = { Gems = 0.08 },
		Color = rgb(170, 150, 220),
		Glow = 0.5,
		Order = 10,
	},
	Emberstone = {
		Name = "Emberstone",
		Says = "Hot to the touch. Coal and ore, far from the door.",
		Toil = 1.3,
		Gives = { Coal = 0.3, Ore = 0.25 },
		Color = rgb(120, 62, 44),
		Glow = 0.8,
		Order = 11,
	},
}

-- Layers count from a cave's entrance: the heart in the chest, the way towards the chest everywhere else.
export type Layer = { Name: string, Toil: number, Gives: number, Shade: number }
local Layers: { Layer } = {
	{ Name = "Warm rock", Toil = 1, Gives = 1, Shade = 0 },
	{ Name = "Old rock", Toil = 1.35, Gives = 1.5, Shade = 0.14 },
	{ Name = "Deep rock", Toil = 1.8, Gives = 2.2, Shade = 0.28 },
}

-- A seam is a rock that runs through the ground rock in blobs. `Share` is roughly how much of the cave it takes where it may
-- lie; `From` and `To` are the layers it lies in; `Size` is how many cells wide its blobs are.
export type Seam = { Rock: RockId, Share: number, From: number?, To: number?, Size: number? }
export type Strata = {
	Says: string, -- what this part of the body is like, for the player
	Far: { number }, -- cells from the entrance where layers 2 and 3 begin
	Ground: { RockId }, -- the rock of each layer where no seam runs
	Seams: { Seam },
}

-- Caverns are bigger than the caves were (CAVERNS.md), so their layers begin further in
local CAVERNS = GridConfig.Caverns
local ARM: Strata = {
	Says = "Hard flint with ribs of iron. The best ore in the body.",
	Far = if CAVERNS then { 12, 24 } else { 5, 10 },
	Ground = { "Flint", "Flint", "Oldslate" },
	Seams = {
		{ Rock = "Ironrib", Share = 0.32, Size = 4 },
		{ Rock = "Emberstone", Share = 0.3, From = 3, Size = 3 },
	},
}
local LEG: Strata = {
	Says = "The oldest rock, black with coal. Slow to dig, and worth it.",
	Far = if CAVERNS then { 12, 24 } else { 5, 10 },
	Ground = { "Greystone", "Oldslate", "Oldslate" },
	Seams = {
		{ Rock = "Coalseam", Share = 0.3, Size = 5 },
		{ Rock = "Claybank", Share = 0.12, To = 2, Size = 3 },
		{ Rock = "Emberstone", Share = 0.3, From = 3, Size = 3 },
	},
}
local Strata: { [GridId]: Strata } = {
	Chest = {
		Says = "Warm heartstone around the heart, older and harder further down.",
		Far = if CAVERNS then { 12, 21 } else { 13, 22 },
		Ground = { "Heartstone", "Greystone", "Oldslate" },
		Seams = {
			{ Rock = "Claybank", Share = 0.16, Size = 5 },
			{ Rock = "Rootrock", Share = 0.12, To = 2, Size = 4 },
			{ Rock = "Ironrib", Share = 0.1, From = 2, Size = 4 },
			{ Rock = "Emberstone", Share = 0.22, From = 3, Size = 4 },
		},
	},
	LeftArm = ARM,
	RightArm = ARM,
	LeftLeg = LEG,
	RightLeg = LEG,
	Skull = {
		Says = "Light chalk shot through with dreamquartz. Gems, and strange echoes.",
		Far = if CAVERNS then { 11, 20 } else { 7, 13 },
		Ground = { "Chalk", "Chalk", "Greystone" },
		Seams = {
			{ Rock = "Dreamquartz", Share = 0.24, Size = 4 },
			{ Rock = "Rootrock", Share = 0.1, To = 2, Size = 3 },
		},
	},
}

-- Hidden places: several cells of rock with something in them. A place is found when its first cell is dug, and found for
-- good: filling it in again loses nothing, so no mistake here is for ever.
export type PlaceId =
	"OldChamber"
	| "CrystalPocket"
	| "Spring"
	| "FossilBed"
	| "EmberVein"
	| "GlowGarden"
	| "RootHall"
	| "HeartShard"

export type Place = {
	Name: string,
	Says: string, -- what it does, for the planning screens
	Wide: number,
	High: number,
	Opens: boolean?, -- hollow already: all of it is open as soon as one cell is
	Pool: boolean?, -- in a cavern its open cells hold water; a timber floor covers it (CAVERNS.md)
	Gives: { [string]: number }?, -- once, when found; times the layer
	Coins: number?, -- once; times the layer
	Mood: number?, -- once
	Shards: number?, -- once: pieces for the heart
	Yields: { [string]: number }?, -- goods per minute, for ever
	Cheer: number?, -- lasting mood
	Warmth: { Range: number, Work: number }?, -- within so many cells, what works with fire (Inner.IsFiery) makes this much more
	Hint: string, -- what shows in the wall beside it before it is found
	Texts: { string }, -- what the people say; one per place
}

local Places: { [PlaceId]: Place } = {
	OldChamber = {
		Name = "Old Chamber",
		Says = "A room somebody dug long ago. It is yours now, ready to build in.",
		Wide = 6,
		High = 4,
		Opens = true,
		Coins = 60,
		Mood = 0.05,
		Hint = "Draught",
		Texts = {
			"A room! Somebody lived inside you before us. They left their coins.",
			"An old hall with a cold fireplace. Whoever it was liked it cosy.",
			"A chamber with tiny drawings on the wall. One of them looks like you.",
			"An old workshop. The tools are stone, and far too small even for us.",
		},
	},
	CrystalPocket = {
		Name = "Crystal Pocket",
		Says = "Gems to pick, and a glow that cheers everybody up.",
		Wide = 3,
		High = 3,
		Gives = { Gems = 4 },
		Cheer = 0.02,
		Hint = "Glitter",
		Texts = {
			"A pocket full of crystals! They ring when you laugh.",
			"Crystals as tall as a house. A small house. One of ours.",
		},
	},
	Spring = {
		Name = "Hidden Spring",
		Says = "Fresh water for ever, rain or no rain.",
		Wide = 3,
		High = 2,
		Pool = true,
		Gives = { Water = 20 },
		Yields = { Water = 6 },
		Hint = "Drip",
		Texts = {
			"A spring inside you! It tastes a little of stone, and a lot of you.",
			"Water runs out of the wall here and has never stopped. We checked all night.",
		},
	},
	FossilBed = {
		Name = "Fossil Bed",
		Says = "Old bones in the rock. The whole town comes to look.",
		Wide = 5,
		High = 2,
		Coins = 30,
		Mood = 0.1,
		Cheer = 0.01,
		Hint = "Bone",
		Texts = {
			"A fish as long as a street, all bones. It swam here before you were a mountain.",
			"A shell with a spiral you can walk into. The children already do.",
			"The bones of a bird with teeth. We are glad it is a very old bird.",
			"Footprints in the rock, bigger than ours, going down.",
		},
	},
	EmberVein = {
		Name = "Ember Vein",
		Says = "Always hot. Forges and brick kilns near it work faster.",
		Wide = 4,
		High = 2,
		Gives = { Coal = 6 },
		Warmth = { Range = 8, Work = 1.25 },
		Hint = "Glow",
		Texts = {
			"A vein that glows by itself! The smith has moved her bed next to it.",
			"Hot rock, never cooling. Bricks bake just from lying beside it.",
		},
	},
	GlowGarden = {
		Name = "Glow Garden",
		Says = "Mushrooms grow here by themselves, for ever.",
		Wide = 4,
		High = 3,
		Gives = { Mushrooms = 12 },
		Yields = { Mushrooms = 4 },
		Hint = "Spores",
		Texts = {
			"A garden nobody planted. The mushrooms glow, and they are delicious.",
			"Glowing caps as far as we can see, which in here is eleven steps.",
		},
	},
	RootHall = {
		Name = "Root Hall",
		Says = "Roots thick as towers. Wood for ever, without a tree in sight.",
		Wide = 4,
		High = 3,
		Gives = { Wood = 10 },
		Yields = { Wood = 3 },
		Hint = "Roots",
		Texts = {
			"Roots as thick as towers! Whatever grows on your head has been busy.",
			"A hall held up by roots. We asked them nicely for a few planks.",
		},
	},
	HeartShard = {
		Name = "Heart Shard",
		Says = "A piece of your heart, lost far from it. Bring it home to make the heart grow.",
		Wide = 2,
		High = 2,
		Shards = 1,
		Mood = 0.1,
		Hint = "Pulse",
		Texts = {
			"It beats! A piece of your heart, all the way out here. We are carrying it home.",
		},
	},
}

-- What lies where. `From` and `To` are the layers its middle may lie in. Listed in the order they are laid: what must be
-- there comes first.
export type Hidden = { Id: PlaceId, Count: number, From: number?, To: number? }
local ARM_HIDES: { Hidden } = {
	{ Id = "HeartShard", Count = 1, From = 3 },
	{ Id = "EmberVein", Count = 1, From = 2 },
	{ Id = "OldChamber", Count = 1, From = 2 },
	{ Id = "CrystalPocket", Count = 1 },
}
local LEG_HIDES: { Hidden } = {
	{ Id = "HeartShard", Count = 1, From = 3 },
	{ Id = "Spring", Count = 1 },
	{ Id = "OldChamber", Count = 1, From = 2 },
	{ Id = "FossilBed", Count = 1 },
}
local Hides: { [GridId]: { Hidden } } = {
	Chest = {
		{ Id = "HeartShard", Count = 1, From = 3 },
		{ Id = "Spring", Count = 1, To = 2 }, -- not far from the heart, so that a new golem finds something lasting early
		{ Id = "OldChamber", Count = 2, From = 2 },
		{ Id = "EmberVein", Count = 2, From = 2 },
		{ Id = "GlowGarden", Count = 2 },
		{ Id = "RootHall", Count = 1, To = 2 },
		{ Id = "CrystalPocket", Count = 2, From = 2 },
		{ Id = "FossilBed", Count = 2, From = 2 },
		{ Id = "Spring", Count = 1, From = 2 },
	},
	LeftArm = ARM_HIDES,
	RightArm = ARM_HIDES,
	LeftLeg = LEG_HIDES,
	RightLeg = LEG_HIDES,
	Skull = {
		{ Id = "HeartShard", Count = 1, From = 3 },
		{ Id = "CrystalPocket", Count = 2 },
		{ Id = "OldChamber", Count = 1, From = 2 },
		{ Id = "RootHall", Count = 1 },
		{ Id = "FossilBed", Count = 1 },
		{ Id = "GlowGarden", Count = 1 },
	},
}

-- The heart grows one level at a time. `Shards` is how many must have been found by then (they are not used up); the
-- goods are paid. What each level gives adds up.
export type HeartLevel = { Name: string, Shards: number, Cost: { [string]: number } }
local Heart = {
	Levels = {
		{ Name = "Kindled Heart", Shards = 1, Cost = { Coal = 20, Gems = 2 } },
		{ Name = "Steady Heart", Shards = 2, Cost = { Coal = 40, Gems = 6, Iron = 10 } },
		{ Name = "Bright Heart", Shards = 3, Cost = { Coal = 80, Gems = 12, Iron = 30 } },
		{ Name = "Great Heart", Shards = 5, Cost = { Coal = 150, Gems = 24, Jewels = 6 } },
		{ Name = "Sun Heart", Shards = 6, Cost = { Coal = 300, Gems = 40, Jewels = 20 } },
	} :: { HeartLevel },
	-- For each level
	Dig = 0.08, -- more cells a second
	Work = 0.1, -- more from everything that makes with the heart
	Cheer = 0.01, -- lasting mood
	Health = 0.04, -- more golem health in fights and in the Deep
	Light = 0.15, -- brighter and wider light in the chest
}

return table.freeze({
	Rocks = table.freeze(Rocks),
	Layers = table.freeze(Layers),
	Strata = table.freeze(Strata),
	Places = table.freeze(Places),
	Hides = table.freeze(Hides),
	Heart = table.freeze(Heart),
	Stone = 0.2, -- stone out of every cell that is dug for the first time, whatever its rock
	Margin = 2, -- cells of plain rock between a place and the heart, a way and the first cave
	Edge = 1, -- and between a place and the grid's edge
	Gap = 1, -- cells of plain rock between two places
	MostCheer = 0.12, -- from places and the heart together
	Tries = 240, -- places a hidden thing may try before it is left out
	Towns = 48, -- maps kept at a time
})
