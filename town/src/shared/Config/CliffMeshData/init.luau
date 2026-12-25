--!strict
-- The ledges of cliff villages (Config/CliffConfig), for each kind of stone, and what stands on them. The files beside this
-- one are written by art/golem/cliffs.py. A shape's At is the middle of its box from the origin of its ledge.
export type Shape = { At: Vector3, Size: Vector3 }
export type Ledge = { From: number, Out: number, At: { Vector3 } }
export type Limb = { On: string, Ledges: { Ledge } }
export type Kind = { Shapes: { [string]: Shape }, Limbs: { [string]: Limb } }

local CliffMeshData = {
	Town = require(script.Town) :: { [string]: Shape },
	Kinds = {
		Fieldstone = require(script.Fieldstone) :: any,
		Clay = require(script.Clay) :: any,
		Slate = require(script.Slate) :: any,
		Ember = require(script.Ember) :: any,
		Crystal = require(script.Crystal) :: any,
	} :: { [string]: Kind },
}

return table.freeze(CliffMeshData)
