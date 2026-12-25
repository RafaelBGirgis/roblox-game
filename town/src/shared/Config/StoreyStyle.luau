--!strict
-- How a storey looks (client/City/StoreyLand, STOREYS.md): a timber floor over part of a cavern, with the stairs that lead up to
-- it. Shared/StoreyShape reads the sizes that the hero feels as well. Lengths are cells unless they say otherwise; lists go by
-- level of detail, 1 to 4.
local rgb = Color3.fromRGB

return table.freeze({
	Thick = 0.24, -- of the planks: their top is the floor

	RoadDeep = 0.12, -- of a street from its top down: it must not come out under the planks

	Colors = table.freeze({
		Plank = rgb(188, 132, 82),
		Dark = rgb(126, 82, 50), -- beams, posts and railings
		Stair = rgb(178, 122, 74),
	}),
	Tint = 0.12, -- lighter or darker, from one band of planks to the next

	-- Planks: slabs of so many rows, one tint each, and no longer than so many cells, so that one that is seen through before
	-- the camera on foot is not half the floor
	Planks = table.freeze({
		Rows = table.freeze({ 44, 22, 11, 11 }),
		Long = table.freeze({ 48, 24, 16, 16 }),
	}),

	-- The beam under an open edge, and those from post to post under the floor
	Beam = table.freeze({ High = 0.42, Wide = 0.36, In = 0.2 }),
	Girder = table.freeze({ High = 0.3, Wide = 0.34, From = 2 }),

	-- Posts stand on free ground of the floors below: never on a road, a way, stairs, the heart's hollow or a building
	Post = table.freeze({
		Wide = 0.4,
		Inner = 12, -- cells between those that stand under the floor
		Apart = 3, -- none stands nearer to another than this
		Look = 2, -- so far a post may move from its place to find free ground
		Out = 0.28, -- from the middle of its cell towards the open edge
	}),

	-- Where there is a drop. A cell beside the edge counts as one where the ceiling is higher than the floor
	Rail = table.freeze({
		High = 0.62,
		Thick = 0.13,
		In = 0.12, -- from the edge
		Every = table.freeze({ 0, 8, 6, 4 }), -- cells between its posts; 0: none
		Middle = 5, -- from this level on there is a second bar: none, there is no such level
	}),

	-- Winding stairs in their two by two cells, round a post in the middle, twice around: flat for the first and the last eighth of
	-- a turn, where one comes in and steps off
	Stairs = table.freeze({
		Turns = 2,
		Ends = 2, -- slabs of the flat piece at the top
		Steps = table.freeze({ 8, 12, 18, 18 }),
		Thick = 0.24,
		Post = 0.36, -- the one in the middle
		Corner = 0.2, -- those at the corners
		RailFrom = 3, -- the level from which they have a railing
		RailHigh = 0.62,
		-- What the hero walks on: a plate a step, tilted so that they join at this distance from the middle
		Walk = 0.6,
		Plates = 24,
		PlateEnds = 4, -- and for the flat piece at the top: narrow, so that none lies over the last step
		PlateThick = 0.12,
		Door = 2.3, -- of the way in below
		Open = 0.85, -- so much of a cell is open where one steps off above
		-- While its storey is not shown, so many times around it is still seen from the floor below
		Stub = 1,
	}),

	-- The rock from above goes up to the storey's ceiling, but only where its face is turned to the camera at least this much (the
	-- cosine), asked anew at each of so many headings of the camera
	Cut = table.freeze({ Headings = 24, Faces = 0.1 }),

	-- Where a floor is to be laid
	Marked = table.freeze({ Color = rgb(255, 222, 160), Clear = 0.55, Thick = 0.1, Gap = 0.06 }),

	-- From above, over everything lower than the floor that is looked at: one dark pane that is seen through. Nothing below it
	-- changes, so nothing has to be put back.
	Shade = table.freeze({
		Color = rgb(13, 12, 19),
		Clear = 0.56,
		Under = 0.75, -- below the floor
		Around = 14, -- cells further than the grid on each side
		Thick = 0.02,
	}),

	-- Real lights of its lamps; the cavern below has its own (CavernStyle.Lamp)
	Lights = table.freeze({ 0, 1, 2, 4 }),
})
