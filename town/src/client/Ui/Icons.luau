--!strict
-- Icons drawn from rounded frames, so they look the same on every platform and need no images.
-- Shapes are { x, y, width, height, colour, corner (share of the short side, 0..0.5), rotation? } in a 0..1 box.
-- Rotated frames are not clipped by scrolling frames, so icons used inside lists (Wood, Ore, Lock) have none.
local Theme = require(script.Parent.Theme)

type Shape = { any }

local INK = Theme.Ink
local PAPER = Theme.OnColor
local rgb = Color3.fromRGB

local function face(skin: Color3, mouth: { Shape }): { Shape }
	local shapes: { Shape } = {
		{ 0.04, 0.04, 0.92, 0.92, skin, 0.5 },
		{ 0.27, 0.32, 0.12, 0.17, INK, 0.5 },
		{ 0.61, 0.32, 0.12, 0.17, INK, 0.5 },
	}
	for _, shape in mouth do
		table.insert(shapes, shape)
	end
	return shapes
end

local SUNNY = rgb(255, 205, 84)
local PALE = rgb(247, 190, 110)
local GLUM = rgb(166, 186, 206)

local shapes: { [string]: { Shape } } = {
	Water = {
		{ 0.29, 0.14, 0.42, 0.42, Theme.Water, 0.12, 45 },
		{ 0.18, 0.3, 0.64, 0.64, Theme.Water, 0.5 },
		{ 0.3, 0.56, 0.14, 0.22, rgb(190, 228, 248), 0.5 },
	},
	Food = { -- an apple
		{ 0.47, 0.04, 0.09, 0.26, rgb(122, 80, 48), 0.5 },
		{ 0.54, 0.08, 0.3, 0.16, Theme.Leaf, 0.5 },
		{ 0.1, 0.24, 0.5, 0.7, Theme.Food, 0.5 },
		{ 0.4, 0.24, 0.5, 0.7, Theme.Food, 0.5 },
		{ 0.2, 0.38, 0.12, 0.22, rgb(250, 168, 150), 0.5 },
	},
	Wood = { -- two logs
		{ 0.06, 0.18, 0.88, 0.32, rgb(150, 96, 52), 0.5 },
		{ 0.06, 0.18, 0.32, 0.32, rgb(236, 196, 140), 0.5 },
		{ 0.16, 0.28, 0.12, 0.12, rgb(176, 118, 66), 0.5 },
		{ 0.06, 0.54, 0.88, 0.32, rgb(176, 118, 66), 0.5 },
		{ 0.06, 0.54, 0.32, 0.32, rgb(236, 196, 140), 0.5 },
		{ 0.16, 0.64, 0.12, 0.12, rgb(176, 118, 66), 0.5 },
	},
	Ore = {
		{ 0.06, 0.4, 0.88, 0.5, rgb(104, 116, 138), 0.34 },
		{ 0.24, 0.12, 0.5, 0.6, rgb(134, 147, 170), 0.3 },
		{ 0.32, 0.22, 0.18, 0.18, rgb(206, 218, 236), 0.35 },
		{ 0.64, 0.58, 0.16, 0.14, rgb(255, 205, 84), 0.4 },
		{ 0.2, 0.64, 0.12, 0.11, rgb(255, 205, 84), 0.4 },
	},
	Person = {
		{ 0.16, 0.52, 0.68, 0.6, Theme.Persimmon, 0.5 },
		{ 0.16, 0.82, 0.68, 0.14, Theme.Persimmon, 0.2 },
		{ 0.26, 0.06, 0.48, 0.48, rgb(250, 208, 164), 0.5 },
		{ 0.24, 0.04, 0.52, 0.2, rgb(122, 80, 48), 0.5 },
	},
	People = { -- the town talking
		{ 0.02, 0.46, 0.5, 0.5, Theme.Sky, 0.5 },
		{ 0.02, 0.72, 0.5, 0.24, Theme.Sky, 0.2 },
		{ 0.1, 0.14, 0.34, 0.34, rgb(224, 170, 124), 0.5 },
		{ 0.44, 0.52, 0.54, 0.46, Theme.Persimmon, 0.5 },
		{ 0.44, 0.76, 0.54, 0.22, Theme.Persimmon, 0.2 },
		{ 0.52, 0.18, 0.38, 0.38, rgb(250, 208, 164), 0.5 },
		{ 0.6, 0.33, 0.06, 0.08, INK, 0.5 },
		{ 0.76, 0.33, 0.06, 0.08, INK, 0.5 },
	},
	Happy = face(SUNNY, {
		{ 0.27, 0.46, 0.46, 0.34, INK, 0.5 },
		{ 0.25, 0.43, 0.5, 0.18, SUNNY, 0.2 },
	}),
	Fine = face(PALE, { { 0.32, 0.64, 0.36, 0.09, INK, 0.5 } }),
	Sad = face(GLUM, {
		{ 0.3, 0.6, 0.4, 0.3, INK, 0.5 },
		{ 0.27, 0.71, 0.46, 0.2, GLUM, 0.2 },
	}),
	Hammer = {
		{ 0.42, 0.3, 0.17, 0.66, rgb(236, 196, 140), 0.4, -45 },
		{ 0.1, 0.2, 0.62, 0.28, PAPER, 0.25, -45 },
	},
	Plus = { { 0.4, 0.12, 0.2, 0.76, PAPER, 0.5 }, { 0.12, 0.4, 0.76, 0.2, PAPER, 0.5 } },
	Check = { { 0.1, 0.52, 0.44, 0.18, PAPER, 0.5, 45 }, { 0.28, 0.41, 0.7, 0.18, PAPER, 0.5, -50 } },
	Close = { { 0.06, 0.41, 0.88, 0.18, PAPER, 0.5, 45 }, { 0.06, 0.41, 0.88, 0.18, PAPER, 0.5, -45 } },
	Left = { { 0.2, 0.28, 0.56, 0.18, PAPER, 0.5, -45 }, { 0.2, 0.54, 0.56, 0.18, PAPER, 0.5, 45 } },
	Right = { { 0.24, 0.28, 0.56, 0.18, PAPER, 0.5, 45 }, { 0.24, 0.54, 0.56, 0.18, PAPER, 0.5, -45 } },
	Up = { { 0.06, 0.4, 0.56, 0.2, PAPER, 0.5, -45 }, { 0.38, 0.4, 0.56, 0.2, PAPER, 0.5, 45 } },
	Lock = {
		{ 0.24, 0.06, 0.52, 0.62, INK, 0.5 },
		{ 0.36, 0.18, 0.28, 0.4, PAPER, 0.5 },
		{ 0.12, 0.42, 0.76, 0.52, INK, 0.25 },
		{ 0.44, 0.58, 0.12, 0.2, PAPER, 0.5 },
	},
	Book = {
		{ 0.08, 0.14, 0.4, 0.7, PAPER, 0.14 },
		{ 0.52, 0.14, 0.4, 0.7, PAPER, 0.14 },
		{ 0.16, 0.28, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.16, 0.42, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.16, 0.56, 0.16, 0.07, Theme.Stone, 0.5 },
		{ 0.6, 0.28, 0.24, 0.07, Theme.Stone, 0.5 },
		{ 0.6, 0.42, 0.24, 0.07, Theme.Stone, 0.5 },
	},
	Drain = { -- waves, for the flood
		{ 0.06, 0.2, 0.88, 0.16, PAPER, 0.5 },
		{ 0.2, 0.44, 0.74, 0.16, PAPER, 0.5 },
		{ 0.06, 0.68, 0.6, 0.16, PAPER, 0.5 },
	},
	Gear = {
		{ 0.4, 0.04, 0.2, 0.92, PAPER, 0.3 },
		{ 0.4, 0.04, 0.2, 0.92, PAPER, 0.3, 60 },
		{ 0.4, 0.04, 0.2, 0.92, PAPER, 0.3, 120 },
		{ 0.18, 0.18, 0.64, 0.64, PAPER, 0.5 },
		{ 0.36, 0.36, 0.28, 0.28, Theme.Stone, 0.5 },
	},
	Swords = {
		{ 0.44, 0.02, 0.13, 0.76, rgb(214, 226, 240), 0.4, 42 },
		{ 0.43, 0.02, 0.13, 0.76, PAPER, 0.4, -42 },
		{ 0.1, 0.62, 0.34, 0.1, Theme.Honey, 0.4, 42 },
		{ 0.56, 0.62, 0.34, 0.1, Theme.Honey, 0.4, -42 },
		{ 0.07, 0.78, 0.17, 0.17, Theme.Honey, 0.5 },
		{ 0.76, 0.78, 0.17, 0.17, Theme.Honey, 0.5 },
	},

	-- Town book: one for each section, and one for everything there is to find. No rotated shapes: they are in lists.
	Festival = { -- bunting
		{ 0.04, 0.16, 0.92, 0.07, PAPER, 0.5 },
		{ 0.08, 0.22, 0.22, 0.42, Theme.Honey, 0.25 },
		{ 0.39, 0.22, 0.22, 0.56, rgb(250, 168, 150), 0.25 },
		{ 0.7, 0.22, 0.22, 0.42, rgb(150, 210, 240), 0.25 },
	},
	Places = { -- a signpost
		{ 0.45, 0.08, 0.12, 0.88, rgb(176, 118, 66), 0.3 },
		{ 0.12, 0.16, 0.7, 0.24, PAPER, 0.25 },
		{ 0.22, 0.48, 0.68, 0.22, Theme.Honey, 0.25 },
	},
	Wonder = { -- a crown
		{ 0.08, 0.26, 0.18, 0.5, Theme.Honey, 0.3 },
		{ 0.41, 0.14, 0.18, 0.6, Theme.Honey, 0.3 },
		{ 0.74, 0.26, 0.18, 0.5, Theme.Honey, 0.3 },
		{ 0.08, 0.52, 0.84, 0.34, rgb(255, 205, 84), 0.2 },
		{ 0.42, 0.6, 0.16, 0.16, Theme.Berry, 0.5 },
	},
	QuietFeast = {
		{ 0.3, 0.06, 0.4, 0.4, rgb(255, 205, 84), 0.5 },
		{ 0.06, 0.54, 0.88, 0.12, rgb(176, 118, 66), 0.4 },
		{ 0.16, 0.64, 0.1, 0.3, rgb(150, 96, 52), 0.2 },
		{ 0.74, 0.64, 0.1, 0.3, rgb(150, 96, 52), 0.2 },
		{ 0.24, 0.4, 0.2, 0.17, Theme.Food, 0.5 },
		{ 0.54, 0.44, 0.24, 0.11, rgb(236, 196, 140), 0.5 },
	},
	RainDance = {
		{ 0.08, 0.2, 0.84, 0.3, rgb(166, 186, 206), 0.5 },
		{ 0.26, 0.06, 0.46, 0.4, rgb(166, 186, 206), 0.5 },
		{ 0.18, 0.58, 0.1, 0.22, Theme.Water, 0.5 },
		{ 0.45, 0.66, 0.1, 0.26, Theme.Water, 0.5 },
		{ 0.72, 0.58, 0.1, 0.22, Theme.Water, 0.5 },
	},
	LanternNight = {
		{ 0.4, 0.04, 0.2, 0.14, INK, 0.5 },
		{ 0.24, 0.16, 0.52, 0.1, Theme.Berry, 0.4 },
		{ 0.16, 0.24, 0.68, 0.54, rgb(246, 140, 60), 0.4 },
		{ 0.34, 0.3, 0.32, 0.42, rgb(255, 226, 140), 0.5 },
		{ 0.24, 0.76, 0.52, 0.1, Theme.Berry, 0.4 },
		{ 0.46, 0.86, 0.08, 0.12, Theme.Berry, 0.4 },
	},
	SnowDay = { -- a snowman
		{ 0.16, 0.48, 0.68, 0.5, rgb(214, 230, 244), 0.5 },
		{ 0.28, 0.16, 0.44, 0.42, rgb(236, 244, 252), 0.5 },
		{ 0.3, 0.04, 0.4, 0.16, INK, 0.2 },
		{ 0.38, 0.28, 0.07, 0.09, INK, 0.5 },
		{ 0.55, 0.28, 0.07, 0.09, INK, 0.5 },
		{ 0.44, 0.38, 0.24, 0.07, Theme.Persimmon, 0.5 },
	},
	Regatta = {
		{ 0.46, 0.06, 0.07, 0.6, rgb(122, 80, 48), 0.3 },
		{ 0.54, 0.1, 0.32, 0.44, PAPER, 0.3 },
		{ 0.24, 0.24, 0.2, 0.3, Theme.Food, 0.3 },
		{ 0.1, 0.6, 0.8, 0.22, rgb(176, 118, 66), 0.45 },
		{ 0.02, 0.8, 0.96, 0.14, Theme.Water, 0.5 },
	},
	TwoTowns = {
		{ 0.04, 0.4, 0.34, 0.44, Theme.Honey, 0.12 },
		{ 0.0, 0.28, 0.42, 0.18, Theme.Food, 0.4 },
		{ 0.62, 0.4, 0.34, 0.44, rgb(236, 220, 190), 0.12 },
		{ 0.58, 0.28, 0.42, 0.18, Theme.Sky, 0.4 },
		{ 0.3, 0.72, 0.4, 0.12, rgb(150, 96, 52), 0.5 },
		{ 0.16, 0.6, 0.12, 0.24, INK, 0.3 },
		{ 0.73, 0.6, 0.12, 0.24, INK, 0.3 },
	},
	OldBoot = {
		{ 0.24, 0.08, 0.36, 0.74, rgb(150, 96, 52), 0.2 },
		{ 0.24, 0.5, 0.7, 0.34, rgb(150, 96, 52), 0.45 },
		{ 0.2, 0.06, 0.44, 0.14, rgb(196, 142, 88), 0.4 },
		{ 0.22, 0.82, 0.72, 0.1, INK, 0.3 },
	},
	TeaTable = {
		{ 0.62, 0.34, 0.3, 0.32, rgb(150, 190, 206), 0.5 },
		{ 0.68, 0.41, 0.16, 0.18, Theme.PaperDeep, 0.5 },
		{ 0.14, 0.26, 0.6, 0.5, rgb(150, 190, 206), 0.3 },
		{ 0.18, 0.26, 0.52, 0.12, rgb(150, 96, 52), 0.5 },
		{ 0.06, 0.8, 0.8, 0.1, Theme.Stone, 0.5 },
	},
	SingingStones = {
		{ 0.06, 0.4, 0.24, 0.54, rgb(134, 147, 170), 0.4 },
		{ 0.37, 0.18, 0.28, 0.76, rgb(163, 172, 190), 0.4 },
		{ 0.72, 0.46, 0.22, 0.48, rgb(134, 147, 170), 0.4 },
		{ 0.46, 0.42, 0.1, 0.14, INK, 0.5 },
		{ 0.76, 0.12, 0.05, 0.22, INK, 0.3 },
		{ 0.66, 0.28, 0.14, 0.1, INK, 0.5 },
	},
	SunkenBell = {
		{ 0.42, 0.04, 0.16, 0.16, rgb(176, 118, 66), 0.5 },
		{ 0.24, 0.14, 0.52, 0.56, rgb(226, 170, 60), 0.45 },
		{ 0.24, 0.42, 0.52, 0.3, rgb(226, 170, 60), 0.1 },
		{ 0.12, 0.66, 0.76, 0.12, rgb(196, 138, 44), 0.5 },
		{ 0.42, 0.78, 0.16, 0.14, INK, 0.5 },
	},
	SummitChair = {
		{ 0.2, 0.06, 0.16, 0.86, rgb(150, 96, 52), 0.3 },
		{ 0.2, 0.12, 0.2, 0.4, Theme.Food, 0.3 },
		{ 0.2, 0.52, 0.62, 0.14, rgb(176, 118, 66), 0.3 },
		{ 0.68, 0.6, 0.14, 0.32, rgb(150, 96, 52), 0.3 },
		{ 0.04, 0.9, 0.92, 0.08, rgb(214, 230, 244), 0.5 },
	},
	Lighthouse = {
		{ 0.32, 0.3, 0.36, 0.62, rgb(236, 240, 244), 0.1 },
		{ 0.32, 0.44, 0.36, 0.14, Theme.Food, 0 },
		{ 0.32, 0.72, 0.36, 0.14, Theme.Food, 0 },
		{ 0.04, 0.16, 0.92, 0.1, rgb(255, 226, 140), 0.5 },
		{ 0.38, 0.12, 0.24, 0.2, rgb(255, 205, 84), 0.2 },
		{ 0.34, 0.04, 0.32, 0.1, Theme.Berry, 0.5 },
		{ 0.18, 0.9, 0.64, 0.08, Theme.Stone, 0.5 },
	},
	FallenGiant = { -- a stone head in the grass
		{ 0.2, 0.12, 0.6, 0.74, rgb(163, 172, 180), 0.35 },
		{ 0.3, 0.38, 0.14, 0.08, INK, 0.5 },
		{ 0.56, 0.38, 0.14, 0.08, INK, 0.5 },
		{ 0.45, 0.42, 0.1, 0.2, rgb(134, 144, 154), 0.4 },
		{ 0.16, 0.1, 0.4, 0.14, Theme.Leaf, 0.5 },
		{ 0.02, 0.78, 0.96, 0.18, Theme.Leaf, 0.5 },
	},
	FireflyHollow = { -- a jar
		{ 0.3, 0.06, 0.4, 0.14, rgb(176, 118, 66), 0.3 },
		{ 0.18, 0.18, 0.64, 0.76, rgb(88, 110, 140), 0.25 },
		{ 0.3, 0.38, 0.16, 0.16, rgb(255, 232, 120), 0.5 },
		{ 0.54, 0.56, 0.18, 0.18, rgb(255, 232, 120), 0.5 },
		{ 0.34, 0.72, 0.1, 0.1, rgb(255, 232, 120), 0.5 },
	},
	HatStump = {
		{ 0.2, 0.52, 0.6, 0.42, rgb(150, 96, 52), 0.15 },
		{ 0.16, 0.48, 0.68, 0.16, rgb(236, 196, 140), 0.5 },
		{ 0.12, 0.38, 0.76, 0.11, rgb(88, 66, 130), 0.5 },
		{ 0.28, 0.08, 0.44, 0.34, rgb(88, 66, 130), 0.25 },
		{ 0.28, 0.3, 0.44, 0.08, Theme.Honey, 0 },
	},
	MarbleRing = {
		{ 0.04, 0.04, 0.92, 0.92, rgb(206, 178, 130), 0.5 },
		{ 0.12, 0.12, 0.76, 0.76, rgb(236, 214, 170), 0.5 },
		{ 0.24, 0.3, 0.26, 0.26, Theme.Sky, 0.5 },
		{ 0.54, 0.24, 0.2, 0.2, Theme.Leaf, 0.5 },
		{ 0.48, 0.54, 0.24, 0.24, Theme.Food, 0.5 },
	},
	-- Where a building can stand
	Inside = { -- a little door
		{ 0.14, 0.02, 0.72, 0.6, PAPER, 0.5 },
		{ 0.14, 0.32, 0.72, 0.66, PAPER, 0.08 },
		{ 0.34, 0.3, 0.32, 0.4, Theme.Persimmon, 0.5 },
		{ 0.34, 0.5, 0.32, 0.48, Theme.Persimmon, 0 },
	},
	Outside = { -- the sun
		{ 0.24, 0.24, 0.52, 0.52, PAPER, 0.5 },
		{ 0.42, 0, 0.16, 0.16, PAPER, 0.5 },
		{ 0.42, 0.84, 0.16, 0.16, PAPER, 0.5 },
		{ 0, 0.42, 0.16, 0.16, PAPER, 0.5 },
		{ 0.84, 0.42, 0.16, 0.16, PAPER, 0.5 },
	},
	Chest = { -- a golem with caves in its chest, lights in them and the heart on top
		{ 0.02, 0.24, 0.96, 0.4, rgb(134, 132, 124), 0.4 },
		{ 0.34, 0, 0.32, 0.26, rgb(158, 156, 146), 0.3 },
		{ 0.14, 0.16, 0.72, 0.8, rgb(158, 156, 146), 0.2 },
		{ 0.26, 0.24, 0.48, 0.28, INK, 0.5 },
		{ 0.52, 0.4, 0.14, 0.3, INK, 0.4 },
		{ 0.24, 0.58, 0.46, 0.26, INK, 0.45 },
		{ 0.41, 0.29, 0.18, 0.18, Theme.Honey, 0.5 },
		{ 0.31, 0.67, 0.1, 0.1, rgb(255, 226, 140), 0.3 },
		{ 0.5, 0.67, 0.1, 0.1, rgb(255, 226, 140), 0.3 },
	},

	-- Tools for a cave
	Dig = { -- a pickaxe
		{ 0.44, 0.2, 0.14, 0.76, rgb(236, 196, 140), 0.4, 45 },
		{ 0.24, 0.2, 0.3, 0.17, PAPER, 0.5, -8 },
		{ 0.4, 0.17, 0.42, 0.2, PAPER, 0.4, 45 },
		{ 0.64, 0.45, 0.17, 0.32, PAPER, 0.5, 8 },
	},
	Fill = { -- a pile of stones
		{ 0.04, 0.56, 0.46, 0.36, rgb(214, 208, 194), 0.34 },
		{ 0.5, 0.52, 0.46, 0.4, PAPER, 0.34 },
		{ 0.27, 0.16, 0.46, 0.4, rgb(236, 230, 216), 0.36 },
	},
	House = {
		{ 0.62, 0.1, 0.13, 0.3, rgb(236, 196, 140), 0.1 },
		{ 0.21, 0.14, 0.58, 0.58, rgb(250, 168, 150), 0.14, 45 },
		{ 0.17, 0.44, 0.66, 0.5, PAPER, 0.08 },
		{ 0.41, 0.6, 0.2, 0.34, rgb(150, 96, 52), 0.2 },
	},
	Undo = { -- an arrow going back
		{ 0.5, 0.26, 0.42, 0.56, PAPER, 0.5 },
		{ 0.4, 0.42, 0.36, 0.24, Theme.Stone, 0.5 },
		{ 0.28, 0.66, 0.42, 0.16, PAPER, 0.5 },
		{ 0.24, 0.26, 0.46, 0.16, PAPER, 0.4 },
		{ 0.06, 0.18, 0.36, 0.14, PAPER, 0.5, -45 },
		{ 0.06, 0.36, 0.36, 0.14, PAPER, 0.5, 45 },
	},
	Decor = { -- a fern in a pot
		{ 0.44, 0.1, 0.13, 0.5, rgb(170, 220, 120), 0.5 },
		{ 0.18, 0.2, 0.36, 0.15, rgb(170, 220, 120), 0.5, 35 },
		{ 0.47, 0.2, 0.36, 0.15, rgb(170, 220, 120), 0.5, -35 },
		{ 0.24, 0.54, 0.52, 0.14, PAPER, 0.4 },
		{ 0.29, 0.62, 0.42, 0.32, PAPER, 0.25 },
	},
	Hand = { -- a pointing finger, its tip at the top left
		{ 0.12, 0.02, 0.27, 0.62, INK, 0.5 },
		{ 0.12, 0.4, 0.74, 0.58, INK, 0.42 },
		{ 0.17, 0.07, 0.17, 0.6, PAPER, 0.5 },
		{ 0.17, 0.45, 0.64, 0.48, PAPER, 0.42 },
		{ 0.38, 0.45, 0.04, 0.2, Theme.PaperEdge, 0.5 },
		{ 0.54, 0.45, 0.04, 0.2, Theme.PaperEdge, 0.5 },
		{ 0.69, 0.47, 0.04, 0.18, Theme.PaperEdge, 0.5 },
	},
	Mouse = { -- its left button held
		{ 0.14, 0.02, 0.72, 0.96, INK, 0.5 },
		{ 0.2, 0.08, 0.6, 0.84, PAPER, 0.5 },
		{ 0.2, 0.08, 0.28, 0.36, Theme.Honey, 0.5 },
		{ 0.34, 0.08, 0.14, 0.36, Theme.Honey, 0 },
		{ 0.2, 0.26, 0.28, 0.18, Theme.Honey, 0 },
		{ 0.47, 0.08, 0.06, 0.38, INK, 0 },
	},
	Crystal = {
		{ 0.36, 0.08, 0.28, 0.82, rgb(214, 160, 255), 0.35 },
		{ 0.12, 0.38, 0.24, 0.5, rgb(176, 116, 236), 0.35 },
		{ 0.64, 0.46, 0.24, 0.42, rgb(176, 116, 236), 0.35 },
		{ 0.42, 0.18, 0.08, 0.4, PAPER, 0.5 },
	},
	Fossil = { -- a snail turned to stone
		{ 0.06, 0.06, 0.88, 0.88, rgb(206, 186, 150), 0.5 },
		{ 0.18, 0.2, 0.66, 0.66, rgb(150, 124, 92), 0.5 },
		{ 0.24, 0.24, 0.52, 0.52, rgb(236, 220, 190), 0.5 },
		{ 0.36, 0.36, 0.32, 0.32, rgb(150, 124, 92), 0.5 },
		{ 0.4, 0.38, 0.2, 0.2, rgb(236, 220, 190), 0.5 },
	},
	Golem = { -- a face of stone, for the book
		{ 0.08, 0.14, 0.84, 0.78, rgb(214, 208, 194), 0.3 },
		{ 0.24, 0.42, 0.18, 0.2, INK, 0.35 },
		{ 0.58, 0.42, 0.18, 0.2, INK, 0.35 },
		{ 0.06, 0.06, 0.5, 0.24, Theme.Leaf, 0.5 },
	},
	Alert = { { 0.4, 0.08, 0.2, 0.54, PAPER, 0.5 }, { 0.39, 0.72, 0.22, 0.22, PAPER, 0.5 } },
}

