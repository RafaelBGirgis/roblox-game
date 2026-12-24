--!strict
-- How the ten grids of the golem look, and how much of a kingdom is drawn (client/City). Lengths are body units.
local rgb = Color3.fromRGB

export type QualityName = "High" | "Medium" | "Low"
-- What a cave in a limb or in the skull is set in: the golem's own stone round the opening, from the grid's Center
export type Frame = { Side: number, Low: number, High: number, Front: number, Rear: number }

local LandStyle = {
	-- Heights over a deck's ground
	GrassThick = 0.05,
	WaterTop = -0.02,
	BaseTop = -0.042, -- the ledge under the grass, and the bed of the rivers
	RoadTop = 0.009,
	BridgeTop = 0.02,

	Colors = {
		Water = rgb(58, 158, 214),
		Shallow = rgb(126, 214, 236),
		Foam = rgb(234, 250, 253),
		Sand = rgb(238, 214, 160),
		Bed = rgb(96, 140, 92),
		-- Trodden earth at first, laid stone once Guildfolk live here
		Road = rgb(226, 194, 138),
		RoadEdge = rgb(186, 146, 98),
		Paved = rgb(214, 206, 196),
		PavedEdge = rgb(150, 142, 140),
		Wall = rgb(214, 204, 190),
		WallDark = rgb(168, 158, 152),
		WallTop = rgb(236, 228, 214),
		TowerRoof = rgb(70, 96, 170),
		TowerTip = rgb(255, 206, 92),
		Hole = rgb(40, 30, 38),
		Good = rgb(112, 226, 122), -- a building that may stand here
		Bad = rgb(255, 92, 84),
	},
	PavedTier = 3,

	Wall = { Width = 0.6, Height = 2, Tower = 1.25, TowerHeight = 2.9 }, -- cells
	FallLength = 0.5, -- of water over the rim
	Reeds = 0.84, -- of 1: a dice over this grows something
	TreeFrom = 0.66,
	MeadowFrom = 0.58,

	Frames = {
		LeftArm = { Side = 0.57, Low = -0.05, High = 0.9, Front = -0.34, Rear = 0.72 },
		RightArm = { Side = 0.57, Low = -0.05, High = 0.9, Front = -0.34, Rear = 0.72 },
		LeftLeg = { Side = 0.53, Low = -0.1, High = 0.83, Front = -0.34, Rear = 0.68 },
		RightLeg = { Side = 0.53, Low = -0.1, High = 0.83, Front = -0.34, Rear = 0.68 },
		Skull = { Side = 0.66, Low = -0.16, High = 0.95, Front = -0.36, Rear = 0.82 },
	} :: { [string]: Frame },

	-- Parts of one golem, land and buildings together. The people have their own share on top (150, 70, 40).
	Parts = { High = 1350, Medium = 630, Low = 340 } :: { [QualityName]: number },
	-- Every other golem, people included
	OtherParts = { High = 250, Medium = 120, Low = 60 } :: { [QualityName]: number },
	OtherLandShare = 0.45,
	LandShare = 0.42, -- of the parts, at most, as long as there is something built
	-- Levels of the land (Kit.Level; 0 is less than that): where the camera works, and everywhere else
	LandFocus = { High = 4, Medium = 3, Low = 2 } :: { [QualityName]: number },
	LandRest = { High = 3, Medium = 2, Low = 1 } :: { [QualityName]: number },
	BuiltPerFrame = { High = 160, Medium = 80, Low = 50 } :: { [QualityName]: number }, -- parts
	Lights = { High = 6, Medium = 3, Low = 0 } :: { [QualityName]: number },
	Spins = { High = 40, Medium = 16, Low = 6 } :: { [QualityName]: number }, -- moving bits at most

	-- When a grid can be seen. Degrees between the way a cave opens and the eye.
	CaveWide = 78,
	BackWide = 126, -- further round to the front than this the body hides the terraces
	Slack = 5,
	FrameSlack = 0.12, -- of a view's half width: a grid just outside the picture stays
	HideSeconds = 0.8, -- out of the picture this long before it goes
	CaveWithin = 260, -- studs from the camera, of the chest
	LimbWithin = 110, -- the limbs open when one is this near
	LimbWithinOther = { High = 60, Medium = 0, Low = 0 } :: { [QualityName]: number },
	OtherFar = 200, -- from here on another golem gets half
	DoorShut = 6,
	DoorSeconds = 1,
	RedrawSeconds = 0.1, -- land being painted is drawn at most this often
}

return table.freeze(LandStyle)
