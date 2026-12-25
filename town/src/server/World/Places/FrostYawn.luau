--!strict
-- The Frozen Yawn: the face of an old giant who fell asleep in his nightcap. His mouth is a cave of ice.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local FrostThings = require(script.Parent.FrostThings)
local RedCraft = require(script.Parent.RedCraft)

local C = FrostThings.Colors
local rgb = Color3.fromRGB
local SKIN = rgb(150, 176, 206)
local SKIN_DARK = rgb(112, 138, 176)
local LIP = rgb(168, 150, 190)
local TONGUE = rgb(214, 132, 152)
local CAP = rgb(206, 74, 80)
local CAP_PALE = rgb(246, 232, 216)

local STONE: Kit.Props = { Name = "Face", Material = Enum.Material.Slate, Collide = true, Shadow = true }
local SKINNY: Kit.Props = { Name = "Face", Material = Enum.Material.Slate, Shadow = true }
local SNOW: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow, Shadow = true }
local ICE: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Collide = true }

-- Front is -Z. The mouth is 50 wide and 56 high.
return function(folder: Folder, base: CFrame, dice: Kit.Dice)
	local function box(
		x: number,
		y: number,
		z: number,
		size: Vector3,
		color: Color3,
		props: Kit.Props,
		tilt: number?
	): Part
		return Kit.Box(folder, base * CFrame.new(x, y, z) * CFrame.Angles(0, 0, tilt or 0), size, color, props)
	end
	-- A round beam that lies along the frame's X
	local function roll(
		x: number,
		y: number,
		z: number,
		long: number,
		radius: number,
		color: Color3,
		tilt: number,
		props: Kit.Props
	)
		local part = Kit.Box(
			folder,
			base * CFrame.new(x, y, z) * CFrame.Angles(0, 0, tilt),
			Vector3.new(long, radius * 2, radius * 2),
			color,
			props
		)
		part.Shape = Enum.PartType.Cylinder
	end
	local function ball(x: number, y: number, z: number, radius: number, color: Color3, props: Kit.Props?): Part
		return Kit.Ball(folder, (base * CFrame.new(x, y, z)).Position, radius, color, props)
	end

	Kit.Disc(folder, base * CFrame.new(0, -2.6, 0), 57, 3, Palette.Snow, {
		Name = "Snow",
		Material = Enum.Material.Snow,
		Collide = true,
	})
	-- Cheeks, the back of the throat, the top of the head
	for _, side in { -1, 1 } do
		box(side * 35, 26, 8, Vector3.new(19, 64, 52), SKIN, STONE, side * 0.05)
		box(side * 41, 18, 14, Vector3.new(14, 46, 42), SKIN_DARK, STONE, side * 0.12)
		ball(side * 34, 46, -12, 13, SKIN, SKINNY)
		ball(side * 33, 14, -14, 11, SKIN, SKINNY)
		-- Ears
		ball(side * 47, 64, 10, 9, SKIN_DARK, SKINNY)
		ball(side * 49, 64, 5, 5.5, LIP, SKINNY)
	end
	box(0, 27, 32, Vector3.new(66, 62, 10), C.IceDeep, ICE)
	box(0, 72, 8, Vector3.new(84, 26, 50), SKIN, STONE)
	roll(0, 72, -10, 80, 15, SKIN, 0, SKINNY)
	roll(0, 86, 6, 76, 17, SKIN, 0, SKINNY)
	-- Lips
	roll(0, 59, -20, 52, 4.6, LIP, 0, SKINNY)
	roll(-29, 53, -19, 18, 4.4, LIP, 0.9, SKINNY)
	roll(29, 53, -19, 18, 4.4, LIP, -0.9, SKINNY)
	roll(0, -1.5, -21, 56, 5, LIP, 0, SKINNY)
	-- Teeth: he never had many
	for index, x in { -17, -6, 7, 18 } do
		box(x, 53 - index % 2, -14, Vector3.new(9, 9 + index % 3, 5), C.IcePale, SKINNY, dice.Range(-0.06, 0.06))
	end
	for _, x in { -14, 11 } do
		box(x, 4.5, -14, Vector3.new(8, 7, 5), C.IcePale, SKINNY, dice.Range(-0.08, 0.08))
	end
	-- A tongue to walk in on, and the cold light at the end of it
	Kit.Box(folder, base * CFrame.new(0, 0.4, 6) * CFrame.Angles(0.05, 0, 0), Vector3.new(34, 3, 44), TONGUE, {
		Name = "Tongue",
		Material = Enum.Material.Ice,
		Collide = true,
	})
	box(0, 2.6, 8, Vector3.new(2, 0.6, 30), Kit.Shade(TONGUE, -0.18), SKINNY)
	local glow = ball(0, 34, 25, 6.5, C.Ice, { Name = "Glow", Material = Enum.Material.Neon })
	RedCraft.Light(glow, C.Ice, 60, 2.4)
	for index = 1, 5 do
		FrostThings.Crystals(
			folder,
			(base * CFrame.new(if index % 2 == 0 then 19 else -19, 2, 22 - index * 6)).Position,
			dice.Range(10, 18),
			2,
			dice
		)
	end
	for index = 1, 9 do
		local x = -24 + index * 4.8 + dice.Range(-1, 1)
		FrostThings.Icicle(folder, (base * CFrame.new(x, 59, 2 + index % 3 * 8)).Position, dice.Range(8, 19), dice)
	end
	-- Nose, with something on the end of it
	Kit.Box(folder, base * CFrame.new(0, 75, -27) * CFrame.Angles(-0.35, 0, 0), Vector3.new(13, 20, 15), SKIN, SKINNY)
	ball(0, 67, -33, 8.6, Kit.Shade(LIP, 0.08), SKINNY)
	Kit.Box(
		folder,
		base * CFrame.new(0, 81, -32) * CFrame.Angles(-0.35, 0, 0),
		Vector3.new(11, 9, 6),
		Palette.Snow,
		SNOW
	)
	FrostThings.Icicle(folder, (base * CFrame.new(1, 60, -35)).Position, 13, dice)
	-- Eyes squeezed shut, a tear frozen in each, and white brows
	for _, side in { -1, 1 } do
		ball(side * 21, 78, -21, 7.6, SKIN, SKINNY)
		box(side * 21, 79, -28.6, Vector3.new(15, 1.8, 2), SKIN_DARK, SKINNY, side * 0.28)
		box(side * 22, 75.4, -28, Vector3.new(11, 1.4, 2), SKIN_DARK, SKINNY, -side * 0.2)
		ball(side * 30, 71, -25, 2.6, C.IcePale, { Material = Enum.Material.Ice })
		box(side * 21, 88, -25, Vector3.new(21, 6, 8), Palette.Snow, SNOW, -side * 0.24)
		FrostThings.Icicle(folder, (base * CFrame.new(side * 28, 85, -27)).Position, 8, dice)
	end
	-- The nightcap
	roll(0, 97, 4, 76, 13, CAP_PALE, 0, SKINNY)
	roll(1, 107, 5, 62, 14.5, CAP, 0, SKINNY)
	roll(6, 117, 6, 48, 12.5, CAP_PALE, -0.12, SKINNY)
	roll(14, 125, 7, 36, 10.5, CAP, -0.3, SKINNY)
	roll(28, 126, 6, 24, 9, CAP_PALE, -0.75, SKINNY)
	roll(39, 117, 4, 20, 7.6, CAP, -1.15, SKINNY)
	roll(46, 104, 2, 20, 6, CAP_PALE, -1.4, SKINNY)
	ball(48, 90, 2, 7.5, Palette.Snow, SNOW)
	roll(-8, 121, 5, 26, 10, Palette.Snow, -0.05, SNOW)
	-- Snow that has drifted up against him, and the tiny people who came to look
	for index = 1, 8 do
		local side = if index % 2 == 0 then -1 else 1
		ball(side * dice.Range(40, 50), -4, dice.Range(-20, 30), dice.Range(8, 14), Palette.Snow, SNOW)
	end
	for index = 1, 3 do
		local at = (base * CFrame.new(28 + index * 5, 0, -30 - index * 6)).Position
		Kit.Box(
			folder,
			CFrame.new(at + Vector3.new(0, 1, 0)) * CFrame.Angles(0, index, math.pi / 4),
			Vector3.new(4.4, 4.4, 5.6),
			C.Flags[index],
			{ Shadow = true }
		)
		Kit.Box(folder, CFrame.new(at + Vector3.new(3.4, 1.4, -3)), Vector3.new(1, 1.6, 1), C.Warm, {
			Name = "Lamp",
			Material = Enum.Material.Neon,
		})
	end
end
