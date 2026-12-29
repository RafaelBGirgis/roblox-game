--!strict
-- How a figure from Blender (Config/CityMeshes/Hero) sits on the joints of a player's own R15 body (HERO.md, "The hero").
--
-- The figures have a big head and short limbs, so their hips, shoulders and neck are lower than those of any R15 body. The
-- joints of the body are moved to where the figure bends, each piece hangs on the part behind its joint, and the body stands
-- lower by as much as its hips came down. Roblox's own animations go on turning the joints. Knees, elbows and what
-- hangs behind them are unseen and turn nothing.
--
-- Pure: nothing here touches an instance. Everything is measured from the body that is there; no size is taken for granted.
local Types = require(script.Parent.Config.CityMeshes.Types)

export type Joint = { Part0: string, Part1: string, C0: CFrame, C1: CFrame }
export type Rig = {
	Root: string, -- the part that everything hangs on
	RootHigh: number, -- its height
	Joints: { [string]: Joint }, -- by R15 name
}
export type Piece = {
	Name: string,
	Mesh: string,
	On: string, -- the part of the body it is welded to
	Offset: CFrame, -- of the piece's middle, from that part's
	Size: Vector3,
}
export type Fit = {
	HipHeight: number,
	C0: { [string]: CFrame }, -- the joints that move; no C1 does
	Pieces: { Piece },
}

local HeroRig = {
	-- The joint a piece turns with. The body hangs on the part that carries the shoulders and the neck.
	Joints = table.freeze({
		LegL = "LeftHip",
		LegR = "RightHip",
		ArmL = "LeftShoulder",
		ArmR = "RightShoulder",
		Head = "Neck",
		Body = "Waist",
		Tool = "RightShoulder", -- in the hand, and the arm is one piece
	}) :: { [string]: string },
}

-- Where a part is from the root while no joint is turned; nil when it doesn't hang on the root
local function rest(rig: Rig, moved: { [string]: CFrame }, part: string): CFrame?
	local by: { [string]: string } = {}
	for name, joint in rig.Joints do
		by[joint.Part1] = name
	end
	local frame = CFrame.identity
	local steps = 0
	while part ~= rig.Root do
		local name = by[part]
		steps += 1
		if name == nil or steps > 20 then
			return nil
		end
		local joint = rig.Joints[name]
		frame = (moved[name] or joint.C0) * joint.C1:Inverse() * frame
		part = joint.Part0
	end
	return frame
end
HeroRig.Rest = rest

-- What to change on a body so that it carries this figure, `scale` studs for one of its cells: the feet on the ground and
-- every piece where it was modelled while no joint is turned. `leastHip` is the least HipHeight. nil when a joint or a
-- piece is not there. `hold` turns the tool in the hand (Marks.HandR), in degrees.
function HeroRig.Fit(rig: Rig, figure: Types.Asset, scale: number, leastHip: number, hold: Vector3?): Fit?
	local pieces: { [string]: Types.Piece } = {}
	for _, piece in figure.Pieces do
		pieces[piece.Name] = piece
	end
	for name, joint in HeroRig.Joints do
		if pieces[name] == nil or rig.Joints[joint] == nil then
			return nil
		end
	end
	local hand = figure.Marks.HandR
	local neck, left, right = figure.Marks.Neck, pieces.LegL.Pivot, pieces.LegR.Pivot
	local armL, armR = pieces.ArmL.Pivot, pieces.ArmR.Pivot
	if not (neck and left and right and armL and armR) then
		return nil
	end

	-- The hips keep their height in the body, and the body comes down with them
	local moved: { [string]: CFrame } = {}
	local hips = 0
	for _, name in { "LeftHip", "RightHip" } do
		local joint = rig.Joints[name]
		local holder = rest(rig, moved, joint.Part0)
		if holder == nil then
			return nil
		end
		hips += (holder * joint.C0).Position.Y / 2
	end
	local half = rig.RootHigh / 2
	local hipHeight = math.max(leastHip, (left.Y + right.Y) / 2 * scale - hips - half)
	local ground = Vector3.new(0, -hipHeight - half, 0) -- from the middle of the root

	local places: { [string]: Vector3 } =
		{ LeftHip = left, RightHip = right, LeftShoulder = armL, RightShoulder = armR, Neck = neck }
	for name, at in places do
		local joint = rig.Joints[name]
		local holder = rest(rig, moved, joint.Part0)
		if holder == nil then
			return nil
		end
		-- Only its place: animations turn the joint about the axes it has
		moved[name] = joint.C0.Rotation + holder:PointToObjectSpace(at * scale + ground)
	end

	local worn: { Piece } = {}
	for _, piece in figure.Pieces do
		local joint = HeroRig.Joints[piece.Name]
		if joint then
			local on = rig.Joints[joint].Part1
			local holder = rest(rig, moved, on)
			if holder == nil then
				return nil
			end
			local place = CFrame.new(piece.At * scale + ground)
			if piece.Name == "Tool" and hold and hand then
				local grip = CFrame.new(hand * scale + ground)
				place = grip
					* CFrame.Angles(math.rad(hold.X), math.rad(hold.Y), math.rad(hold.Z))
					* grip:Inverse()
					* place
			end
			table.insert(worn, {
				Name = piece.Name,
				Mesh = piece.Mesh,
				On = on,
				Offset = holder:ToObjectSpace(place),
				Size = piece.Size * scale,
			})
		end
	end
	return { HipHeight = hipHeight, C0 = moved, Pieces = worn }
end

-- Animations are made for slim bodies with knees and elbows. This gives a hip or shoulder that swings the same way, but
-- softly never further than `front` and `back`, nor more than `out` to the side (degrees). `side` is -1 on the left.
function HeroRig.Limit(turn: CFrame, side: number, front: number, back: number, out: number): CFrame
	local down = turn:VectorToWorldSpace(Vector3.new(0, -1, 0))
	local angle = math.deg(math.atan2(-down.Z, -down.Y))
	if angle < -100 then
		angle += 360 -- up over the head is reached from the front
	end
	local most = if angle >= 0 then front else back
	local held = most * math.tanh(angle / most)
	local aside = math.clamp(math.deg(math.asin(math.clamp(down.X * side, -1, 1))), 0, out)
	return CFrame.Angles(math.rad(held), 0, 0) * CFrame.Angles(0, 0, math.rad(aside * side)) + turn.Position
end

return table.freeze(HeroRig)
