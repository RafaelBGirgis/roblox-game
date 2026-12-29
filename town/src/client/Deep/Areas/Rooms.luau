--!strict
-- How the special rooms look, on every level: the coffers, the rune stone and the plates in the floor (art/deep/rooms.py).
-- The numbers are in Config/Deep/Rooms. The stone takes the colour of the level's rock; the runes glow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Endless = require(Shared.Config.Deep.Endless)
local MeshKit = require(Shared.MeshKit)

local DeepModels = require(script.Parent.Parent.DeepModels)

type Piece = DeepModels.Piece
type Quality = DeepModels.Quality
type Make = (rock: Color3, glow: Color3, used: boolean, quality: Quality) -> { Piece }

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade
local mesh = DeepModels.Mesh

local GUARD, TRAP = Color3.fromRGB(255, 96, 60), Color3.fromRGB(255, 190, 74)
local SEAL = Color3.fromRGB(255, 84, 132)
local GOLD = Color3.fromRGB(255, 214, 120)

-- A stroke of a rune on a front that looks to -Z.
local function stroke(list: { Piece }, x: number, y: number, z: number, long: number, lean: number, glow: Color3)
	table.insert(list, box(x, y, z, 0.42, long, 0.3, glow, { Neon = true, Role = "Pulse", Turn = rad(0, 0, lean) }))
end

local function plate(list: { Piece }, rock: Color3, scale: number)
	if MeshKit.Has("RoomPlate") then
		table.insert(list, mesh("RoomPlate", 0, -0.1, 0, rock, { Scale = Vector3.new(scale, 1, scale) }))
	else
		table.insert(list, drum(0, 0.4, 0, 9.3 * scale, 0.9, shade(rock, 0.15)))
	end
end

local function coffer(list: { Piece }, rock: Color3, glow: Color3, open: boolean)
	local pale = shade(rock, 0.45)
	if MeshKit.Has("RoomCoffer") then
		table.insert(list, mesh("RoomCoffer", 0, 0.8, 0, pale))
		-- Open, the lid leans against the back
		table.insert(
			list,
			if open
				then mesh("RoomLid", 0, 6.2, 8.4, pale, { Turn = rad(68, 0, 0) })
				else mesh("RoomLid", 0, 8.5, 0, pale)
		)
	else
		table.insert(list, box(0, 4.6, 0, 14, 7.6, 9, pale))
		if open then
			table.insert(list, box(0, 7.4, 7.6, 15, 10, 1.6, shade(pale, 0.1), { Turn = rad(-20, 0, 0) }))
		else
			table.insert(list, box(0, 9.2, 0, 15, 2, 10, shade(pale, 0.1)))
		end
	end
	if open then
		table.insert(list, egg(0, 6.6, 0, 9.6, 2, 5.4, GOLD, { Neon = true, Clear = 0.35 }))
	else
		stroke(list, 0, 4.7, -4.45, 3.9, 0, glow)
		stroke(list, 0.8, 5.7, -4.45, 2, -45, glow)
		stroke(list, 0.8, 4.1, -4.45, 2, -45, glow)
	end
end

-- The stone with its three runes; `k` is its size.
local function stele(list: { Piece }, at: CFrame, k: number, rock: Color3, glow: Color3?)
	local own: { Piece } = {}
	if MeshKit.Has("RoomStele") then
		table.insert(own, mesh("RoomStele", 0, 0, 0, shade(rock, 0.4), { Scale = k }))
	else
		table.insert(own, box(0, 10 * k, 0.4 * k, 7.4 * k, 20 * k, 4.4 * k, shade(rock, 0.3)))
	end
	if glow then
		local z = -1.6 * k
		stroke(own, 0, 15.6 * k, z, 3.2 * k, 0, glow)
		stroke(own, 0.8 * k, 16.2 * k, z, 2 * k, -45, glow)
		for _, side in { -0.85, 0.85 } do
			stroke(own, side * k, (11.2 - side) * k, z, 2.5 * k, -45, glow)
			stroke(own, side * k, (11.2 + side) * k, z, 2.5 * k, 45, glow)
		end
		stroke(own, 0, 6.8 * k, z, 3.2 * k, 0, glow)
		stroke(own, -0.8 * k, 6.2 * k, z, 2 * k, 45, glow)
	end
	for _, made in own do
		made.At = at * made.At
		table.insert(list, made)
	end
end

local Sites: { [string]: Make } = {
	-- Four stones stand guard; their runes go out when the coffer is open
	RoomGuarded = function(rock: Color3, _glow: Color3, used: boolean, quality: Quality): { Piece }
		local list: { Piece } = {}
		plate(list, rock, 1.25)
		coffer(list, rock, GUARD, used)
		for corner = 1, if quality == "Low" then 2 else 4 do
			local turn = CFrame.Angles(0, math.rad(corner * 90 - 45), 0)
			local lean = CFrame.Angles(math.rad(if corner % 2 == 0 then 5 else -4), 0, 0)
			stele(list, turn * CFrame.new(0, -0.4, -17) * lean, 0.55, rock, if used then nil else GUARD)
		end
		return list
	end,
	RoomTrapped = function(rock: Color3, _glow: Color3, used: boolean, _quality: Quality): { Piece }
		local list: { Piece } = {}
		coffer(list, rock, TRAP, used)
		return list
	end,
	RoomShrine = function(rock: Color3, glow: Color3, used: boolean, _quality: Quality): { Piece }
		local list: { Piece } = {}
		plate(list, rock, 1.5)
		stele(list, CFrame.new(0, 0.6, 0), 1, rock, if used then nil else glow)
		return list
	end,
}

-- A seal of the endless depths: a tall stone between three small ones, dark and sunken once it is broken
Sites[Endless.Seal] = function(rock: Color3, _glow: Color3, used: boolean, quality: Quality): { Piece }
	local list: { Piece } = {}
	local glow = if used then nil else SEAL
	plate(list, rock, 1.3)
	stele(list, CFrame.new(0, if used then -8 else 0.4, 0) * rad(if used then 14 else 0, 0, 0), 0.85, rock, glow)
	for index = 1, if quality == "Low" then 0 else 3 do
		local turn = CFrame.Angles(0, index / 3 * math.pi * 2, 0)
		stele(list, turn * CFrame.new(0, -0.6, -10) * rad(if used then 20 else -6, 0, 0), 0.32, rock, glow)
	end
	return list
end

local Rooms = {
	Meshes = { "RoomCoffer", "RoomLid", "RoomStele", "RoomPlate" },
}

function Rooms.Site(kind: string, rock: Color3, glow: Color3, used: boolean, quality: Quality): { Piece }
	local make = Sites[kind]
	return if make then make(rock, glow, used, quality) else {}
end

-- A plate that strikes, with its diamond alight.
function Rooms.Vent(rock: Color3): { Piece }
	local list: { Piece } = {}
	plate(list, shade(rock, 0.3), 1)
	for _, x in { -2, 2 } do
		for _, z in { -2, 2 } do
			local turn = rad(0, -45 * math.sign(x * z), 0)
			table.insert(list, box(x, 0.75, z, 0.5, 0.3, 5.4, TRAP, { Neon = true, Role = "Pulse", Turn = turn }))
		end
	end
	return list
end

return table.freeze(Rooms)
