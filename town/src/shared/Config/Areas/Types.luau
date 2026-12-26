--!strict
-- What an area may add to the shape of the land (RegionConfig joins them all). Studs; the numbers mean what they mean there.
export type Pad = { X: number, Z: number, Y: number, Radius: number, Blend: number? }
-- Ribs: how deep the gullies that run down its bare flanks are cut, 0..1
export type Peak = { X: number, Z: number, Radius: number, Height: number, Ridge: number, Ribs: number? }
export type Lake = { X: number, Z: number, Radius: number, Depth: number, Shore: number }
export type Area = {
	Pads: { Pad }, -- flat ground: under the sleeper, the village, a field
	Peaks: { Peak }, -- mountains on top of the hills; Ridge is how deep their gullies are, 0..1
	Lakes: { Lake }, -- still water, as high as the sea
	Roads: { { { number } } }, -- each a list of { x, z }; one end lies on another road
}

return {}