local Icons = {}

function Icons.Exists(name: string): boolean
	return shapes[name] ~= nil
end

-- Fills the holder unless it already shows that picture. With `shade` everything takes that one colour.
local function draw(holder: Frame, key: string, list: { Shape }, shade: Color3?)
	if shade then
		key ..= " shade"
	end
	if holder:GetAttribute("Icon") == key then
		return
	end
	holder:SetAttribute("Icon", key)
	holder:ClearAllChildren()
	for index, shape in list do
		local part = Instance.new("Frame")
		part.BorderSizePixel = 0
		part.Position = UDim2.fromScale(shape[1], shape[2])
		part.Size = UDim2.fromScale(shape[3], shape[4])
		part.BackgroundColor3 = shade or shape[5]
		part.Rotation = shape[7] or 0
		part.ZIndex = index
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape[6], 0)
		corner.Parent = part
		part.Parent = holder
	end
end

-- Fills `holder` with the icon, replacing the one there. With `shade` it is a silhouette.
function Icons.Draw(holder: Frame, name: string, shade: Color3?)
	draw(holder, name, shapes[name] or {}, shade)
end

local function hatShapes(hat: string, color: Color3): { Shape }
	if hat == "Tall" then
		return { { 0.2, 0.2, 0.6, 0.08, color, 0.5 }, { 0.3, 0, 0.4, 0.24, color, 0.15 } }
	elseif hat == "Wide" then
		return { { 0.04, 0.2, 0.92, 0.09, color, 0.5 }, { 0.28, 0.06, 0.44, 0.2, color, 0.45 } }
	elseif hat == "Cap" then
		return { { 0.25, 0.12, 0.5, 0.18, color, 0.5 }, { 0.46, 0.22, 0.42, 0.08, color, 0.5 } }
	elseif hat == "Crown" then
		return {
			{ 0.27, 0.12, 0.46, 0.15, Theme.Honey, 0.1 },
			{ 0.27, 0.02, 0.11, 0.16, Theme.Honey, 0.3 },
			{ 0.445, 0, 0.11, 0.16, Theme.Honey, 0.3 },
			{ 0.62, 0.02, 0.11, 0.16, Theme.Honey, 0.3 },
		}
	elseif hat == "Flower" then
		return {
			{ 0.25, 0.14, 0.5, 0.14, Theme.Leaf, 0.5 },
			{ 0.38, 0, 0.14, 0.14, rgb(250, 168, 150), 0.5 },
			{ 0.5, 0, 0.14, 0.14, rgb(250, 168, 150), 0.5 },
			{ 0.44, 0.1, 0.14, 0.14, rgb(250, 168, 150), 0.5 },
			{ 0.455, 0.055, 0.1, 0.1, Theme.Honey, 0.5 },
		}
	end
	return {}
