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
		-- The city (art/city). A set whose shapes are not written yet is left out by SculptService.
		CityHomes = { Order = 3 },
		CityProps = { Order = 3 },
		CityWalls = { Order = 3 },
		CityRaw = { Order = 4 },
		CityWorkshops = { Order = 4 },
		CityServices = { Order = 4 },
		CitySmall = { Order = 4 },
		CityPeople = { Order = 4 },
		CityDefence = { Order = 5 },
		CityKingdom = { Order = 5 },
		CityHero = { Order = 6 },
	} :: { [string]: Set },
	FrameSeconds = 0.006, -- a frame of the server that making meshes may take; one mesh is never split
}

return table.freeze(MeshConfig)
