--!strict
-- Where clay can be picked up by hand: a wet pit under a cut bank, boards to walk on and a hand cart. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local FEN, NATURE = "WorldFen", "WorldNature"
local WET = { rgb(150, 122, 88), rgb(128, 100, 72), rgb(104, 80, 60) } -- from the rim to the middle
local SOLID: Kit.Props = { Name = "Bank", Collide = true, Transparency = 1 }
local LUMP = rgb(196, 178, 146)
local YARD = { { -846, 222 }, { -842, 200 } } -- of the fen, where the bricks dry: no bank there
local PIECES, APART = 2, 0.45 -- of the bank to each side of its middle, and the angle between two

-- The bank stands where the land rises, and never on a road or in the water
local function uphill(at: Vector3, out: number): number
	local best, most = 0, -math.huge
	for turn = 0, 15 do
		local angle = turn * math.pi / 8
		local worth = 0
		for piece = -PIECES, PIECES do
			local way = angle + piece * APART
			local x, z = at.X - math.sin(way) * out, at.Z - math.cos(way) * out
			local height = Land.HeightAt(x, z) - at.Y
			worth += math.clamp(height, -3, 8)
			if height < -3 or (Land.RoadAt(x, z) or math.huge) < 14 then
				worth -= 20
			end
			for _, spot in YARD do
				if (x - spot[1]) ^ 2 + (z - spot[2]) ^ 2 < 20 ^ 2 then
					worth -= 20
				end
			end
		end
		if worth > most then
			best, most = angle, worth
		end
	end
	return best
end

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	-- The pit: each layer lies a little higher and is wetter, with a puddle in the last
	for index, layer in { { 0, 0, 1 }, { -3, 2, 0.66 }, { -5, 4, 0.36 } } do
		local wide = radius * layer[3] / 12
		Models.Place(
			folder,
			"WorldRedSteps",
			"Patch",
			CFrame.new(at + Vector3.new(layer[1], (index - 1) * 0.2, layer[2])) * CFrame.Angles(0, index * 2, 0),
			Vector3.new(wide, 0.6, wide),
			{ Name = "Floor", Tint = WET[index] }
		)
	end
	Kit.Drum(folder, at + Vector3.new(-6, -0.7, 5), radius * 0.2, 1.7, rgb(112, 116, 102), {
		Name = "Puddle",
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	})
	-- The bank on one side, cut in steps. What is solid of it stands unseen inside
	local frame = CFrame.new(at) * CFrame.Angles(0, uphill(at, radius - 3), 0)
	for piece = -PIECES, PIECES do
		local size = 1.25 - math.abs(piece) * 0.16 + dice.Range(-0.05, 0.05)
		local foot = frame * CFrame.Angles(0, piece * APART, 0) * CFrame.new(0, 0, 4 - radius)
		Kit.Box(folder, foot * CFrame.new(0, size * 3, -size), Vector3.new(15, 6.4, 9) * size, WET[2], SOLID)
		Models.Place(
			folder,
			NATURE,
			"ClayBank",
			foot * CFrame.Angles(0, math.pi + dice.Range(-0.08, 0.08), 0),
			Vector3.new(1.2, size, size),
			{ Name = "Bank", Shadow = true }
		)
	end
	-- Boards over the wet clay to the bank, and the cart that waits at their end
	for step, spot in { { 1, -4, 0.06 }, { -0.6, -15.5, -0.1 }, { 14, -9, 1.25 } } do
		local boards = frame * CFrame.new(spot[1], 0, spot[2]) * CFrame.Angles(0, spot[3], 0)
		local far = boards * Vector3.new(0, 0, -12)
		local ground = math.max(at.Y, Land.HeightAt(boards.X, boards.Z), Land.HeightAt(far.X, far.Z)) - at.Y
		local lying = CFrame.new(0, ground + 1.2 + step * 0.06, 0) * boards
		Models.Place(folder, FEN, "Walk", lying, Vector3.new(0.9, 0.6, 1), { Name = "Boards" })
	end
	local cart = frame * CFrame.new(7, 0.4, 5) * CFrame.Angles(0, 2.6, 0)
	Models.Place(folder, NATURE, "HandCart", cart, 1.1, { Name = "Cart", Shadow = true })
	Models.Place(folder, FEN, "ClayLump", cart * CFrame.new(-0.4, 2, 1.6), 1.1, { Name = "Clay", Tint = LUMP })
	Models.Place(folder, FEN, "ClayLump", cart * CFrame.new(0.6, 2, 0.2), 0.9, { Name = "Clay", Tint = LUMP })
	-- Lumps, cut and not yet carried away, and the spade beside them
	for heap, spot in { { -9, -20 }, { 12, -21 }, { -20, -8 } } do
		for lump = 1, 4 do
			local angle = lump * 1.9 + heap
			local out = if lump == 4 then 0 else 2.2
			Models.Place(
				folder,
				FEN,
				"ClayLump",
				frame
					* CFrame.new(
						spot[1] + math.cos(angle) * out,
						if lump == 4 then 1.3 else 0.3,
						spot[2] + math.sin(angle) * out
					)
					* CFrame.Angles(0, angle, 0),
				dice.Range(1.3, 1.9),
				{ Name = "Clay", Tint = LUMP }
			)
		end
	end
	local spade = frame * CFrame.new(5, 0.4, -20) * CFrame.Angles(0.2, 0.4, 0.1)
	Models.Place(folder, "WorldShallows", "Spade", spade, 0.2)
end
