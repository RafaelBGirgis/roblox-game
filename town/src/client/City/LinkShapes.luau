--!strict
-- What the links between the towns look like: bridges that hang between a shoulder and the head, stairs over the rock to
-- the back, and gates where the ways lead into the caves. Everything in body units, `from` and `to` are the ground at both
-- ends. Level 1 is rope and planks, or rough steps; level 2 has chains, gate towers and lanterns, or laid steps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LandStyle = require(Shared.Config.LandStyle)
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = require(script.Parent.Parent.Town.Kit)

local LinkShapes = {
	Portal = "portal", -- the key of what stands upright at the ends of a bridge (Links)
}

local LAND, COLORS = StyleConfig.Land, LandStyle.Colors
local LOOK = LandStyle.Links
local at = Kit.At
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local NEAR: Kit.Options = table.freeze({ Level = 3 }) :: any
local CLOSE: Kit.Options = table.freeze({ Level = 4 }) :: any
local GLOW: Kit.Options = table.freeze({ Level = 3, Tag = "Glow" }) :: any

-- A straight bar between two places
local function bar(b: Kit.Sketch, from: Vector3, to: Vector3, thick: number, color: Color3, options: Kit.Options)
	local long = (to - from).Magnitude
	if long > 1e-4 then
		b:Block(thick, thick, long, CFrame.lookAt(from:Lerp(to, 0.5), to), color, options)
	end
end

-- Upright, looking along `way` seen from above
local function upright(place: Vector3, way: Vector3): CFrame
	return CFrame.lookAt(place, place + Vector3.new(way.X, 0, way.Z).Unit)
end

-- How high a bridge hangs at a share of its length: its ends stay where they are
function LinkShapes.Along(from: Vector3, to: Vector3, share: number, sag: number): Vector3
	return from:Lerp(to, share) - Vector3.new(0, sag * 4 * share * (1 - share), 0)
end

-- How deep a bridge hangs in its middle
function LinkShapes.Sag(long: number, level: number): number
	return long * (if level < 2 then LOOK.Sag else LOOK.Sag * 0.5)
end

local function lantern(b: Kit.Sketch, place: Vector3)
	b:Block(0.012, 0.016, 0.012, CFrame.new(place), LOOK.Lantern, GLOW)
	b:Block(0.016, 0.004, 0.016, CFrame.new(place + Vector3.new(0, 0.01, 0)), LAND.Wood, CLOSE)
end

-- Two posts with a beam at an end of a bridge; at level 2 a small roofed tower to walk through
local function portal(b: Kit.Sketch, place: Vector3, way: Vector3, level: number)
	local frame = upright(place, way)
	local half = LOOK.Wide / 2 + 0.008
	if level < 2 then
		for _, side in { -1, 1 } do
			b:Drum(0.018, 0.16, frame * at(side * half, 0.06, 0, 0, 0, side * -4), LAND.Wood, ON)
			b:Drum(0.023, 0.009, frame * at(side * half, 0.128, 0), LAND.WoodLight, CLOSE)
		end
		return
	end
	for _, side in { -1, 1 } do
		b:Block(0.022, 0.17, 0.036, frame * at(side * (half + 0.004), 0.055, 0), COLORS.Wall, ON)
		b:Block(0.027, 0.012, 0.041, frame * at(side * (half + 0.004), 0.0, 0), COLORS.WallDark, NEAR)
		lantern(b, (frame * at(side * (half + 0.004), 0.1, -0.026)).Position)
	end
	b:Block(half * 2 + 0.034, 0.02, 0.04, frame * at(0, 0.145, 0), COLORS.WallTop, ON)
	for _, side in { -1, 1 } do
		b:Wedge(0.05, 0.034, 0.05, frame * at(side * 0.025, 0.172, 0, 0, side * -90, 0), COLORS.TowerRoof, ON)
	end
end

