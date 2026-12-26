--!strict
-- Finds what an area draws itself, and falls back on what all of them share (DeepModels).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local RoomConfig = require(Shared.Config.Deep.Rooms)

local AreaTypes = require(script.Parent.Areas.AreaTypes)
local DeepModels = require(script.Parent.DeepModels)
local Rooms = require(script.Parent.Areas.Rooms)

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

-- A floor of the endless depths looks like one of the areas.
local function areaOf(level: number): AreaTypes.Area?
	local config = DeepConfig.Levels[level]
	return AREAS[if config then config.Area or level else level]
end

-- The sculptures of every area, the top levels first.
function DeepAreas.Meshes(): { string }
	local names = table.clone(Rooms.Meshes)
	for _, area in AREAS do
		for _, name in area.Meshes or {} do
			table.insert(names, name)
		end
	end
	return names
end

-- nil in the camp.
function DeepAreas.Of(level: number): AreaTypes.Area?
	return areaOf(level)
end

function DeepAreas.Mob(level: number, kind: string, rock: Color3): DeepModels.Mob
	local area = areaOf(level)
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
	local area = areaOf(level)
	local own = if area and area.Veins then area.Veins[kind] else nil
	return if own then own(rock, variant, quality) else DeepModels.Vein(kind, rock, variant, quality)
end

-- `roll` gives the same every time, so that a site does not change its shape when it is used.
function DeepAreas.Site(
	level: number,
	kind: string,
	rock: Color3,
	roll: DeepModels.Roll,
	used: boolean,
	quality: DeepModels.Quality
): { Piece }
	local area = areaOf(level)
	local own = if area then area.Sites[kind] else nil
	return if own
		then own(roll, used, quality)
		else Rooms.Site(kind, rock, DeepConfig.Levels[level].Glow, used, quality)
end

-- What marks a dangerous place, by the name of its hazard.
function DeepAreas.Vent(level: number, name: string, rock: Color3, roll: DeepModels.Roll): { Piece }
	if name == RoomConfig.Hazard then
		return Rooms.Vent(rock)
	end
	local area = areaOf(level)
	local make = if area and area.Vents then area.Vents[name] else nil
	return if make then make(roll) else {}
end

-- Of an attack, by its name; nil for those that all levels share.
function DeepAreas.Look(level: number, look: string): AreaTypes.Look?
	local area = areaOf(level)
	local own = if area and area.Looks then area.Looks[look] else nil
	if own then
		return own
	end
	-- A visitor brings its blows along
	for _, other in AREAS do
		if other.Looks and other.Looks[look] then
			return other.Looks[look]
		end
	end
	return nil
end

-- How a creature of an area moves, whatever level it is on; nil for those that all levels share.
function DeepAreas.PoseOf(kind: string): ((pose: DeepModels.Pose, info: AreaTypes.PoseInfo) -> ())?
	for _, area in AREAS do
		if area.Poses and area.Poses[kind] then
			return area.Poses[kind]
		end
	end
	return nil
end

-- What a named attack does: one of the shared looks.
function DeepAreas.Like(look: string): string
	return DeepConfig.Likes[look] or look
end

return table.freeze(DeepAreas)
