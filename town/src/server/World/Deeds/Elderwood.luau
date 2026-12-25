--!strict
-- What stands at Elderwood's deeds, for everybody. Things in a child folder whose name starts with "Hid" are unseen
-- until client/Deeds/Elderwood shows them to the player who does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local COLORS = require(World.Palette)

local rgb = Color3.fromRGB
local SET, NATURE = "WorldElderwood", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local CAP_BLUE = rgb(96, 190, 255)
local GOLD = rgb(255, 236, 150)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

-- A model on the ground, turned by `angle`. `unseen`: until the client shows it
local function put(
	parent: Instance,
	set: string,
	name: string,
	foot: Vector3,
	angle: number,
	scale: number | Vector3,
	unseen: boolean?,
	tint: Color3?
): BasePart
	return Models.Place(
		parent,
		set,
		name,
		CFrame.new(foot) * CFrame.Angles(0, angle, 0),
		scale,
		{ Shadow = not unseen, Tint = tint, Transparency = if unseen then 1 else 0 }
	)
end

local function shine(part: BasePart, color: Color3)
	(part:FindFirstChild("Glow") :: BasePart).Color = color
end

local function solid(parent: Instance, frame: CFrame, size: Vector3): Part
	return Kit.Box(parent, frame, size, WHITE, { Collide = true, Transparency = 1 })
end

local builders: { [string]: Builder } = {}

local LOG = Vector3.new(2.6, 1.7, 2.2) -- as long as a golem's log

builders.ElderwoodSawmill = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local first, mill = deed.Steps[1], deed.Steps[2]
	-- The pile; the top log is the one that is carried away
	local pile = Field.At(first.X, first.Z)
	put(folder, NATURE, "Log", pile + Vector3.new(0, -0.3, -3), 0.3, LOG)
	put(folder, NATURE, "Log", pile + Vector3.new(0, -0.3, 3.2), 0.3 + math.pi, LOG)
	put(Kit.Folder(folder, "Log"), NATURE, "Log", pile + Vector3.new(0, 4.4, 0), 0.3, LOG * 0.92)
	put(folder, NATURE, "Mushrooms", pile + Vector3.new(11, 0, 7), 1, 2)
	-- The sawyer's flag, so that the pile is found from afar
	put(folder, SET, "SawFlag", pile + Vector3.new(-17, 0, 9), 0, 1)

	-- The mill: a bench as long as a golem's log, a saw, and a hut as high as a golem's ankle
	local at = Field.At(mill.X, mill.Z)
	local turn = CFrame.new(at) * CFrame.Angles(0, math.rad(40), 0)
	Models.Place(folder, SET, "Sawmill", turn, 1, { Shadow = true })
	solid(folder, turn * CFrame.new(0, 2.9, 0), Vector3.new(26, 6, 8))
	local blade = Models.Place(
		folder,
		SET,
		"SawBlade",
		turn * CFrame.new(0, 7, -1) * CFrame.Angles(0, math.pi / 2, 0),
		1,
		{ Name = "Blade" }
	)
	blade:SetAttribute("Home", blade.CFrame)
	-- The log on the bench while they saw
	put(Kit.Folder(folder, "HidLog"), NATURE, "Log", turn * Vector3.new(0, 5.9, 2), math.rad(40), LOG * 0.92, true)
	-- What is left when it is done
	put(Kit.Folder(folder, "HidPlanks"), SET, "Planks", turn * Vector3.new(19, 0, 0), math.rad(40), 1.05, true)
end

