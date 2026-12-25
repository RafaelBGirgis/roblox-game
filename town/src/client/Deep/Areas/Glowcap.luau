--!strict
-- How Glowcap Hollows look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Glowcap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece
type Roll = DeepModels.Roll
type Quality = DeepModels.Quality

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade
local ball = function(x: number, y: number, z: number, size: number, color: Color3, more: any?): Piece
	return DeepModels.Piece("Ball", x, y, z, Vector3.one * size, color, more)
end

local rgb = Color3.fromRGB
local STEM, GILL = rgb(200, 216, 232), rgb(120, 255, 214)
local BLUE, PURPLE, PINK = rgb(52, 96, 190), rgb(120, 78, 190), rgb(255, 150, 226)
local SPORE, DEW, DARK = rgb(170, 255, 190), rgb(150, 230, 255), rgb(26, 22, 44)

-- A mushroom: stem, cap and a glowing underside. Three pieces.
local function shroom(
	x: number,
	z: number,
	tall: number,
	wide: number,
	cap: Color3,
	glow: Color3,
	lean: CFrame?
): { Piece }
	return {
		drum(x, tall / 2, z, wide * 0.09 + 0.6, tall, STEM, { Turn = lean }),
		egg(x, tall, z, wide, wide * 0.46, wide, cap),
		drum(x, tall - wide * 0.07, z, wide * 0.43, 0.8, glow, { Neon = true, Role = "Pulse" }),
	}
end

