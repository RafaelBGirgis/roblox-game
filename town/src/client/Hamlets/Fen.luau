--!strict
-- Puddleby, the hamlet of the Weeping Fen: it always rains here, so everything is an umbrella. A camp under three
-- umbrellas stuck in the mud, then round clay houses with umbrella roofs on plank decks, a square with a rain mill,
-- and at last the Great Umbrella over the whole town. Built anew for each stage, only on the player's own screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)

type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

local rgb = Color3.fromRGB
local CLAY = rgb(214, 136, 98)
local CLAY_DARK = rgb(160, 100, 80)
local WOOD = rgb(150, 104, 68)
local PLANK = rgb(206, 170, 118)
local CREAM = rgb(250, 236, 200)
local WATER = rgb(112, 190, 222)
local DARK = rgb(62, 58, 70)
local GLOW = rgb(255, 214, 110)
local REED = rgb(120, 176, 84)
local BRIGHT = {
	rgb(255, 128, 148),
	rgb(255, 214, 84),
	rgb(178, 136, 240),
	rgb(255, 160, 80),
	rgb(120, 200, 240),
	rgb(96, 200, 150),
}
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X: this stands it up

-- Where things of one hamlet go: its folder and the frame of its middle.
type Site = { Folder: Folder, Base: CFrame, Dice: Dice }

local function part(site: Site, shape: Enum.PartType, frame: CFrame, size: Vector3, color: Color3, name: string?): Part
	local item = Instance.new("Part")
	item.Name = name or "Part"
	item.Anchored = true
	item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
	item.CastShadow = false
	item.Material = if name == "Light" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.Shape = shape
	item.Size = size
	item.CFrame = frame
	item.Color = color
	item.Parent = site.Folder
	return item
end

-- The frame on the ground at (x, z) of the hamlet, turned like the hamlet and then by `turn`.
local function spot(site: Site, x: number, z: number, turn: number?): CFrame
	local at = site.Base * Vector3.new(x, 0, z)
	local ground = Vector3.new(at.X, Land.HeightAt(at.X, at.Z), at.Z)
	return CFrame.new(ground) * site.Base.Rotation * CFrame.Angles(0, turn or 0, 0)
end

local function drum(site: Site, foot: CFrame, radius: number, height: number, color: Color3, name: string?): Part
	local size = Vector3.new(height, radius * 2, radius * 2)
	return part(site, Enum.PartType.Cylinder, foot * CFrame.new(0, height / 2, 0) * UP, size, color, name)
end

local function ball(site: Site, middle: CFrame, radius: number, color: Color3, name: string?): Part
	return part(site, Enum.PartType.Ball, middle, Vector3.one * radius * 2, color, name)
end

local function box(site: Site, frame: CFrame, size: Vector3, color: Color3, name: string?): Part
	return part(site, Enum.PartType.Block, frame, size, color, name)
end

-- An umbrella: a canopy of two flat rounds and a knob, on a pole when it stands by itself. 3 or 4 parts.
local function umbrella(site: Site, foot: CFrame, height: number, radius: number, color: Color3, pole: boolean)
	if pole then
		drum(site, foot, math.max(0.3, radius * 0.07), height, WOOD)
	end
	drum(site, foot * CFrame.new(0, height, 0), radius, radius * 0.16, color)
	drum(site, foot * CFrame.new(0, height + radius * 0.16, 0), radius * 0.62, radius * 0.18, CREAM)
	ball(site, foot * CFrame.new(0, height + radius * 0.4, 0), radius * 0.24, color)
end

-- One of the tiny people: a cream body and a bright rain hat; some hop in the puddles. 2 parts.
local function person(site: Site, x: number, z: number, hops: boolean?)
	local foot = spot(site, x, z)
	local name = if hops then "Bob" else nil
	drum(site, foot, 0.9, 2.2, CREAM, name)
	ball(site, foot * CFrame.new(0, 2.9, 0), 1.25, site.Dice.Pick(BRIGHT), name)
end

local function puddle(site: Site, x: number, z: number, radius: number)
	drum(site, spot(site, x, z) * CFrame.new(0, -0.15, 0), radius, 0.4, WATER).Transparency = 0.2
end

-- A round clay house on a plank deck with an umbrella for a roof, its door to the square. 7 parts, 9 with two floors.
local function house(site: Site, x: number, z: number, size: number, color: Color3, tall: boolean?)
	local foot = spot(site, x, z, math.atan2(-x, -z) + math.pi)
	drum(site, foot * CFrame.new(0, -1, 0), 5.4 * size, 2.2, PLANK)
	local wall = if tall then 9 else 5.5
	drum(site, foot * CFrame.new(0, 1.2, 0), 4 * size, wall * size, CLAY)
	box(site, foot * CFrame.new(0, 1.2 + 1.5 * size, -3.7 * size), Vector3.new(1.8, 3, 1) * size, CLAY_DARK)
	ball(site, foot * CFrame.new(1.9 * size, 1.2 + 3.6 * size, -3.4 * size), 0.8 * size, GLOW, "Light")
	if tall then
		drum(site, foot * CFrame.new(0, 1.2 + 4.6 * size, 0), 4.5 * size, 0.6 * size, PLANK)
		ball(site, foot * CFrame.new(-1.6 * size, 1.2 + 7 * size, -3.5 * size), 0.8 * size, GLOW, "Light")
	end
	umbrella(site, foot, 1.2 + wall * size, 6.2 * size, color, false)
