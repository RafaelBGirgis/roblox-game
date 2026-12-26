--!strict
-- How shapes from Blender come into the picture for the first time (client/Town/Reveal). On Windows that holds the picture up,
-- about a tenth of a second for each (measured in Studio on Rafael's PC), and never again.
return table.freeze({
	Quick = 0.04, -- a frame shorter than this is not held up; many phones take 33 ms for every frame
	-- Pictures on cards: a frame longer than this is followed by a pause, this many times as long
	Slow = 0.034,
	Pause = 1.5,
})
