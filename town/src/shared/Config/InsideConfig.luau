--!strict
-- Walking inside the golem as a hero (HERO.md): how big the kingdom is drawn for that, where its stage stands in the world,
-- what a body can't pass, and who the hero of every kind of golem is. Shared/Inside reads the sizes.
local CityPeopleConfig = require(script.Parent.CityPeopleConfig)
local GolemConfig = require(script.Parent.GolemConfig)
local GridConfig = require(script.Parent.GridConfig)
local LandStyle = require(script.Parent.LandStyle)

-- A thing the hero wears or carries, sketched from parts by Shared/HeroLook
export type Piece = {
	Name: string,
	On: string, -- the R15 part that holds it
	Color: Color3,
	Glows: boolean?,
}
-- How far the limbs of a hero's figure swing at most, in degrees to the front and to the back, whatever the animation asks
-- for: legs without knees stay under a skirt, and what the right hand holds stays clear of face and body
export type Swing = { LegFront: number, LegBack: number, ToolFront: number, ToolBack: number }
export type Hero = {
	Name: string,
	Title: string, -- after the name: "Bram the Mason"
	Says: string,
	Figure: string, -- its key in Config/CityMeshes/Hero; the rest is what stands in until those meshes are there
	Swing: Swing,
	Hold: Vector3?, -- degrees the tool is turned in the hand from how it was modelled
	Skin: Color3,
	Hair: Color3,
	Top: Color3,
	Bottom: Color3,
	Kit: { Piece },
}

local rgb = Color3.fromRGB
local CELL = 6 -- studs: a cell of any grid is this wide and high for a hero
local SCALE = CELL / GridConfig.Cell -- studs for one body unit, about 130

local Heroes: { [string]: Hero } = {
	Fieldstone = {
		Name = "Bram",
		Title = "the Mason",
		Says = "Measure the rock twice, dig it once.",
		Figure = "HeroBram_1_1",
		Swing = { LegFront = 48, LegBack = 38, ToolFront = 34, ToolBack = 24 },
		Hold = Vector3.new(-20, 0, -15), -- the mallet leaned into his beard
		Skin = rgb(214, 170, 132),
		Hair = rgb(92, 70, 52),
		Top = rgb(128, 130, 128),
		Bottom = rgb(84, 80, 74),
		Kit = {
			{ Name = "Cloak", On = "UpperTorso", Color = rgb(138, 140, 138) },
			{ Name = "Hat", On = "Head", Color = rgb(104, 98, 90) },
			{ Name = "Moss", On = "Head", Color = GolemConfig.Kinds.Fieldstone.Accent },
			{ Name = "Trowel", On = "RightHand", Color = rgb(196, 200, 204) },
		},
	},
	Clay = {
		Name = "Odile",
		Title = "the Potter",
		Says = "Everything here was mud once. Look at it now.",
		Figure = "HeroOdile_1_1",
		Swing = { LegFront = 14, LegBack = 22, ToolFront = 40, ToolBack = 6 },
		Skin = rgb(176, 124, 92),
		Hair = rgb(58, 40, 34),
		Top = rgb(232, 214, 186),
		Bottom = rgb(116, 84, 66),
		Kit = {
			{ Name = "Apron", On = "UpperTorso", Color = rgb(172, 84, 52) },
			{ Name = "Sleeve", On = "LeftUpperArm", Color = rgb(232, 214, 186) },
			{ Name = "Sleeve", On = "RightUpperArm", Color = rgb(232, 214, 186) },
			{ Name = "Lantern", On = "LeftHand", Color = GolemConfig.Kinds.Clay.Glow, Glows = true },
		},
	},
	Slate = {
		Name = "Corvin",
		Title = "the Scribe",
		Says = "I write down every tunnel, so that none is lost.",
		Figure = "HeroCorvin_1_1",
		Swing = { LegFront = 13, LegBack = 24, ToolFront = 40, ToolBack = 6 },
		Skin = rgb(226, 196, 170),
		Hair = rgb(40, 44, 58),
		Top = rgb(62, 92, 148),
		Bottom = rgb(48, 54, 72),
		Kit = {
			{ Name = "Coat", On = "UpperTorso", Color = rgb(62, 92, 148) },
			{ Name = "Collar", On = "UpperTorso", Color = GolemConfig.Kinds.Slate.Accent },
			{ Name = "Tablet", On = "UpperTorso", Color = GolemConfig.Kinds.Slate.Dark },
			{ Name = "Quill", On = "RightHand", Color = rgb(240, 240, 232) },
		},
	},
	Ember = {
		Name = "Hesper",
		Title = "the Smith",
		Says = "Warm rock, good iron. Mind the sparks.",
		Figure = "HeroHesper_1_1",
		Swing = { LegFront = 30, LegBack = 32, ToolFront = 20, ToolBack = 8 },
		Skin = rgb(150, 104, 80),
		Hair = rgb(196, 72, 40),
		Top = rgb(66, 50, 44),
		Bottom = rgb(46, 40, 40),
		Kit = {
			{ Name = "Jerkin", On = "UpperTorso", Color = rgb(74, 54, 44) },
			{ Name = "Gloves", On = "LeftHand", Color = rgb(52, 44, 40) },
			{ Name = "Hammer", On = "RightHand", Color = GolemConfig.Kinds.Ember.Glow, Glows = true },
			{ Name = "Belt", On = "LowerTorso", Color = rgb(128, 96, 60) },
		},
	},
	Crystal = {
		Name = "Linnea",
		Title = "the Cutter",
		Says = "Every stone has one true face. I only find it.",
		Figure = "HeroLinnea_1_1",
		Swing = { LegFront = 7, LegBack = 14, ToolFront = 36, ToolBack = 22 },
		Skin = rgb(238, 214, 200),
		Hair = rgb(232, 226, 240),
		Top = rgb(240, 228, 234),
		Bottom = rgb(206, 186, 204),
		Kit = {
			{ Name = "Robe", On = "UpperTorso", Color = rgb(240, 228, 234) },
			{ Name = "Crown", On = "Head", Color = GolemConfig.Kinds.Crystal.Stone, Glows = true },
			{ Name = "Chisel", On = "RightHand", Color = rgb(190, 196, 210) },
			{ Name = "Sash", On = "LowerTorso", Color = GolemConfig.Kinds.Crystal.Spot },
		},
	},
}

