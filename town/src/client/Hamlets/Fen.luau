--!strict
-- Puddleby, the hamlet of the Weeping Fen: it always rains here, so everything is an umbrella. A camp under three
-- umbrellas stuck in the mud, then round clay houses on stilts with umbrella roofs, a square with a rain mill,
-- and at last the Great Umbrella over the whole town. Built anew for each stage, only on the player's own screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HamletKit = require(script.Parent.Parent.HamletKit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET = "WorldFenFolk" -- art/world/fenfolk.py
local KIT = "WorldHomeFolk"

type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

local rgb = Color3.fromRGB
local CLAY_DARK = rgb(160, 100, 80)
local WOOD = rgb(150, 104, 68)
local CREAM = rgb(250, 236, 200)
local WATER = rgb(112, 190, 222)
local GLOW = rgb(255, 214, 110)
local BRIGHT = {
	rgb(255, 128, 148),
	rgb(255, 214, 84),
	rgb(178, 136, 240),
	rgb(255, 160, 80),
	rgb(120, 200, 240),
	rgb(96, 200, 150),
}
local SKINS = { rgb(255, 222, 186), rgb(226, 172, 130), rgb(168, 118, 86), rgb(255, 234, 208) }

-- Where things of one hamlet go: its folder and the frame of its middle; Boards: the square has its round of planks.
type Site = { Folder: Folder, Base: CFrame, Dice: Dice, Boards: boolean, People: number }

