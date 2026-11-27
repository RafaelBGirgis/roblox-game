--!strict
-- Island decorating. Players buy pieces and place them anywhere free on their island, then move, turn,
-- resize, recolour or remove them at will (ProfileData.Decor). Models come from Shared.DecorModels.
-- Positions are island-local studs (X right, Z toward the soil); the reserved zones keep pieces off the
-- working parts of the farm so planting, pedestals, the spawn pad and the updraft stay usable.
export type Piece = {
	Id: string,
	Name: string,
	Price: number,
	MinScale: number,
	MaxScale: number,
}

local list: { Piece } = {
	-- stylua: ignore start
	{ Id = "Rock",       Name = "Mossy Rock",       Price = 150,    MinScale = 0.6, MaxScale = 2.2 },
	{ Id = "Stones",     Name = "Stepping Stones",  Price = 200,    MinScale = 0.7, MaxScale = 1.8 },
	{ Id = "Mushrooms",  Name = "Mushroom Patch",   Price = 300,    MinScale = 0.6, MaxScale = 2.0 },
	{ Id = "FlowerBed",  Name = "Flower Bed",       Price = 400,    MinScale = 0.7, MaxScale = 1.8 },
	{ Id = "Fence",      Name = "Picket Fence",     Price = 250,    MinScale = 0.8, MaxScale = 1.6 },
	{ Id = "HayBale",    Name = "Hay Bale",         Price = 350,    MinScale = 0.7, MaxScale = 1.6 },
	{ Id = "Signpost",   Name = "Signpost",         Price = 500,    MinScale = 0.8, MaxScale = 1.5 },
	{ Id = "Lantern",    Name = "Garden Lantern",   Price = 800,    MinScale = 0.7, MaxScale = 1.8 },
	{ Id = "Bench",      Name = "Garden Bench",     Price = 900,    MinScale = 0.8, MaxScale = 1.5 },
	{ Id = "Topiary",    Name = "Topiary",          Price = 1_200,  MinScale = 0.6, MaxScale = 2.0 },
	{ Id = "Scarecrow",  Name = "Scarecrow",        Price = 1_500,  MinScale = 0.8, MaxScale = 1.6 },
	{ Id = "BirdBath",   Name = "Bird Bath",        Price = 2_000,  MinScale = 0.8, MaxScale = 1.6 },
	{ Id = "Banner",     Name = "Banner Pole",      Price = 2_500,  MinScale = 0.8, MaxScale = 1.6 },
	{ Id = "Arch",       Name = "Garden Arch",      Price = 4_000,  MinScale = 0.8, MaxScale = 1.5 },
	{ Id = "Crystal",    Name = "Sky Crystal",      Price = 8_000,  MinScale = 0.6, MaxScale = 1.8 },
	{ Id = "Fountain",   Name = "Fountain",         Price = 15_000, MinScale = 0.8, MaxScale = 1.4 },
	{ Id = "Windmill",   Name = "Windmill",         Price = 30_000, MinScale = 0.8, MaxScale = 1.3 },
	{ Id = "Gazebo",     Name = "Gazebo",           Price = 60_000, MinScale = 0.8, MaxScale = 1.2 },
	-- stylua: ignore end
}

local byId: { [string]: Piece } = {}
for _, piece in list do
	byId[piece.Id] = table.freeze(piece)
end

-- Reserved zones, island-local. Rect = { MinX, MaxX, MinZ, MaxZ }; Circle = { X, Z, Radius }.
local rects = {
	{ -19.5, 19.5, 4.5, 31 }, -- soil garden
	{ -22.5, 22.5, -20.5, -7 }, -- pedestal rows
}
local circles = {
	{ 0, 2, 4 }, -- spawn pad
	{ 0, -32, 5.5 }, -- updraft pad
	{ 24, 2, 2.5 }, -- like post
}

local DecorConfig = {
	List = table.freeze(list),
	ById = table.freeze(byId),
	-- Accent colours a piece can be painted (index stored in the save).
	Palette = table.freeze({
		Color3.fromRGB(240, 110, 120),
		Color3.fromRGB(246, 160, 64),
		Color3.fromRGB(250, 214, 90),
		Color3.fromRGB(120, 200, 110),
		Color3.fromRGB(64, 196, 178),
		Color3.fromRGB(90, 160, 250),
		Color3.fromRGB(170, 112, 232),
		Color3.fromRGB(240, 130, 190),
		Color3.fromRGB(245, 245, 245),
		Color3.fromRGB(90, 84, 110),
	}),
	MaxPieces = 60,
	RefundFraction = 0.5, -- coins back when a piece is removed
	RotationStep = 15,
	TouchAheadStuds = 9, -- on touch, a new piece starts this far ahead of the character
	ScaleStep = 0.1,
	MaxRadius = 34, -- pieces must sit this close to the island centre (the island's radius is 38)
	-- Each level of the Bigger Island upgrade (UpgradeConfig "Land") widens the island and its limits.
	LandStudsPerLevel = 5, -- neighbours stay at least IslandGap - 2 * 3 * this apart
	LandPiecesPerLevel = 20,
}

-- How far from the centre pieces may sit, and how many are allowed, at a Land level.
function DecorConfig.MaxRadiusFor(land: number?): number
	return DecorConfig.MaxRadius + (land or 0) * DecorConfig.LandStudsPerLevel
end

function DecorConfig.MaxPiecesFor(land: number?): number
	return DecorConfig.MaxPieces + (land or 0) * DecorConfig.LandPiecesPerLevel
end

-- True when a piece may sit at island-local (x, z) on an island with that Land level.
function DecorConfig.CanPlace(x: number, z: number, land: number?): boolean
	if x ~= x or z ~= z or math.sqrt(x * x + z * z) > DecorConfig.MaxRadiusFor(land) then
		return false
	end
	for _, rect in rects do
		if x >= rect[1] and x <= rect[2] and z >= rect[3] and z <= rect[4] then
			return false
		end
	end
	for _, circle in circles do
		local dx, dz = x - circle[1], z - circle[2]
		if dx * dx + dz * dz <= circle[3] * circle[3] then
			return false
		end
	end
	return true
end

return table.freeze(DecorConfig)
