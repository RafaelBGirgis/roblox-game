--!strict
-- What the area RedSteps adds to the shape of the land: flat ground, peaks, lakes and its own roads
local Types = require(script.Parent.Types)

local Area: Types.Area = {
	Pads = {},
	Peaks = {},
	Lakes = {},
	Roads = {},
}

return Area