local function add(list: { Piece }, more: { Piece })
	table.move(more, 1, #more, #list + 1, list)
end

local function growth(roll: Roll, glow: Color3): { Piece }
	local kind = roll(0, 1)
	local cap = if roll(0, 1) < 0.5 then BLUE else PURPLE
	if kind < 0.45 then
		-- One as high as a house, with a child beside it
		local tall, wide = roll(26, 46), roll(20, 32)
		local list = shroom(0, 2, tall, wide, cap, glow, rad(roll(-4, 4), 0, roll(-4, 4)))
		add(list, shroom(roll(7, 11), -3, roll(6, 10), roll(7, 10), PINK, PINK))
		return list
	elseif kind < 0.75 then
		-- Shelves up the wall, with a thread hanging from the highest
		local list: { Piece } = {}
		local x, y = 0, 0
		for index = 1, 4 do
			local wide = roll(10, 18)
			x, y = roll(-8, 8), index * roll(9, 12)
			table.insert(list, egg(x, y, 4, wide, 2.6, wide * 0.8, if index % 2 == 0 then cap else PURPLE))
		end
		table.insert(list, box(x, y - 7, 0, 0.3, 12, 0.3, glow, { Neon = true, Role = "Sway" }))
		table.insert(list, ball(x, y - 13.6, 0, 1.8, glow, { Neon = true, Role = "Sway" }))
		return list
	end
	-- A glowing pool with small caps around it
	local list = {
		drum(0, 0.12, -3, roll(7, 10), 0.24, DEW, { Neon = true, Clear = 0.25, Role = "Pulse" }),
		drum(0, 0.08, -3, 11.5, 0.16, shade(DEW, -0.6)),
		ball(roll(-3, 3), 5, -3, 1.2, DEW, { Neon = true, Role = "Float" }),
	}
	add(list, shroom(roll(-12, -9), 2, roll(8, 14), roll(8, 12), cap, glow))
	return list
end

-- Mobs --------------------------------------------------------------------------------------------------------------

local function puffling(): DeepModels.Mob
	local look = DeepConfig.Mobs.Puffling
	local skin, glow = look.Color, look.Glow
	local list = {
		egg(0, 7, 0, 8.6, 8, 8.6, skin, { Role = "Core" }),
		egg(0, 5.6, 0.4, 7.4, 5.6, 7.4, shade(skin, -0.18)),
		-- The hole on top that it puffs from
		drum(0, 11, 0, 1.6, 0.9, shade(skin, -0.45), { Role = "Head" }),
		drum(0, 11.4, 0, 1, 0.4, glow, { Neon = true, Role = "Head" }),
		ball(-1.7, 7.6, -3.9, 1.5, DARK),
		ball(1.7, 7.6, -3.9, 1.5, DARK),
		ball(-1.5, 7.9, -4.5, 0.5, glow, { Neon = true }),
		ball(1.9, 7.9, -4.5, 0.5, glow, { Neon = true }),
		box(0, 5.8, -4.1, 1.8, 0.5, 0.5, rgb(120, 60, 90), { Role = "Jaw" }),
		egg(-3, 9.6, -1, 1.8, 1.2, 1.8, glow, { Neon = true }),
		egg(2.6, 9.9, 1.6, 2.2, 1.3, 2.2, glow, { Neon = true }),
		egg(3.6, 6.6, -1.6, 1.5, 1.5, 1.2, glow, { Neon = true }),
		egg(-3.4, 5.6, 2.2, 1.6, 1.6, 1.4, glow, { Neon = true }),
		-- Threads that trail below
		box(-1.6, 1.8, 0.6, 0.4, 3.4, 0.4, STEM, { Role = "LegA" }),
		box(1.6, 1.8, 0.6, 0.4, 3.4, 0.4, STEM, { Role = "LegB" }),
		box(0, 1.4, 2, 0.4, 4, 0.4, STEM, { Role = "LegA" }),
	}
	return {
		Pieces = list,
		Pivots = {
			Core = Vector3.new(0, 7, 0),
			Head = Vector3.new(0, 10.4, 0),
			Jaw = Vector3.new(0, 6, -3.6),
			LegA = Vector3.new(0, 3.6, 1),
			LegB = Vector3.new(0, 3.6, 1),
		},
	}
end

local function capmother(): DeepModels.Mob
	local look = DeepConfig.Mobs.Capmother
	local cap, glow = look.Color, look.Glow
	local list = {
		-- A skirt of a stem
		egg(0, 3.4, 0, 10.4, 7.6, 10.4, STEM),
		drum(0, 8, 0, 2.7, 7, shade(STEM, -0.1)),
		drum(0, 5.6, 0, 4.4, 0.8, glow, { Neon = true }),
		-- A wide hat that droops
		egg(0, 14.4, 0, 17, 6.4, 17, cap, { Role = "Head" }),
		drum(0, 13, 0, 7.6, 0.8, glow, { Neon = true, Role = "Head" }),
		egg(0, 17, 0, 8, 3.6, 8, shade(cap, 0.18), { Role = "Head" }),
		egg(-4.6, 16, -3.6, 2.6, 1.4, 2.6, glow, { Neon = true, Role = "Head" }),
		egg(4.8, 15.6, 2.6, 3, 1.5, 3, glow, { Neon = true, Role = "Head" }),
		egg(1, 18.4, 0.6, 2.4, 1.2, 2.4, glow, { Neon = true, Role = "Head" }),
		ball(-1.3, 9.8, -2.5, 1.2, DARK),
		ball(1.3, 9.8, -2.5, 1.2, DARK),
		box(0, 8.4, -2.7, 1.4, 0.5, 0.4, rgb(150, 80, 120), { Role = "Jaw" }),
		-- Arms that cradle a light
		box(-3.6, 8, -2.4, 1.2, 1.2, 5.4, STEM, { Role = "ArmL", Turn = rad(20, -24, 0) }),
		box(3.6, 8, -2.4, 1.2, 1.2, 5.4, STEM, { Role = "ArmR", Turn = rad(20, 24, 0) }),
		ball(0, 6.8, -5.4, 2.8, glow, { Neon = true, Role = "Core" }),
		-- Her little ones
		drum(-4.6, 1.6, -4, 0.5, 3.2, STEM),
		egg(-4.6, 3.4, -4, 3, 1.6, 3, cap),
		drum(4.8, 1.2, -3.2, 0.45, 2.4, STEM),
		egg(4.8, 2.6, -3.2, 2.4, 1.3, 2.4, PINK, { Neon = true }),
	}
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 11.6, 0),
			Jaw = Vector3.new(0, 8.6, -2.4),
			Core = Vector3.new(0, 6.8, -5.4),
			ArmL = Vector3.new(-3.6, 8.6, 0),
			ArmR = Vector3.new(3.6, 8.6, 0),
		},
	}
end

