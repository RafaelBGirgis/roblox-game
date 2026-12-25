--!strict
-- Low Tide, the hamlet of the Coral Shallows: everything the sea left on the sand is a house. A camp under one
-- upturned rowing boat, then boats and big snail shells to live in, a square round an open clam with its pearl,
-- and at last a striped lighthouse with a shell for a roof and a ship on stilts for a town hall.
-- Built anew for each stage, only on the player's own screen (OVERWORLD.md, "Hamlets").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local HamletKit = require(script.Parent.Parent.HamletKit)

local SET = "WorldShallowsFolk" -- art/world/shallowsfolk.py
local SHORE = "WorldShallows"
local KIT = "WorldHomeFolk"

type Dice = HamletKit.Dice
type Site = { Folder: Folder, Base: CFrame, Dice: Dice }

local rgb = Color3.fromRGB
local DRIFT = rgb(186, 172, 150) -- driftwood, bleached
local PLANK = rgb(222, 196, 150)
local DARK = rgb(64, 54, 60)
local CREAM = rgb(255, 240, 212)
local WHITE = rgb(252, 250, 244)
local GLOW = rgb(255, 216, 120)
local PEARL = rgb(250, 244, 255)
local HULLS = { rgb(236, 88, 78), rgb(64, 168, 176), rgb(255, 200, 72), rgb(72, 132, 214), rgb(252, 250, 244) }
local SHELLS = { rgb(255, 170, 190), rgb(255, 214, 150), rgb(200, 170, 240), rgb(150, 220, 200), rgb(255, 190, 140) }
local CLOTHES = { rgb(72, 132, 214), rgb(236, 88, 78), rgb(255, 200, 72), rgb(96, 190, 140), rgb(252, 250, 244) }
local SKINS = { rgb(240, 200, 160), rgb(200, 150, 110), rgb(150, 104, 76), rgb(250, 220, 190) }

-- The frame on the ground at (x, z) of the hamlet, turned like the hamlet and then by `turn`.
local function spot(site: Site, x: number, z: number, turn: number?): CFrame
	local at = site.Base * Vector3.new(x, 0, z)
	local ground = Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
	return CFrame.new(ground) * site.Base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

local function model(
	site: Site,
	set: string,
	name: string,
	frame: CFrame,
	scale: (number | Vector3)?,
	tint: Color3?,
	as: string?
): BasePart
	return Models.Place(site.Folder, set, name, frame, scale, { Tint = tint, Name = as or name, Shadow = false })
end

-- An upturned boat to live in: the hull is the roof, the keel its ridge; it was modelled 8 long. 3 parts, 4 with a chimney.
local function boatHouse(site: Site, foot: CFrame, length: number, color: Color3, chimney: boolean?)
	local scale = length / 8
	model(site, SET, "BoatHouse", foot, scale)
	model(site, SET, "BoatRoof", foot, scale, color)
	model(
		site,
		KIT,
		"YawnWindow",
		foot * CFrame.new(1.42 * scale, 1.75 * scale, -4.2 * scale),
		scale * 0.62,
		GLOW,
		"Light"
	)
	if chimney then
		model(site, KIT, "Chimney", foot * CFrame.new(-0.8 * scale, 2.1 * scale, 1.4 * scale), 0.8 * scale, CREAM)
	end
end

-- A big snail shell to live in, a round door in its mouth and a window beside it; it was modelled 7 wide. 2 parts.
local function shellHouse(site: Site, foot: CFrame, across: number, color: Color3)
	local scale = across / 7
	model(site, SET, "ShellHouse", foot, scale, color:Lerp(WHITE, 0.2))
	model(
		site,
		KIT,
		"YawnWindow",
		foot * CFrame.Angles(0, -0.95, 0) * CFrame.new(0, 3.05 * scale, -2.12 * scale),
		scale * 0.5,
		GLOW,
		"Light"
	)
end

local function driftTent(site: Site, foot: CFrame, height: number, cloth: Color3)
	model(site, KIT, "Tent", foot, height / 3.7, cloth)
end

-- Fish to dry on a line between two posts.
local function dryingRack(site: Site, foot: CFrame, wide: number)
	model(site, SET, "Rack", foot, Vector3.new(wide / 5, 1, 1))
end

-- A fire in a ring of stones; the flame glows.
local function campfire(site: Site, foot: CFrame)
	model(site, KIT, "Fire", foot, 0.8)
end

-- A small boat the right way up, pulled on the sand.
local function beached(site: Site, foot: CFrame, color: Color3)
	model(site, "WorldHome", "Boat", foot, 0.9, color:Lerp(WHITE, 0.35))
end

