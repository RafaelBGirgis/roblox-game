--!strict
-- The sets of meshes that the server makes from server/Sculpture (art/pack.py, DESIGN.md "Meshes"), by folder name.
-- Order: which one is made first. Lazy: only when somebody asks for it with Meshes.Want.
export type Set = { Order: number, Lazy: boolean? }

local MeshConfig = {
	Sets = {
		GolemFieldstone = { Order = 1 }, -- what new golems are made of
		GolemClay = { Order = 2, Lazy = true },
		GolemSlate = { Order = 2, Lazy = true },
		GolemEmber = { Order = 2, Lazy = true },
		GolemCrystal = { Order = 2, Lazy = true },
		-- The overworld (art/world). The town uses WorldNature as well.
		WorldNature = { Order = 3 },
		WorldLand = { Order = 4 },
		WorldMarks = { Order = 4 },
		WorldHome = { Order = 5 },
		WorldHomeFolk = { Order = 5 },
	} :: { [string]: Set },
	FrameSeconds = 0.006, -- a frame of the server that making meshes may take; one mesh is never split
}

return table.freeze(MeshConfig)