function LinkShapes.Bridge(b: Kit.Sketch, from: Vector3, to: Vector3, level: number)
	local way = to - from
	local long = way.Magnitude
	local sag = LinkShapes.Sag(long, level)
	b.Key = LinkShapes.Portal
	portal(b, from, way, level)
	portal(b, to, -way, level)
	b.Key = nil
	local count = math.max(4, math.round(long / LOOK.Plank * LOOK.Fine[b.Detail]))
	local side = Vector3.new(-way.Z, 0, way.X).Unit * LOOK.Wide / 2
	local last: Vector3? = nil
	for index = 0, count do
		local place = LinkShapes.Along(from, to, index / count, sag)
		if last then
			local middle = last:Lerp(place, 0.5)
			local plank = CFrame.lookAt(middle, place)
			local worn = Kit.Hash(index * 7.3 + long * 100)
			b:Block(
				LOOK.Wide * (if level < 2 then 0.92 + 0.14 * worn else 1),
				0.008,
				(place - last).Magnitude * (if level < 2 then 0.74 else 0.95),
				plank * CFrame.new(0, 0.004, 0),
				LAND.WoodLight:Lerp(LAND.Wood, worn * 0.7),
				ON
			)
		end
		last = place
	end
	-- Two ropes a side, with uprights between them
	local parts = math.max(3, math.round(long / LOOK.Plank * LOOK.Fine[b.Detail] / 3))
	for _, sign in { -1, 1 } do
		local low: Vector3?, high: Vector3? = nil, nil
		for index = 0, parts do
			local share = index / parts
			local foot = LinkShapes.Along(from, to, share, sag) + side * sign
			local hand = LinkShapes.Along(from, to, share, sag * 0.7)
				+ side * sign * 1.08
				+ Vector3.new(0, if level < 2 then 0.05 else 0.055, 0)
			if low and high then
				bar(b, high, hand, if level < 2 then 0.006 else 0.009, if level < 2 then LOOK.Rope else LOOK.Chain, ON)
				bar(b, low, foot, 0.007, LAND.Wood, NEAR)
			end
			if index > 0 and index < parts then
				bar(b, foot, hand, 0.005, if level < 2 then LOOK.Rope else LAND.Wood, NEAR)
				if level >= 2 and index % 2 == 0 then
					lantern(b, hand + Vector3.new(0, 0.012, 0))
				end
			end
			low, high = foot, hand
		end
	end
end

-- Steps over the rock between two decks of one body part. `ground` tells how high the way lies at a share of its length.
function LinkShapes.Stairs(b: Kit.Sketch, places: { Vector3 }, level: number)
	for index = 1, #places - 1 do
		local from, to = places[index], places[index + 1]
		local way = to - from
		local flat = Vector3.new(way.X, 0, way.Z).Magnitude
		local count =
			math.max(1, math.round(math.max(flat / LOOK.Step, math.abs(way.Y) / LOOK.Rise) * LOOK.Fine[b.Detail]))
		for step = 1, count do
			local place = from:Lerp(to, (step - 0.5) / count)
			local seed = Kit.Hash(index * 31 + step * 7.7)
			local wide = LOOK.Wide * (if level < 2 then 0.9 + 0.35 * seed else 1.25)
			local frame = upright(place, way) * at(0, -0.045, 0, 0, if level < 2 then (seed - 0.5) * 16 else 0, 0)
			local color = if level < 2 then LAND.Rock:Lerp(LAND.RockDark, seed * 0.5) else COLORS.Paved
			b:Block(wide, 0.1, flat / count * 1.25, frame, color, ON)
		end
		if level >= 2 then
			local side = Vector3.new(-way.Z, 0, way.X).Unit * LOOK.Wide * 0.72
			for _, sign in { -1, 1 } do
				local a, c = from + side * sign, to + side * sign
				b:Block(
					0.018,
					0.07,
					(c - a).Magnitude,
					CFrame.lookAt(a:Lerp(c, 0.5) + Vector3.new(0, 0.005, 0), c + Vector3.new(0, 0.005, 0)),
					COLORS.Wall,
					ON
				)
				b:Block(0.026, 0.1, 0.026, CFrame.new(a + Vector3.new(0, 0.012, 0)), COLORS.WallTop, NEAR)
				lantern(b, a + Vector3.new(0, 0.07, 0))
			end
		end
	end
