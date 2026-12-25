--!strict
-- Low Tide, the hamlet of the Coral Shallows: everything the sea left on the sand is a house. A camp under one
-- upturned rowing boat, then boats and big snail shells to live in, a square round an open clam with its pearl,
-- and at last a striped lighthouse with a shell for a roof and a ship on stilts for a town hall.
-- Built anew for each stage, only on the player's own screen (OVERWORLD.md, "Hamlets").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local HamletKit = require(script.Parent.Parent.HamletKit)

type Dice = HamletKit.Dice
type Site = { Folder: Folder, Base: CFrame, Dice: Dice }

local rgb = Color3.fromRGB
local DRIFT = rgb(186, 172, 150) -- driftwood, bleached
local WOOD = rgb(150, 104, 70)
local PLANK = rgb(222, 196, 150)
local DARK = rgb(64, 54, 60)
local CREAM = rgb(255, 240, 212)
local WHITE = rgb(252, 250, 244)
local RED = rgb(236, 88, 78)
local GLOW = rgb(255, 216, 120)
local PEARL = rgb(250, 244, 255)
local STONE = rgb(170, 164, 156)
local SILVER = rgb(170, 200, 214)
local HULLS = { rgb(236, 88, 78), rgb(64, 168, 176), rgb(255, 200, 72), rgb(72, 132, 214), rgb(252, 250, 244) }
local SHELLS = { rgb(255, 170, 190), rgb(255, 214, 150), rgb(200, 170, 240), rgb(150, 220, 200), rgb(255, 190, 140) }
local CLOTHES = { rgb(72, 132, 214), rgb(236, 88, 78), rgb(255, 200, 72), rgb(96, 190, 140), rgb(252, 250, 244) }
local SKINS = { rgb(240, 200, 160), rgb(200, 150, 110), rgb(150, 104, 76), rgb(250, 220, 190) }
local STRAW = rgb(240, 214, 130)
local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder's axis is X: this lays it front to back

-- The frame on the ground at (x, z) of the hamlet, turned like the hamlet and then by `turn`.
local function spot(site: Site, x: number, z: number, turn: number?): CFrame
	local at = site.Base * Vector3.new(x, 0, z)
	local ground = Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
	return CFrame.new(ground) * site.Base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

local function lying(site: Site, frame: CFrame, length: number, across: number, color: Color3): Part
	return HamletKit.Box(
		site.Folder,
		frame * ALONG,
		Vector3.new(length, across, across),
		color,
		{ Shape = Enum.PartType.Cylinder }
	)
end

-- An upturned boat to live in: the hull is the roof, the keel its ridge. 5 parts, 6 with a chimney.
local function boatHouse(site: Site, foot: CFrame, length: number, color: Color3, chimney: boolean?)
	local across = length * 0.56
	lying(site, foot * CFrame.new(0, 0.2, 0), length, across, color)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0, 0.2, length / 2), across, color)
	HamletKit.Box(site.Folder, foot * CFrame.new(0, across / 2 + 0.25, 0.6), Vector3.new(0.4, 0.5, length + 1.6), WOOD)
	HamletKit.Box(
		site.Folder,
		foot * CFrame.new(0, across * 0.19, -length / 2 - 0.05),
		Vector3.new(across * 0.3, across * 0.38, 0.2),
		DARK
	)
	HamletKit.Ball(site.Folder, foot * CFrame.new(across * 0.27, across * 0.3, -length / 2 + 0.1), 0.8, GLOW, {
		Name = "Light",
	})
	if chimney then
		HamletKit.Drum(site.Folder, foot * CFrame.new(-across * 0.2, across / 2 + 0.5, length * 0.2), 1.6, 0.6, DARK)
	end
end

