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
		WorldRest = { Order = 6 },
		WorldFen = { Order = 7 },
		WorldFrostcrown = { Order = 8 },
		WorldDowns = { Order = 9 },
		WorldElderwood = { Order = 10 },
		WorldRedSteps = { Order = 11 },
		WorldShallows = { Order = 12 },
	} :: { [string]: Set },
	Workers = 8, -- meshes made at the same time; with 64 the server falls to 43 frames a second
	Tries = 20, -- when the memory for unfinished meshes is full
	TryAgainSeconds = 0.25,
}

return table.freeze(MeshConfig)
