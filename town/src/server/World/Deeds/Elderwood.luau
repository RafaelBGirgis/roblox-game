--!strict
-- What stands at Elderwood's deeds, for everybody. Things in a child folder whose name starts with "Hid" are unseen
-- until client/Deeds/Elderwood shows them to the player who does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local SET, FOLK, NATURE, MARKS = "WorldElderwood", "WorldElderwoodFolk", "WorldNature", "WorldMarks"
local WHITE = Color3.new(1, 1, 1)
local RUNE, DARK = rgb(127, 230, 242), rgb(112, 105, 88)
local BROWN = rgb(214, 160, 104)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

-- `unseen`: until the client shows it
local function put(
	parent: Instance,
	set: string,
	name: string,
	frame: CFrame,
	scale: number | Vector3,
	unseen: boolean?,
	tint: Color3?
): BasePart
	return Models.Place(
		parent,
		set,
		name,
		frame,
		scale,
		{ Shadow = not unseen, Tint = tint, Transparency = if unseen then 1 else 0 }
	)
end

local function ground(x: number, z: number, turn: number?): CFrame
	return CFrame.new(Field.At(x, z)) * CFrame.Angles(0, turn or 0, 0)
end

local builders: { [string]: Builder } = {}

local TRUNK = 1.9 -- a trunk as long as a golem carries

builders.ElderwoodSawmill = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local first, pit = deed.Steps[1], deed.Steps[2]
	-- The storm broke it in three; the topmost piece is the one that is carried away. SawLog lies 5.8 over its foot
	local low = -(5.8 - 1.4) * TRUNK
	for _, side in { -1, 1 } do
		put(folder, SET, "SawLog", ground(first.X + side * 3.1, first.Z, 0.5) * CFrame.new(0, low, side * 2), TRUNK)
	end
	put(
		Kit.Folder(folder, "Log"),
		SET,
		"SawLog",
		ground(first.X, first.Z, 0.5) * CFrame.new(0, low + 2.4 * TRUNK, 0),
		TRUNK
	)
	put(folder, NATURE, "Stump", ground(first.X + 24, first.Z - 12), 2.4)
	put(folder, NATURE, "Fern", ground(first.X - 14, first.Z + 12), 2.2)

	-- The saw pit beside the road, its boards to the grass
	local frame = ground(pit.X + 23, pit.Z + 4, math.rad(-12))
	put(folder, SET, "SawPit", frame, TRUNK * 0.8)
	put(Kit.Folder(folder, "HidLog"), SET, "SawLog", frame, TRUNK * 0.8, true)
	for index = 1, 3 do
		local boards = frame * CFrame.new(-2 + index * 9, 0, 22 - (index % 2) * 3) * CFrame.Angles(0, index * 0.2, 0)
		put(Kit.Folder(folder, `HidBoards{index}`), SET, "Planks", boards, 0.72, true)
	end
end

builders.ElderwoodCones = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local foot = Field.At(step.X, step.Z)
	ElderTrees.Great(folder, CFrame.new(foot - Vector3.new(0, 1, 0)), 178, "Tall", 1.1)
	-- Four bunches of cones under the lowest boughs; each stomp shakes one down
	for bunch = 1, 4 do
		local own = Kit.Folder(folder, `Cones{bunch}`)
		for index = 1, 4 do
			local angle = (bunch - 1) * math.pi / 2 + index * 0.36 + dice.Range(-0.1, 0.1)
			local far = dice.Range(17, 27)
			local lies = Field.At(step.X + math.cos(angle) * far, step.Z + math.sin(angle) * far)
			local high = dice.Range(70, 76)
			local cone = put(own, SET, "Cone", CFrame.new(lies.X, foot.Y + high, lies.Z), 0.8)
			cone.Name = "Cone"
			cone:SetAttribute("Home", cone.CFrame)
			cone:SetAttribute("Fall", foot.Y + high - lies.Y - 1.4)
		end
	end
	-- What the foresters plant of them
	local young = Kit.Folder(folder, "HidYoung")
	for index = 1, 4 do
		local at = ground(step.X + 8 + index * 9, step.Z + 26 + (index % 2) * 6, index)
		put(young, SET, "Trunk", at, 0.07, true)
		put(young, SET, "CrownTall", at, 0.07, true)
	end
end

builders.ElderwoodShy = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	-- A broad flat stone to sit on, and reeds at the water
	put(folder, MARKS, "MossSeat", ground(step.X - 3, step.Z, 0.7), Vector3.new(4, 2, 4))
	for index = 1, 3 do
		put(folder, NATURE, "Reeds", ground(step.X + 20, step.Z - 28 + index * 14, index), 1.8)
	end
	local gifts = Kit.Folder(folder, "HidGifts")
	for index = 1, 5 do
		-- They stand between him and the water, their heads to it
		local angle = (index - 3) * 0.55
		local x, z = step.X + math.cos(angle) * 19, step.Z + math.sin(angle) * 24
		local at = Field.At(x, z)
		local deer = CFrame.lookAt(at, at + Vector3.new(1, 0, (index % 3 - 1) * 0.7))
		put(Kit.Folder(folder, `HidShy{index}`), FOLK, if index == 2 then "Stag" else "Hind", deer, 1.7, true)
		local gift = ground(step.X - 10 + index * 3, step.Z + (index - 3) * 9, index)
		put(gifts, SET, "Caps", gift, dice.Range(1, 1.5), true, BROWN)
	end
end

builders.ElderwoodCaps = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index = 1, 3 do
		local step = deed.Steps[index]
		-- The stones look up the valley, to the giant
		local at = Field.At(step.X + 13, step.Z + 6)
		local frame = CFrame.lookAt(at, Vector3.new(at.X - 20, at.Y, at.Z - 34)) * CFrame.new(0, -0.6, 0)
		put(folder, MARKS, `ListenStone{index}`, frame, 1.15)
		put(folder, MARKS, `ListenRune{index}`, frame, 1.15, false, DARK)
		-- The same sign, awake
		put(Kit.Folder(folder, `HidLit{index}`), MARKS, `ListenRune{index}`, frame, 1.16, true, RUNE)
		-- The root comes up out of the grass on the way to the next one
		local after = deed.Steps[index + 1]
		if index < 3 then
			for piece = 0, 1 do
				local share = 0.3 + piece * 0.42
				local x = step.X + 13 + (after.X - step.X) * share
				local z = step.Z + 6 + (after.Z - step.Z) * share
				local way = Vector3.new(after.X - step.X, 0, after.Z - step.Z)
				local foot = Field.At(x, z)
				put(folder, SET, "Root", CFrame.lookAt(foot, foot + way), Vector3.new(0.7, 0.55, 0.62))
			end
		end
	end
	-- The ring that comes up where the golem ran
	local last = deed.Steps[4]
	local ring = Kit.Folder(folder, "HidRing")
	for index = 1, 10 do
		local angle = index * math.pi / 5
		local foot = ground(last.X + math.cos(angle) * 33, last.Z + math.sin(angle) * 33, index)
		put(ring, SET, "Caps", foot, dice.Range(1.2, 2), true, if index % 2 == 0 then BROWN else WHITE)
	end
end

return builders
