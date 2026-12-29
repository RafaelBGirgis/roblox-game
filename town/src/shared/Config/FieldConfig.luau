--!strict
-- The battlefield (WAR.md, "Battlefields"): how the piece of land is made on which a fight takes place. The rules are in
-- Shared/World/Battlefield, what is built in server/World/FieldBuilder. Studs.
return table.freeze({
	-- Far out in the south: both armies look along X, so neither has the overworld in the picture. Positions are sent up to 8191 (WarView)
	Middle = table.freeze({ X = 0, Z = 7040 }),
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
	Gate = table.freeze({ Health = 700, Radius = 16 }), -- the castle's
	Golem = 6.5, -- size of the golems: about 34 studs tall
	Camera = 19, -- its distance, in units of the body
	Slope = 0.54, -- how far it looks down for each stud forwards: over the golem, at the soldiers before it
	Sight = 26, -- studs round the golem, and a little before it, that walls and trees never hide
	Aftermath = 5, -- seconds between the end of a fight and the way home
	Clear = 85, -- studs round the starts, and behind them where the camera is, without anything tall
	Prepare = 0.016, -- seconds of every frame spent on writing it
	-- Trees, rocks and flowers: tries, and how big
	Scenery = table.freeze({ Tries = 520, Most = 170, Size = 1.9 }),
	-- Lighting while one is there. The afternoon sun stands behind those who attack. At night dark figures have to be seen
	Sky = table.freeze({
		Day = table.freeze({
			ClockTime = 15.4,
			OutdoorAmbient = Color3.fromRGB(158, 154, 146),
			Ambient = Color3.fromRGB(122, 116, 108),
			Brightness = 3,
			ColorShift_Top = Color3.fromRGB(52, 32, 6),
		}),
		Night = table.freeze({
			ClockTime = 0.4,
			OutdoorAmbient = Color3.fromRGB(140, 150, 204),
			Ambient = Color3.fromRGB(124, 130, 176),
			Brightness = 2.2,
			ColorShift_Top = Color3.fromRGB(0, 0, 0),
		}),
	}),
	SeaInner = 760, -- the far sheets of the sea begin so far from the middle
})