local function motherMorel(): DeepModels.Mob
	local look = DeepConfig.Mobs.MotherMorel
	local hide, glow = look.Color, look.Glow
	local pale, dark = rgb(232, 222, 200), shade(hide, -0.4)
	local list = {
		-- A stem as thick as a tower, in a skirt of roots
		egg(0, 4, 0, 24, 9, 24, shade(pale, -0.25)),
		drum(0, 10, 0, 8, 14, pale),
		egg(0, 15, 0, 18, 10, 17, shade(pale, 0.1)),
		ball(0, 13, -7.4, 5, glow, { Neon = true, Role = "Core" }),
		drum(0, 18.4, 0, 9.6, 1.4, glow, { Neon = true }),
		-- The honeycomb cap, in three storeys
		egg(0, 24, 0, 22, 13, 22, hide, { Role = "Head" }),
		egg(0, 31, 0.6, 17, 12, 17, shade(hide, -0.12), { Role = "Head" }),
		egg(0, 37.4, 1.4, 10.6, 10, 10.6, shade(hide, -0.24), { Role = "Head", Turn = rad(8, 0, 0) }),
		-- Eyes under the rim and a wide mouth
		egg(-4, 21.4, -8.6, 3.6, 2.4, 2, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -14) }),
		egg(4, 21.4, -8.6, 3.6, 2.4, 2, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 14) }),
		box(0, 16.4, -8.2, 7, 1.4, 1.6, dark, { Role = "Jaw" }),
	}
	-- Pits in the cap that glow from inside
	for index = 1, 7 do
		local angle = index * 2.4
		local y = 23 + index * 2
		local r = 10.6 - index * 0.95
		table.insert(
			list,
			egg(math.sin(angle) * r, y, -math.abs(math.cos(angle)) * r, 3, 4, 2.4, glow, { Neon = true, Role = "Head" })
		)
	end
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(list, box(side * 11.4, 15, -1, 4, 12, 4, pale, { Role = arm, Turn = rad(0, 0, side * 16) }))
		table.insert(list, egg(side * 13.6, 8.4, -1.6, 7, 6, 7, hide, { Role = arm }))
		table.insert(list, drum(side * 13.6, 6.2, -1.6, 2.6, 0.7, glow, { Neon = true, Role = arm }))
		table.insert(list, box(side * 6, 1.6, -7, 4.4, 3.2, 10, dark, { Role = leg, Turn = rad(0, side * -24, 0) }))
		table.insert(list, box(side * 8.6, 1.6, 6, 4.4, 3.2, 10, dark, { Role = leg, Turn = rad(0, side * 30, 0) }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 19, 0),
			Jaw = Vector3.new(0, 17, -7),
			Core = Vector3.new(0, 13, -7.4),
			ArmL = Vector3.new(-9.6, 20, 0),
			ArmR = Vector3.new(9.6, 20, 0),
			LegA = Vector3.new(0, 3, 0),
			LegB = Vector3.new(0, 3, 0),
		},
	}
end

-- Sites -------------------------------------------------------------------------------------------------------------