local function place(
	site: Site,
	set: string,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(site.Folder, set, name, frame, scale, { Tint = tint, Name = as or name })
end

-- The frame on the ground at (x, z) of the hamlet, turned like the hamlet and then by `turn`.
local function spot(site: Site, x: number, z: number, turn: number?): CFrame
	local at = site.Base * Vector3.new(x, 0, z)
	local ground = Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
	return CFrame.new(ground) * site.Base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

-- A pole that stands in the mud, `thick` through
local function pole(parent: Instance, foot: CFrame, height: number, thick: number)
	local wide = thick / 0.28
	Models.Place(
		parent,
		KIT,
		"Pole",
		foot * CFrame.new(0, -1, 0),
		Vector3.new(wide, (height + 1) / 8.1, wide),
		{ Tint = WOOD, Name = "Pole" }
	)
end

-- An umbrella with its rim at `height`, cream and coloured by turns, on a pole when it stands by itself. 2 or 3 parts.
local function umbrella(parent: Instance, foot: CFrame, height: number, radius: number, color: Color3, stands: boolean)
	if stands then
		pole(parent, foot, height + radius * 0.5, math.max(0.3, radius * 0.1))
	end
	local rim = foot * CFrame.new(0, height, 0)
	Models.Place(parent, SET, "BrollyCloth", rim, radius / 6, { Tint = color, Name = "Umbrella" })
	Models.Place(parent, SET, "BrollyCream", rim, radius / 6, { Name = "Umbrella" })
end

-- One of the tiny people in a bright rain hat, every third under an umbrella of their own; some hop in the puddles.
local function person(site: Site, x: number, z: number, hops: boolean?)
	local foot = spot(site, x, z, site.Dice.Range(-3, 3))
	if site.Boards and x * x + (z - 2) ^ 2 < 190 then
		foot += Vector3.new(0, 0.5, 0)
	end
	site.People += 1
	local scale = 1.9
	local color = site.Dice.Pick(BRIGHT)
	local who = HamletKit.Folk(site.Folder, foot, site.Dice.Pick(BRIGHT):Lerp(CREAM, 0.35), {
		Height = 1.6 * scale,
		Skin = SKINS[1 + site.People % #SKINS],
		Name = if hops then "Bob" else "Folk",
	})
	Models.Place(who, SET, "RainHat", foot * CFrame.new(0, 1.4 * scale, 0), scale, { Tint = color, Name = "Hat" })
	if site.People % 3 == 1 then
		local hand = foot * CFrame.new(0.42 * scale, 0.5 * scale, -0.1 * scale)
		Models.Place(who, KIT, "Pole", hand, Vector3.new(0.6, 0.43, 0.6), { Tint = WOOD, Name = "Pole" })
		umbrella(who, hand, 2.5, 2, color, false)
	end
end

-- Water in a ring of wet stones. 2 parts.
local function puddle(site: Site, x: number, z: number, radius: number)
	local foot = spot(site, x, z)
	local water = HamletKit.Drum(site.Folder, foot, 0.5, radius * 2, WATER, { Name = "Water" })
	water.Transparency = 0.2
	local wide = radius / 10
	place(site, "WorldFen", "PoolRim", foot, Vector3.new(wide, 0.36, wide))
end

-- A round clay house on stilts with an umbrella for a roof, its door to the square; its windows are lit at night.
-- 4 parts, 6 with two floors.
local function house(site: Site, x: number, z: number, size: number, color: Color3, tall: boolean?)
	local foot = spot(site, x, z, math.atan2(-x, -z) + math.pi)
	local floors = if tall then { "PuddleHouse", "PuddleUpper" } else { "PuddleHouse" }
	for _, name in floors do
		local built = place(site, SET, name, foot, size, nil, "House")
		local window = built:FindFirstChild("Glow")
		if window then
			window.Name = "Light"
		end
	end
	local lean = CFrame.Angles(math.sin(x * 1.7) * 0.07, z, math.cos(z * 2.3) * 0.07)
	umbrella(site.Folder, foot * lean, (if tall then 11 else 7.3) * size, 6.7 * size, color, false)
end

-- The hamlet's name on a board, readable from both sides, with an umbrella of its own. 5 parts.
local function sign(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	HamletKit.Sign(site.Folder, foot, "Puddleby", CREAM, CLAY_DARK, 12)
	umbrella(site.Folder, foot * CFrame.new(0, 0, 0.7), 7.4, 4.4, BRIGHT[1], true)
end

local function lamp(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	place(site, KIT, "LampPost", foot, Vector3.new(2, 1.5, 2), WOOD, "Stand")
	place(site, KIT, "LampHead", foot * CFrame.new(0, 6.6, 0), 2, GLOW, "Light")
	umbrella(
		site.Folder,
		foot,
		7.3,
		2.3,
		BRIGHT[1 + (math.floor(math.abs(x)) + (if z > 2 then 1 else 0)) % #BRIGHT],
		false
	)
end

-- A rain barrel, full to the brim. 1 part.
local function barrel(site: Site, x: number, z: number, size: number)
	place(site, SET, "Barrel", spot(site, x, z), size)
end

-- A plank walk on posts from one place to another, a little over the mud. 1 part.
local function walk(site: Site, fromX: number, fromZ: number, toX: number, toZ: number)
	local from, to = spot(site, fromX, fromZ).Position, spot(site, toX, toZ).Position
	local up = Vector3.new(0, 0.8, 0)
	local frame = CFrame.lookAt(from:Lerp(to, 0.5) + up, to + up)
	place(site, "WorldFen", "Walkway", frame, Vector3.new(1.1, 1, (to - from).Magnitude / 12))
end

local function reeds(site: Site, x: number, z: number)
	place(site, "WorldNature", "Reeds", spot(site, x, z, x), 0.95)
end

-- A fire that never quite goes out, under a small umbrella of its own.
local function fire(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	place(site, KIT, "Fire", foot, 1.2)
	umbrella(site.Folder, foot * CFrame.new(2.4, 0, 1.5) * CFrame.Angles(0, 0, 0.3), 6.5, 3.6, BRIGHT[4], true)
end

-- The rain mill: a gutter fills a wheel that turns, and the wheel does nothing but please everybody. 4 parts.
local function mill(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	place(site, SET, "MillStand", foot, 1)
	place(site, SET, "MillWheel", foot * CFrame.new(0, 6.5, 0), 1, nil, "Spin")
	place(site, SET, "Drop", foot * CFrame.new(0, 11.4, -1.6), 0.6, nil, "Bob")
	barrel(site, x, z - 8, 1.2)
end

-- A puddle with a paper boat on it and somebody who watches.
local function pond(site: Site, x: number, z: number)
	puddle(site, x, z, 5.5)
	place(site, SET, "PaperBoat", spot(site, x + 1, z - 0.5, 0.7) * CFrame.new(0, 0.4, 0), 1.1, nil, "Bob")
	person(site, x - 6.5, z + 2)
end

-- The Great Umbrella: one canopy over the whole square on a mast that ends in a hook, somebody's cabin halfway up,
-- lanterns under it, drops at its rim and a pinwheel on top. Seen from far over the fen. 11 parts.
local function greatUmbrella(site: Site)
	local foot = spot(site, 0, 4)
	Models.Place(site.Folder, SET, "GreatUmbrella", foot, 1, { Name = "GreatUmbrella", Shadow = true })
	place(site, KIT, "PinHead", foot * CFrame.new(0.6, 67.6, 0), 0.85, nil, "Spin")
	for index = 1, 8 do
		local around = CFrame.Angles(0, (index + 0.5) * math.pi / 4, 0)
		place(site, SET, "Drop", foot * around * CFrame.new(29.5, 47, 0), 1.2, nil, "Bob")
	end
end

local function camp(site: Site)
	sign(site, 0, -30)
	local ground = site.Folder
	umbrella(ground, spot(site, -12, 2) * CFrame.Angles(0, 0, 0.22), 7, 7, BRIGHT[1], true)
	umbrella(ground, spot(site, 11, 6) * CFrame.Angles(0.2, 0, -0.18), 6, 6, BRIGHT[5], true)
	umbrella(ground, spot(site, 1, 16) * CFrame.Angles(-0.2, 0, 0), 5.5, 5.5, BRIGHT[2], true)
	fire(site, 0, -4)
	barrel(site, -17, -8, 1)
	-- a boat turned over to sleep under (its mast is in the mud), and the bundles nobody has unpacked
	local boat = spot(site, 16, -10, 0.5) * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.pi + 0.12)
	place(site, "WorldHome", "Boat", boat, 1.5)
	for index, at in { { -9, 5 }, { -14, 4 }, { 9, 9 } } do
		place(site, "WorldDowns", "WoolSack", spot(site, at[1], at[2], index), 0.34, BRIGHT[2 + index], "Bundle")
	end
	puddle(site, -5, -16, 5)
	puddle(site, 9, -20, 3.2)
	puddle(site, -20, 12, 4)
	reeds(site, -24, 6)
	reeds(site, 20, 18)
	person(site, -3, -8)
	person(site, 3.5, -6.5)
	person(site, -10, 1)
	person(site, -5, -16, true)
end

-- Homes stand on a horseshoe that is open to the waystone: { x, z, size, colour }
local HOMES = {
	{ -22, -6, 1, 1 },
	{ 22, -4, 1.05, 5 },
	{ -17, 18, 0.9, 2 },
	{ 15, 20, 1, 3 },
	{ 0, 28, 1.15, 4 },
	{ -30, 8, 0.85, 6 },
	{ 30, 10, 0.9, 2 },
	{ -27, -20, 0.8, 3 },
	{ 28, -19, 0.85, 1 },
}

local function homes(site: Site, count: number, tall: { [number]: boolean }?)
	for index = 1, count do
		local home = HOMES[index]
		house(site, home[1], home[2], home[3], BRIGHT[home[4]], tall ~= nil and tall[index] == true)
	end
end

local function fewHomes(site: Site)
	sign(site, 0, -32)
	homes(site, 4)
	fire(site, 0, 2)
	walk(site, -17, -5, -3, 0)
	walk(site, 17, -3, 3, 1)
	walk(site, 0, -8, 0, -27)
	barrel(site, -27, 1, 1)
	barrel(site, 21, 12, 0.9)
	pond(site, 2, -17)
	puddle(site, -12, 8, 3.5)
	puddle(site, 26, -14, 4)
	reeds(site, -28, -14)
	reeds(site, 29, 14)
	reeds(site, -6, 30)
	-- the washing never dries, and they hang it out all the same
	local from, to = spot(site, -11, 24), spot(site, 9, 26)
	pole(site.Folder, from, 6, 0.5)
	pole(site.Folder, to, 6, 0.5)
	local up = Vector3.new(0, 5.6, 0)
	local long = (to.Position - from.Position).Magnitude
	local line = CFrame.lookAt(from.Position + up, to.Position + up)
	place(site, "WorldHome", "WashLine", line, Vector3.new(0.6, 0.8, long / 10))
	for index, name in { "Shirt", "Sock", "Towel", "Shirt" } do
		local share = index / 5
		local hung = CFrame.new(0, -0.72 * math.sin(math.pi * share), -long * share) * CFrame.Angles(0, math.pi / 2, 0)
		place(site, "WorldHome", name, line * hung, 0.62, BRIGHT[index], "Washing")
	end
	person(site, -4, 5)
	person(site, 5, 4)
	person(site, -15, -1)
	person(site, 1, 23)
	person(site, 12, -24, true)
end

-- The square: a round of planks with lamps about it and plank walks to the homes.
local function square(site: Site, lamps: number)
	place(site, SET, "Square", spot(site, 0, 2), 1)
	site.Boards = true
	for index = 1, lamps do
		local angle = (index + 0.5) / lamps * math.pi * 2
		lamp(site, math.sin(angle) * 14.5, 2 + math.cos(angle) * 14.5)
	end
	walk(site, 0, -12, 0, -28)
	walk(site, -13, 0, -18, -5)
	walk(site, 13, 1, 18, -3)
	walk(site, 0, 16, 0, 23)
end

local function village(site: Site)
	sign(site, 0, -34)
	homes(site, 7)
	square(site, 4)
	mill(site, 0, 5)
	-- the market: one stall under its umbrella
	local stall = spot(site, -8, -5, 0.5)
	place(site, KIT, "Stall", stall, 1.1)
	umbrella(site.Folder, stall * CFrame.new(0, 0, 1.6), 6, 4.4, BRIGHT[3], true)
	pond(site, 10, -20)
	puddle(site, -12, -22, 4)
	puddle(site, 23, 27, 3.5)
	barrel(site, -24, 6, 1)
	barrel(site, 8, 26, 0.9)
	reeds(site, -33, -8)
	reeds(site, 34, 0)
	person(site, -9, -8.5)
	person(site, -4, -2)
	person(site, 6, -3)
	person(site, 8, 8)
	person(site, -7, 10)
	person(site, 0, -20)
	person(site, -12, -22, true)
end

local function town(site: Site)
	sign(site, 0, -36)
	homes(site, 9, { [1] = true, [2] = true, [5] = true })
	square(site, 4)
	greatUmbrella(site)
	mill(site, -9, -6)
	-- bunting from the first two homes to the mast
	for _, home in { HOMES[1], HOMES[2] } do
		local from = spot(site, home[1], home[2]).Position + Vector3.new(0, 15.5 * home[3], 0)
		local to = spot(site, 0, 4).Position + Vector3.new(0, 30, 0)
		local line = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.Angles(0, math.pi / 2, 0)
		place(site, SET, "Garland", line, Vector3.new((to - from).Magnitude / 24, 1, 1))
	end
	pond(site, 10, -22)
	puddle(site, -13, -24, 4)
	barrel(site, 8, 27, 0.9)
	person(site, 9, -8.5)
	person(site, -4, -3)
	person(site, 5, 9)
	person(site, -7, 10)
	person(site, 0, -22)
	person(site, 3, 0)
	person(site, -13, -24, true)
end

local STAGES: { (site: Site) -> () } = { fewHomes, village, town }

local function build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	local site: Site = { Folder = folder, Base = base, Dice = dice, Boards = false, People = 0 }
	local grown = STAGES[math.clamp(math.floor(stage), 0, 3)]
	if grown then
		grown(site)
	else
		camp(site)
	end
end

local LINES: { [number]: { string } } = {
	{
		"We built with clay. It was that or more mud.",
		"The washing has been out since spring. Nearly dry!",
		"The brickmakers need somebody heavy. We thought of you.",
		"Four stone frogs sleep by the water. Stomp nicely.",
	},
	{
		"The rain mill grinds nothing. We love it anyway.",
		"Herbs, pots, hats! All a little damp, all very good.",
		"The pickers at the bank still have dry feet. Go and sit!",
		"When the frogs all sing, we leave the windows open.",
		"You make the best puddles. Deep ones!",
	},
	{
		"One umbrella for everybody. You may stand under it too.",
		"Is it raining? We honestly cannot tell any more.",
		"Come by when the frogs sing. Best seats are on your head.",
		"Puddleby, driest town in the fen! Do not check.",
	},
}
LINES[0] = {
	"Mind the puddle! No, the other one. No, all of them.",
	"We would light a bigger fire, but, well. Look up.",
	"A dry bowl stands east of here. Could you drip into it?",
	"Three umbrellas and a boat. It is a start!",
}

return {
	Build = build,
	Lines = LINES,
}