return table.freeze({
	-- The whole of the hero's game. While this is false, going inside is the camera on the golem's chest as before and
	-- nothing of what follows is used. It belongs together with GridConfig.Caverns:
	-- the hero's game runs only while both are on. Ask Inside.On(), never this line.
	Enabled = true,
	-- Walking through the towns on foot. Rafael, 2026-12-25: "Get rid of the first person in the cities and towns". While
	-- this is false, going inside opens the city view from above, and closing that leads out again.
	OnFoot = false,

	Cell = CELL,
	Scale = SCALE,

	-- Where the stages stand in the world: that of slot n has the middle of the golem's root at Origin + Apart * n
	-- (Inside.Origin). Far from the island (within 2,800 studs of the world's middle), Battle Isle (0, 120, -1900) and the
	-- Deep (from 0, 1200, 4500 towards +X), and high over the sea. A stage reaches 287 studs to each side of its origin,
	-- from 347 under it to 370 over it, 130 to the front and 247 to the back (tests/inside_test prints it).
	Origin = Vector3.new(-6000, 3000, -6000),
	Apart = Vector3.new(-1200, 0, 0),
	Floor = -420, -- a hero lower than this, in studs from the stage's origin, fell out and is put back at the start

	Hero = table.freeze({
		WalkSpeed = 22,
		JumpHeight = 8, -- a cell is 6 high: one is hopped, a kingdom wall is not
		Scale = 1,
		-- Of every hero, as Swing: the arm without a tool, and how far limbs may go out to the side
		ArmFront = 80,
		ArmBack = 50,
		ArmOut = 30,
		LegOut = 8,
		LeastHip = 0.5, -- studs: a body whose legs are very short for its hero still has room under it for a step
	}),

	-- What a body can't pass (Inside.Solids), in studs
	Wall = 6, -- how thick the unseen walls, floor and roof round a cave's room are
	Ground = 6, -- how thick the ground of a deck is under its lowest terrace
	Platform = 0.6, -- a floor in a cave: it lies under the cell it belongs to, so the cell keeps its height
	BuildingDepth = 0.6, -- the share of a cave's room, from its back, that a building takes; the hero walks past in front
	Chunk = 10, -- cells: rock, water and walls are covered in squares of this size, so a change stays a small one
	-- Hills and mountains are plates that lie on the slope, turned with it, each over as many cells as it fits
	Hill = table.freeze({
		Off = 1, -- a plate lies at most so far over or under the drawn ground, so no lip between two is much over 2, which a
		-- character steps up without a jump
		Thick = 4,
		Least = 1, -- ground lower than this over the flat gets no plate
		Most = 6, -- cells along a side
	}),
	Band = 4, -- water and walls on a slope are cut where the ground climbs by this much, so that none stands much too high
	WaterHigh = 3, -- the low wall over water
	KingdomWallHigh = LandStyle.Wall.Height * CELL,
	Rim = table.freeze({ Thick = 2, High = 12 }), -- the unseen rail round a deck, over its highest hill
	Sky = 60, -- how far over a deck's ground a place still belongs to it (Inside.GridAt)

	-- Climbing (Inside.Climbs)
	Truss = 2, -- how thick a ladder's unseen truss is
	LadderOut = CityPeopleConfig.LadderOut * SCALE, -- from the middle of a cave's room towards its front, as the people's
	Hatch = 7, -- the hole in a floor before a ladder that comes up through it

	-- Doors between the districts (Inside.Doors)
	Door = table.freeze({
		Deep = 3, -- of a doorway at the back wall of a cave
		Out = 9, -- how far before that wall one arrives
	}),
	StartOut = 30, -- how far before the heart the hero begins

	-- Caverns (GridConfig.Caverns), in studs: their floors lie side by side under all decks (Inside.Frame)
	Cavern = table.freeze({
		Level = -360, -- of their floors, from the stage's origin; over Floor
		Gap = 72, -- between the rock of one and the rock of the next: the slopes at their rims fall away into it
		WallHigh = 60, -- the unseen wall at the edge of the rock: nobody jumps over it, not from a roof either
		Short = 0.3, -- cells: a piece of the line in a room's corner that is shorter gets no wall of its own
		WallThick = 1, -- of that wall, behind the line that is drawn
		DoorHigh = 14, -- of the doorway in a passage: one who jumps is taken as well
	}),

	-- Floors over a cavern (STOREYS.md), in studs
	Storey = table.freeze({
		Rail = 1, -- how thick the unseen rail round a floor and its stairs is
		-- The middle of the body, 3 over the feet: a hero is on an upper floor once it is so far over it, and until it is so
		-- far under it again
		Up = 1.5,
		Down = 1.5,
	}),

	-- Coming and going (InsideService)
	Slots = 64, -- stages there is room for; nobody else gets in while all are taken
	ReadySeconds = 5, -- the hero is held at the start until the client has built its ground, or for this long
	EnterRest = 1.5, -- seconds between two times of going in or out
	SleepLids = 1, -- the eyelids of the golem that waits outside: shut
	DoorRest = 0.6, -- seconds after a door before the next one takes the hero
	Reach = 0.5, -- studs a hero may be outside a door's block and still be taken through

	-- The camera behind the hero (view "Foot"): Roblox's own, with these limits in studs. `Under`: the most under each level
	-- of a cavern's ceiling, so that it stays below a low roof or close over it
	Foot = table.freeze({
		Zoom = 16,
		ZoomMin = 4,
		ZoomMax = 60,
		Down = 0.35,
		Under = { 32, 44, 60, 60 },
		UnderGlide = 3,
	}),
	-- The camera over the grid (view "Above", Shared/InsideCamera). A grid that stands as a wall of rooms (a cave of
	-- KINGDOM.md) is looked at from before its open side instead, nearly level.
	Above = table.freeze({
		Pitch = 55, -- degrees down
		WallPitch = 12,
		WallTurn = 50, -- degrees to each side of straight on, before a wall
		Zoom = 110, -- studs from what it looks at, at first
		ZoomMin = 30,
		ZoomMax = 320,
		FieldOfView = 50,
		Glide = 10, -- how fast the view follows what was asked for
		KeySlide = 0.9, -- of the zoom, in studs per second, with the keys
		KeyTurn = 90, -- degrees per second with Q and E
		WheelZoom = 0.88,
		TwistLeast = 6, -- pixels two fingers must be apart before their twist counts
		-- Caverns: what the picture holds at first is the open floor round the hero, no more than so many studs of it and
		-- not less, with so much of the picture's height left round it
		SpanLeast = 84,
		SpanMost = 190,
		SpanRoom = 1.3,
		SpanNear = 0.06, -- so much of it nearer than its middle: what is near takes more of the picture
		-- Rock between the camera and the floor it looks at is seen through (Inside/NearWall)
		-- (anything wider than Roof is the roof of the whole cavern, which is never seen through)
		NearWall = table.freeze({
			Roof = 200,
			Step = 9,
			Clear = 0.85,
			ClearAbove = 0.5, -- from above its shape is still to be made out
			Reach = 34,
			Low = 3,
			Stone = 4, -- studs: what glows and is higher than this is the heart stone, not a lamp
			Beside = 1.6, -- on foot: studs to each side of the hero that must be seen too
			Feet = 3, -- and so far under the head
			Glide = 9,
			Every = 0.12,
			Still = 0.8,
		}),
	}),

	-- The light under the stone (client/Inside/InsideLight), while the hero is in a cave or cavern: no sun and no sky, the
	-- heart and the lamps, and a cool dim light in which the far walls can just be made out. Fog in studs from the camera.
	Light = table.freeze({
		Ambient = rgb(128, 128, 146),
		Exposure = 0, -- from above: more washes the rock out around the lamps
		ExposureFoot = 0, -- the hero stands among the lamps: more makes rock and faces pale
		-- In the small caves of KINGDOM.md (GridConfig.Caverns off), whose rooms the lamps reach all of
		Cave = table.freeze({ Ambient = rgb(74, 78, 100), Exposure = 0.25, ExposureFoot = 0.25 }),
		Dark = rgb(15, 14, 21), -- what the fog ends in, and the vault over it all
		Foot = table.freeze({ Start = 90, End = 420 }), -- closes in behind the next streets
		Above = table.freeze({ Start = 640, End = 1000 }), -- or later: it begins `Beyond` studs behind its middle
		Beyond = 260,
		-- What the hero sees by where no lamp is near: a soft light over the head, on this screen only
		Lantern = table.freeze({ Color = rgb(255, 214, 170), Range = 44, Brightness = 0.2, High = 7 }),
		Glide = 5, -- how fast the fog moves when the view changes
		-- From the middle of the cavern to each side of the dark box around it; more, in steps, when the camera is further away
		Vault = 700,
		VaultStep = 400,
	}),

	Heroes = table.freeze(Heroes),
})
