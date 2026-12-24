--!strict
-- The land: which parts of the body can be built on, and where each plot lies.
--
-- Positions are in "body units" on an unscaled R15 body (UpperTorso 2 x 1.6 x 1, Head about 1.2), relative to the
-- district's deck: X to the body's right, Y up, Z towards the body's back. Shared/Body turns them into world space.
-- `Deck` is the centre of the ground, as an offset from the centre of `BodyPart`.
local Types = require(script.Parent.Parent.Types)

export type District = {
	Name: string,
	BodyPart: string,
	Deck: Vector3,
	Size: Vector2, -- X by Z of the ground
	Plots: { Vector3 }, -- centre of each plot, relative to Deck
	PlotSize: number,
	UnlockPopulation: number,
	-- Local climate: how much of each thing reaches this district.
	SunShare: number,
	RainShare: number,
	WindShare: number,
	QuakeShare: number,
	Hint: string,
	Order: number,
}

local DistrictConfig: { [Types.DistrictId]: District } = {
	-- The shoulders stand 0.28 above the torso: a swinging blocky arm reaches 0.27 above it and must stay in the earth.
	LeftShoulder = {
		Name = "Left Shoulder",
		BodyPart = "UpperTorso",
		Deck = Vector3.new(-1.36, 1.08, 0),
		Size = Vector2.new(1.36, 1.5),
		Plots = {
			Vector3.new(-0.38, 0, -0.44),
			Vector3.new(0.12, 0, -0.44),
			Vector3.new(-0.38, 0, 0.02),
			Vector3.new(0.12, 0, 0.02),
			Vector3.new(-0.38, 0, 0.48),
			Vector3.new(0.12, 0, 0.48),
		},
		PlotSize = 0.42,
		UnlockPopulation = 0,
		SunShare = 1,
		RainShare = 1,
		WindShare = 0.7,
		QuakeShare = 1,
		Hint = "Sunny and open. Good for farms.",
		Order = 1,
	},
	RightShoulder = {
		Name = "Right Shoulder",
		BodyPart = "UpperTorso",
		Deck = Vector3.new(1.36, 1.08, 0),
		Size = Vector2.new(1.36, 1.5),
		Plots = {
			Vector3.new(0.38, 0, -0.44),
			Vector3.new(-0.12, 0, -0.44),
			Vector3.new(0.38, 0, 0.02),
			Vector3.new(-0.12, 0, 0.02),
			Vector3.new(0.38, 0, 0.48),
			Vector3.new(-0.12, 0, 0.48),
		},
		PlotSize = 0.42,
		UnlockPopulation = 12,
		SunShare = 1,
		RainShare = 1,
		WindShare = 0.7,
		QuakeShare = 1,
		Hint = "Sunny and open. Good for farms.",
		Order = 2,
	},
	Back = {
		Name = "Back",
		BodyPart = "UpperTorso",
		Deck = Vector3.new(0, -0.1, 0.95),
		Size = Vector2.new(2, 1.2),
		-- Three shelves going down the back like rice terraces, far enough apart that roofs clear the shelf above.
		Plots = {
			Vector3.new(-0.6, 0.45, -0.24),
			Vector3.new(0, 0.45, -0.24),
			Vector3.new(0.6, 0.45, -0.24),
			Vector3.new(-0.6, -0.15, 0.12),
			Vector3.new(0, -0.15, 0.12),
			Vector3.new(0.6, -0.15, 0.12),
			Vector3.new(-0.35, -0.75, 0.48),
			Vector3.new(0.35, -0.75, 0.48),
		},
		PlotSize = 0.46,
		UnlockPopulation = 27,
		SunShare = 0.5,
		RainShare = 0.5,
		WindShare = 0.2,
		QuakeShare = 0.4,
		Hint = "Sheltered. Quakes and rain are weaker here.",
		Order = 3,
	},
	Head = {
		Name = "Head",
		BodyPart = "Head",
		Deck = Vector3.new(0, 0.66, 0),
		Size = Vector2.new(1.5, 1.5),
		Plots = {
			Vector3.new(0, 0, -0.42),
			Vector3.new(0.42, 0, -0.08),
			Vector3.new(0.27, 0, 0.42),
			Vector3.new(-0.27, 0, 0.42),
			Vector3.new(-0.42, 0, -0.08),
		},
		PlotSize = 0.42,
		UnlockPopulation = 50,
		SunShare = 1,
		RainShare = 1.2,
		WindShare = 1.5,
		QuakeShare = 0.8,
		Hint = "High and windy. Windmills love it.",
		Order = 4,
	},
}

for _, district in DistrictConfig do
	table.freeze(district.Plots)
	table.freeze(district)
end

return table.freeze(DistrictConfig)
