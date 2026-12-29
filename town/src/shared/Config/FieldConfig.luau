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
	-- Seen from high up (WAR.md, "Seen from above"): a fixed slant, far away through a long lens, so that near and far are about as big
	Above = table.freeze({
		Yaw = 45, -- degrees: the way from the attackers to the castle goes up and to the right
		Pitch = 48,
		Lens = 24, -- degrees from the top of the picture to its foot
		Least = 170, -- studs from the camera to the middle of the picture
		Most = 720,
		First = 360,
		FirstAt = table.freeze({ X = 55, Z = 10 }), -- studs from the golem to the middle of the first picture: it and its army around it
		FirstWide = 140, -- and at least so many studs from side to side, on an upright phone
		Room = 430, -- so far from the middle of the field it can look
		Keys = 0.95, -- share of the picture's height a second, by keys or at the window's edge
		Edge = 6, -- pixels
		Wheel = 1.14, -- times nearer or further for each step
		Glide = 14, -- how quickly the picture follows
		Drag = 7, -- pixels until a press becomes a drag
		Hold = 0.28, -- seconds until a resting finger draws a frame
		-- Brighter land than one walks on, by material, and clear air
		Ground = table.freeze({
			Grass = Color3.fromRGB(134, 172, 78),
			LeafyGrass = Color3.fromRGB(112, 150, 68),
			Ground = Color3.fromRGB(190, 158, 108),
		}),
		-- What lies on a field that is seen from above: a road from where the attackers begin to the gate, woods beside the open land in
		-- the middle, and in farming country crops: X and Z from the field's middle, how many beds wide and long, and what grows
		Road = table.freeze({ Half = 8, Sway = 13 }),
		Open = 105, -- studs to each side of the way from one army to the other without anything tall
		Woods = table.freeze({ Tries = 1100, Most = 300, From = 100 }),
		Farms = table.freeze({
			{ X = -120, Z = -92, Wide = 3, Long = 2, Grows = "WheatField" },
			{ X = 25, Z = -118, Wide = 2, Long = 2, Grows = "Crops" },
			{ X = -45, Z = 96, Wide = 3, Long = 2, Grows = "Crops" },
			{ X = 85, Z = 122, Wide = 3, Long = 2, Grows = "WheatField" },
		}) :: { { X: number, Z: number, Wide: number, Long: number, Grows: string } },
		-- Models that come white take their colour from here
		CropTints = table.freeze({ Crops = Color3.fromRGB(122, 146, 66) }) :: { [string]: Color3 },
		FarmRegions = table.freeze({ Home = true, Downs = true }) :: { [string]: boolean },
		Saturation = 0.12,
		Contrast = 0.06,
		-- Men behind something shine through it: how high and wide a thing must be to count, how much of its box it fills, and how
		-- clear the colour is
		Shine = table.freeze({ High = 7, Wide = 5, Fill = 0.72, Clear = 0.35 }),
		Point = 60, -- studs: an enemy so near to the pointer is the one a rock is thrown at
		AimEarly = 3, -- seconds before a rock is ready one sees already where it would land
		Twice = 0.35, -- seconds between two clicks that mean all of a kind
	}),
	SeaInner = 760, -- the far sheets of the sea begin so far from the middle
})
