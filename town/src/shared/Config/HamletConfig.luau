--!strict
-- The hamlets: in each region a tiny village that grows as the player does deeds there, seen only by that player
-- (client/Hamlets/<Region> builds it, HamletController shows it). How many deeds were done is in the saved KingdomState.
local RegionConfig = require(script.Parent.RegionConfig)

export type Hamlet = {
	Name: string,
	X: number, -- its middle, on level ground; nothing else stands within Room of it
	Z: number,
	Room: number?, -- when it spreads wider than the others
}

local Hamlets: { [RegionConfig.RegionId]: Hamlet } = {
	Home = { Name = "Little Yawn", X = -92, Z = -112 },
	Fen = { Name = "Reedwake", X = -988, Z = 246, Room = 58 },
	Frostcrown = { Name = "Rimehollow", X = 735, Z = 137 },
	Downs = { Name = "Breathlee", X = -1398, Z = 1398 },
	Rest = { Name = "Wakestone", X = 312, Z = 1214 },
	Elderwood = { Name = "Rootfold", X = 1425, Z = 1690 },
	RedSteps = { Name = "Emberfoot", X = -908, Z = 2504 },
	Shallows = { Name = "Waderslee", X = 890, Z = 2832 },
}

return table.freeze({
	Hamlets = Hamlets,
	Room = 42,
	-- Deeds done in the region for stage 1, 2 and 3. Stage 0 is a camp with a sign: there from the start.
	Needs = { 1, 4, 9 },
	-- Each stage adds this share to what is gathered by hand in that region
	GatherPerStage = 0.05,
	ShowWithin = 620, -- studs from the player at which it is built, and taken away HideBeyond
	HideBeyond = 760,
	TalkWithin = 70, -- its people say something to a golem that comes this near
	MostParts = 150,
})
