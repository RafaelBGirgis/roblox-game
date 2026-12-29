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
		GolemFieldstoneLight = { Order = 1 }, -- what new golems are made of
		LandMountains = { Order = 1 }, -- the land on his head and shoulders (art/land)
		GolemClay = { Order = 2, Lazy = true },
		GolemSlate = { Order = 2, Lazy = true },
		GolemEmber = { Order = 2, Lazy = true },
		GolemCrystal = { Order = 2, Lazy = true },
		-- The full bodies are only worn near the camera on High; Light has fewer triangles (art/golem/light.py)
		GolemFieldstone = { Order = 5 },
		GolemClayLight = { Order = 2, Lazy = true },
		GolemSlateLight = { Order = 2, Lazy = true },
		GolemEmberLight = { Order = 2, Lazy = true },
		GolemCrystalLight = { Order = 2, Lazy = true },
		-- Rock that players pack onto their golem (Shared/GolemMass), and the same for phones
		MassFieldstone = { Order = 2, Lazy = true },
		MassClay = { Order = 2, Lazy = true },
		MassSlate = { Order = 2, Lazy = true },
		MassEmber = { Order = 2, Lazy = true },
		MassCrystal = { Order = 2, Lazy = true },
		MassFieldstoneLight = { Order = 2, Lazy = true },
		MassClayLight = { Order = 2, Lazy = true },
		MassSlateLight = { Order = 2, Lazy = true },
		MassEmberLight = { Order = 2, Lazy = true },
		MassCrystalLight = { Order = 2, Lazy = true },
		-- The ledges in that rock and what stands on them (Shared/GolemCliffs), and the same for phones
		CliffTown = { Order = 3, Lazy = true },
		CliffFieldstone = { Order = 3, Lazy = true },
		CliffClay = { Order = 3, Lazy = true },
		CliffSlate = { Order = 3, Lazy = true },
		CliffEmber = { Order = 3, Lazy = true },
		CliffCrystal = { Order = 3, Lazy = true },
		CliffTownLight = { Order = 3, Lazy = true },
		CliffFieldstoneLight = { Order = 3, Lazy = true },
		CliffClayLight = { Order = 3, Lazy = true },
		CliffSlateLight = { Order = 3, Lazy = true },
		CliffEmberLight = { Order = 3, Lazy = true },
		CliffCrystalLight = { Order = 3, Lazy = true },
		-- The city (art/city). A set whose shapes are not written yet is left out by SculptService.
		CityRound = { Order = 2 }, -- one ball of few triangles, for small far models (Ctx.Ball)
		CityHomes = { Order = 4 },
		CityProps = { Order = 4 },
		CityWalls = { Order = 3, Lazy = true },
		CityRaw = { Order = 4 },
		CityWorkshops = { Order = 4 },
		CityServices = { Order = 4 },
		CitySmall = { Order = 4 },
		CityPeople = { Order = 4 },
		CityDefence = { Order = 5 },
		CityKingdom = { Order = 5 },
		CityHero = { Order = 6, Lazy = true },
		-- The mine (DeepConfig.Sets): its rock, lift and camp when the first player goes down, a level when one gets there
		DeepCave = { Order = 3, Lazy = true },
		DeepShared = { Order = 3, Lazy = true },
		DeepRoom = { Order = 3, Lazy = true },
		DeepCamp = { Order = 3, Lazy = true },
		DeepMossy = { Order = 4, Lazy = true },
		DeepAmber = { Order = 4, Lazy = true },
		DeepGlowcap = { Order = 4, Lazy = true },
		DeepViolet = { Order = 4, Lazy = true },
		DeepEmber = { Order = 4, Lazy = true },
		-- The overworld (art/world). The town uses WorldNature as well.
		-- The first four are what a new golem sees around it (LoadingConfig.Sets). All the others can be seen from there on the
		-- horizon, and are made behind the cover too (LoadingConfig.Far).
		WorldNature = { Order = 2 },
		WorldFar = { Order = 5 }, -- trees and boulders for far away (art/world/far.py, FarShapeController)
		WorldLand = { Order = 2 },
		WorldMarks = { Order = 2 },
		WorldHome = { Order = 2 },
		WorldHomeFolk = { Order = 3 },
		-- Caravans and the little kingdoms (TRADE.md)
		WorldTrade = { Order = 3 },
		WorldRealm = { Order = 3 },
		WorldArmy = { Order = 3 }, -- soldiers of a battle seen from above (WAR.md)
		WorldRest = { Order = 3 },
		WorldFen = { Order = 3 },
		WorldFrostcrown = { Order = 3 },
		WorldDowns = { Order = 3 },
		WorldElderwood = { Order = 3 },
		WorldRedSteps = { Order = 3 },
		WorldShallows = { Order = 3 },
		-- Villages, people and animals of the regions
		WorldRestFolk = { Order = 3 },
		WorldFenFolk = { Order = 3 },
		WorldFrostcrownFolk = { Order = 3 },
		WorldDownsFolk = { Order = 3 },
		WorldElderwoodFolk = { Order = 3 },
		WorldRedStepsFolk = { Order = 3 },
		WorldShallowsFolk = { Order = 3 },
		-- The rock inside (CAVERNS.md, art/cavern). Nobody sees it as long as the caverns are off.
		Cavern = { Order = 1, Lazy = not GridConfig.Caverns },
	} :: { [string]: Set },
	-- The villages and what lives round them; every village also uses WorldHomeFolk
	Folk = {
		"WorldHomeFolk",
		"WorldRestFolk",
		"WorldFenFolk",
		"WorldFrostcrownFolk",
		"WorldDownsFolk",
		"WorldElderwoodFolk",
		"WorldRedStepsFolk",
		"WorldShallowsFolk",
	},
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
		Roof1 = cavern("Block"),
		Roof2 = cavern("Block"),
		Crag1 = cavern("Block"),
		Crag2 = cavern("Block"),
		Boulder1 = cavern("Ellipsoid"),
		Boulder2 = cavern("Ellipsoid"),
		Rubble = cavern("Ellipsoid"),
		Spire = cavern("None"),
		Rib = cavern("None"),
		Heart = cavern("Ellipsoid"),
	} :: { [string]: Shape },
	-- Meshes made at the same time, and seconds of each frame for unpacking them. First for what everybody waits for behind the
	-- cover (LoadingConfig.Sets), then for the rest, while people play: at full speed that made the game stutter for its first 50
	-- seconds on Rafael's PC, where one computer is server and client.
	-- Upto: the last Order of these; UptoEager: of those that are not Lazy, which nobody asks for while playing;
	First = { Upto = 2, UptoEager = 3, Workers = 8, Slice = 0.012 }, -- with 64 workers the server falls to 43 frames a second
	Later = { Workers = 4, Slice = 0.002 },
	Tries = 20, -- when the memory for unfinished meshes is full
	TryAgainSeconds = 0.25,
}

return table.freeze(MeshConfig)
