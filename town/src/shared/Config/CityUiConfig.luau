--!strict
-- Tuning for the kingdom's screens and for the camera while building. Pixels are layout pixels. What it does not hold
-- (taps, pinches, camera speeds) is still in UiConfig.
local GridConfig = require(script.Parent.GridConfig)

export type View = {
	Yaw: number, -- degrees around the body: 0 looks at its face, 180 at its back
	Pitch: number, -- degrees above the horizon
	YawLimit: number,
	PitchMin: number,
	PitchMax: number,
}

local function cave(yaw: number, pitch: number): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = 34, PitchMin = -10, PitchMax = 28 }
end

local function deck(yaw: number, pitch: number): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = 75, PitchMin = 16, PitchMax = 80 }
end

local CityUiConfig = {
	Views = {
		Chest = cave(0, 3),
		LeftShoulder = deck(-24, 56),
		RightShoulder = deck(24, 56),
		LeftArm = cave(0, 4),
		RightArm = cave(0, 4),
		Back = deck(180, 40),
		LeftLeg = cave(0, 6),
		RightLeg = cave(0, 6),
		Skull = cave(180, 3),
		Crown = deck(0, 58),
	} :: { [GridConfig.GridId]: View },
	-- Which way a point of the body lies on the little golem
	GlanceSeconds = 2.6, -- "Show me" looks at a place in the world this long
	GlanceGlide = 0.7,
	GlanceBack = 9, -- body units behind the golem while it looks there
	GlanceUp = 5,

	DeckFieldOfView = 30, -- degrees

	-- Strokes
	SendSeconds = 0.15, -- cells of one stroke are collected this long before they are sent
	BatchCells = 40, -- in one Paint remote
	UndoStrokes = 30,
	PaintCalls = 14, -- where RemoteConfig says nothing else
	PaintWindow = 2,

	-- Things that show up only when they are useful, by how many people have ever lived here
	WaterFrom = 8,
	WallFrom = 32,
	BattleFrom = 8,
	DeepFrom = 18,
	AllGoodsFrom = 8, -- before, the bar holds only water, wood and food
	CastleFrom = 90,
	LockedShown = 2, -- cards that can't be built yet, for each group

	-- Goods
	LowShare = 0.1, -- of the limit
	EmptyMinutes = 2.5, -- a stock that will be gone this soon is short
	FlatRate = 0.25, -- per minute; less than this is standing still
	-- Warnings
	WarnEvery = 45, -- seconds before the same warning may come back after it went away
	WarnShow = 25, -- it has been read by then, and rests for WarnEvery although nothing changed
	WarnHold = 5, -- and how long it stays at least
	WarnCutOff = 1, -- this many buildings without a road are worth a word

	-- The building card
	RangeDots = 90, -- cells drawn for the range of a service
}

table.freeze(CityUiConfig.Views)
return table.freeze(CityUiConfig)
