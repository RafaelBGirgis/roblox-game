--!strict
-- Every building, wall and bridge of the kingdom, made of simple parts.
--
-- Build(kind, level, detail, seed, cell, place) gives a model whose pivot is the middle of its footprint on the ground;
-- the front looks to -Z. Its parts are not anchored and hang on the PrimaryPart. To put it on a giant, weld the
-- PrimaryPart with C0 = place * PrimaryPart.PivotOffset:Inverse(). What the attributes mean: see Ctx.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityConfig)
local Ctx = require(script.Ctx)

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
	local ctx = Ctx.new(kind, level, detail, seed, cell, place)
	local draw = draws[kind] or plain
	draw(ctx)
	return ctx:Finish()
end

function Models.Has(kind: string): boolean
	return CityConfig[kind] ~= nil and draws[kind] ~= nil
end

return table.freeze(Models)