builders.ElderwoodCones = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z)
	-- The tallest pine, with a lantern on its top
	put(folder, SET, "ElderSpire", foot, 0.6, Vector3.new(1.15, 0.95, 1.15))
	Kit.Drum(folder, foot - Vector3.new(0, 3, 0), 6, 58, WHITE, { Collide = true, Transparency = 1 })
	put(folder, SET, "Lantern", foot + Vector3.new(1, 114, 0), 0, 1.2)
	-- Four bunches of cones under the lowest tier; each stomp shakes one down
	for bunch = 1, 4 do
		local own = Kit.Folder(folder, `Cones{bunch}`)
		for index = 1, 4 do
			local angle = (bunch - 1) * math.pi / 2 + index * 0.36 + dice.Range(-0.1, 0.1)
			local far = dice.Range(15, 27)
			local ground = Field.At(step.X + math.cos(angle) * far, step.Z + math.sin(angle) * far)
			local high = dice.Range(34, 39)
			local cone = put(own, SET, "Cone", Vector3.new(ground.X, foot.Y + high, ground.Z), index, 1)
			cone.Name = "Cone"
			cone:SetAttribute("Home", cone.CFrame)
			cone:SetAttribute("Fall", foot.Y + high - ground.Y - 2.2)
		end
	end
	-- The tiny people's basket, and what is in it afterwards
	local basket = Field.At(step.X + 30, step.Z + 22)
	local woven = Models.Data("WorldHome", "Basket").Size
	put(folder, "WorldHome", "Basket", basket, 0.4, 10.5 / woven.X)
	local full = Kit.Folder(folder, "HidBasket")
	for index = 1, 5 do
		local angle = index * 1.26
		put(full, SET, "Cone", basket + Vector3.new(math.cos(angle) * 2.4, 6, math.sin(angle) * 2.4), index, 0.75, true)
	end
end

builders.ElderwoodShy = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local middle = Field.At(step.X, step.Z)
	-- A moss cushion to sit on
	put(folder, SET, "MossMound", middle, 0.5, Vector3.new(0.85, 0.45, 0.85))
	-- Three tall mushrooms mark the hollow; their caps show over the bushes at night
	for index = 1, 3 do
		local angle = index * 0.5 + 3.6
		local foot = Field.At(step.X + math.cos(angle) * 43, step.Z + math.sin(angle) * 43)
		local tall = (26 + index * 7) / 40
		shine(put(folder, SET, "LitCap", foot, index, Vector3.new(0.35, tall, 0.35)), COLORS.Mushroom[1 + index % 2])
	end
	local gifts = Kit.Folder(folder, "HidGifts")
	for index = 1, 5 do
		local angle = index * math.pi * 2 / 5 + 0.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = Field.At(step.X + out.X * 31, step.Z + out.Z * 31)
		local facing = math.atan2(out.X, out.Z) -- to the middle
		put(folder, SET, "Burrow", at, facing, 1.05)
		-- Who lives there: round, glowing, with two eyes that look at the golem
		local shy = put(Kit.Folder(folder, `HidShy{index}`), SET, "Shy", at - out * 10, facing, 1, true)
		shine(shy, COLORS.Mushroom[1 + index % 2])
		local gift = Field.At(step.X + out.X * 19, step.Z + out.Z * 19)
		put(gifts, NATURE, "Mushrooms", gift, index, dice.Range(1.6, 2.2), true)
	end
end

builders.ElderwoodCaps = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index = 1, 3 do
		local step = deed.Steps[index]
		local foot = Field.At(step.X + 12, step.Z + 12)
		local size = Vector3.new(0.68, 0.52, 0.68)
		put(folder, SET, "MoonCap", foot, index, size, false, rgb(176, 214, 255))
		-- The same cap, lit
		shine(put(Kit.Folder(folder, `HidLit{index}`), SET, "LitCap", foot, index, size, true), CAP_BLUE)
		-- Small ones that point the way to the next
		local after = deed.Steps[index + 1]
		if index < 3 then
			for share = 1, 2 do
				local x = step.X + (after.X - step.X) * share / 3 + dice.Range(-5, 5)
				local z = step.Z + (after.Z - step.Z) * share / 3 + dice.Range(-5, 5)
				shine(put(folder, SET, "LitCap", Field.At(x - 14, z), index, 0.16), CAP_BLUE)
			end
		end
	end
	-- The ring that comes up where the golem ran
	local last = deed.Steps[4]
	local ring = Kit.Folder(folder, "HidRing")
	for index = 1, 8 do
		local angle = index * math.pi / 4
		local foot = Field.At(last.X + math.cos(angle) * 38, last.Z + math.sin(angle) * 38)
		put(
			ring,
			NATURE,
			"BigMushroom",
			foot,
			index,
			dice.Range(0.65, 0.9),
			true,
			if index % 2 == 0 then WHITE else GOLD
		)
	end
end

return builders