-- Little flags on a line between two high points; the line was modelled 10 long.
local function bunting(site: Site, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	model(site, SET, "Pennants", CFrame.lookAt(from, to), Vector3.new(1.3, 1.3, length / 10))
end

-- A driftwood pole for the flags
local function mast(site: Site, foot: CFrame, tall: number)
	model(site, KIT, "Pole", foot, Vector3.new(1.4, tall / 8, 1.4), DRIFT)
end

-- One of the tiny people, in a straw hat or with a shell on the head
local function folk(site: Site, x: number, z: number, turn: number, hop: boolean?)
	local foot = spot(site, x, z, turn)
	local height = site.Dice.Range(1.5, 1.9)
	local who = HamletKit.Folk(site.Folder, foot, site.Dice.Pick(CLOTHES), {
		Height = height,
		Skin = site.Dice.Pick(SKINS),
		Name = if hop then "Bob" else nil,
	})
	local scale = height / 1.6
	local straw = site.Dice.Range(0, 1) < 0.55
	Models.Place(
		who,
		SET,
		if straw then "StrawHat" else "ShellHat",
		foot * CFrame.new(0, 1.25 * scale, 0),
		scale,
		{ Tint = if straw then nil else site.Dice.Pick(SHELLS), Name = "Hat" }
	)
end

-- The open clam of the square: its pearl goes up and down, and glows at night. 4 parts.
local function clam(site: Site, foot: CFrame)
	local pink = rgb(255, 190, 206)
	model(site, SHORE, "Clam", foot, 0.36, pink)
	-- The lid was modelled lying, its hinge behind; here it stands open
	model(site, SHORE, "ClamLid", foot * CFrame.new(0, 1.7, 3) * CFrame.Angles(1.15, 0, 0), 0.36, pink)
	HamletKit.Ball(
		site.Folder,
		foot * CFrame.new(0, 3, -0.3),
		1.9,
		PEARL,
		{ Name = "Bob", Material = Enum.Material.Neon }
	)
	local lamp = HamletKit.Ball(site.Folder, foot * CFrame.new(0, 2, -0.3), 0.9, GLOW, { Name = "Light" })
	lamp.Transparency = 0.4
end

-- A market stall with a striped cloth, fish and fruit.
local function stall(site: Site, foot: CFrame)
	model(site, KIT, "Stall", foot, 0.95)
end

-- The lighthouse: pink and cream rings that get thinner, a lamp, a shell for a roof, and a beam that goes round. 3 parts.
local function lighthouse(site: Site, foot: CFrame)
	Models.Place(site.Folder, SET, "ShellLighthouse", foot, 1, { Name = "Tower" })
	-- "Spin" turns about its own X axis, which stands upright here: the beam sweeps over the sand
	HamletKit.Box(
		site.Folder,
		foot * CFrame.new(0, 41, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.9, 1.5, 64),
		rgb(255, 240, 190),
		{ Name = "Spin", Material = Enum.Material.Neon, Transparency = 0.62 }
	)
end

-- The town hall: a ship that was carried up the beach and never went back. 3 parts.
local function shipHall(site: Site, foot: CFrame)
	model(site, SET, "Stilts", foot)
	model(site, SHORE, "Ship", foot * CFrame.new(0, 2, 0), 0.66)
	model(site, KIT, "YawnWindow", foot * CFrame.new(0, 7.1, 2.05), 0.7, GLOW, "Light")
end

-- Shells and starfish lying about in a loose handful round one middle.
local function strewn(site: Site, x: number, z: number, count: number)
	for index = 1, count do
		local foot = spot(site, x + site.Dice.Range(-3, 3), z + site.Dice.Range(-3, 3), site.Dice.Range(0, 6))
		local across = site.Dice.Range(0.7, 1.4)
		local what = ({ "Starfish", "Whelk", "Scallop" })[index % 3 + 1]
		model(site, SHORE, what, foot, if what == "Starfish" then across else across * 0.18, site.Dice.Pick(SHELLS))
	end
end

local function sign(site: Site)
	HamletKit.Sign(site.Folder, spot(site, 0, -31), "Low Tide", PLANK, DARK, 6)
end

local function camp(site: Site)
	sign(site)
	boatHouse(site, spot(site, -7, 2, 0.5), 8, HULLS[1])
	campfire(site, spot(site, 3, -4))
	driftTent(site, spot(site, 11, 5, -0.6), 4, CREAM)
	dryingRack(site, spot(site, 4, 9, 0.2), 5)
	beached(site, spot(site, -14, -12, 0.9), HULLS[3])
	strewn(site, 14, -14, 3)
	folk(site, 1, -6, 0.4)
	folk(site, 5, -2, 2.4)
	folk(site, -3, -20, 0, true)
end

local function homes(site: Site)
	sign(site)
	boatHouse(site, spot(site, -13, 3, 0.9), 9, HULLS[1], true)
	boatHouse(site, spot(site, 12, 8, -0.8), 8, HULLS[2])
	boatHouse(site, spot(site, -4, 16, 0.1), 8.5, HULLS[3], true)
	shellHouse(site, spot(site, 14, -8, -0.9), 7, SHELLS[1])
	campfire(site, spot(site, 0, -2))
	driftTent(site, spot(site, -17, -10, 0.8), 4, CREAM)
	dryingRack(site, spot(site, 5, 18, 0.3), 5)
	beached(site, spot(site, -22, 14, 0.4), HULLS[4])
	HamletKit.Lamp(site.Folder, spot(site, -5, -24), 3.4, GLOW, DRIFT)
	strewn(site, 22, 4, 3)
	folk(site, -2, -4, 0.6)
	folk(site, 2, -1, 2.6)
	folk(site, 10, -12, 0.2)
	folk(site, -9, 9, -1)
	folk(site, 3, -22, 0, true)
end

-- What stage 2 and 3 share: the square with the clam, and the homes round it.
local function village(site: Site)
	sign(site)
	local middle = spot(site, 0, -2)
	HamletKit.Drum(site.Folder, middle * CFrame.new(0, 0.1, 0), 0.2, 24, PLANK, { Material = Enum.Material.Wood })
	clam(site, middle)
	boatHouse(site, spot(site, -19, -6, 1.3), 9.5, HULLS[1], true)
	boatHouse(site, spot(site, 19, 4, -1.4), 9, HULLS[2], true)
	boatHouse(site, spot(site, -17, 12, 1.9), 8.5, HULLS[3])
	shellHouse(site, spot(site, 17, -12, -1), 7.5, SHELLS[1])
	shellHouse(site, spot(site, -8, 20, 2.6), 6.5, SHELLS[3])
	shellHouse(site, spot(site, 9, 21, -2.7), 8, SHELLS[2])
	stall(site, spot(site, -9, -14, 0.5))
	dryingRack(site, spot(site, 24, 18, 0.9), 5)
	HamletKit.Lamp(site.Folder, spot(site, -6, -24), 3.6, GLOW, DRIFT)
	HamletKit.Lamp(site.Folder, spot(site, 6, -24), 3.6, GLOW, DRIFT)
	beached(site, spot(site, -27, 22, 0.4), HULLS[4])
	folk(site, -7, -11, 3.4)
	folk(site, -10, -17, 0.4)
	folk(site, 4, -8, 0.6)
	folk(site, -4, 5, 2.2)
	folk(site, 12, -4, -1)
	folk(site, 3, -27, 0, true)
end

local function square(site: Site)
	village(site)
	driftTent(site, spot(site, 27, -18, -0.7), 4, CREAM)
	strewn(site, -26, -14, 3)
	local left, right = spot(site, -11, 4), spot(site, 11, 6)
	mast(site, left, 5)
	mast(site, right, 5)
	bunting(site, (left * CFrame.new(0, 4.9, 0)).Position, (right * CFrame.new(0, 4.9, 0)).Position)
	folk(site, 14, 12, -2)
	folk(site, -13, 2, 1.2)
end

local function town(site: Site)
	village(site)
	local tower = spot(site, 4, 31)
	lighthouse(site, tower)
	shipHall(site, spot(site, 27, -20, -0.5))
	shellHouse(site, spot(site, -27, -16, 0.9), 7, SHELLS[4])
	boatHouse(site, spot(site, -29, 4, 1.5), 8, HULLS[5])
	-- Flags from the square up to the lighthouse and across
	local pole = spot(site, -11, 4)
	mast(site, pole, 6)
	local top = (pole * CFrame.new(0, 5.9, 0)).Position
	bunting(site, top, (tower * CFrame.new(-3, 14, -3)).Position)
	bunting(site, top, (spot(site, 11, 6) * CFrame.new(0, 5, 0)).Position)
	mast(site, spot(site, 11, 6), 5)
	HamletKit.Lamp(site.Folder, spot(site, -22, 26), 3.6, GLOW, DRIFT)
	folk(site, 24, -27, 0.3)
	folk(site, 1, 24, 2.8)
	folk(site, -22, -10, 1)
	folk(site, 7, -29, 0, true)
end

local Lines: { [number]: { string } } = {
	[0] = {
		"Hello up there! Mind the boat. It is also the roof.",
		"We have a sign and a fire. The rest is on its way.",
		"Scare some fish out of the weeds for us, and we stay!",
		"Is the tide coming in, or is that just your feet?",
	},
	[1] = {
		"Three boats, all upside down. None of them leak now!",
		"A ship sat down on the sand out west. Could you carry it home?",
		"Grandma lives in the pink shell. She says it hums.",
		"Step softly, please. The soup is on.",
	},
	[2] = {
		"Welcome to the square! We swept it for you. Twice.",
		"Four big shells sleep in the east. Wake them in a row!",
		"Fish today: fat ones, flat ones, and one that looks like you.",
		"The pearl is not for sale. We asked it.",
	},
	[3] = {
		"See our lighthouse? Now you can sleep at night. Or stand there anyway.",
		"A real town! The mayor lives in the ship. She gets seasick.",
		"When the old whale comes by, the whole town waves. Wave too!",
		"The whale has a village on its back, just like you. Say hello!",
		"Low Tide loves you. Please keep standing beside it.",
	},
}

local STAGES: { [number]: (site: Site) -> () } = { [0] = camp, [1] = homes, [2] = square, [3] = town }

local function Build(stage: number, folder: Folder, base: CFrame, dice: Dice)
	local build = STAGES[math.clamp(math.floor(stage), 0, 3)]
	build({ Folder = folder, Base = base, Dice = dice })
end

return { Build = Build, Lines = Lines }
