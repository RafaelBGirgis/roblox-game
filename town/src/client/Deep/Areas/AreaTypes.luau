--!strict
-- What an area draws itself. Everything but Growth, Mobs and Sites may be left out.
local DeepModels = require(script.Parent.Parent.DeepModels)

type Piece = DeepModels.Piece
type Roll = DeepModels.Roll
type Quality = DeepModels.Quality

-- A blow with a name of its own (Attack.Look). It is always drawn on the ground as a mark that fills; this is the rest.
export type Look = {
	Color: Color3, -- of what flies, spouts or lies there
	-- Above: falls down. Mob: flies over from who threw it. Below: spouts up when it lands. Along: rushes along the line
	From: ("Above" | "Mob" | "Below" | "Along")?,
	Shape: ("Block" | "Ball" | "Cylinder")?,
	Size: number?, -- of what flies; for Below how high it spouts
	Neon: boolean?,
	Sound: string?, -- of SoundConfig, when it lands
}

export type PoseInfo = {
	State: string,
	Now: number,
	Phase: number, -- so that not all move alike
	Pace: number, -- 0 standing .. 1 at full speed
	Stride: number, -- goes on with every step
	Attack: string?, -- the look of the blow it is winding up for or just made
	Ready: number, -- 0..1 until the blow
	After: number, -- seconds since the blow, below 0 before it
}

export type Area = {
	-- The sculptures of Shared/Meshes it draws with. They are made when the game starts; until then, and where the
	-- engine makes none, MeshKit.Has says false and the area draws with plain pieces.
	Meshes: { string }?,
	-- Against the walls. 18 on High, 11 on Medium, 3 on Low: about 6 pieces each
	Growth: (roll: Roll, glow: Color3) -> { Piece },
	-- By key of the area's Mobs; "Hidden" for a lurker that pretends (roles named Eye open now and then)
	Mobs: { [string]: (rock: Color3) -> DeepModels.Mob },
	-- By key of Level.Sites; they face the open. `used`: what is left of it until it comes back
	Sites: { [string]: (roll: Roll, used: boolean, quality: Quality) -> { Piece } },
	Veins: { [string]: (rock: Color3, variant: number, quality: Quality) -> { Piece } }?,
	-- By name of the hazard: what marks a place where the ground is dangerous
	Vents: { [string]: (roll: Roll) -> { Piece } }?,
	-- Around the middle of a hall without lift or arena. Radius in studs; walls begin there, give or take 25
	Hall: ((radius: number, index: number, roll: Roll, quality: Quality) -> { Piece })?,
	-- Around the middle of the arena, instead of the plain rings
	Arena: ((radius: number, roll: Roll, quality: Quality) -> { Piece })?,
	Nook: ((rock: Color3, glow: Color3) -> { Piece })?, -- the cracked wall; see DeepModels.Nook
	Looks: { [string]: Look }?,
	-- After the usual pose; changes it
	Poses: { [string]: (pose: DeepModels.Pose, info: PoseInfo) -> () }?,
	-- Now and then, from somewhere near
	Murmurs: { { Sound: string, Every: { number }, Loud: number } }?,
}

return nil
