--!strict
-- What PaceController writes to Studio's log
return table.freeze({
	Slow = 0.034, -- a frame longer than this is a stutter
	Start = 120, -- seconds with a line Often, then Seldom
	Often = 5,
	Seldom = 30,
})
