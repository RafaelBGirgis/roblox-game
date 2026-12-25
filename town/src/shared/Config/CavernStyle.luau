--!strict
-- How a cavern looks (client/City/CavernLand, CAVERNS.md): a wide floor seen from above, with rock around it that is
-- dug away. Lengths are cells unless they say otherwise; lists go by level of detail, 1 to 4.
local rgb = Color3.fromRGB

local CavernStyle = {
	Margin = 5, -- solid rock drawn around the grid, so that a cavern dug to its edge still lies in rock
	WallHigh = 3.6, -- the rock stands this high over the floor
	MassShade = 0.3, -- how dark the plain rock is, of black
	MassBelow = 0.4, -- how far it goes on under the floor

	Bed = 0.03, -- the dark under all rock, over the floor
	RoadTop = 0.045, -- of the roads over the floor

	Floor = {
		Thick = 0.3,
		StoneShare = 0.55, -- of the golem's own stone in the worn floor; the rest is Warm
		Warm = rgb(150, 116, 92),
		Edge = 0.5, -- how far it goes on under the boulders
		-- Worn flags: one in so many cells, where nothing stands
		FlagStep = { 0, 0, 4, 3 },
		FlagShare = 0.62,
		FlagSize = { 1.5, 2.9 },
		FlagHigh = 0.022,
		FlagTint = 0.09, -- lighter or darker than the floor
		FlagLight = 0.12, -- against the shade in the mesh
	},

	-- The boxes of the meshes (art/cavern/make.py, SHAPES), in cells. `Front` and `Back` count from the line where rock and
	-- floor meet, `Low` and `High` from the floor.
	Mesh = {
		Wall = { Wide = 4.4, Low = 0.25, High = 4, Front = 0.55, Back = 2.75 },
		Nose = { Wide = 2.8, Deep = 2.8, Low = 0.25, High = 4 },
		Nook = { Wide = 3.8, Deep = 3, Low = 0.2, High = 3.3 },
		Top = { High = 1.3, Over = 0.3 },
		Slope = { High = 9, Deep = 10 },
		Rib = { Wide = 1.9, High = 5, Tip = 4.75 },
	},

	-- The cliffs between rock and floor
	Cliff = {
		Step = { 7.5, 6.6, 3.8, 3.4 }, -- cells from one of the places they belong to to the next
		Jitter = 0.6,
		Soft = 0.34, -- how far the line is pulled off the edges of the cells, so that it runs softly
		Bend = 0.45, -- a piece is cut where the line leaves the straight way this far
		Past = 0.55, -- a piece goes on under the next one
		PastCorner = 0.25,
		Tooth = 1.7, -- a pier where a single cell of rock stands out
		Narrow = 2.3,
		Thin = 0.9,
		Tight = 0.2, -- set back beside a road or a building
		High = { 0.86, 1 },
		Lean = 2.5, -- degrees
		RockShare = 0.42, -- of the rock's own colour; the rest is the golem's stone
		Tint = 0.07,
		FadeDark = 0.35, -- towards the edge of the drawn rock, like its top
		Sharp = 48, -- degrees by which the line turns in a corner
		Corners = { 0, 0, 0.5, 0.8 }, -- share of the corners that get a pier or fallen blocks
		Nose = { 0.7, 0.95 },
		Nook = { 0.55, 0.85 },
		-- Stones on the floor before the wall
		Foot = { 0, 0, 0.25, 0.45 },
		FootSize = { 0.5, 1.05 },
		FootOut = { 0.55, 1.1 },
		Spires = 0.3, -- of them dripstones
	},

	-- The top of the rock: slabs that lie over each other's rims
	Top = {
		Step = { 13, 10, 6.6, 5.4 },
		Broad = 0.95, -- half of a slab's width, of the step
		Behind = 0.9, -- cells between the floor and a slab
		Least = 1.4,
		Bed = 0.55, -- how far the solid rock lies under them
		Lift = { 0, 0.1 },
		Lean = 0.8, -- degrees
		RockShare = 0.15,
		Dark = 0.45, -- towards the plain dark rock
		Shade = 0.8, -- of the slabs' own grey: the bed under them has none
		Tint = 0.02,
		Fade = 6, -- cells from the edge of the drawn rock where it begins to go dark
		FadeDark = 0.28,
	},

	-- Where the drawn rock ends
	Slope = {
		Every = { 60, 60, 14, 11 },
		Broad = 1.3,
		Lift = -0.1,
		Under = 1.5,
		Corner = 1.5,
		Across = 13,
	},

	-- The roof over the hero on foot
	Vault = {
		High = 13,
		Broad = 1.02, -- of the drawn rock
		Under = 0.6,
		StoneShare = 0.8,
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
		RibWide = 0.62,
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
