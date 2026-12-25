--!strict
-- What art/city/build.py writes into this folder: one module for each group of models made in Blender, <Group>.luau, whose
-- meshes are the set "City<Group>" (Shared/Meshes, MeshConfig). client/City/Models/Meshed puts them together.
--
-- Everything is in cells from the middle of the footprint on the ground; Y is up and the front looks to -Z.
export type Piece = {
	Name: string,
	Mesh: string, -- its name in the set
	At: Vector3, -- the middle of its box
	Size: Vector3,
	Tint: ("Wall" | "Roof")?, -- its Color is the plaster or the roof colour; every other piece stays white
	Glass: boolean?, -- window panes: lit at night
	Glow: boolean?, -- a lamp or a fire, always lit; its name is its colour in CityStyle
	-- A piece that moves: it turns (Spin, Amount = pace, 1 is normal) or rocks (Sway, Amount = degrees) round this axis
	-- through Pivot
	Spin: Vector3?,
	Sway: Vector3?,
	Amount: number?,
	Pivot: Vector3?,
}

export type Asset = {
	Kind: string,
	Level: number,
	Variant: number,
	Triangles: number,
	Tints: { [string]: string }, -- Wall and Roof: the colours it was made for, names from CityStyle.Colors
	Smoke: { Vector3 }, -- where smoke leaves a chimney
	Marks: { [string]: Vector3 }, -- named places: a door, a hand, a joint
	Pieces: { Piece },
}

-- By `<Kind>_<level>_<variant>`
export type Manifest = { [string]: Asset }

local Types = {
	-- The groups whose kinds are buildings of CityConfig
	Buildings = { "Homes", "Raw", "Workshops", "Services", "Defence", "Kingdom", "Small" },
	-- Kinds of their own: WallStraight, WallCorner, WallTee, WallCross, WallEnd, WallPost and Bridge; things; who walks
	Others = { "Walls", "Props", "People", "Hero" },
	SetPrefix = "City", -- the set of a group is this and its name
}

return table.freeze(Types)