-- A big snail shell to live in: three balls that wind up to a point, a round door and a window. 5 parts.
local function shellHouse(site: Site, foot: CFrame, across: number, color: Color3)
	local radius = across / 2
	local sunk = across * 0.18
	local pale = color:Lerp(WHITE, 0.45)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0, radius - sunk, 0), across, color)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0.3, across * 0.82 - sunk, across * 0.12), across * 0.62, pale)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0.7, across * 1.16 - sunk, across * 0.2), across * 0.34, color)
	local low = across * 0.2 -- the door's middle above the ground
	local out = math.sqrt(radius * radius - (low - radius + sunk) ^ 2)
	HamletKit.Box(
		site.Folder,
		foot * CFrame.new(0, low, -out + 0.1) * ALONG,
		Vector3.new(0.4, across * 0.34, across * 0.34),
		DARK,
		{ Shape = Enum.PartType.Cylinder }
	)
	local side = Vector3.new(0.5, 0.25, -0.83).Unit * (radius - 0.1)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0, radius - sunk, 0) * CFrame.new(side), across * 0.13, GLOW, {
		Name = "Light",
	})
end

-- Three driftwood logs that lean together, and a cloth between two of them. 4 parts.
local function driftTent(site: Site, foot: CFrame, height: number, cloth: Color3)
	for index = 0, 2 do
		local log = foot
			* CFrame.Angles(0, index * math.pi * 2 / 3, 0)
			* CFrame.new(0, 0, height * 0.42)
			* CFrame.Angles(-0.4, 0, 0)
		HamletKit.Drum(site.Folder, log * CFrame.new(0, height * 0.55, 0), height * 1.1, 0.36, DRIFT)
	end
	HamletKit.Wedge(
		site.Folder,
		foot * CFrame.new(0, height * 0.4, 0.1) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(height * 0.62, height * 0.8, height * 0.5),
		cloth
	)
end

-- A line of fish to dry between two posts. 3 parts and one for each fish.
local function dryingRack(site: Site, foot: CFrame, wide: number, fish: number)
	local left, right = foot * CFrame.new(-wide / 2, 0, 0), foot * CFrame.new(wide / 2, 0, 0)
	HamletKit.Drum(site.Folder, left * CFrame.new(0, 1.2, 0), 2.4, 0.24, DRIFT)
	HamletKit.Drum(site.Folder, right * CFrame.new(0, 1.2, 0), 2.4, 0.24, DRIFT)
	HamletKit.Beam(
		site.Folder,
		(left * CFrame.new(0, 2.3, 0)).Position,
		(right * CFrame.new(0, 2.3, 0)).Position,
		0.1,
		WOOD
	)
	for index = 1, fish do
		local along = (index - 0.5) / fish * (wide - 0.8) - (wide - 0.8) / 2
		HamletKit.Box(
			site.Folder,
			foot * CFrame.new(along, 1.75, 0) * CFrame.Angles(0, 0, site.Dice.Range(-0.15, 0.15)),
			Vector3.new(0.45, 1, 0.14),
			if index % 2 == 0 then SILVER else rgb(255, 170, 110)
		)
	end
end

-- A fire in a ring of stones; the flame glows at night. 3 parts.
local function campfire(site: Site, foot: CFrame)
	HamletKit.Drum(site.Folder, foot * CFrame.new(0, 0.15, 0), 0.3, 2.4, STONE)
	lying(site, foot * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0.7, 0), 1.8, 0.4, WOOD)
	HamletKit.Ball(site.Folder, foot * CFrame.new(0, 0.95, 0), 1, rgb(255, 170, 70), {
		Name = "Light",
		Material = Enum.Material.Neon,
	})
end

-- A small boat the right way up, pulled on the sand. 3 parts.
local function beached(site: Site, foot: CFrame, color: Color3)
	HamletKit.Box(site.Folder, foot * CFrame.new(0, 0.45, 0), Vector3.new(1.8, 0.9, 3.6), color)
	HamletKit.Wedge(
		site.Folder,
		foot * CFrame.new(0, 0.45, 2.5) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(1.8, 0.9, 1.4),
		color
	)
	HamletKit.Box(
		site.Folder,
		foot * CFrame.new(0, 0.95, 0) * CFrame.Angles(0, 0.3, 0),
		Vector3.new(3.4, 0.12, 0.3),
		DRIFT
	)
end

