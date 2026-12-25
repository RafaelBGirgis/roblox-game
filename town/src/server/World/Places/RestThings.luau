--!strict
-- Standing stones, cairns, chalk, old trees and the Open Hand: what is between the sleepers of Giants' Rest.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local STONE: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local LOOSE: Kit.Props = { Material = Enum.Material.Slate }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local BARK: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }
local GLOW: Kit.Props = { Name = "Candle", Material = Enum.Material.Neon }

local CHALK = Color3.fromRGB(236, 232, 216)
local MENHIR = { Color3.fromRGB(150, 148, 142), Color3.fromRGB(172, 164, 148), Color3.fromRGB(136, 142, 148) }
local OLIVE = { Color3.fromRGB(116, 152, 92), Color3.fromRGB(138, 168, 98), Color3.fromRGB(98, 138, 96) }

local RestThings = {}

-- One tall stone, deep in the ground, a little crooked, with moss on its head. `angle` is where its broad side looks.
function RestThings.Menhir(folder: Instance, x: number, z: number, height: number, angle: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, angle, 0.3) * CFrame.Angles(dice.Range(-0.09, 0.09), 0, dice.Range(-0.12, 0.12))
	local color = Kit.Shade(dice.Pick(MENHIR), dice.Range(-0.06, 0.08))
	local wide = height * dice.Range(0.28, 0.38)
	Kit.Box(folder, frame * CFrame.new(0, height * 0.3, 0), Vector3.new(wide, height, wide * 0.55), color, STONE)
	-- The upper half is narrower
	Kit.Box(
		folder,
		frame * CFrame.new(wide * 0.06, height * 0.76, 0) * CFrame.Angles(0, 0, dice.Range(-0.08, 0.08)),
		Vector3.new(wide * 0.78, height * 0.5, wide * 0.5),
		Kit.Shade(color, 0.05),
		STONE
	)
	Kit.Box(
		folder,
		frame * CFrame.new(wide * 0.06, height * 1.01, 0),
		Vector3.new(wide * 0.84, height * 0.05, wide * 0.56),
		Palette.Moss,
		FUZZ
	)
end

-- A ring of stones, some of them fallen or gone, with a flat one in the middle.
function RestThings.Ring(folder: Instance, x: number, z: number, radius: number, count: number, dice: Kit.Dice)
	for index = 1, count do
		local angle = index * 2 * math.pi / count + dice.Range(-0.08, 0.08)
		local px, pz = x + math.cos(angle) * radius, z + math.sin(angle) * radius
		if index % 5 == 3 then
			Kit.Box(
				folder,
				Field.Frame(px, pz, angle + 1.1) * CFrame.new(0, 1, 0) * CFrame.Angles(0.08, 0, 0.1),
				Vector3.new(5, 4, 15),
				dice.Pick(MENHIR),
				STONE
			)
		else
			RestThings.Menhir(folder, px, pz, dice.Range(14, 25), angle, dice)
		end
	end
	Kit.Box(folder, Field.Frame(x, z, 0.4) * CFrame.new(0, 1.4, 0), Vector3.new(13, 3.4, 8), MENHIR[2], STONE)
end