local function dewCap(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local list = {
		drum(0, 6, 0, 1.6, 12, STEM),
		-- A bowl of a cap, upside down
		egg(0, 12.4, 0, 15, 5, 15, rgb(70, 150, 200)),
		drum(0, 0.1, 0, 9, 0.2, shade(DEW, -0.5), { Clear = 0.3 }),
	}
	if used then
		table.insert(list, drum(0, 14.4, 0, 5.4, 0.5, shade(DEW, -0.6)))
		return list
	end
	table.insert(list, drum(0, 14.6, 0, 5.8, 0.8, DEW, { Neon = true, Role = "Lamp" }))
	table.insert(list, ball(0, 16.4, 0, 4.4, DEW, { Neon = true, Clear = 0.3, Role = "Pulse" }))
	table.insert(list, ball(-6.4, 9.4, -2, 1.4, DEW, { Neon = true, Role = "Float" }))
	table.insert(list, ball(5.6, 8.4, 3, 1.1, DEW, { Neon = true, Role = "Float" }))
	table.insert(list, ball(2, 7.4, -6.4, 1.2, DEW, { Neon = true, Role = "Float" }))
	return list
end

local function songCap(roll: Roll, used: boolean, _quality: Quality): { Piece }
	local gold = rgb(255, 214, 120)
	local list = {}
	-- Bells of three sizes on bent stems
	for index, x in { -5, 0, 5.4 } do
		local tall = 8 + index * 4 + roll(-1, 1)
		local color = if used then shade(gold, -0.6) else gold
		table.insert(list, drum(x, tall / 2, 0, 0.7, tall, STEM, { Turn = rad(0, 0, (index - 2) * -7) }))
		table.insert(
			list,
			egg(x, tall, -0.6, 6, 6.6, 6, color, { Neon = not used, Role = if used then nil else "Sway" })
		)
	end
	if not used then
		table.insert(list, ball(0, 22, -1, 1.6, gold, { Neon = true, Role = "Lamp" }))
		table.insert(list, drum(0, 0.1, -1, 8, 0.2, gold, { Neon = true, Clear = 0.8, Role = "Pulse" }))
	end
	return list
end

local function cradle(_roll: Roll, used: boolean, _quality: Quality): { Piece }
	local gem = DeepConfig.Veins.Gems.Color
	local list = {
		-- A nest of curled caps
		egg(0, 2.4, 0, 18, 5, 16, rgb(70, 54, 120)),
		egg(-7, 5, 3, 8, 7, 6, PURPLE, { Turn = rad(0, 0, 30) }),
		egg(7, 5, 3, 8, 7, 6, PURPLE, { Turn = rad(0, 0, -30) }),
		egg(0, 5.4, 6, 10, 8, 5, shade(PURPLE, -0.2)),
	}
	if used then
		table.insert(list, drum(0, 5, 0, 5, 0.4, shade(SPORE, -0.6)))
		return list
	end
	table.insert(list, egg(0, 7.6, 0, 7, 8.4, 7, SPORE, { Neon = true, Role = "Lamp" }))
	table.insert(list, box(-3.6, 6, -4, 1.6, 4, 1.6, gem, { Neon = true, Turn = rad(-30, 20, 24) }))
	table.insert(list, box(4, 6, -3.6, 1.4, 3.4, 1.4, gem, { Neon = true, Turn = rad(-34, 40, -20) }))
	table.insert(list, ball(0, 14.4, 0, 1.6, SPORE, { Neon = true, Role = "Float" }))
	return list
end

-- Curtains of light that hang from the dark
local function threads(roll: Roll, _used: boolean, quality: Quality): { Piece }
	local list = {}
	for index = 1, if quality == "Low" then 2 else 4 do
		local angle = index * 1.7 + roll(0, 1)
		local x, z = math.cos(angle) * roll(5, 12), math.sin(angle) * roll(5, 12)
		local low = roll(26, 40)
		table.insert(
			list,
			box(x, (84 + low) / 2, z, 0.35, 84 - low, 0.35, GILL, { Neon = true, Clear = 0.35, Role = "Sway" })
		)
		table.insert(
			list,
			ball(x, low - 1, z, 2.2, if index % 2 == 0 then PINK else GILL, { Neon = true, Role = "Sway" })
		)
	end
	return list
end

local function fairyRing(roll: Roll, _used: boolean, _quality: Quality): { Piece }
	local list = { drum(0, 0.1, -2, 9, 0.2, PINK, { Neon = true, Clear = 0.82, Role = "Pulse" }) }
	for index = 1, 7 do
		local angle = index / 7 * math.pi * 2
		local tall = roll(2.4, 5)
		table.insert(
			list,
			egg(
				math.cos(angle) * 9,
				tall,
				-2 + math.sin(angle) * 9,
				3.6,
				tall * 2,
				3.6,
				PINK,
				{ Neon = index % 2 == 0 }
			)
		)
	end
	return list
end

-- Places ------------------------------------------------------------------------------------------------------------

local function geyser(roll: Roll): { Piece }
	return {
		-- A puffed-up mound with a hole that breathes
		egg(0, 0.6, 0, 15, 3.4, 15, rgb(84, 74, 120)),
		drum(0, 2.2, 0, 3.4, 0.6, DARK),
		drum(0, 2.5, 0, 2.4, 0.3, SPORE, { Neon = true, Role = "Pulse" }),
		ball(roll(-2, 2), 6, roll(-2, 2), 1.2, SPORE, { Neon = true, Clear = 0.3, Role = "Float" }),
	}
end

-- Giants around the middle, whose caps meet above the walking golems
local function hall(radius: number, index: number, roll: Roll, quality: Quality): { Piece }
	local count = if quality == "High" then 4 elseif quality == "Medium" then 2 else 1
	local list = {}
	local turn = roll(0, 6.28)
	for step = 1, count do
		local angle = turn + step / count * math.pi * 2
		local far = radius * roll(0.62, 0.8)
		local tall, wide = roll(54, 70), roll(46, 64)
		local cap = if (step + index) % 2 == 0 then BLUE else PURPLE
		add(
			list,
			shroom(
				math.cos(angle) * far,
				math.sin(angle) * far,
				tall,
				wide,
				cap,
				GILL,
				rad(roll(-3, 3), 0, roll(-3, 3))
			)
		)
	end
	if quality == "High" then
		-- A lantern of spores high in the middle
		table.insert(list, ball(0, 62, 0, 7, SPORE, { Neon = true, Clear = 0.2, Role = "Lamp" }))
		table.insert(list, box(0, 75, 0, 0.5, 19, 0.5, GILL, { Neon = true, Clear = 0.4 }))
	elseif quality == "Medium" then
		table.insert(list, ball(0, 62, 0, 7, SPORE, { Neon = true, Clear = 0.2, Role = "Lamp" }))
	end
	return list
end

-- Mother Morel's grove: a ring of tall morels, a fairy ring on the ground and lanterns above
local function arena(radius: number, roll: Roll, quality: Quality): { Piece }
	local count = if quality == "High" then 6 elseif quality == "Medium" then 3 else 2
	local brown = DeepConfig.Mobs.MotherMorel.Color
	local list = {}
	for step = 1, count do
		local angle = step / count * math.pi * 2 + 0.4
		local x, z = math.cos(angle) * radius * 0.88, math.sin(angle) * radius * 0.88
		local tall = roll(40, 58)
		table.insert(list, drum(x, tall * 0.3, z, 5, tall * 0.6, STEM))
		table.insert(list, egg(x, tall * 0.8, z, 20, tall * 0.62, 20, shade(brown, roll(-0.3, 0))))
		table.insert(list, drum(x, tall * 0.52, z, 7.6, 1, GILL, { Neon = true, Role = "Pulse" }))
	end
	if quality == "Low" then
		return list
	end
	table.insert(list, drum(0, 0.1, 0, radius * 0.5, 0.2, GILL, { Neon = true, Clear = 0.88, Role = "Pulse" }))
	for step = 1, if quality == "High" then 5 else 2 do
		local angle = step * 1.26
		local far = radius * 0.4
		table.insert(
			list,
			ball(math.cos(angle) * far, roll(52, 66), math.sin(angle) * far, 5, PINK, { Neon = true, Role = "Lamp" })
		)
	end
	return list
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = { Puffling = puffling, Capmother = capmother, MotherMorel = motherMorel },
	Sites = { DewCap = dewCap, SongCap = songCap, Cradle = cradle, Threads = threads, FairyRing = fairyRing },
	Vents = { ["Spore Geyser"] = geyser },
	Hall = hall,
	Arena = arena,
	Looks = {
		SporeCloud = { Color = SPORE, From = "Below", Shape = "Ball", Size = 9, Neon = true, Sound = "GlowcapPuff" },
		Geyser = { Color = SPORE, From = "Below", Shape = "Cylinder", Size = 30, Neon = true, Sound = "GlowcapGeyser" },
		SporeFan = { Color = GILL, From = "Along", Shape = "Ball", Size = 4, Neon = true, Sound = "GlowcapPuff" },
		SporeRain = { Color = PINK, From = "Mob", Shape = "Ball", Size = 5, Neon = true, Sound = "GlowcapPuff" },
	},
	Poses = {
		-- Floats, and swells before it lunges
		Puffling = function(pose: DeepModels.Pose, info: AreaTypes.PoseInfo)
			pose.Lift += 2.4 + math.sin(info.Now * 2.2 + info.Phase) * 1.1
			pose.Tall *= 1 + info.Ready * 0.18
		end,
		Capmother = function(pose: DeepModels.Pose, info: AreaTypes.PoseInfo)
			pose.Roll += math.sin(info.Now * 1.4 + info.Phase) * 3
		end,
	},
	Murmurs = {
		{ Sound = "GlowcapDrip", Every = { 3, 8 }, Loud = 0.7 },
		{ Sound = "GlowcapChime", Every = { 14, 30 }, Loud = 0.6 },
		{ Sound = "GlowcapPuff", Every = { 20, 45 }, Loud = 0.35 },
	},
}

return table.freeze(Area)
