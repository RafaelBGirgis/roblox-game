--!strict
-- How shapes from Blender come into the picture for the first time (client/Town/Reveal). On Windows that holds the picture up,
-- 16 ms and more for each (measured in Studio on Rafael's PC), and never again.
return table.freeze({
	-- Behind the cover: so many in one frame, by turns, then a rest until the frames are as quick as before, or for RestMost
	-- seconds. The log tells which number is the cheapest for each shape ("[Pace] first look").
	Blocks = { 6, 24, 60 },
	RestMost = 1.5,
	Quick = 1.5, -- times the usual frame: quick again
	Usual = 1 / 60, -- seconds of a frame at best; measured first, over so many frames
	Sample = 9,
	Ahead = 30, -- studs in front of the camera
	Size = 0.5, -- the longest side; big enough to be drawn at all
	Look = 0.5, -- seconds without another shape in the world: all are there
	-- Pictures on cards: a frame longer than this is followed by a pause, this many times as long
	Slow = 0.034,
	Pause = 1.5,
})
