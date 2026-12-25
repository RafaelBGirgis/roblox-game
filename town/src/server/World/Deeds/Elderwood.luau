--!strict
-- What stands at Elderwood's deeds, for everybody. Things in a child folder whose name starts with "Hid" are unseen
-- until client/Deeds/Elderwood shows them to the player who does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local COLORS = require(World.Palette)

local rgb = Color3.fromRGB
local BARK = rgb(138, 92, 62)
local CUT = rgb(240, 208, 150)
local PLANK = rgb(250, 222, 160)
local CAP_BLUE = rgb(96, 190, 255)
local CAP_RED = rgb(240, 96, 84)
local STALK = rgb(252, 244, 226)
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local SOLID: Kit.Props = { Material = Enum.Material.Wood, Collide = true, Shadow = true }
local LIT: Kit.Props = { Material = Enum.Material.Neon }

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local function hide(folder: Instance)
	for _, item in folder:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = 1
		end
	end
end

-- A log lying on its side, with pale ends.
local function log(parent: Instance, middle: Vector3, angle: number, long: number, radius: number)
	local frame = CFrame.new(middle) * CFrame.Angles(0, angle, 0)
	local part = Kit.Box(parent, frame, Vector3.new(long, radius * 2, radius * 2), BARK, WOOD)
	part.Shape = Enum.PartType.Cylinder
	local face = Kit.Box(parent, frame, Vector3.new(long + 1, radius * 1.6, radius * 1.6), CUT, WOOD)
	face.Shape = Enum.PartType.Cylinder
end

-- A toadstool: stalk, round cap, pale dots.
local function toadstool(parent: Instance, foot: Vector3, high: number, wide: number, color: Color3, props: Kit.Props?)
	Kit.Drum(parent, foot - Vector3.new(0, 1, 0), wide * 0.22, high + 1, STALK)
	local cap = Kit.Ball(parent, foot + Vector3.new(0, high, 0), wide / 2, color, props)
	cap.Size = Vector3.new(wide, wide * 0.55, wide)
end

local builders: { [string]: Builder } = {}

builders.ElderwoodSawmill = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local first, mill = deed.Steps[1], deed.Steps[2]
	-- The pile; the top log is the one that is carried away
	local pile = Field.At(first.X, first.Z)
	log(folder, pile + Vector3.new(0, 2.6, -3), 0.3, 26, 3)
	log(folder, pile + Vector3.new(0, 2.6, 3.2), 0.3, 24, 3)
	Kit.Ball(folder, pile + Vector3.new(11, 2, 7), 3, COLORS.Moss)
	log(Kit.Folder(folder, "Log"), pile + Vector3.new(0, 7.4, 0), 0.3, 22, 2.8)
	-- The sawyer's flag, so that the pile is found from afar
	Kit.Drum(folder, pile + Vector3.new(-17, -1, 9), 0.8, 44, BARK, WOOD)
	Kit.Box(folder, CFrame.new(pile + Vector3.new(-11.5, 38.5, 9)), Vector3.new(11, 7, 0.6), CAP_RED)
	Kit.Ball(folder, pile + Vector3.new(-17, 44, 9), 1.8, COLORS.Glow, LIT)

	-- The mill: a bench as long as a golem's log, a saw, and a hut as high as a golem's ankle
	local at = Field.At(mill.X, mill.Z)
	local turn = CFrame.new(at) * CFrame.Angles(0, math.rad(40), 0)
	for _, side in { -1, 1 } do
		Kit.Box(folder, turn * CFrame.new(side * 9, 2.5, 0), Vector3.new(2.4, 5, 9), BARK, SOLID)
	end
	Kit.Box(folder, turn * CFrame.new(0, 5.4, 0), Vector3.new(26, 1, 8), PLANK, SOLID)
	local blade = Kit.Box(
		folder,
		turn * CFrame.new(0, 7, -1) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(0.6, 13, 13),
		rgb(214, 222, 232),
		{ Name = "Blade", Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder }
	)
	blade:SetAttribute("Home", blade.CFrame)
	Kit.Box(
		folder,
		turn * CFrame.new(0, 7, -1) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(1.2, 3.4, 3.4),
		CAP_RED,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	local hut = turn * CFrame.new(-21, 0, -3)
	Kit.Box(folder, hut * CFrame.new(0, 4, 0), Vector3.new(11, 8, 9), rgb(252, 238, 210), { Shadow = true })
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			hut * CFrame.new(0, 9.6, side * 2.6) * CFrame.Angles(side * math.rad(38), 0, 0),
			Vector3.new(13, 1.2, 7.4),
			CAP_RED,
			WOOD
		)
	end
	Kit.Box(folder, hut * CFrame.new(1, 2.4, 4.6), Vector3.new(2.6, 4.8, 0.4), BARK, WOOD)
	Kit.Box(folder, hut * CFrame.new(-2.6, 4.6, 4.6), Vector3.new(2.4, 2.4, 0.4), COLORS.Glow, LIT)
	Kit.Drum(folder, (hut * CFrame.new(3, 9, -1)).Position, 1, 5, COLORS.RuinDark)
	-- The log on the bench while they saw
	local onBench = Kit.Folder(folder, "HidLog")
	local lying = turn * CFrame.new(0, 8.7, 2)
	local wood = Kit.Box(onBench, lying, Vector3.new(22, 5.6, 5.6), BARK, WOOD)
	wood.Shape = Enum.PartType.Cylinder
	hide(onBench)
	-- What is left when it is done: planks, and a heap of sawdust
	local planks = Kit.Folder(folder, "HidPlanks")
	for layer = 0, 4 do
		for row = -1, 1 do
			local frame = turn
				* CFrame.new(19, 0.8 + layer * 1.5, row * 3.1)
				* CFrame.Angles(0, (layer % 2) * math.pi / 2, 0)
			Kit.Box(planks, frame, Vector3.new(9, 1.2, 2.6), PLANK, WOOD)
		end
	end
	Kit.Ball(planks, (turn * CFrame.new(2, 0.6, -8)).Position, 3.4, rgb(250, 226, 170))
	hide(planks)