end

-- The same as a few plain pieces, for golems of others and slow devices
function LinkShapes.Plain(b: Kit.Sketch, from: Vector3, to: Vector3, look: string, level: number)
	local bridge = look == "Bridge"
	local count = if bridge then LOOK.Pieces else 1
	local sag = if bridge then LinkShapes.Sag((to - from).Magnitude, level) else 0
	local color = if bridge then LAND.WoodLight elseif level < 2 then LAND.Rock else COLORS.Paved
	for index = 1, count do
		local near = LinkShapes.Along(from, to, (index - 1) / count, sag)
		local far = LinkShapes.Along(from, to, index / count, sag)
		local down = Vector3.new(0, if bridge then 0.002 else 0.02, 0)
		b:Block(
			LOOK.Wide,
			if bridge then 0.02 else 0.05,
			(far - near).Magnitude * 1.03,
			CFrame.lookAt(near:Lerp(far, 0.5) - down, far - down),
			color,
			ON
		)
	end
end

-- Two shut doors of wood under a stone arch, a lantern on each side: the same outside in the rock and at the end of a cavern.
-- `place` is the ground in the middle of the threshold, `out` where one comes out. `plain`: without hinges, knobs and lanterns.
function LinkShapes.Doors(b: Kit.Sketch, place: Vector3, out: Vector3, plain: boolean?)
	local frame = upright(place + Vector3.new(0, 0.004, 0), out)
	for _, side in { -1, 1 } do
		b:Block(0.018, 0.09, 0.026, frame * at(side * 0.041, 0.034, -0.014), COLORS.Wall, ON)
		b:Block(0.032, 0.076, 0.008, frame * at(side * 0.0165, 0.037, -0.012), LAND.Wood, ON)
		if plain then
			continue
		end
		for _, high in { 0.016, 0.056 } do
			b:Block(0.028, 0.005, 0.01, frame * at(side * 0.0185, high, -0.0125), LOOK.Chain, NEAR)
		end
		b:Ball(0.007, frame * at(side * 0.005, 0.036, -0.018), COLORS.TowerTip, CLOSE)
		lantern(b, (frame * at(side * 0.042, 0.066, -0.034)).Position)
	end
	-- Five stones make the arch, over the round top of the doors
	for index = -2, 2 do
		b:Block(
			0.029,
			0.018,
			0.028,
			frame * at(0, 0.074, -0.014) * CFrame.Angles(0, 0, math.rad(index * 36)) * at(0, 0.04, 0),
			if index == 0 then COLORS.WallTop else COLORS.Wall,
			ON
		)
	end
	b:Drum(0.068, 0.0075, frame * at(0, 0.074, -0.012, 90, 0, 0), LAND.Wood, ON)
end

-- A way into the caves: those doors in a hump of rock. The ground falls away before it, so there are steps.
function LinkShapes.Gate(b: Kit.Sketch, place: Vector3, out: Vector3)
	local frame = upright(place + Vector3.new(0, 0.004, 0), out)
	b:Blob(0.15, 0.17, 0.12, frame * at(0, 0.012, 0.045), LAND.Rock, ON)
	b:Blob(0.12, 0.06, 0.095, frame * at(0.006, 0.082, 0.05), LAND.Moss, NEAR)
	b:Blob(0.06, 0.09, 0.07, frame * at(-0.066, 0.004, 0.022), LAND.RockDark, NEAR)
	b:Blob(0.055, 0.08, 0.06, frame * at(0.068, -0.002, 0.024), LAND.Rock, NEAR)
	LinkShapes.Doors(b, place, out)
	for step = 0, 1 do
		b:Block(
			0.1 + step * 0.012,
			0.09,
			0.03,
			frame * at(0, -0.046 - step * 0.018, -0.036 - step * 0.022),
			COLORS.Paved,
			ON
		)
	end
end

return LinkShapes
