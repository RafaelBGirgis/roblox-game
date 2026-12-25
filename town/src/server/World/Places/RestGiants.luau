--!strict
-- Golems who lay down in Giants' Rest and became part of the land. One body, many poses: a pose says how hips, chest and
-- head are turned and where hands and feet are; elbows and knees follow. All of it is solid, for whoever wants to climb.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Ruins = require(World.Ruins)

export type Limb = { To: Vector3, Bend: Vector3 } -- where the hand or foot is, and which way elbow or knee points
export type Pose = {
	Size: number, -- studs of one body unit; a standing giant is almost 8 of them tall
	Tone: Color3,
	Hips: CFrame?, -- turn of the hips on the seat: lying down, leaning back
	Chest: CFrame?, -- turn of the chest on the hips
	Head: CFrame?, -- turn of the head on the chest
	-- Left and right, in body units seen from the seat: X to its right, Y up, -Z to the front
	Arms: { Limb },
	Legs: { Limb }?, -- none when they are deep in the ground
	Soft: boolean?, -- feet hang from the shins instead of standing flat
	Crown: ("Moss" | "Stones" | "Band")?,
}
export type Body = { Hips: CFrame, Chest: CFrame, Head: CFrame, Size: number }

local STONE: Kit.Props = { Name = "Giant", Material = Enum.Material.Slate, Collide = true, Shadow = true }
local MOSS: Kit.Props = { Name = "Moss", Material = Enum.Material.Grass, Collide = true }
local DARK = Color3.fromRGB(74, 72, 74)
local SHOULDER, HIP = 1.42, 0.62
local ARM, LEG = 1.32, 1.55 -- length of an upper or lower arm or leg

local RestGiants = {}

RestGiants.Tones = {
	Grey = Color3.fromRGB(158, 156, 148),
	Warm = Color3.fromRGB(176, 164, 144),
	Blue = Color3.fromRGB(142, 150, 158),
	Pale = Color3.fromRGB(196, 190, 174),
}

-- Moss lies on whatever looks up: a slightly smaller copy of the part, moved up.
local function mossy(folder: Instance, part: Part, thick: number)
	local color = Kit.Shade(Palette.Moss, (part.CFrame.Position.X * 7 % 10) / 60 - 0.06)
	local moss = Kit.Box(folder, part.CFrame + Vector3.new(0, thick, 0), part.Size * 0.93, color, MOSS)
	moss.Shape = part.Shape
end

-- Elbow or knee between two joints
local function bent(from: Vector3, to: Vector3, length: number, way: Vector3): Vector3
	local line = to - from
	local far = math.min(line.Magnitude, length * 1.98)
	local unit = line.Unit
	local out = way - unit * way:Dot(unit)
	out = if out.Magnitude < 0.01 then Vector3.yAxis else out.Unit
	return from + line / 2 + out * math.sqrt(math.max(0, length * length - far * far / 4))
end

