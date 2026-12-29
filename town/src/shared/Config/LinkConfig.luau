--!strict
-- Bridges and stairs that join the towns on the golem (KINGDOM.md, "Links"). A player builds them between two open
-- districts. From then on both ends are road: people walk across, and storehouses, markets and schools count over there too.
-- The ways into the caves (GridConfig.Ways) are always there and are not links.
local GridConfig = require(script.Parent.GridConfig)
local ShelfData = require(script.Parent.ShelfData)

type GridId = GridConfig.GridId
export type Link = {
	Name: string,
	Look: "Bridge" | "Stairs" | "Gate", -- Gate: a door in the rock at each end, and the way is inside
	A: GridId, -- each end: the cell people step off
	ColumnA: number,
	RowA: number,
	B: GridId,
	ColumnB: number,
	RowB: number,
	Order: number,
	Own: boolean?, -- comes with the shelf in packed rock that it leads to (Sim/Kingdom/Shelves); nobody builds or improves it
}
export type Level = {
	Name: { [string]: string }, -- by Look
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

-- To the shelves in packed rock: a gate from each shoulder into its arm, because arms swing, and steps over the rock from
-- the back; then steps from shelf to shelf, now at the one end, now at the other
for index, side in
	{
		{ Id = "LeftCliff", Part = "LeftArm", From = "LeftShoulder", Look = "Gate", Column = 4, Row = 9 },
		{ Id = "RightCliff", Part = "RightArm", From = "RightShoulder", Look = "Gate", Column = 27, Row = 9 },
		{ Id = "BackCliff", Part = "Back", From = "Back", Look = "Stairs", Column = 14, Row = 13 },
	}
do
	for number = 1, 3 do
		local shelf = ShelfData[side.Part .. number]
		local above = if number > 1 then ShelfData[side.Part .. (number - 1)].Down else nil
		Links[side.Id .. number] = {
			Name = `To the {string.lower(GridConfig.Grids[(side.Id .. number) :: GridId].Name)}`,
			Look = (if above then "Stairs" else side.Look) :: any,
			A = (if above then side.Id .. (number - 1) else side.From) :: GridId,
			ColumnA = if above then above.Column else side.Column,
			RowA = if above then above.Row else side.Row,
			B = (side.Id .. number) :: GridId,
			ColumnB = shelf.Up.Column,
			RowB = shelf.Up.Row,
			Order = 2 + index * 3 + number,
			Own = true,
		}
	end
end

local LinkConfig = {
	Links = Links,
	Levels = {
		{
			Name = { Bridge = "Rope bridge", Stairs = "Rough steps" },
			Cost = { Wood = 20, Stone = 15 },
			Stock = 0,
			Text = "People walk across: shops, stores and schools serve both towns.",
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
