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
}

local rgb = Color3.fromRGB

local Neutral: Mood = {
	Density = 0.27,
	Offset = 0.15,
	Haze = 1.5,
	Glare = 0.25,
	Color = rgb(226, 230, 222),
	Decay = rgb(214, 184, 140),
	Tint = rgb(255, 255, 255),
	Saturation = 0,
	Contrast = 0,
	Drizzle = 0,
}

local function mood(
	air: { number }, -- density, offset, haze, glare
	color: Color3,
	decay: Color3,
	tint: Color3,
	saturation: number,
	contrast: number,
	drizzle: number?
): Mood
	return {
		Density = air[1],
		Offset = air[2],
		Haze = air[3],
		Glare = air[4],
		Color = color,
		Decay = decay,
		Tint = tint,
		Saturation = saturation,
		Contrast = contrast,
		Drizzle = drizzle or 0,
	}
end

local Moods: { [RegionConfig.RegionId]: Mood } = {
	Home = Neutral,
	-- Soft grey-gold, drizzle
	Fen = mood({ 0.32, 0.1, 2.3, 0.1 }, rgb(218, 214, 194), rgb(198, 184, 142), rgb(252, 249, 236), -0.07, 0, 1),
	-- Clear cold blue
	Frostcrown = mood({ 0.22, 0.2, 0.8, 0.2 }, rgb(208, 225, 242), rgb(154, 188, 222), rgb(242, 247, 255), 0.02, 0.03),
	-- Golden
	Downs = mood({ 0.25, 0.15, 1.4, 0.4 }, rgb(238, 227, 198), rgb(232, 198, 132), rgb(255, 250, 235), 0.05, 0),
	-- The rose mist of a dawn
	Rest = mood({ 0.31, 0.12, 2.1, 0.2 }, rgb(236, 218, 214), rgb(226, 180, 174), rgb(255, 246, 242), -0.02, 0),
	-- Green shade with amber light in it: the trees make it dark enough
	Elderwood = mood({ 0.25, 0.16, 1.4, 0.3 }, rgb(224, 230, 202), rgb(214, 200, 132), rgb(255, 253, 240), 0.07, 0.02),
	-- Hot apricot
	RedSteps = mood({ 0.27, 0.15, 1.7, 0.4 }, rgb(242, 216, 186), rgb(232, 162, 110), rgb(255, 245, 231), 0.03, 0),
	-- Clear and warm
	Shallows = mood({ 0.21, 0.2, 1, 0.4 }, rgb(222, 234, 230), rgb(226, 208, 166), rgb(255, 253, 244), 0.07, 0.01),
}

return table.freeze({
	Neutral = Neutral,
	Moods = Moods,
	Above = 900, -- higher than this there is no weather: the mine
	Seconds = 3.5, -- time to come most of the way to the mood of where one is
	AskSeconds = 0.25, -- how often it is asked where that is
	Night = 0.45, -- share of a mood that is left at night
	DrizzleRate = 90, -- fine drops a second around the camera, before Settings.Particles
})