-- Little flags on a line between two high points. 1 part and one for each flag.
local function bunting(site: Site, from: Vector3, to: Vector3, flags: number)
	HamletKit.Beam(site.Folder, from, to, 0.08, DARK)
	for index = 1, flags do
		local at = from:Lerp(to, index / (flags + 1))
		HamletKit.Box(
			site.Folder,
			CFrame.lookAt(at - Vector3.new(0, 0.4, 0), to - Vector3.new(0, 0.4, 0)),
			Vector3.new(0.08, 0.7, 0.6),
			HULLS[(index - 1) % #HULLS + 1]
		)
	end
end

local function folk(site: Site, x: number, z: number, turn: number, hop: boolean?)
	HamletKit.Folk(site.Folder, spot(site, x, z, turn), site.Dice.Pick(CLOTHES), {
		Height = site.Dice.Range(1.5, 1.9),
		Skin = site.Dice.Pick(SKINS),
		Hat = if site.Dice.Range(0, 1) < 0.45 then STRAW else nil,
		Name = if hop then "Bob" else nil,
	})
end

-- The open clam of the square: its pearl goes up and down, and glows at night. 5 parts.
local function clam(site: Site, foot: CFrame)
	local pink = rgb(255, 176, 196)
	HamletKit.Drum(site.Folder, foot * CFrame.new(0, 0.3, 0), 0.6, 7, STONE)
	HamletKit.Drum(site.Folder, foot * CFrame.new(0, 0.9, 0), 0.7, 5.6, pink)
	HamletKit.Drum(site.Folder, foot * CFrame.new(0, 3.1, 2.3) * CFrame.Angles(-1.05, 0, 0), 0.6, 5.6, pink)
	HamletKit.Ball(
		site.Folder,
		foot * CFrame.new(0, 2.3, -0.3),
		1.9,
		PEARL,
		{ Name = "Bob", Material = Enum.Material.Neon }
	)
	local lamp = HamletKit.Ball(site.Folder, foot * CFrame.new(0, 1.4, -0.3), 0.9, GLOW, { Name = "Light" })
	lamp.Transparency = 0.4
end

-- A market stall of driftwood with a striped cloth. 6 parts.
local function stall(site: Site, foot: CFrame, cloth: Color3)
	HamletKit.Box(site.Folder, foot * CFrame.new(0, 0.6, 0), Vector3.new(3.6, 1.2, 1.4), DRIFT)
	HamletKit.Drum(site.Folder, foot * CFrame.new(-1.7, 1.5, 0.6), 3, 0.2, WOOD)
	HamletKit.Drum(site.Folder, foot * CFrame.new(1.7, 1.5, 0.6), 3, 0.2, WOOD)
	local roof = foot * CFrame.new(0, 3, -0.1) * CFrame.Angles(0.28, 0, 0)
	HamletKit.Box(site.Folder, roof, Vector3.new(4.2, 0.16, 2.6), cloth)
	HamletKit.Box(site.Folder, roof * CFrame.new(0, 0.02, 0), Vector3.new(1.4, 0.18, 2.62), WHITE)
	HamletKit.Box(site.Folder, foot * CFrame.new(0.6, 1.3, -0.1), Vector3.new(1.6, 0.24, 0.8), SILVER)
end

-- The lighthouse: pink and cream rings that get thinner, a lamp, a shell for a roof, and a beam that goes round. 13 parts.
local function lighthouse(site: Site, foot: CFrame)
	local folder = site.Folder
	HamletKit.Drum(folder, foot * CFrame.new(0, 0.6, 0), 1.2, 13, STONE)
	local at, across = 1.2, 9.4
	for ring = 1, 5 do
		local high = 7.4
		HamletKit.Drum(
			folder,
			foot * CFrame.new(0, at + high / 2, 0),
			high,
			across,
			if ring % 2 == 1 then rgb(255, 150, 170) else CREAM
		)
		at += high
		across -= 1.1
	end
	HamletKit.Drum(folder, foot * CFrame.new(0, at + 0.4, 0), 0.8, 7.6, DARK)
	HamletKit.Drum(
		folder,
		foot * CFrame.new(0, at + 2.8, 0),
		4,
		3.8,
		GLOW,
		{ Name = "Light", Material = Enum.Material.Neon }
	)
	local shell = rgb(255, 170, 190)
	HamletKit.Ball(folder, foot * CFrame.new(0, at + 5.4, 0), 5.6, shell)
	HamletKit.Ball(folder, foot * CFrame.new(0.4, at + 8, 0.3), 3.4, shell:Lerp(WHITE, 0.45))
	HamletKit.Ball(folder, foot * CFrame.new(0.9, at + 9.8, 0.5), 1.8, shell)
	HamletKit.Box(folder, foot * CFrame.new(0, 2.4, -4.7), Vector3.new(1.6, 2.6, 0.3), DARK)
	-- "Spin" turns about its own X axis, which stands upright here: the beam sweeps over the sand
	HamletKit.Box(
		folder,
		foot * CFrame.new(0, at + 2.8, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.9, 1.5, 64),
		rgb(255, 240, 190),
		{ Name = "Spin", Material = Enum.Material.Neon, Transparency = 0.62 }
	)
end

-- The town hall: a ship that was carried up the beach and never went back. 11 parts.
local function shipHall(site: Site, foot: CFrame)
	local folder = site.Folder
	local hull = rgb(72, 132, 214)
	for _, x in { -1.6, 1.6 } do
		HamletKit.Drum(folder, foot * CFrame.new(x, 1, 2), 2, 0.5, DRIFT)
		HamletKit.Drum(folder, foot * CFrame.new(x, 1, -3), 2, 0.5, DRIFT)
	end
	local deck = foot * CFrame.new(0, 2, 0)
	HamletKit.Box(folder, deck * CFrame.new(0, 1.3, 0), Vector3.new(4.6, 2.6, 11), hull)
	HamletKit.Wedge(folder, deck * CFrame.new(0, 1.3, -7.5), Vector3.new(4.6, 2.6, 4), hull)
	HamletKit.Box(folder, deck * CFrame.new(0, 2.75, -0.6), Vector3.new(5, 0.3, 14.6), WHITE)
	HamletKit.House(folder, deck * CFrame.new(0, 2.9, 3), Vector3.new(3.4, 2.4, 3.4), CREAM, RED, {
		Roof = "Flat",
		Window = GLOW,
	})
	HamletKit.Drum(folder, deck * CFrame.new(0, 8.4, -2.4), 11, 0.4, WOOD)
	HamletKit.Box(folder, deck * CFrame.new(0, 9, -2.7), Vector3.new(6, 6.4, 0.16), WHITE)
	HamletKit.Box(folder, deck * CFrame.new(1, 13.4, -2.4), Vector3.new(2, 1, 0.1), RED)
end

-- Shells and starfish lying about: single parts in a loose handful round one middle.
local function strewn(site: Site, x: number, z: number, count: number)
	for _ = 1, count do
		local foot = spot(site, x + site.Dice.Range(-3, 3), z + site.Dice.Range(-3, 3), site.Dice.Range(0, 6))
		local across = site.Dice.Range(0.7, 1.4)
		HamletKit.Ball(site.Folder, foot * CFrame.new(0, across * 0.15, 0), across, site.Dice.Pick(SHELLS))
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
	dryingRack(site, spot(site, 4, 9, 0.2), 5, 3)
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
	dryingRack(site, spot(site, 5, 18, 0.3), 5, 4)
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
	stall(site, spot(site, -9, -14, 0.5), RED)
	dryingRack(site, spot(site, 24, 18, 0.9), 5, 4)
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
	HamletKit.Drum(site.Folder, left * CFrame.new(0, 2.5, 0), 5, 0.26, DRIFT)
	HamletKit.Drum(site.Folder, right * CFrame.new(0, 2.5, 0), 5, 0.26, DRIFT)
	bunting(site, (left * CFrame.new(0, 4.9, 0)).Position, (right * CFrame.new(0, 4.9, 0)).Position, 6)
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
	local mast = spot(site, -11, 4)
	HamletKit.Drum(site.Folder, mast * CFrame.new(0, 3, 0), 6, 0.26, DRIFT)
	local top = (mast * CFrame.new(0, 5.9, 0)).Position
	bunting(site, top, (tower * CFrame.new(-3, 14, -3)).Position, 7)
	bunting(site, top, (spot(site, 11, 6) * CFrame.new(0, 5, 0)).Position, 5)
	HamletKit.Drum(site.Folder, spot(site, 11, 6) * CFrame.new(0, 2.5, 0), 5, 0.26, DRIFT)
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