end

-- Two posts and a board with the hamlet's name on both sides. 3 parts.
local function sign(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	for side = -1, 1, 2 do
		drum(site, foot * CFrame.new(side * 5.5, -1, 0), 0.5, 8, WOOD)
	end
	local board = box(site, foot * CFrame.new(0, 6.5, 0), Vector3.new(13, 3.6, 0.6), CREAM)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(390, 108)
		gui.LightInfluence = 0.6
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = CLAY_DARK
		label.Text = "Puddleby"
		label.Parent = gui
		gui.Parent = board
	end
end

local function lamp(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	drum(site, foot * CFrame.new(0, -1, 0), 0.35, 7, WOOD)
	ball(site, foot * CFrame.new(0, 6.6, 0), 1.1, GLOW, "Light")
end

-- A rain barrel, full to the brim. 2 parts.
local function barrel(site: Site, x: number, z: number, size: number)
	local foot = spot(site, x, z)
	drum(site, foot * CFrame.new(0, -0.5, 0), 1.6 * size, 3.6 * size, WOOD)
	drum(site, foot * CFrame.new(0, 3 * size - 0.3, 0), 1.3 * size, 0.3, WATER)
end

-- A plank walk from one place to another, a little over the mud. 1 part.
local function walk(site: Site, fromX: number, fromZ: number, toX: number, toZ: number)
	local from, to = spot(site, fromX, fromZ).Position, spot(site, toX, toZ).Position
	local frame = CFrame.lookAt(from:Lerp(to, 0.5) + Vector3.new(0, 0.3, 0), to + Vector3.new(0, 0.3, 0))
	box(site, frame, Vector3.new(2.6, 0.5, (to - from).Magnitude), PLANK)
end

local function reeds(site: Site, x: number, z: number)
	for index = 1, 3 do
		local foot = spot(site, x + index * 1.3 - 2.6, z + (index % 2) * 1.2)
		drum(site, foot * CFrame.new(0, -0.5, 0), 0.25, 4 + index, REED)
		ball(site, foot * CFrame.new(0, 3.8 + index, 0), 0.55, WOOD)
	end
end

-- A fire that never quite goes out, under a small umbrella of its own. 7 parts.
local function fire(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	drum(site, foot * CFrame.new(0, -0.4, 0), 2.2, 0.8, DARK)
	ball(site, foot * CFrame.new(0, 1.2, 0), 1.2, rgb(255, 150, 70), "Light")
	ball(site, foot * CFrame.new(0.3, 2.4, 0), 0.7, GLOW, "Bob")
	umbrella(site, foot * CFrame.new(2.4, 0, 1.5) * CFrame.Angles(0, 0, 0.35), 6.5, 3.4, BRIGHT[4], true)
end

-- The rain mill: a gutter fills a wheel that turns, and the wheel does nothing but please everybody. 9 parts.
local function mill(site: Site, x: number, z: number)
	local foot = spot(site, x, z)
	for side = -1, 1, 2 do
		box(site, foot * CFrame.new(side * 1.6, 4, 0), Vector3.new(0.7, 9, 1.4), WOOD)
	end
	for index = 0, 2 do
		local turn = CFrame.Angles(index * math.pi / 3, 0, 0)
		box(site, foot * CFrame.new(0, 6.5, 0) * turn, Vector3.new(2, 9, 0.6), BRIGHT[1 + index * 2], "Spin")
	end
	box(site, foot * CFrame.new(0, 12.2, -3.5) * CFrame.Angles(0.25, 0, 0), Vector3.new(1.6, 0.5, 9), PLANK)
	ball(site, foot * CFrame.new(0, 11.4, 0.6), 0.6, WATER, "Bob")
	barrel(site, x, z - 8, 1.2)
end

-- A puddle with a paper boat on it and somebody who watches. 5 parts.
local function pond(site: Site, x: number, z: number)
	puddle(site, x, z, 5.5)
	local afloat = spot(site, x + 1, z - 0.5, 0.7)
	box(site, afloat * CFrame.new(0, 0.5, 0), Vector3.new(1.1, 0.6, 2.4), CREAM, "Bob")
	box(site, afloat * CFrame.new(0, 1.5, 0), Vector3.new(0.2, 1.6, 1.3), BRIGHT[1], "Bob")
	person(site, x - 6.5, z + 2)
end

-- The Great Umbrella: one mast and a striped canopy over the whole square, lanterns under it, drops at its rim and a
-- pinwheel on top. Seen from far over the fen. 27 parts.
local function greatUmbrella(site: Site)
	local foot = spot(site, 0, 4)
	drum(site, foot * CFrame.new(0, -1, 0), 3.4, 4, CLAY_DARK)
	drum(site, foot, 1.5, 54, WOOD)
	local top = foot * CFrame.new(0, 50, 0)
	drum(site, top, 30, 2.4, BRIGHT[1])
	drum(site, top * CFrame.new(0, 2.4, 0), 22, 3, CREAM)
	drum(site, top * CFrame.new(0, 5.4, 0), 14, 3, BRIGHT[1])
	drum(site, top * CFrame.new(0, 8.4, 0), 6.5, 2.6, CREAM)
	ball(site, top * CFrame.new(0, 12, 0), 2.6, BRIGHT[2])
	for index = 0, 1 do
		local turn = CFrame.new(0, 16.5, 0) * UP * CFrame.Angles(index * math.pi / 2, 0, 0)
		box(site, top * turn, Vector3.new(0.8, 9, 1.8), BRIGHT[5 - index * 3], "Spin")
	end
	for index = 1, 8 do
		local around = CFrame.Angles(0, index * math.pi / 4, 0)
		ball(site, top * around * CFrame.new(29, -1.6, 0), 1.3, WATER, "Bob")
		if index % 2 == 0 then
			local hung = top * around * CFrame.new(17, -4.5, 0)
			box(site, hung * CFrame.new(0, 2.6, 0), Vector3.new(0.25, 4, 0.25), WOOD)
			ball(site, hung, 1.7, GLOW, "Light")
		end
	end
	-- the handle is a hook, as it should be
	ball(site, foot * CFrame.new(0, 3.6, 0), 2.2, BRIGHT[2])
end

local function camp(site: Site)
	sign(site, 0, -30)
	umbrella(site, spot(site, -12, 2) * CFrame.Angles(0, 0, 0.22), 7, 7, BRIGHT[1], true)
	umbrella(site, spot(site, 11, 6) * CFrame.Angles(0.2, 0, -0.18), 6, 6, BRIGHT[5], true)
	umbrella(site, spot(site, 1, 16) * CFrame.Angles(-0.2, 0, 0), 5.5, 5.5, BRIGHT[2], true)
	fire(site, 0, -4)
	barrel(site, -17, -8, 1)
	-- a boat turned over to sleep under, and the bundles nobody has unpacked
	local boat = spot(site, 16, -10, 0.5)
	box(site, boat * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, 0.12), Vector3.new(4.4, 2.2, 10), WOOD)
	box(site, boat * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, 0.12), Vector3.new(1.6, 0.8, 10.6), CLAY_DARK)
	for index, at in { { -9, 5 }, { -14, 4 }, { 9, 9 } } do
		ball(site, spot(site, at[1], at[2]) * CFrame.new(0, 0.9, 0), 1.2, BRIGHT[2 + index])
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
	drum(site, from, 0.3, 6, WOOD)
	drum(site, to, 0.3, 6, WOOD)
	for index = 1, 4 do
		local at = from.Position:Lerp(to.Position, index / 5) + Vector3.new(0, 4.6, 0)
		box(site, CFrame.lookAt(at, at + (to.Position - from.Position)), Vector3.new(1.8, 2.4, 0.2), BRIGHT[index])
	end
	person(site, -4, 5)
	person(site, 5, 4)
	person(site, -15, -1)
	person(site, 1, 23)
	person(site, 12, -24, true)
end

-- The square: a round of planks with lamps about it and plank walks to the homes.
local function square(site: Site, lamps: number)
	drum(site, spot(site, 0, 2) * CFrame.new(0, -1.4, 0), 14, 1.9, PLANK)
	drum(site, spot(site, 0, 2) * CFrame.new(0, -1.3, 0), 10, 1.9, CREAM)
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
	-- the market: one stall under its umbrella, with herbs and pots of clay
	local stall = spot(site, -8, -5, 0.5)
	box(site, stall * CFrame.new(0, 1.2, 0), Vector3.new(5, 1.6, 2.4), WOOD)
	ball(site, stall * CFrame.new(-1.4, 2.5, 0), 0.8, REED)
	ball(site, stall * CFrame.new(0.2, 2.5, 0), 0.8, CLAY)
	ball(site, stall * CFrame.new(1.6, 2.5, 0), 0.8, BRIGHT[2])
	umbrella(site, stall * CFrame.new(0, 0, 1.6), 6, 4.4, BRIGHT[3], true)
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
	for index, home in { HOMES[1], HOMES[2] } do
		local from = spot(site, home[1], home[2]).Position + Vector3.new(0, 17, 0)
		local to = spot(site, 0, 4).Position + Vector3.new(0, 30, 0)
		for flag = 1, 3 do
			local at = from:Lerp(to, flag / 4)
			box(site, CFrame.lookAt(at, to), Vector3.new(0.2, 2.2, 2.2), BRIGHT[flag + index])
		end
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
	local site: Site = { Folder = folder, Base = base, Dice = dice }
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
