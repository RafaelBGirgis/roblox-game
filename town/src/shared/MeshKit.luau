--!strict
-- The sculptures of the Deep (art/sculpt.py), by name. The meshes themselves are made by the server and found through
-- Shared/Meshes (DESIGN.md, "Meshes"); here is which set each one is in, how large it is and where its pivot lies.
--
-- A sculpture is made around its pivot: put a part at pivot * CFrame.new(Offset * scale) with Size * scale.
-- The part's Color multiplies the painted colours: white shows them as they are.
-- Meshes come late or never, so ask MeshKit.Has first and draw with plain pieces while it says no.
local Meshes = require(script.Parent.Meshes)

export type Info = { Set: string, Size: Vector3, Offset: Vector3, Triangles: number }
type Listed = { Set: string, Meshes: { [string]: { Size: Vector3, Offset: Vector3, Triangles: number } } }

local LISTS: { Listed } = {
	require(script.Parent.Sculpted.DeepCave) :: any,
	require(script.Parent.Sculpted.DeepShared) :: any,
	require(script.Parent.Sculpted.DeepRoom) :: any,
	require(script.Parent.Sculpted.DeepCamp) :: any,
	require(script.Parent.Sculpted.DeepMossy) :: any,
	require(script.Parent.Sculpted.DeepAmber) :: any,
	require(script.Parent.Sculpted.DeepGlowcap) :: any,
	require(script.Parent.Sculpted.DeepViolet) :: any,
	require(script.Parent.Sculpted.DeepEmber) :: any,
}

local MeshKit = {
	-- Set by the previews, which draw the sculptures by their numbers: everything known counts as made
	Pretend = false,
}

local infos: { [string]: Info } = {}
for _, list in LISTS do
	for name, mesh in list.Meshes do
		infos[name] = { Set = list.Set, Size = mesh.Size, Offset = mesh.Offset, Triangles = mesh.Triangles }
	end
end

function MeshKit.Info(name: string): Info?
	return infos[name]
end

function MeshKit.Has(name: string): boolean
	local info = infos[name]
	if info == nil then
		return false
	end
	return MeshKit.Pretend or Meshes.Get(info.Set, name) ~= nil
end

-- A copy that nothing bumps into, or nil while there is none.
function MeshKit.Part(name: string): MeshPart?
	local info = infos[name]
	local template = if info and not MeshKit.Pretend then Meshes.Get(info.Set, name) else nil
	if template == nil then
		return nil
	end
	local part = template:Clone()
	part.CastShadow = false
	return part
end

return MeshKit
