--!strict
-- Small scenes of the Coral Shallows: the tiny fleet that ran onto the reef, the rod an old giant left standing,
-- tide pools, and the round corals of the gardens.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local ShallowsReef = require(World.Places.ShallowsReef)
local rgb = Color3.fromRGB

local HULL = { rgb(176, 112, 70), rgb(150, 92, 62), rgb(196, 134, 84) }
local STRIPE = { rgb(240, 92, 88), rgb(76, 160, 226), rgb(255, 206, 80), rgb(96, 196, 150) }
local SAIL, ROPE = rgb(255, 250, 236), rgb(236, 224, 196)
local GARDEN = {
	rgb(255, 112, 122),
	rgb(255, 158, 84),
	rgb(255, 208, 92),
	rgb(236, 112, 196),
	rgb(168, 122, 236),
	rgb(82, 204, 196),
}
local PEBBLE = { rgb(206, 186, 156), rgb(176, 168, 160), rgb(228, 210, 178) }
local POOL = rgb(92, 196, 214)
local WOOD: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }
local SHADE: Kit.Props = { Shadow = true }

local ShallowsWreck = {}

-- One of the tiny people's ships, `long` from stem to stern, lying on its keel at `frame` (looks along -Z). 6 parts.
function ShallowsWreck.Ship(parent: Instance, frame: CFrame, long: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Ship")
	local hull, stripe = dice.Pick(HULL), dice.Pick(STRIPE)
	local wide, high = long * 0.34, long * 0.26
	Kit.Box(folder, frame * CFrame.new(0, high / 2, 0), Vector3.new(wide, high, long * 0.7), hull, WOOD)
	-- The bow is the same plank turned on its corner
	Kit.Box(
		folder,
		frame * CFrame.new(0, high / 2, -long * 0.35) * CFrame.Angles(0, math.pi / 4, 0),
		Vector3.new(wide * 0.707, high, wide * 0.707),
		hull,
		WOOD
	)
	Kit.Box(
		folder,
		frame * CFrame.new(0, high * 1.3, long * 0.2),
		Vector3.new(wide * 0.8, high * 0.6, long * 0.26),
		stripe,
		SHADE
	)
	local mast = long * dice.Range(0.75, 0.95)
	-- Not every mast came through it straight
	local top = frame
		* CFrame.Angles(dice.Range(-0.3, 0.3), 0, dice.Range(-0.3, 0.3))
		* CFrame.new(0, high, -long * 0.08)
	Kit.Box(
		folder,
		top * CFrame.new(0, mast / 2, 0),
		Vector3.new(long * 0.05, mast, long * 0.05),
		Kit.Shade(hull, -0.2),
		WOOD
	)
	Kit.Box(
		folder,
		top * CFrame.new(0, mast * 0.56, -long * 0.04),
		Vector3.new(long * 0.52, mast * 0.5, long * 0.03),
		SAIL,
		SHADE
	)
	Kit.Box(
		folder,
		top * CFrame.new(long * 0.09, mast * 0.95, 0),
		Vector3.new(long * 0.18, long * 0.09, long * 0.02),
		stripe
	)
end

-- A long rod on two forked sticks, its line still out, and the bucket beside it. A giant's, so golem-sized. 12 parts.
function ShallowsWreck.GiantRod(parent: Instance, foot: Vector3, out: Vector3, float: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "GiantRod")
	local side = out:Cross(Vector3.yAxis).Unit
	local wood, dark = rgb(190, 148, 96), rgb(150, 110, 76)
	local butt = foot - out * 12 + Vector3.new(0, 1, 0)
	local tip = foot + out * 46 + Vector3.new(0, 44, 0)
	ShallowsReef.Limb(folder, butt, tip, 1.5, wood, WOOD)
	-- The fork that holds it
	local rest = butt:Lerp(tip, 0.34)
	ShallowsReef.Limb(folder, foot + out * 8 + side * 5, rest + side * -2.5 + Vector3.new(0, 4, 0), 1.2, dark, WOOD)
	ShallowsReef.Limb(folder, foot + out * 8 - side * 5, rest + side * 2.5 + Vector3.new(0, 4, 0), 1.2, dark, WOOD)
	local reel = butt:Lerp(tip, 0.16)
	Kit.Disc(
		folder,
		CFrame.lookAt(reel - side * 2.6, reel + side * 4) * CFrame.Angles(-math.pi / 2, 0, 0),
		3.6,
		5.2,
		rgb(214, 160, 72),
		SHADE
	)
	Kit.Beam(folder, tip, float + Vector3.new(0, 3, 0), 0.5, ROPE)
	Kit.Ball(folder, float + Vector3.new(0, 1.2, 0), 4, rgb(240, 92, 88), SHADE)
	Kit.Ball(folder, float + Vector3.new(0, 3.6, 0), 2.9, SAIL, SHADE)
	-- The bucket, with what was caught last
	local pail = foot - out * 4 + side * 17
	Kit.Drum(folder, pail, 6.5, 10, rgb(76, 160, 226), SHADE)
	Kit.Drum(folder, pail + Vector3.new(0, 9.4, 0), 5.8, 0.8, POOL)
	local tail = pail + Vector3.new(1.5, 9, -1)
	ShallowsReef.Limb(folder, tail, tail + Vector3.new(1.5, 6, 0.5), 1.5, rgb(255, 158, 84), SHADE)
	Kit.Box(
		folder,
		CFrame.new(tail + Vector3.new(1.9, 7.6, 0.6)) * CFrame.Angles(0, dice.Range(0, 3), math.pi / 4),
		Vector3.new(4, 4, 0.8),
		rgb(255, 208, 92),
		SHADE
	)
	Kit.Ball(folder, pail + side * 9 - Vector3.new(0, 0.6, 0), 2.6, dice.Pick(PEBBLE), SHADE)
end

-- Water the tide left in a hollow, with stones around it. 6 or 7 parts.
function ShallowsWreck.TidePool(parent: Instance, frame: CFrame, radius: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "TidePool")
	Kit.Disc(folder, frame * CFrame.new(0, -0.25, 0), radius, 0.5, POOL, { Material = Enum.Material.Glass })
	local turn = dice.Range(0, 6)
	for index = 1, 5 do
		local angle = turn + index * 1.26 + dice.Range(-0.2, 0.2)
		local size = radius * dice.Range(0.24, 0.42)
		local at = frame * CFrame.new(math.cos(angle) * radius, size * 0.25, math.sin(angle) * radius)
		Kit.Ball(folder, at.Position, size, dice.Pick(PEBBLE), SHADE)
	end
	if dice.Range(0, 1) < 0.6 then
		ShallowsReef.Starfish(folder, frame * CFrame.new(radius * 0.3, 0.1, radius * -0.2), radius * 0.3, dice)
	end
end

-- Round corals that show their heads above the water like stepping stones. 3 parts.
function ShallowsWreck.Garden(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "Garden")
	local turn = dice.Range(0, 6)
	local first = dice.Range(1, 6)
	for index = 0, 2 do
		local radius = if index == 0 then dice.Range(6, 8) else dice.Range(3.5, 5.5)
		local out = if index == 0 then 0 else dice.Range(8, 11)
		local angle = turn + index * 2.4
		local color = GARDEN[(math.floor(first) + index * 2) % #GARDEN + 1]
		-- Each one's crown is just out of the water
		local center = Vector3.new(
			foot.X + math.cos(angle) * out,
			math.max(foot.Y, surface - radius * dice.Range(0.5, 0.8)),
			foot.Z + math.sin(angle) * out
		)
		Kit.Ball(folder, center, radius, color, SHADE)
	end
end

return table.freeze(ShallowsWreck)
