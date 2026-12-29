--!strict
-- Where the meshes of each sculpted kind of golem belong (GolemConfig.Sculpted). The files beside this one are written by
-- art/golem/export.py.
export type Mesh = { On: string, At: Vector3, Size: Vector3 }

local GolemMeshData: { [string]: { [string]: Mesh } } = {
	Fieldstone = require(script.Fieldstone) :: any,
	Clay = require(script.Clay) :: any,
	Slate = require(script.Slate) :: any,
	Ember = require(script.Ember) :: any,
	Crystal = require(script.Crystal) :: any,
}

return table.freeze(GolemMeshData)