end

builders.ElderwoodCones = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z)
	-- A pine like a child draws one: a trunk and four tiers
	Kit.Drum(folder, foot - Vector3.new(0, 3, 0), 6, 58, BARK, SOLID)
	for tier = 0, 3 do
		local wide = 30 - tier * 6
		local needles = Kit.Ball(folder, foot + Vector3.new(0, 52 + tier * 20, 0), wide, COLORS.Pine[1 + tier % 2], {
			Shadow = true,
		})
		needles.Size = Vector3.new(wide * 2, 26, wide * 2)
	end
	Kit.Ball(folder, foot + Vector3.new(0, 128, 0), 5, COLORS.Glow, LIT)
	-- Four bunches of cones under the lowest tier; each stomp shakes one down
	for bunch = 1, 4 do
		local own = Kit.Folder(folder, `Cones{bunch}`)
		for index = 1, 4 do
			local angle = (bunch - 1) * math.pi / 2 + index * 0.36 + dice.Range(-0.1, 0.1)
			local far = dice.Range(15, 27)
			local ground = Field.At(step.X + math.cos(angle) * far, step.Z + math.sin(angle) * far)
			local high = dice.Range(34, 39)
			local cone = Kit.Ball(own, Vector3.new(ground.X, foot.Y + high, ground.Z), 1.9, rgb(176, 112, 60), WOOD)
			cone.Size = Vector3.new(3.4, 5, 3.4)
			cone.Name = "Cone"
			cone:SetAttribute("Home", cone.CFrame)
			cone:SetAttribute("Fall", foot.Y + high - ground.Y - 2.2)
		end
	end
	-- The tiny people's basket, and what is in it afterwards
	local basket = Field.At(step.X + 30, step.Z + 22)
	Kit.Drum(folder, basket, 5, 4, rgb(226, 180, 110), WOOD)
	Kit.Drum(folder, basket + Vector3.new(0, 3.6, 0), 5.5, 0.8, BARK, WOOD)
	local full = Kit.Folder(folder, "HidBasket")
	for index = 1, 5 do
		local angle = index * 1.26
		Kit.Ball(
			full,
			basket + Vector3.new(math.cos(angle) * 2.4, 5, math.sin(angle) * 2.4),
			1.7,
			rgb(176, 112, 60),
			WOOD
		)
	end
	hide(full)
