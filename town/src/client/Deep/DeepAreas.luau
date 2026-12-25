--!strict
-- Finds what an area draws itself, and falls back on what all of them share (DeepModels).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local AreaTypes = require(script.Parent.Areas.AreaTypes)
local DeepModels = require(script.Parent.DeepModels)

type Piece = DeepModels.Piece

-- From the top down, as in DeepConfig
local AREAS: { AreaTypes.Area } = {
	require(script.Parent.Areas.Mossy) :: any,
	require(script.Parent.Areas.Amber) :: any,
	require(script.Parent.Areas.Glowcap) :: any,
	require(script.Parent.Areas.Violet) :: any,
	require(script.Parent.Areas.Ember) :: any,
}

local DeepAreas = {}

-- The sculptures of every area, the top levels first.
function DeepAreas.Meshes(): { string }
	local names = {}
	for _, area in AREAS do
		for _, name in area.Meshes or {} do
			table.insert(names, name)
		end
	end
	return names
end

-- nil in the camp.
function DeepAreas.Of(level: number): AreaTypes.Area?
	return AREAS[level]
end

function DeepAreas.Mob(level: number, kind: string, rock: Color3): DeepModels.Mob
	local area = AREAS[level]
	local own = if area then area.Mobs[kind] else nil
	if own then
		return own(rock)
	end
	if kind ~= "Hidden" then
		-- A visitor from another level
		for _, other in AREAS do
			local make = other.Mobs[kind]
			if make then
				return make(rock)
			end
		end
	end
	return DeepModels.Mob(kind, rock)
end

function DeepAreas.Vein(
	level: number,
	kind: string,
	rock: Color3,
	variant: number,
	quality: DeepModels.Quality
): { Piece }
	local area = AREAS[level]
	local own = if area and area.Veins then area.Veins[kind] else nil
	return if own then own(rock, variant, quality) else DeepModels.Vein(kind, rock, variant, quality)
end

-- Of an attack, by its name; nil for those that all levels share.
function DeepAreas.Look(level: number, look: string): AreaTypes.Look?
	local area = AREAS[level]
	return if area and area.Looks then area.Looks[look] else nil
end

-- What a named attack does: one of the shared looks.
function DeepAreas.Like(look: string): string
	return DeepConfig.Likes[look] or look
end

return table.freeze(DeepAreas)
