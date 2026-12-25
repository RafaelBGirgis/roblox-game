--!strict
-- The mood of each area: its air and a breath of colour, mixed as a golem walks from one into the next. Always bright and
-- natural (Rafael): nothing here makes the picture darker than the neutral one by more than a hair.
local RegionConfig = require(script.Parent.RegionConfig)

export type Mood = {
	-- Of the Atmosphere. Neutral is what WorldService sets.
	Density: number,
	Offset: number,
	Haze: number,
	Glare: number,
	Color: Color3, -- of the haze, and the sky near the horizon
	Decay: Color3, -- of the haze away from the sun
	-- Of the whole picture
	Tint: Color3,
	Saturation: number,
	Contrast: number,
	Drizzle: number, -- 0..1
	-- Of the Clouds in the sky
	Cover: number,
	Thick: number,
	Clouds: Color3,
}

local rgb = Color3.fromRGB

-- Tuned by eye in Studio in the late afternoon; Neutral and Home in the morning, when more haze than this turned the
-- meadow and its sky a milky grey. Haze under about 2 lets the bright blue of the default sky through.
local Neutral: Mood = {
	Density = 0.2,
	Offset = 0.1,
	Haze = 1,
	Glare = 0.4,
	Color = rgb(200, 222, 246),
	Decay = rgb(254, 228, 184),
	Tint = rgb(255, 255, 255),
	Saturation = 0,
	Contrast = 0,
	Drizzle = 0,
	Cover = 0.55,
	Thick = 0.35,
	Clouds = rgb(255, 246, 232),
}

-- The air of the night, everywhere
local Night: Mood = {
	Density = 0.3,
	Offset = 0.1,
	Haze = 2.2,
	Glare = 0.3,
	Color = rgb(120, 146, 196),
	Decay = rgb(80, 100, 152),
	Tint = rgb(255, 255, 255),
	Saturation = 0,
	Contrast = 0,
	Drizzle = 0,
	Cover = 0.5,
	Thick = 0.35,
	Clouds = rgb(112, 128, 172),
}

local Moods: { [RegionConfig.RegionId]: Mood } = {
	-- Fresh and golden
	Home = {
		Density = 0.2,
		Offset = 0.1,
		Haze = 1,
		Glare = 0.4,
		Color = rgb(200, 222, 246),
		Decay = rgb(254, 228, 184),
		Tint = rgb(255, 251, 243),
		Saturation = -0.02,
		Contrast = 0.06,
		Drizzle = 0,
		Cover = 0.55,
		Thick = 0.35,
		Clouds = rgb(255, 246, 232),
	},
	-- Soft grey-gold, overcast, drizzle
	Fen = {
		Density = 0.32,
		Offset = 0,
		Haze = 2.8,
		Glare = 0.35,
		Color = rgb(236, 222, 204),
		Decay = rgb(240, 222, 190),
		Tint = rgb(252, 249, 238),
		Saturation = -0.08,
		Contrast = 0.03,
		Drizzle = 1,
		Cover = 0.9,
		Thick = 0.5,
		Clouds = rgb(236, 230, 216),
	},
	-- Clear cold blue
	Frostcrown = {
		Density = 0.27,
		Offset = 0.15,
		Haze = 2.4,
		Glare = 0.3,
		Color = rgb(206, 220, 236),
		Decay = rgb(222, 230, 242),
		Tint = rgb(246, 250, 255),
		Saturation = -0.02,
		Contrast = 0.07,
		Drizzle = 0,
		Cover = 0.58,
		Thick = 0.35,
		Clouds = rgb(255, 255, 255),
	},
	-- Golden
	Downs = {
		Density = 0.3,
		Offset = 0.1,
		Haze = 2.35,
		Glare = 0.6,
		Color = rgb(220, 222, 222),
		Decay = rgb(255, 220, 158),
		Tint = rgb(255, 248, 232),
		Saturation = 0,
		Contrast = 0.06,
		Drizzle = 0,
		Cover = 0.55,
		Thick = 0.35,
		Clouds = rgb(255, 246, 232),
	},
	-- The rose mist of a dawn
	Rest = {
		Density = 0.33,
		Offset = 0.05,
		Haze = 2.6,
		Glare = 0.3,
		Color = rgb(244, 216, 214),
		Decay = rgb(250, 204, 190),
		Tint = rgb(255, 248, 244),
		Saturation = -0.04,
		Contrast = 0.04,
		Drizzle = 0,
		Cover = 0.6,
		Thick = 0.35,
		Clouds = rgb(255, 232, 224),
	},
	-- Green shade with amber light in it
	Elderwood = {
		Density = 0.32,
		Offset = 0,
		Haze = 2.5,
		Glare = 0.3,
		Color = rgb(224, 224, 194),
		Decay = rgb(244, 222, 158),
		Tint = rgb(254, 253, 240),
		Saturation = 0,
		Contrast = 0.06,
		Drizzle = 0,
		Cover = 0.55,
		Thick = 0.35,
		Clouds = rgb(255, 246, 232),
	},
	-- Hot apricot
	RedSteps = {
		Density = 0.29,
		Offset = 0.05,
		Haze = 2.5,
		Glare = 0.5,
		Color = rgb(244, 220, 192),
		Decay = rgb(250, 196, 144),
		Tint = rgb(255, 248, 238),
		Saturation = -0.03,
		Contrast = 0.05,
		Drizzle = 0,
		Cover = 0.45,
		Thick = 0.3,
		Clouds = rgb(255, 236, 214),
	},
	-- Clear and warm
	Shallows = {
		Density = 0.27,
		Offset = 0.12,
		Haze = 2.15,
		Glare = 0.4,
		Color = rgb(196, 224, 246),
		Decay = rgb(252, 234, 204),
		Tint = rgb(255, 253, 247),
		Saturation = 0.03,
		Contrast = 0.06,
		Drizzle = 0,
		Cover = 0.5,
		Thick = 0.35,
		Clouds = rgb(255, 250, 240),
	},
}

return table.freeze({
	Neutral = Neutral,
	NightAir = Night,
	Moods = Moods,
	Above = 900, -- higher than this there is no weather: the mine
	Seconds = 3.5, -- time to come most of the way to the mood of where one is
	AskSeconds = 0.25, -- how often it is asked where that is
	Night = 0.25, -- share of a mood that is left at night
	DrizzleRate = 90, -- fine drops a second around the camera, before Settings.Particles
})