-- `seat` is where its hips are, upright, looking to where hands and feet are.
function RestGiants.Build(folder: Instance, seat: CFrame, pose: Pose, dice: Kit.Dice): Body
	local u, tone = pose.Size, pose.Tone
	local hips = seat * (pose.Hips or CFrame.identity)
	local function shade(): Color3
		return Kit.Shade(tone, dice.Range(-0.08, 0.06))
	end
	local function block(frame: CFrame, size: Vector3, color: Color3?): Part
		return Kit.Box(folder, frame, size * u, color or shade(), STONE)
	end
	local function ball(at: Vector3, radius: number): Part
		return Kit.Ball(folder, at, radius * u, shade(), STONE)
	end
	local function bone(from: Vector3, to: Vector3, thick: number): Part
		local part = Kit.Beam(folder, from, to, thick * u, shade(), STONE)
		part.Shape = Enum.PartType.Cylinder
		part.CFrame *= CFrame.Angles(0, math.pi / 2, 0)
		part.Size = Vector3.new(part.Size.Z, thick * u, thick * u)
		return part
	end

	-- Trunk
	local waist = hips * CFrame.new(0, 0.55 * u, 0) * (pose.Chest or CFrame.identity)
	local chest = waist * CFrame.new(0, 1.15 * u, 0)
	block(hips, Vector3.new(2.05, 1, 1.35))
	block(waist * CFrame.new(0, 0.22 * u, -0.04 * u), Vector3.new(1.85, 1, 1.4))
	local ribs = block(chest * CFrame.new(0, 0.1 * u, 0), Vector3.new(2.6, 1.55, 1.65))
	mossy(folder, ribs, u * 0.1)
	-- Two plates on the breast, so that front and back are not the same
	for _, side in { -1, 1 } do
		block(
			chest * CFrame.new(side * 0.64 * u, 0.22 * u, -0.82 * u) * CFrame.Angles(0, side * -0.12, side * 0.08),
			Vector3.new(1.12, 0.95, 0.3)
		)
	end

	-- Arms and legs
	for index, side in { -1, 1 } do
		local arm, leg = pose.Arms[index], pose.Legs and pose.Legs[index]
		local shoulder = (chest * CFrame.new(side * SHOULDER * u, 0.42 * u, 0)).Position
		local hand = seat * (arm.To * u)
		local elbow = bent(shoulder, hand, ARM * u, seat:VectorToWorldSpace(arm.Bend))
		mossy(folder, ball(shoulder, 0.66), u * 0.1)
		bone(shoulder, elbow, 0.74)
		ball(elbow, 0.42)
		bone(elbow, hand, 0.8)
		local reach = (hand - elbow).Unit
		local back: Vector3 = hips:VectorToWorldSpace(Vector3.new(0, 0.3, -1))
		local palm = CFrame.lookAt(hand, hand + reach, back)
		block(palm * CFrame.new(0, 0, -0.1 * u), Vector3.new(0.85, 0.5, 0.8))
		block(palm * CFrame.new(0, -0.06 * u, -0.66 * u) * CFrame.Angles(-0.35, 0, 0), Vector3.new(0.8, 0.38, 0.5))

		if not leg then
			continue
		end
		local hip = (hips * CFrame.new(side * HIP * u, -0.1 * u, 0)).Position
		local foot = seat * (leg.To * u)
		local knee = bent(hip, foot, LEG * u, seat:VectorToWorldSpace(leg.Bend))
		bone(hip, knee, 0.98)
		mossy(folder, ball(knee, 0.58), u * 0.09)
		bone(knee, foot, 0.92)
		-- The sole is flat on the ground, or goes across the shin with the toes to where the knee points
		local shin = (foot - knee).Unit
		local up = if pose.Soft then -shin else seat.UpVector
		local ahead = if pose.Soft then seat:VectorToWorldSpace(leg.Bend) else foot - hip
		ahead -= up * ahead:Dot(up)
		local sole = CFrame.lookAt(foot, foot + (if ahead.Magnitude < 0.01 then Vector3.zAxis else ahead.Unit), up)
		block(sole * CFrame.new(0, -0.1 * u, -0.28 * u), Vector3.new(1.05, 0.55, 1.6))
	end

	-- Head: a long, quiet face
	local head = chest * CFrame.new(0, 0.95 * u, -0.1 * u) * (pose.Head or CFrame.identity) * CFrame.new(0, 0.62 * u, 0)
	block(chest * CFrame.new(0, 0.95 * u, -0.05 * u), Vector3.new(0.95, 0.6, 0.9))
	local skull = block(head * CFrame.new(0, 0.12 * u, 0), Vector3.new(1.42, 1.3, 1.36), tone)
	block(head * CFrame.new(0, -0.5 * u, -0.1 * u), Vector3.new(1.12, 0.62, 1.2), Kit.Shade(tone, 0.04))
	block(head * CFrame.new(0, 0.42 * u, -0.7 * u), Vector3.new(1.46, 0.26, 0.34), Kit.Shade(tone, -0.1))
	block(
		head * CFrame.new(0, 0.02 * u, -0.76 * u) * CFrame.Angles(0.1, 0, 0),
		Vector3.new(0.3, 0.72, 0.34),
		Kit.Shade(tone, 0.08)
	)
	for _, side in { -1, 1 } do
		-- A heavy lid, and the shadow under it: asleep
		block(
			head * CFrame.new(side * 0.4 * u, 0.18 * u, -0.68 * u) * CFrame.Angles(0.15, 0, side * -0.06),
			Vector3.new(0.44, 0.3, 0.16),
			Kit.Shade(tone, 0.1)
		)
		block(
			head * CFrame.new(side * 0.4 * u, 0.0 * u, -0.67 * u) * CFrame.Angles(0, 0, side * -0.1),
			Vector3.new(0.48, 0.07, 0.12),
			DARK
		)
		block(
			head * CFrame.new(side * 0.78 * u, 0.02 * u, 0.05 * u),
			Vector3.new(0.2, 0.52, 0.42),
			Kit.Shade(tone, -0.06)
		)
	end
	block(head * CFrame.new(0, -0.52 * u, -0.69 * u), Vector3.new(0.52, 0.06, 0.06), DARK)

	if pose.Crown == "Stones" then
		for index = -2, 2 do
			local tall = 0.95 - math.abs(index) * 0.17
			block(
				head
					* CFrame.new(index * 0.3 * u, (0.72 + tall * 0.4) * u, 0.1 * u)
					* CFrame.Angles(0, 0, index * -0.12),
				Vector3.new(0.26, tall, 0.4),
				Kit.Shade(tone, 0.12)
			)
		end
	elseif pose.Crown == "Band" then
		block(head * CFrame.new(0, 0.68 * u, 0), Vector3.new(1.54, 0.2, 1.48), Palette.Bronze)
	end
	-- No moss on a face that looks at the sky
	if pose.Crown ~= "Stones" and head.LookVector.Y < 0.5 then
		mossy(folder, skull, u * 0.1)
	end
	return { Hips = hips, Chest = chest, Head = head, Size = u }
end

-- What is left of the town that somebody carried: a few houses, grown over, upright on `at`.
function RestGiants.OldTown(folder: Instance, at: Vector3, count: number, size: number, dice: Kit.Dice)
	local town = Kit.Folder(folder, "OldTown")
	Ruins.Hamlet(town, at, count, dice)
	for _, item in town:GetChildren() do
		if item:IsA("BasePart") then
			-- Nobody has lit a lamp here for a long time
			item.Material = Enum.Material.Slate
			item.Color = if item.Name == "Window" then Palette.Ink else item.Color:Lerp(Palette.RuinDark, 0.55)
		end
	end
	Kit.Grow(town, at, size)
end

return table.freeze(RestGiants)
