--!strict
-- What the creatures of the mode Hordes look like: those of the mine (Deep/DeepModels), in at most three pieces each, for there
-- are many. Lengths are those of DeepModels; Raw is how tall that makes them. They look towards -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local MeshKit = require(Shared.MeshKit)
local Pool = require(script.Parent.Pool)

type Piece = {
	Mesh: string?, -- a sculpture; its Size and At are a scale and a place for its pivot
	Scale: Vector3?,
	Pivot: Vector3?,
	Shape: Pool.Shape, -- and while it is not there: this
	Size: Vector3,
	At: Vector3,
	Color: Color3,
	Neon: boolean?,
	Head: boolean?, -- goes forward with a bite
}
type Look = { Raw: number, Pieces: { Piece } }
export type Drawn = { Part: BasePart, At: Vector3, Head: boolean }
export type Beast = { Parts: { Drawn }, Height: number }

local MOBS = DeepConfig.Mobs
local WHITE = Color3.new(1, 1, 1)
local v = Vector3.new

local function pale(color: Color3, share: number): Color3
	return color:Lerp(WHITE, share)
end

local looks: { [string]: Look } = {
	Gnawer = {
		Raw = 9.7,
		Pieces = {
			{
				Mesh = "DeepGnawBody",
				Shape = "Ellipsoid",
				Size = v(7, 6.4, 9),
				At = v(0, 3.9, 1.2),
				Color = pale(MOBS.Gnawling.Color, 0.25),
			},
			{
				Mesh = "DeepGnawHead",
				Shape = "Ellipsoid",
				Size = v(6.4, 5, 5.4),
				At = v(0, 5, -3.2),
				Color = pale(MOBS.Gnawling.Color, 0.45),
				Head = true,
			},
			{
				Shape = "Ellipsoid",
				Size = v(5, 1.5, 1.5),
				At = v(0, 5.6, -4.9),
				Color = MOBS.Gnawling.Glow,
				Neon = true,
				Head = true,
			},
		},
	},
	Spitter = {
		Raw = 14.4,
		Pieces = {
			{
				Mesh = "DeepSpitStem",
				Shape = "Ellipsoid",
				Size = v(7, 9, 7),
				At = v(0, 4, 0),
				Color = Color3.fromRGB(240, 222, 196),
			},
			{
				Mesh = "DeepSpitCap",
				Shape = "Ellipsoid",
				Size = v(13, 7.4, 13),
				At = v(0, 9.6, 0),
				Color = MOBS.Spitcap.Color,
				Head = true,
			},
			{
				Shape = "Ellipsoid",
				Size = v(3.4, 1.6, 3.4),
				At = v(0, 13.6, -3.2),
				Color = MOBS.Spitcap.Glow,
				Neon = true,
				Head = true,
			},
		},
	},
	Breaker = {
		Raw = 12,
		Pieces = {
			{
				Mesh = "DeepVeinRock",
				Scale = v(1.1, 1.15, 1.15),
				Shape = "Block",
				Size = v(11, 9, 8),
				At = v(0, 5, 0.6),
				Color = pale(MOBS.Lurkstone.Color, 0.25),
			},
			{
				Mesh = "DeepOreLump",
				Scale = v(1.5, 1.5, 1.5),
				Pivot = v(1.6, 8.4, 0.6),
				Shape = "Block",
				Size = v(4, 3.4, 4),
				At = v(1.6, 10.4, 0.6),
				Color = DeepConfig.Veins.Ore.Color,
			},
			{
				Shape = "Ellipsoid",
				Size = v(5.6, 1.4, 1.6),
				At = v(0, 6.4, -4.1),
				Color = MOBS.Lurkstone.Glow,
				Neon = true,
			},
		},
	},
	Ram = {
		Raw = 20,
		Pieces = {
			{
				Mesh = "DeepGrumbleBody",
				Shape = "Ellipsoid",
				Size = v(18, 16, 21),
				At = v(0, 11, 3),
				Color = pale(MOBS.Grumblehide.Color, 0.4),
			},
			{
				Mesh = "DeepGrumbleHead",
				Shape = "Block",
				Size = v(11, 9, 8),
				At = v(0, 9.6, -8.4),
				Color = pale(MOBS.Grumblehide.Color, 0.5),
				Head = true,
			},
			{
				Shape = "Ellipsoid",
				Size = v(8.4, 1.9, 1.6),
				At = v(0, 10.4, -12),
				Color = MOBS.Grumblehide.Glow,
				Neon = true,
				Head = true,
			},
			{
				Shape = "Ellipsoid",
				Size = v(8, 1.8, 1.7),
				At = v(0, 18.2, 3.4),
				Color = MOBS.Grumblehide.Glow,
				Neon = true,
			},
		},
	},
}

local Beasts = {}

-- How many parts one of a kind takes.
function Beasts.Cost(kind: string): number
	return #looks[kind].Pieces
end

function Beasts.Make(kind: string, height: number): Beast
	local look = looks[kind]
	local share = height / look.Raw
	local list: { Drawn } = {}
	for _, piece in look.Pieces do
		local info = if piece.Mesh then MeshKit.Info(piece.Mesh) else nil
		local part: BasePart? = nil
		local at = piece.At
		if info and piece.Mesh then
			local scale = piece.Scale or Vector3.one
			part = Pool.Take(piece.Mesh, info.Size * scale * share, piece.Color, false)
			if part then
				at = (piece.Pivot or Vector3.zero) + info.Offset * scale
			end
		end
		local shown = part or Pool.Take(piece.Shape, piece.Size * share, piece.Color, piece.Neon == true)
		if shown then
			table.insert(list, { Part = shown, At = at / look.Raw, Head = piece.Head == true })
		end
	end
	return { Parts = list, Height = height }
end

-- `bite` 0..1 pushes the head forward. A beast made for another height keeps its parts' size, so make it again.
function Beasts.Move(beast: Beast, frame: CFrame, bite: number)
	for _, one in beast.Parts do
		local forward = if one.Head then v(0, -0.04, -0.2) * bite else Vector3.zero
		Pool.Move(one.Part, frame * CFrame.new((one.At + forward) * beast.Height))
	end
end

function Beasts.Drop(beast: Beast)
	for _, one in beast.Parts do
		Pool.Give(one.Part)
	end
	table.clear(beast.Parts)
end

return Beasts