end

-- One of the named residents, in their coat and hat.
function Icons.DrawPerson(holder: Frame, coat: Color3, hat: string, shade: Color3?)
	local dark = coat:Lerp(INK, 0.45)
	local list: { Shape } = {
		{ 0.14, 0.58, 0.72, 0.42, coat, 0.45 },
		{ 0.46, 0.66, 0.08, 0.3, dark, 0.3 },
		{ 0.28, 0.18, 0.44, 0.44, rgb(250, 208, 164), 0.5 },
		{ 0.38, 0.38, 0.07, 0.09, INK, 0.5 },
		{ 0.55, 0.38, 0.07, 0.09, INK, 0.5 },
	}
	if hat == "Hood" then
		table.insert(list, 1, { 0.2, 0.06, 0.6, 0.62, dark, 0.5 })
	end
	for _, shape in hatShapes(hat, dark) do
		table.insert(list, shape)
	end
	draw(holder, `Person {hat} {coat:ToHex()}`, list, shade)
end

-- A golem of one kind of stone: head and shoulders, moss on top, light in the eyes and the heart.
function Icons.DrawGolem(
	holder: Frame,
	key: string,
	stone: Color3,
	dark: Color3,
	accent: Color3,
	glow: Color3,
	shade: Color3?
)
	draw(holder, `Golem {key}`, {
		{ 0, 0.5, 0.4, 0.42, dark, 0.45 },
		{ 0.6, 0.5, 0.4, 0.42, dark, 0.45 },
		{ 0, 0.46, 0.34, 0.16, accent, 0.5 },
		{ 0.66, 0.46, 0.34, 0.16, accent, 0.5 },
		{ 0.18, 0.5, 0.64, 0.5, stone, 0.2 },
		{ 0.34, 0.62, 0.32, 0.34, dark, 0.2 },
		{ 0.42, 0.68, 0.16, 0.18, glow, 0.5 },
		{ 0.26, 0.08, 0.48, 0.46, stone, 0.3 },
		{ 0.26, 0.36, 0.48, 0.07, dark, 0.3 },
		{ 0.34, 0.24, 0.11, 0.11, glow, 0.35 },
		{ 0.55, 0.24, 0.11, 0.11, glow, 0.35 },
		{ 0.24, 0.02, 0.4, 0.14, accent, 0.5 },
	}, shade)
end

return Icons
