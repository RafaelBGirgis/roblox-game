--!strict
-- What a hidden place in the rock is drawn with (InnerLand). One module per PlaceId and one for the hints, each beside this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GolemConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GolemConfig)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

-- One found place, as somebody sees it who looks into the cave: column 1 is on the left, row 1 at the bottom, the viewer is on
-- the minus side of Z. Lengths are body units; a cell is `Cell` wide.
export type Room = {
	Wide: number, -- cells
	High: number,
	Cell: number,
	Level: number, -- of detail, 1..4
	Seed: number, -- the same for the same place, for Kit.Hash
	Kind: GolemConfig.Kind, -- the stone of this golem
	Wall: number, -- Z of the wall behind the rooms
	-- Dug, and nobody has built there. Outside the place: false.
	Free: (column: number, row: number) -> boolean,
	-- Dug or not
	Dug: (column: number, row: number) -> boolean,
	-- The middle of a cell on the surface one sees there: the wall behind a dug cell, or the face of the rock. Fractions
	-- lie between cells; +X right, +Y up, -Z towards the viewer.
	Spot: (column: number, row: number) -> CFrame,
	-- On the floor of a dug cell, `depth` 0 (at the opening) .. 1 (at the wall). Whole rows only.
	Floor: (column: number, row: number, depth: number) -> CFrame,
}

export type Place = {
	-- Parts at the levels 1 to 4: at most 1, 4, 8, 12. The key is set already; do not touch b.Key.
	Draw: (b: Kit.Sketch, room: Room) -> (),
}

-- On the face of the rock at `spot`, one cell large: at most 1 part below level 3, 3 parts from there on
export type Hint = (b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number) -> ()

return table.freeze({})
