--!strict
-- How a cavern looks (client/City/CavernLand, CAVERNS.md): a wide floor seen from above, with rock around it that is
-- dug away. Lengths are cells unless they say otherwise; lists go by level of detail, 1 to 4.
local rgb = Color3.fromRGB

local CavernStyle = {
	Margin = 5, -- solid rock drawn around the grid, so that a cavern dug to its edge still lies in rock
	WallHigh = 3.6, -- the rock stands this high over the floor
	MassShade = 0.5, -- how dark the plain rock is, of black
	MassBelow = 0.4, -- how far it goes on under the floor

	Floor = {
		Thick = 0.3,
		StoneShare = 0.55, -- of the golem's own stone in the worn floor; the rest is Warm
		Warm = rgb(150, 116, 92),
		Edge = 0.5, -- how far it goes on under the boulders
		-- Worn flags: one in so many cells, where nothing stands
		FlagStep = { 0, 0, 4, 3 },
		FlagShare = 0.62,
		FlagSize = { 1.5, 2.9 },
		FlagHigh = 0.035,
		FlagTint = 0.09, -- lighter or darker than the floor
	},

	-- The boulders along the border between rock and floor. `Step`: cells from one to the next.
	Boulder = {
		Step = { 4.2, 3.4, 2.8, 2.4 },
		Jitter = 0.7, -- of a step: how far a boulder's place is off the lattice
		Wide = { 2.2, 4.6 },
		Deep = { 2.1, 2.9 },
		High = { 0.8, 1.12 }, -- of WallHigh
		Over = { 0.2, 0.6 }, -- how far its face reaches over the edge of the floor
		OverTight = 0.06, -- the same beside a road or a building
		Turn = 16, -- degrees off the way it faces
		Lean = 6,
		RockShare = 0.62, -- of the rock's own colour; the rest is the golem's stone
		Tint = 0.1,
		-- Smaller stones on top of the first row, set back, so that the wall is no fence
		Crown = { 0, 0, 0.45, 0.7 }, -- share of the boulders that carry one
		CrownSize = { 1.3, 2.4 },
		-- Stones fallen at the foot of some of them
		Foot = { 0, 0, 0.25, 0.5 },
		FootSize = { 0.45, 0.95 },
	},

	-- Broad flat stones on top of the rock, so that it is no table. They show the rock's kind, darker.
	Top = {
		Step = { 0, 0, 6, 4.4 },
		Shade = 0.36,
		RockShare = 0.5,
		High = { 0.2, 0.6 },
		Over = 0.75, -- cells by which one overlaps the next
		Turn = 12,
		Least = 0.45, -- of its ground must still be rock
	},

	Pool = {
		Deep = 0.12, -- the water lies this far under the floor
		Bank = rgb(74, 82, 96),
		Water = rgb(64, 150, 196),
		Stones = 0.85, -- share of a bank's cells with a stone
		Stone = { 0.7, 1.25 },
	},

	-- A way out: the road goes on into the rock for a few cells
	Mouth = { Long = 3, Dark = rgb(26, 20, 24) },

	-- The heart stone hangs over the middle of its hollow, held by ribs of stone
	Heart = {
		High = 2.6, -- of its middle over the floor
		Size = 1.3,
		Grow = 0.22, -- for each level of the heart
		Halo = 1.9, -- times its size
		HaloClear = 0.78,
		Ribs = 4,
		RibOut = 3.3, -- from the middle to a rib's foot
		RibThick = 0.5,
		Iron = rgb(70, 58, 56),
		Ring = 2.4, -- the glowing ring on the floor under it, across
		Light = { Range = 60, Brightness = 3.2 }, -- Range in studs
		Warm = rgb(255, 170, 96), -- the heart's glow leans towards this, so that the light is warm
		WarmShare = 0.35,
	},

	-- Lamps along the roads
	Lamp = {
		Every = 6, -- cells of road between two, at least
		Most = { 0, 5, 8, 10 }, -- posts
		Lights = { 0, 2, 4, 6 }, -- of them with a real light
		High = 1.25,
		Post = 0.11,
		Head = 0.3,
		Out = 0.5, -- from the middle of the road's cell
		Wood = rgb(92, 66, 50),
		Color = rgb(255, 190, 104),
		Light = { Range = 34, Brightness = 1.7 }, -- Range in studs
	},

	-- Rock that is marked to be dug, and the cell that is being dug
	Mark = {
		Chalk = rgb(250, 246, 226),
		Wide = 0.08,
		Over = 0.66, -- above the top of the rock, over its flat stones
		Rubble = rgb(176, 160, 142),
		Wood = rgb(150, 104, 66),
		Prop = 0.2, -- how thick the timber before a cell that is being dug is
		PropHigh = 2.1,
	},
}

return table.freeze(CavernStyle)
