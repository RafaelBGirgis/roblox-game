--!strict
-- Golems who lay down in Giants' Rest and became part of the land. One body, many poses: a pose says how hips, chest and
-- head are turned and where hands and feet are; elbows and knees follow. The stones are the models of WorldRest, each made
-- for a body unit of 20 studs; plain invisible parts make them solid, for whoever wants to climb.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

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

local SET, NATURE = "WorldRest", "WorldNature"
local UNIT = 20 -- studs of one body unit of the models
local BONE = 28 -- how long the model of an arm or leg is
local SOLID: Kit.Props = { Name = "Giant", Collide = true, Transparency = 1 }
local SHOULDER, HIP = 1.42, 0.62
local ARM, LEG = 1.32, 1.55 -- length of an upper or lower arm or leg

local RestGiants = {}

-- Laid over the stone, so they are all close to white
RestGiants.Tones = {
	Grey = Color3.fromRGB(240, 242, 246),
	Warm = Color3.fromRGB(255, 244, 224),
	Blue = Color3.fromRGB(226, 238, 252),
	Pale = Color3.fromRGB(255, 255, 250),
}

-- A plain part nobody sees, for feet to stand on
function RestGiants.Solid(folder: Instance, frame: CFrame, size: Vector3)
	Kit.Box(folder, frame, size, Color3.new(1, 1, 1), SOLID)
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

-- One length of arm or leg between two points, `thick` studs wide
function RestGiants.Limb(folder: Instance, from: Vector3, to: Vector3, thick: number, tone: Color3)
	local line = to - from
	local along = line.Unit
	local side = if math.abs(along.Y) > 0.95 then Vector3.xAxis else along:Cross(Vector3.yAxis).Unit
	Models.Place(
		folder,
		SET,
		"Forearm",
		CFrame.fromMatrix(from, side, along),
		Vector3.new(thick / 16, line.Magnitude / BONE, thick / 16),
		{ Name = "Giant", Tint = tone, Shadow = true }
	)
	RestGiants.Solid(
		folder,
		CFrame.fromMatrix((from + to) / 2, side, along),
		Vector3.new(thick * 0.8, line.Magnitude, thick * 0.8)
	)
end

-- `seat` is where its hips are, upright, looking to where hands and feet are.
function RestGiants.Build(folder: Instance, seat: CFrame, pose: Pose, dice: Kit.Dice): Body
	local u, tone = pose.Size, pose.Tone
	local scale = u / UNIT
	local hips = seat * (pose.Hips or CFrame.identity)
	local function stone(name: string, frame: CFrame, more: number?)
		Models.Place(folder, SET, name, frame, scale * (more or 1), { Name = "Giant", Tint = tone, Shadow = true })
	end

	-- Trunk
	local waist = hips * CFrame.new(0, 0.55 * u, 0) * (pose.Chest or CFrame.identity)
	local chest = waist * CFrame.new(0, 1.15 * u, 0)
	stone("Hips", hips)
	stone("Chest", chest)
	RestGiants.Solid(folder, hips * CFrame.new(0, 0.2 * u, 0), Vector3.new(2, 1.4, 1.35) * u)
	RestGiants.Solid(folder, chest * CFrame.new(0, 0.1 * u, 0), Vector3.new(2.6, 1.6, 1.6) * u)

	-- Arms and legs
	for index, side in { -1, 1 } do
		local arm, leg = pose.Arms[index], pose.Legs and pose.Legs[index]
		local shoulder = (chest * CFrame.new(side * SHOULDER * u, 0.42 * u, 0)).Position
		local hand = seat * (arm.To * u)
		local elbow = bent(shoulder, hand, ARM * u, seat:VectorToWorldSpace(arm.Bend))
		RestGiants.Limb(folder, shoulder, elbow, 0.84 * u, tone)
		RestGiants.Limb(folder, elbow, hand, 0.86 * u, tone)
		-- Fingers go on where the forearm points, but not into the ground; the palm looks up. A left hand is a right one
		-- turned over, so the thumb is outside on one of them: nobody has complained in a thousand years
		local reach = (hand - elbow).Unit
		if reach.Y < -0.15 then
			reach = (Vector3.new(reach.X, 0, reach.Z).Unit - Vector3.new(0, 0.12, 0)).Unit
		end
		stone("Hand", CFrame.lookAt(hand, hand + reach, Vector3.yAxis), 0.92)

		if not leg then
			continue
		end
		local hip = (hips * CFrame.new(side * HIP * u, -0.1 * u, 0)).Position
		local foot = seat * (leg.To * u)
		local knee = bent(hip, foot, LEG * u, seat:VectorToWorldSpace(leg.Bend))
		RestGiants.Limb(folder, hip, knee, 0.98 * u, tone)
		RestGiants.Limb(folder, knee, foot, 0.94 * u, tone)
		stone("Knee", CFrame.new(knee) * CFrame.Angles(0, dice.Range(0, 6), 0), 1.02)
		-- The sole is flat on the ground, or goes across the shin with the toes to where the knee points
		local shin = (foot - knee).Unit
		local up = if pose.Soft then -shin else seat.UpVector
		local ahead = if pose.Soft then seat:VectorToWorldSpace(leg.Bend) else foot - hip
		ahead -= up * ahead:Dot(up)
		stone("Foot", CFrame.lookAt(foot, foot + (if ahead.Magnitude < 0.01 then Vector3.zAxis else ahead.Unit), up))
	end

	-- Head: a long, quiet face
	local head = chest * CFrame.new(0, 0.95 * u, -0.1 * u) * (pose.Head or CFrame.identity) * CFrame.new(0, 0.62 * u, 0)
	stone("Head", head)
	RestGiants.Solid(folder, head * CFrame.new(0, 0.05 * u, 0), Vector3.new(1.45, 1.4, 1.4) * u)

	if pose.Crown == "Stones" then
		for index = -1, 1 do
			local tall = 0.95 - math.abs(index) * 0.25
			Models.Place(
				folder,
				SET,
				"Menhir",
				head * CFrame.new(index * 0.4 * u, 0.6 * u, 0.1 * u) * CFrame.Angles(0, 0, index * -0.16),
				tall * u / 18,
				{ Tint = tone }
			)
		end
	elseif pose.Crown == "Band" then
		-- Somebody tiny made him a wreath
		for index = -1, 1 do
			Models.Place(
				folder,
				NATURE,
				if index == 0 then "Poppy" else "Daisy",
				head * CFrame.new(index * 0.44 * u, (0.74 - math.abs(index) * 0.04) * u, -0.42 * u),
				u * 0.15,
				{ Name = "Wreath" }
			)
		end
	end
	return { Hips = hips, Chest = chest, Head = head, Size = u }
end

-- What is left of the town that somebody carried: a few houses, grown over, upright on `at`. Nobody has lit a lamp here
-- for a long time.
function RestGiants.OldTown(folder: Instance, at: Vector3, count: number, size: number, dice: Kit.Dice)
	local town = Kit.Folder(folder, "OldTown")
	for index = 1, count do
		local angle = index * 2.4
		local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (3 + index * 1.7) * size
		Models.Place(
			town,
			"WorldMarks",
			"Hut",
			CFrame.new(spot - Vector3.new(0, 0.6, 0)) * CFrame.Angles(dice.Range(-0.1, 0.1), dice.Range(0, 3), 0.06),
			size * dice.Range(1, 1.3),
			{ Name = "Hut", Tint = Color3.fromRGB(226, 240, 206), Shadow = true }
		)
	end
end

return table.freeze(RestGiants)
