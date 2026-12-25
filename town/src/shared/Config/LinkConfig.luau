--!strict
-- Bridges and stairs that join the towns on the golem (KINGDOM.md, "Links"). A player builds them between two open
-- districts. From then on both ends are road: people walk across, and storehouses, markets and schools count over there too.
-- The ways into the caves (GridConfig.Ways) are always there and are not links.
local GridConfig = require(script.Parent.GridConfig)

type GridId = GridConfig.GridId
export type Link = {
	Name: string,
	Look: "Bridge" | "Stairs",
	A: GridId, -- each end: the cell people step off
	ColumnA: number,
	RowA: number,
	B: GridId,
	ColumnB: number,
	RowB: number,
	Order: number,
}
export type Level = {
	Name: { Bridge: string, Stairs: string },
	Cost: { [string]: number },
	Stock: number, -- so much more of everything the stores hold
	Text: string,
}

local Links: { [string]: Link } = {
	LeftBack = {
		Name = "Left shoulder to back",
		Look = "Stairs",
		A = "LeftShoulder",
		ColumnA = 28,
		RowA = 33,
		B = "Back",
		ColumnB = 12,
		RowB = 2,
		Order = 1,
	},
	RightBack = {
		Name = "Right shoulder to back",
		Look = "Stairs",
		A = "RightShoulder",
		ColumnA = 3,
		RowA = 33,
		B = "Back",
		ColumnB = 31,
		RowB = 2,
		Order = 2,
	},
	Shoulders = {
		Name = "Shoulder to shoulder",
		Look = "Bridge",
		A = "LeftShoulder",
		ColumnA = 28,
		RowA = 30,
		B = "RightShoulder",
		ColumnB = 3,
		RowB = 30,
		Order = 3,
	},
	LeftCrown = {
		Name = "Left shoulder to crown",
		Look = "Bridge",
		A = "LeftShoulder",
		ColumnA = 19,
		RowA = 16,
		B = "Crown",
		ColumnB = 2,
		RowB = 21,
		Order = 4,
	},
	RightCrown = {
		Name = "Right shoulder to crown",
		Look = "Bridge",
		A = "RightShoulder",
		ColumnA = 12,
		RowA = 16,
		B = "Crown",
		ColumnB = 33,
		RowB = 21,
		Order = 5,
	},
}

local LinkConfig = {
	Links = Links,
	Levels = {
		{
			Name = { Bridge = "Rope bridge", Stairs = "Rough steps" },
			Cost = { Wood = 20, Stone = 15 },
			Stock = 0,
			Text = "People walk across, and markets and storehouses serve both towns.",
		},
		{
			Name = { Bridge = "Chain bridge", Stairs = "Grand stairs" },
			Cost = { Planks = 20, Bricks = 15, Iron = 4 },
			Stock = 15,
			Text = "More goods get across: your stores hold 15 more of everything.",
		},
	} :: { Level },
}

return table.freeze(LinkConfig)
