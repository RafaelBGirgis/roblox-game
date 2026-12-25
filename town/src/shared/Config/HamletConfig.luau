--!strict
-- The hamlets: in each region a tiny village that grows as the player does deeds there, seen only by that player
-- (client/Hamlets/<Region> builds it, HamletController shows it). How many deeds were done is in the saved KingdomState.
local RegionConfig = require(script.Parent.RegionConfig)

export type Hamlet = {
	Name: string,
	X: number, -- its middle, on level ground; nothing else stands within Room of it
	Z: number,
}

local Hamlets: { [RegionConfig.RegionId]: Hamlet } = {
	Home = { Name = "Little Yawn", X = -92, Z = -112 },
	Fen = { Name = "Puddleby", X = -1227, Z = 216 },
	Frostcrown = { Name = "Mittens", X = 625, Z = -20 },
	Downs = { Name = "Hatsoff", X = -1174, Z = 1041 },
	Rest = { Name = "Hush", X = -100, Z = 1371 },
	Elderwood = { Name = "Knothole", X = 1245, Z = 1791 },
	RedSteps = { Name = "Cinderstep", X = -939, Z = 2099 },
	Shallows = { Name = "Low Tide", X = 783, Z = 2721 },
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
