-- Where the hero stands and where the camera is in each picture of hero.luau. Cells are column, row of the grid.
--   Out: studs from the middle of the rooms towards the opening of a cave; Along: studs towards higher columns.
--   Face: "left" (-X), "right", "into" (the rock; the back of a deck), "out", or radians about Y from "out".
--   Back, Up, Side: where the camera is from the hero's head; Ahead, LookUp, LookSide: what it looks at from there.
local Views = {}

function Views.Chest(shot, plan)
	-- On the gallery of the great hall, looking across it to the heart
	shot("hero-in-the-great-hall", "chest", {
		Grid = "Chest",
		Column = 14,
		Row = 31,
		Out = 19,
		Face = math.pi + 0.75,
		Back = 20,
		Up = 7,
		Side = -4,
		LookUp = 3,
	})
	-- In the tunnel one cell high; the ladder up the shaft is ahead, the room of homes behind it
	shot("hero-in-a-tunnel", "chest", {
		Grid = "Chest",
		Column = 6,
		Row = 14,
		Out = 9,
		Face = -math.pi / 2 + 0.55,
		Back = 10,
		Up = 0.2,
		Side = 3.5,
		LookUp = 3.5,
	})
	-- In front of the home on the other gallery, among the people
	shot("hero-at-a-house", "chest", {
		Grid = "Chest",
		Column = 28,
		Row = 31,
		Out = 19,
		Face = math.pi - 0.5,
		Back = 13,
		Up = 3.5,
		Side = 3,
	})
	-- The view for planning: straight at the whole cross-section, the hero small on the gallery
	shot("plan-view", "chest", {
		Grid = "Chest",
		Column = 14,
		Row = 31,
		Out = 19,
		Face = "out",
		Eye = plan.Eye,
		Look = plan.Look,
	})
end

function Views.Shoulder(shot)
	shot("hero-on-the-shoulder", "shoulder", {
		Grid = "LeftShoulder",
		Column = 10,
		Row = 26,
		Face = "right",
		Back = 16,
		Up = 6,
		Side = 2,
	})
end

function Views.Arm(shot, plan)
	-- In front of the home in the arm; the camera is low, the rock above the way in leaves no room behind the hero
	shot("hero-in-the-arm", "arm", {
		Grid = "LeftArm",
		Column = 8,
		Row = 7,
		Out = 14,
		Face = "left",
		Back = 11,
		Up = 0.8,
		Side = 2.5,
	})
	-- The arm as the planning camera sees it, a little from the side
	shot("plan-view-of-the-arm", "arm", {
		Grid = "LeftArm",
		Column = 8,
		Row = 7,
		Out = 14,
		Face = "left",
		Eye = plan.Eye,
		Look = plan.Look,
	})
end

return Views