-- Flat stones on top of each other, the smallest at the top, and a candle that somebody still lights.
function RestThings.Cairn(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local at = Field.At(x, z)
	local y = -0.6
	for layer = 0, 3 do
		local wide = size * (1 - layer * 0.21)
		local tall = size * dice.Range(0.28, 0.4)
		local frame = CFrame.new(at + Vector3.new(dice.Range(-0.06, 0.06) * size, y + tall / 2, 0))
			* CFrame.Angles(dice.Range(-0.08, 0.08), dice.Range(0, 3), dice.Range(-0.08, 0.08))
		local color = if layer % 2 == 0 then dice.Pick(MENHIR) else Kit.Shade(CHALK, -0.08)
		Kit.Box(folder, frame, Vector3.new(wide, tall, wide * 0.8), color, LOOSE)
		y += tall * 0.94
	end
	local side = Vector3.new(size * 0.8, 0, size * 0.5)
	local foot = Field.At(at.X + side.X, at.Z + side.Z)
	Kit.Drum(folder, foot, 0.5, 1.6, Palette.Lace)
	Kit.Ball(folder, foot + Vector3.new(0, 2.1, 0), 0.55, Palette.Glow, GLOW)
end

-- Smooth pale boulders that lie together like sheep.
function RestThings.Chalk(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 0, 3 do
		local radius = size * (1 - index * 0.2) * dice.Range(0.85, 1.1)
		local far = if index == 0 then 0 else size * (0.9 + index * 0.45)
		local angle = turn + index * 1.9
		local at = Field.At(x + math.cos(angle) * far, z + math.sin(angle) * far)
		local color = Kit.Shade(CHALK, dice.Range(-0.1, 0.05))
		if index == 1 then
			Kit.Box(
				folder,
				CFrame.new(at + Vector3.new(0, radius * 0.25, 0)) * CFrame.Angles(0.3, angle, 0.24),
				Vector3.new(radius * 1.7, radius * 1.3, radius * 1.5),
				color,
				STONE
			)
		else
			Kit.Ball(folder, at + Vector3.new(0, radius * 0.18, 0), radius, color, STONE)
		end
	end
end

-- An old tree that leans, with a wide crown in flat layers.
function RestThings.OldTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	local lean = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local across = Vector3.new(-lean.Z, 0, lean.X)
	local bend = foot + lean * height * 0.12 + Vector3.new(0, height * 0.34, 0)
	local color = dice.Pick(OLIVE)
	Kit.Beam(folder, foot - lean - Vector3.new(0, 1, 0), bend, height * 0.13, Palette.DeadWood, BARK)
	local tips = {
		bend + lean * height * 0.3 + Vector3.new(0, height * 0.3, 0),
		bend - lean * height * 0.14 + across * height * 0.26 + Vector3.new(0, height * 0.34, 0),
		bend - lean * height * 0.1 - across * height * 0.28 + Vector3.new(0, height * 0.24, 0),
	}
	for index, tip in tips do
		Kit.Beam(folder, bend - (tip - bend).Unit, tip, height * 0.075, Palette.DeadWood, BARK)
		local crown: Kit.Props = { Name = "Leaves", Material = Enum.Material.Grass, Shadow = true }
		Kit.Ball(
			folder,
			tip + Vector3.new(0, height * 0.06, 0),
			height * (0.24 - index * 0.015),
			Kit.Shade(color, dice.Range(-0.08, 0.1)),
			crown
		)
	end
	Kit.Ball(folder, bend + Vector3.new(0, height * 0.46, 0), height * 0.22, Kit.Shade(color, 0.14), {
		Name = "Leaves",
		Material = Enum.Material.Grass,
	})
end

-- A hand as tall as a grown golem, open towards whoever comes up the road. There are crumbs in it.
function RestThings.OpenHand(folder: Folder, base: CFrame, dice: Kit.Dice)
	local tone = Color3.fromRGB(184, 176, 158)
	local function piece(frame: CFrame, size: Vector3, shade: number): Part
		return Kit.Box(folder, frame, size, Kit.Shade(tone, shade), STONE)
	end
	-- The arm comes out of the ground leaning back; a worn cuff, the wrist, then the palm tipped up like a bowl
	local arm = base * CFrame.new(0, 0, 10) * CFrame.Angles(0.16, 0, 0.05)
	piece(arm * CFrame.new(0, 3, 0), Vector3.new(19, 22, 16), -0.06)
	piece(arm * CFrame.new(0, 14, 0) * CFrame.Angles(0, 0.06, 0), Vector3.new(22, 5, 19), -0.14)
	piece(arm * CFrame.new(0, 15.5, 0), Vector3.new(16.5, 13, 13.5), 0.03)
	local palm = arm * CFrame.new(0, 21, 0) * CFrame.Angles(0.26, 0, 0)
	piece(palm * CFrame.new(0, 10, 0), Vector3.new(26, 21, 9), 0)
	piece(palm * CFrame.new(0, 3, -4) * CFrame.Angles(-0.35, 0, 0), Vector3.new(22, 9, 8), 0.05) -- heel
	piece(palm * CFrame.new(9, 7, -4.4) * CFrame.Angles(-0.1, 0, 0.3), Vector3.new(8, 14, 6), 0.07) -- ball of the thumb
	for finger = 0, 3 do
		local long = ({ 9.6, 11.6, 11, 8.2 })[finger + 1]
		local thick = 5.7 - (finger // 3) * 0.6
		local joint = palm
			* CFrame.new(9.7 - finger * 6.5, 19.5, 0.4)
			* CFrame.Angles(0.1 - finger * 0.02, 0, (finger - 1.5) * 0.09)
		for part = 0, 2 do
			local size = long * (1 - part * 0.2)
			local width = thick - part * 0.5
			Kit.Ball(folder, joint.Position, width * 0.56, Kit.Shade(tone, -0.08), STONE)
			piece(joint * CFrame.new(0, size / 2, 0), Vector3.new(width, size, width * 0.95), part * 0.035)
			-- Curling in towards the palm, the little finger most
			joint *= CFrame.new(0, size, 0) * CFrame.Angles(-0.36 - finger * 0.05, 0, 0)
		end
	end
	local thumb = palm * CFrame.new(12, 10, -4) * CFrame.Angles(-0.4, 0, -0.75)
	for part = 0, 1 do
		Kit.Ball(folder, thumb.Position, 3.5, Kit.Shade(tone, -0.08), STONE)
		piece(thumb * CFrame.new(0, 5, 0), Vector3.new(6 - part, 11 - part, 5.8 - part), part * 0.04)
		thumb *= CFrame.new(0, 10, 0) * CFrame.Angles(-0.2, 0, 0.45)
	end
	-- Lines of the palm, moss on the cuff
	for line = 0, 1 do
		Kit.Box(
			folder,
			palm * CFrame.new(-3, 12 + line * 3.4, -4.55) * CFrame.Angles(0, 0, 0.16 - line * 0.24),
			Vector3.new(16 - line * 3, 0.6, 0.3),
			Kit.Shade(tone, -0.3)
		)
	end
	for patch = 0, 1 do
		Kit.Box(
			folder,
			arm * CFrame.new(patch * 9 - 7, 16.7, patch * 7 - 6) * CFrame.Angles(0, patch * 0.5, 0),
			Vector3.new(11 - patch * 3, 1.4, 7),
			Palette.Moss,
			FUZZ
		)
	end
	-- Earth it pushed up, a ring of stones broken out of the ground, and candles of the tiny people
	for heap = 1, 9 do
		local turn = base * CFrame.new(0, 0, 10) * CFrame.Angles(0, heap * 0.7 + dice.Range(-0.15, 0.15), 0)
		local size = dice.Range(5, 9)
		Kit.Box(
			folder,
			turn
				* CFrame.new(0, size * 0.18, -dice.Range(15, 20))
				* CFrame.Angles(dice.Range(0.3, 0.7), dice.Range(-0.5, 0.5), 0.2),
			Vector3.new(size * 1.3, size * 0.8, size),
			Kit.Shade(if heap % 3 == 0 then CHALK else MENHIR[heap % 3 + 1], dice.Range(-0.1, 0.05)),
			LOOSE
		)
	end
	for candle = 0, 4 do
		local foot = base * CFrame.new(candle * 5.4 - 11, 0, -15 - (candle * 5) % 4)
		Kit.Drum(folder, foot.Position, 0.6, 1.4 + candle % 3 * 0.6, Palette.Lace)
		Kit.Ball(folder, foot.Position + Vector3.new(0, 2 + candle % 3 * 0.6, 0), 0.6, Palette.Glow, GLOW)
	end
end

return table.freeze(RestThings)
