--!strict
-- How shapes from Blender come into the picture for the first time (client/Town/Reveal). On Windows each of them holds the
-- picture up for 40 to 80 ms then (measured in Studio on Rafael's PC), and never again.
return table.freeze({
	-- Behind the cover: this many in one frame, then so many frames of rest, in which their cost shows
	Block = 6,
	Rest = 3,
	Ahead = 30, -- studs in front of the camera
	Size = 0.5, -- the longest side; big enough to be drawn at all
	-- Pictures on cards: a frame longer than this is followed by a pause, this many times as long
	Slow = 0.034,
	Pause = 1.5,
})
