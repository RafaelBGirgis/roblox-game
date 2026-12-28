--!strict
-- The battlefield (WAR.md, "Battlefields"): how the piece of land is made on which a fight takes place. The rules are in
-- Shared/World/Battlefield, what is built in server/World/FieldBuilder. Studs.
return table.freeze({
	Middle = table.freeze({ X = 6400, Z = 1000 }), -- far out in the east, where the overworld's water ends
	Zoom = 2.4, -- everything of the place stands so many times as big around the fight: hills, roads, the castle
	Flat = 200, -- level ground round the middle, when a mode says nothing else
	FlatMost = 420,
	Blend = 130, -- studs from there to the full hills of the place
	Radius = 440, -- so far one can go
	Low = 0.2, -- share of what lies lower than the place: a field is no crater
	Lowest = -4,
	Pond = -11, -- the ground of water
	Highest = 54, -- of hills round the field
	-- Hills that close it in, and behind them the shore
	Rim = table.freeze({ From = 455, Full = 610, High = 74, Rough = 34, Down = 690, Out = 822, Bed = -34 }),
	Reach = 832, -- half of the square that is written, a multiple of 64
	Castle = 300, -- studs from the middle to the yard of a castle
	CastleFlat = 172, -- level round it
	Start = 235, -- studs from the middle to where the golems of a team begin
	Gate = table.freeze({ Health = 520, Radius = 16 }), -- the castle's
	Golem = 8, -- size of the golems: about 42 studs tall
	Prepare = 0.016, -- seconds of every frame spent on writing it
	-- Trees, rocks and flowers: tries, and how big
	Scenery = table.freeze({ Tries = 520, Most = 230, Size = 1.9 }),
	-- Night has to be bright enough for dark figures
	NightAmbient = Color3.fromRGB(124, 130, 176),
})
