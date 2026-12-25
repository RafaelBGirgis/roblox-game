--!strict
-- What the area Shallows adds to the shape of the land: the Wader's shelf, the harbour of Waderslee at its edge, and the roads
-- to both. The sea bed off the beach is held up here, so that the water over it is shallow and clear.
local Types = require(script.Parent.Types)

type Pad = Types.Pad

-- The straight edge of the quay (World/Places/ShallowsHarbour builds the wall on it): a row of small flat rounds, close together
local QUAY_X, QUAY_FROM, QUAY_TO = 928, 2796, 2886
local STREET, STREET_HALF = 3, 11

local pads: { Pad } = {
	-- The shelf, from the beach out to where he stands; behind him the bed falls to the deep
	{ X = 1046, Z = 2806, Y = -15, Radius = 14, Blend = 48 },
	{ X = 1006, Z = 2850, Y = -12.5, Radius = 34, Blend = 58 },
	{ X = 968, Z = 2968, Y = -10.5, Radius = 34, Blend = 50 },
	{ X = 916, Z = 2968, Y = -9.5, Radius = 20, Blend = 22 }, -- the fishing ground
	-- Waderslee
	{ X = 890, Z = 2830, Y = 4, Radius = 32, Blend = 36 },
	-- The harbour, dug so deep that a boat floats at the wall
	{ X = 958, Z = 2826, Y = -11, Radius = 24, Blend = 14 },
	{ X = 946, Z = 2860, Y = -11, Radius = 16, Blend = 12 },
	{ X = 946, Z = 2886, Y = -10.5, Radius = 14, Blend = 16 },
}
for z = QUAY_FROM, QUAY_TO, 9 do
	table.insert(pads, { X = QUAY_X - STREET_HALF - 1, Z = z, Y = STREET, Radius = STREET_HALF, Blend = 5 })
end

local Area: Types.Area = {
	Pads = pads,
	Peaks = {
		-- The knoll behind the village, where the sea pines stand
		{ X = 822, Z = 2852, Radius = 92, Height = 21, Ridge = 0.2 },
	},
	Lakes = {},
	Roads = {
		-- Past the waystone to Waderslee and along its quay, then down to the fishing beach
		{
			{ 600, 2620 },
			{ 676, 2676 },
			{ 762, 2722 },
			{ 838, 2750 },
			{ 888, 2778 },
			{ 916, 2818 },
			{ 919, 2866 },
			{ 903, 2908 },
			{ 866, 2950 },
			{ 836, 3006 },
		},
		-- On along the shore to the old fire ring on the last sand
		{ { 836, 3006 }, { 768, 3056 }, { 660, 3094 }, { 548, 3140 } },
	},
}

return Area
