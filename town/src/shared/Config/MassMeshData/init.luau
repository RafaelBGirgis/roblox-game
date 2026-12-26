--!strict
-- The rock that players pack onto a golem (Config/MassConfig), for each kind of stone. The files beside this one are written
-- by art/golem/mass.py. At and Size are those of the last level; smaller ones shrink towards From, inside the body.
-- Those with a Level are shelves that carry land (art/golem/shelves.py): there in full from that level on.
export type Mesh = { On: string, At: Vector3, Size: Vector3, From: Vector3, Level: number? }

local MassMeshData: { [string]: { [string]: Mesh } } = {
	Fieldstone = require(script.Fieldstone) :: any,
	Clay = require(script.Clay) :: any,
	Slate = require(script.Slate) :: any,
	Ember = require(script.Ember) :: any,
	Crystal = require(script.Crystal) :: any,
}

return table.freeze(MassMeshData)