end

builders.ElderwoodShy = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local middle = Field.At(step.X, step.Z)
	-- A moss cushion to sit on
	local seat = Kit.Ball(folder, middle - Vector3.new(0, 1, 0), 15, COLORS.Moss)
	seat.Size = Vector3.new(34, 5, 34)
	-- Three tall glow reeds mark the hollow; their tips show over the bushes at night
	for index = 1, 3 do
		local angle = index * 0.5 + 3.6
		local reed = Field.At(step.X + math.cos(angle) * 43, step.Z + math.sin(angle) * 43)
		local high = 26 + index * 7
		Kit.Drum(folder, reed - Vector3.new(0, 1, 0), 0.7, high, COLORS.Moss)
		Kit.Ball(folder, reed + Vector3.new(0, high, 0), 2.6, COLORS.Mushroom[1 + index % 2], LIT)
	end
	local gifts = Kit.Folder(folder, "HidGifts")
	for index = 1, 5 do
		local angle = index * math.pi * 2 / 5 + 0.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = Field.At(step.X + out.X * 31, step.Z + out.Z * 31)
		-- A burrow: a mound with a dark door
		local mound = Kit.Ball(folder, at - Vector3.new(0, 1, 0), 6, COLORS.Litter)
		mound.Size = Vector3.new(12, 8, 12)
		Kit.Ball(folder, at - out * 4.6 + Vector3.new(0, 1.2, 0), 2.2, COLORS.Ink)
		-- Who lives there: round, glowing, with two eyes that look at the golem
		local shy = Kit.Folder(folder, `HidShy{index}`)
		local body = at - out * 10 + Vector3.new(0, 2.4, 0)
		local color = COLORS.Mushroom[1 + index % 2]
		Kit.Ball(shy, body, 2.4, color, LIT)
		Kit.Ball(shy, body + Vector3.new(0, 3, 0), 1, Kit.Shade(color, 0.4), LIT)
		local side = Vector3.new(-out.Z, 0, out.X)
		for _, sign in { -1, 1 } do
			Kit.Ball(shy, body - out * 2 + side * sign * 0.9 + Vector3.new(0, 0.6, 0), 0.5, COLORS.Ink)
		end
		hide(shy)
		toadstool(gifts, Field.At(step.X + out.X * 19, step.Z + out.Z * 19), dice.Range(3, 4.4), 5, CAP_RED)
	end
	hide(gifts)
end

builders.ElderwoodCaps = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index = 1, 3 do
		local step = deed.Steps[index]
		local foot = Field.At(step.X + 12, step.Z + 12)
		toadstool(folder, foot, 15, 22, Kit.Shade(CAP_BLUE, -0.25), { Shadow = true })
		Kit.Ball(folder, foot + Vector3.new(0, 20.4, 0), 2, STALK)
		-- The same cap, lit
		local lit = Kit.Folder(folder, `HidLit{index}`)
		local glow = Kit.Ball(lit, foot + Vector3.new(0, 15, 0), 11.6, CAP_BLUE, LIT)
		glow.Size = Vector3.new(23.2, 13, 23.2)
		hide(lit)
		-- Small ones that point the way to the next
		local after = deed.Steps[index + 1]
		if index < 3 then
			for share = 1, 2 do
				local x = step.X + (after.X - step.X) * share / 3 + dice.Range(-5, 5)
				local z = step.Z + (after.Z - step.Z) * share / 3 + dice.Range(-5, 5)
				toadstool(folder, Field.At(x - 14, z), 3, 5, CAP_BLUE, LIT)
			end
		end
	end
	-- The ring that comes up where the golem ran
	local last = deed.Steps[4]
	local ring = Kit.Folder(folder, "HidRing")
	for index = 1, 8 do
		local angle = index * math.pi / 4
		local foot = Field.At(last.X + math.cos(angle) * 38, last.Z + math.sin(angle) * 38)
		toadstool(ring, foot, dice.Range(6, 9), dice.Range(9, 12), if index % 2 == 0 then CAP_RED else COLORS.Elders[1])
	end
	hide(ring)
end

return builders
