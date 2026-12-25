--!strict
-- The sets of meshes that the server makes from server/Sculpture (art/pack.py, DESIGN.md "Meshes"), by folder name.
-- Order: which one is made first. Lazy: only when somebody asks for it with Meshes.Want.
local GridConfig = require(script.Parent.GridConfig)

export type Set = { Order: number, Lazy: boolean? }
-- A mesh that Town/Kit draws like any other shape. Until its set is there, or if it never comes, a plain part of the same size
-- stands in for it; "None" shows nothing.
export type Shape = { Set: string, StandIn: "Block" | "Ellipsoid" | "None" }

local function cavern(standIn: "Block" | "Ellipsoid" | "None"): Shape
	return { Set = "Cavern", StandIn = standIn }
end

local MeshConfig = {
	Sets = {
		GolemFieldstone = { Order = 1 }, -- what new golems are made of
		GolemClay = { Order = 2, Lazy = true },
		GolemSlate = { Order = 2, Lazy = true },
		GolemEmber = { Order = 2, Lazy = true },
		GolemCrystal = { Order = 2, Lazy = true },
		-- The rock inside (CAVERNS.md, art/cavern). Nobody sees it as long as the caverns are off.
		Cavern = { Order = 1, Lazy = not GridConfig.Caverns },
	} :: { [string]: Set },
	-- By the name of the mesh, which is the Kit.Shape
	Shapes = {
		Cliff1 = cavern("Block"),
		Cliff2 = cavern("Block"),
		Cliff3 = cavern("Block"),
		Nose = cavern("Block"),
		Nook = cavern("Ellipsoid"),
		Top1 = cavern("Ellipsoid"),
		Top2 = cavern("Ellipsoid"),
		Slope = cavern("None"),
		Vault = cavern("None"),
		Boulder1 = cavern("Ellipsoid"),
		Boulder2 = cavern("Ellipsoid"),
		Rubble = cavern("Ellipsoid"),
		Spire = cavern("None"),
		Rib = cavern("None"),
		Heart = cavern("Ellipsoid"),
	} :: { [string]: Shape },
	Workers = 8, -- meshes made at the same time; with 64 the server falls to 43 frames a second
	Tries = 20, -- when the memory for unfinished meshes is full
	TryAgainSeconds = 0.25,
}

return table.freeze(MeshConfig)
