--!strict
-- How shapes from Blender come into the picture for the first time (client/Town/Reveal). On Windows that holds the picture up,
-- 16 ms and more for each (measured in Studio on Rafael's PC), and never again.
return table.freeze({
	-- So many in one frame, then a rest until the frames are as quick as before, or for RestMost seconds
	Block = 60,
	-- Sets that arrive are shown together: once there are Block shapes, or when nothing more has come for Gather seconds
	Gather = 0.4,
	Under = -100, -- height at which they stand once the cover is gone: under the island and the sea, under the camera
	Keep = 30, -- seconds until those copies are removed
	-- City sets are many and a new town needs few of them: shown ahead only in a town with so many buildings
	TownFrom = 12,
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
