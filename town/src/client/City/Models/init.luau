--!strict
-- Every building, wall and bridge of the kingdom, made of simple parts.
--
-- Build(kind, level, detail, seed, cell, place) gives a model whose pivot is the middle of its footprint on the ground;
-- the front looks to -Z. Its parts are not anchored and hang on the PrimaryPart. To put it on a giant, weld the
-- PrimaryPart with C0 = place * PrimaryPart.PivotOffset:Inverse(). What the attributes mean: see Ctx.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityConfig)
local Ctx = require(script.Ctx)
local Meshed = require(script.Meshed)
local Walls = require(script.Walls)

export type Draw = (ctx: Ctx.Ctx) -> ()

local Models = {}

local draws: { [string]: Draw } = {}
for _, name in { "Homes", "Raw", "Workshops", "Services", "Defence", "Kingdom", "Small" } do
	local module = script:FindFirstChild(name)
	if module then
		for kind, draw in (require :: any)(module) :: { [string]: Draw } do
			draws[kind] = draw
		end
	end
end

-- Stands in for a kind that has no model yet
local function plain(ctx: Ctx.Ctx)
	local fit = ctx.Fit
	local wall = math.min(fit.H * 0.6, 1.8)
	ctx:Block("Wall", Vector3.new(fit.W * 0.8, wall, fit.D * 0.75), ctx.At(0, wall / 2, 0), "Plaster")
	ctx:Block("Roof", Vector3.new(fit.W * 0.9, 0.3, fit.D * 0.85), ctx.At(0, wall + 0.15, 0), "RoofRed")
end

function Models.Build(
	kind: string,
	level: number,
	detail: Ctx.Detail,
	seed: number,
	cell: number,
	place: Ctx.Place
): Model
	-- Made in Blender, if its meshes are there (Meshed); else of parts
	local meshed = Meshed.Build(kind, level, detail, seed, cell, place)
	if meshed then
		return meshed
	end
	local ctx = Ctx.new(kind, level, detail, seed, cell, place)
	local draw = draws[kind] or plain
	draw(ctx)
	return ctx:Finish()
end

function Models.Has(kind: string): boolean
	return CityConfig[kind] ~= nil and draws[kind] ~= nil
end

-- One cell of kingdom wall. `mask` tells which neighbours are wall or gatehouse too: 1 = behind (+Z, next row), 2 = +X (next
-- column), 4 = in front (-Z), 8 = -X. The pivot is the middle of the cell on the ground.
function Models.Wall(mask: number, detail: Ctx.Detail, cell: number): Model
	local meshed = Meshed.Wall(mask, detail, cell)
	if meshed then
		return meshed
	end
	local ctx = Ctx.new("Wall", 1, detail, mask, cell, "Deck")
	Walls.Cell(ctx, mask)
	return ctx:Finish()
end

-- A straight piece of wall along X, `length` cells long, in far fewer parts than cell by cell. The pivot is its middle.
function Models.WallRun(length: number, detail: Ctx.Detail, cell: number): Model
	local meshed = Meshed.WallRun(length, detail, cell)
	if meshed then
		return meshed
	end
	local ctx = Ctx.new("Wall", 1, detail, length, cell, "Deck")
	Walls.Run(ctx, length)
	return ctx:Finish()
end

-- One cell of road over water. It leads along Z; turn it for a road along X. Several in a row join up.
function Models.Bridge(cell: number, detail: Ctx.Detail?): Model
	local meshed = Meshed.Bridge(cell, detail)
	if meshed then
		return meshed
	end
	local ctx = Ctx.new("Bridge", 1, detail or "Full", 1, cell, "Deck")
	Walls.Bridge(ctx)
	return ctx:Finish()
end

-- For the renderer: Stamp(kind, detail) is part of a building's look and changes when its meshes arrive; Arrived(callback)
-- tells when to look again
Models.Stamp = Meshed.Stamp
Models.Arrived = Meshed.Arrived

return table.freeze(Models)
