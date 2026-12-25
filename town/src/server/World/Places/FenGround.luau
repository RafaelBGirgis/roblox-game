--!strict
-- What fills the Weeping Fen between its places: reed belts along all water, lilies, boardwalks of the tiny people,
-- mossy humps, old trunks and the mist that lies over the water.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenFolk = require(script.Parent.FenFolk)
local FenPlants = require(script.Parent.FenPlants)
local FenScenes = require(script.Parent.FenScenes)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local SURFACE = WorldConfig.WaterLevel
local PLANKS = { rgb(196, 160, 112), rgb(176, 138, 98), rgb(210, 178, 128) }
local POST = rgb(98, 72, 60)
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

export type IsOpen = (x: number, z: number, radius: number) -> boolean

local FenGround = {}

-- The way from a spot in the shallows to deeper water, or nil where there is none near
local function outward(at: Vector3): Vector3?
	local best, deepest = nil, at.Y - 1.5
	for step = 0, 7 do
		local way = Vector3.new(math.cos(step * math.pi / 4), 0, math.sin(step * math.pi / 4))
		local bed = Land.HeightAt(at.X + way.X * 30, at.Z + way.Z * 30)
		if bed < deepest then
			best, deepest = way, bed
		end
	end
	return best
end

-- Planks on posts that zigzag from the bank out over the water, a lantern and a boat at the end. Too small for a
-- golem and nothing collides: it is the tiny people's way to their fishing. 16 parts.
function FenGround.Boardwalk(parent: Instance, shore: Vector3, way: Vector3, dice: Kit.Dice)
	local side = Vector3.new(-way.Z, 0, way.X)
	local deck = SURFACE + 2.4
	local from = Vector3.new(shore.X, deck, shore.Z) - way * 12
	for index = 1, 4 do
		local to = from + way * 13 + side * (if index % 2 == 0 then 5 else -5)
		Kit.Box(
			parent,
			CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, 0, dice.Range(-0.06, 0.06)),
			Vector3.new(4.4, 0.6, (to - from).Magnitude + 1.6),
			PLANKS[1 + index % 3],
			WOOD
		)
		local bed = math.min(Land.HeightAt(to.X, to.Z), SURFACE) - 1
		Kit.Beam(parent, Vector3.new(to.X, bed, to.Z), to + Vector3.new(0, 1.8, 0), 0.8, POST, WOOD)
		from = to
	end
	local jetty = from + way * 5
	Kit.Box(parent, CFrame.lookAt(jetty, jetty + way), Vector3.new(11, 0.7, 9), PLANKS[1], WOOD)
	Kit.Beam(parent, jetty + way * 4 - Vector3.new(0, 8, 0), jetty + way * 4 + Vector3.new(0, 2, 0), 0.9, POST, WOOD)
	FenFolk.Lantern(parent, jetty + side * 3.4, 8, dice, true)
	FenScenes.Boat(
		parent,
		CFrame.lookAt(Vector3.new(jetty.X, SURFACE, jetty.Z) + way * 9 - side * 3, jetty + side * 30)
	)
	-- Somebody is fishing
	local seat = jetty - side * 3 + way * 3.6
	Kit.Box(parent, CFrame.new(seat + Vector3.new(0, 1.2, 0)), Vector3.new(1.1, 1.7, 1.1), rgb(120, 176, 220))
	Kit.Ball(parent, seat + Vector3.new(0, 2.6, 0), 0.7, rgb(255, 222, 190))
	Kit.Beam(parent, seat + Vector3.new(0, 1.6, 0), seat + way * 7 + Vector3.new(0, 4.6, 0), 0.25, POST)
end

function FenGround.Build(folder: Folder, dice: Kit.Dice, isOpen: IsOpen)
	-- Reeds stand thick in the shallows of every lake and along the river; not in the sea
	local water = Kit.Folder(folder, "Water")
	local beds, walks = 0, 0
	local rules: Field.ScatterRules = { Apart = 21, InWater = true, From = SURFACE - 5, Slope = 1.2, Most = 62 }
	Field.Scatter("Fen", dice, rules, function(at: Vector3)
		if at.X < -1590 or at.Z < 60 or not isOpen(at.X, at.Z, 3) then
			return
		end
		beds += 1
		FenPlants.Reeds(water, at, SURFACE, dice, dice.Range(13, 21))
		if beds % 12 == 6 and walks < 4 then
			local way = outward(at)
			if way and isOpen(at.X + way.X * 30, at.Z + way.Z * 30, 20) then
				walks += 1
				FenGround.Boardwalk(Kit.Folder(folder, `Boardwalk{walks}`), at, way, dice)
			end
		end
	end)
	Field.Scatter(
		"Fen",
		dice,
		{ Apart = 60, InWater = true, To = SURFACE - 5, Slope = 1.2, Most = 16 },
		function(at: Vector3)
			if at.X > -1560 and at.Z > 60 and isOpen(at.X, at.Z, 6) then
				FenPlants.Lilies(water, at, SURFACE, if dice.Range(0, 1) < 0.5 then 3 else 2, dice)
			end
		end
	)

	-- Mist over the still water, spilling over the banks
	local mist = Kit.Folder(folder, "Mist")
	Field.Scatter("Fen", dice, { Apart = 105, InWater = true, Slope = 2, Most = 14 }, function(at: Vector3)
		if at.X > -1620 then
			local spot = Vector3.new(at.X, SURFACE + dice.Range(4, 7), at.Z)
			FenPlants.Mist(mist, spot, dice.Range(30, 46), dice.Range(0, 3))
		end
	end)

	-- Humps of moss in families on the open ground between the groves, with an old trunk now and then
	local humps, count = Kit.Folder(folder, "Humps"), 0
	Field.Scatter("Fen", dice, { Apart = 105, Radius = 14, Slope = 0.6, Most = 19 }, function(at: Vector3)
		if not isOpen(at.X, at.Z, 14) then
			return
		end
		count += 1
		FenPlants.Humps(humps, Field.At, at.X, at.Z, dice.Range(11, 19), 3, dice)
		if count % 3 == 0 then
			local angle = dice.Range(0, math.pi * 2)
			local x, z = at.X + math.cos(angle) * 30, at.Z + math.sin(angle) * 30
			if Land.HeightAt(x, z) > SURFACE + 1.5 and isOpen(x, z, 12) then
				FenPlants.Log(humps, Field.Frame(x, z, dice.Range(0, 6)), dice.Range(30, 46), dice)
			end
		end
	end)
end

return table.freeze(FenGround)
