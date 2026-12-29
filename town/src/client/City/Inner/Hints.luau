--!strict
-- What shows in the wall beside a place that has not been found yet, by InnerConfig.Places[..].Hint. Small promises: one
-- part from afar, three from close by, each about half a cell and turned a little differently in every spot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InnerStyle = require(ReplicatedStorage:WaitForChild("Shared").Config.InnerStyle)

local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local at, hash = Kit.At, Kit.Hash
local COLORS = InnerStyle.Colors
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local LIT: Kit.Options = table.freeze({ Level = 1, Tag = "Lit" }) :: any
local WISP: Kit.Options = table.freeze({ Level = 1, Transparency = 0.45 }) :: any

local SIDEWAYS = CFrame.Angles(0, math.pi / 2, 0)
local CRACK = Color3.fromRGB(34, 28, 34)
local BREATH = Color3.fromRGB(226, 236, 240)

-- Between -1 and 1, the same for the same spot
local function sway(seed: number, n: number): number
	return hash(seed + n * 7.3) * 2 - 1
end

-- A dark crack with a thin pale wisp of air
local function draught(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local lean = sway(seed, 1) * 24
	local here = spot * at(sway(seed, 2) * cell * 0.1, 0, 0, 0, 0, lean)
	b:Block(cell * 0.17, cell * 0.6, 0.008, here * at(0, cell * 0.08, 0), CRACK, ON)
	if level >= 3 then
		b:Block(cell * 0.11, cell * 0.3, 0.008, here * at(cell * 0.08, -cell * 0.26, 0, 0, 0, -38), CRACK, ON)
		b:Blob(cell * 0.12, cell * 0.6, 0.012, here * at(cell * 0.03, cell * 0.2, -0.009, 0, 0, 14), BREATH, WISP)
	end
end

-- Tiny crystals
local function glitter(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	b:Block(
		cell * 0.2,
		cell * 0.42,
		cell * 0.2,
		spot * at(sway(seed, 1) * cell * 0.1, 0, 0, -20, 45, sway(seed, 2) * 30),
		COLORS.Violet,
		LIT
	)
	if level >= 3 then
		b:Block(
			cell * 0.14,
			cell * 0.28,
			cell * 0.14,
			spot * at(cell * 0.26, -cell * 0.18, 0, -20, 45, -40 + sway(seed, 3) * 15),
			COLORS.Pink,
			LIT
		)
		b:Block(
			cell * 0.11,
			cell * 0.22,
			cell * 0.11,
			spot * at(-cell * 0.27, cell * (0.1 + sway(seed, 4) * 0.12), 0, -20, 45, 36),
			COLORS.Ice,
			LIT
		)
	end
end

-- A wet streak with a drop
local function drip(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local x = sway(seed, 1) * cell * 0.12
	b:Blob(
		cell * 0.24,
		cell * 0.8,
		0.008,
		spot * at(x, cell * 0.06, 0, 0, 0, sway(seed, 2) * 6),
		COLORS.Wet:Lerp(COLORS.Water, 0.3),
		ON
	)
	if level >= 3 then
		b:Blob(cell * 0.19, cell * 0.27, cell * 0.19, spot * at(x, -cell * 0.3, -0.006), COLORS.Water, LIT)
		b:Blob(cell * 0.09, cell * 0.3, 0.008, spot * at(x + cell * 0.03, cell * 0.2, -0.003), COLORS.Foam, ON)
	end
end

-- The end of a bone
local function bone(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local here = spot * at(sway(seed, 1) * cell * 0.08, 0, 0, 0, 0, sway(seed, 2) * 50)
	if level < 3 then
		b:Blob(cell * 0.62, cell * 0.36, cell * 0.3, here, COLORS.Bone, ON)
		return
	end
	-- Two knuckles, and the shaft going into the rock
	b:Ball(cell * 0.34, here * at(-cell * 0.13, 0, -0.004), COLORS.Bone, ON)
	b:Ball(cell * 0.3, here * at(cell * 0.14, cell * 0.03, -0.004), COLORS.Bone, ON)
	b:Drum(cell * 0.3, 0.02, here * at(0, cell * 0.02, 0.006, 90), COLORS.BoneDark, ON)
end

-- A warm crack
local function glow(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local here = spot * at(0, 0, 0, 0, 0, 90 + sway(seed, 1) * 28)
	b:Block(cell * 0.15, cell * 0.78, 0.008, here, COLORS.Lava, LIT)
	if level >= 3 then
		b:Block(cell * 0.3, cell * 0.92, 0.006, here * at(0, 0, 0.002), COLORS.Crust, ON)
		b:Block(cell * 0.07, cell * 0.4, 0.008, here * at(0, sway(seed, 2) * cell * 0.12, -0.002), COLORS.LavaHot, LIT)
	end
end

-- Small glowing dots
local function spores(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	b:Ball(cell * 0.24, spot * at(sway(seed, 1) * cell * 0.14, sway(seed, 2) * cell * 0.1, 0), COLORS.Cap, LIT)
	if level >= 3 then
		b:Ball(cell * 0.15, spot * at(cell * 0.3, cell * (0.26 + sway(seed, 3) * 0.08), -0.002), COLORS.CapBlue, LIT)
		b:Ball(
			cell * 0.12,
			spot * at(-cell * 0.3, -cell * (0.24 + sway(seed, 4) * 0.1), -0.002),
			COLORS.Cap:Lerp(COLORS.Stem, 0.4),
			LIT
		)
	end
end

-- Root tips that hang out of the rock
local function roots(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local function tip(x: number, long: number, thick: number, turn: number, color: Color3)
		-- A tooth with its point downwards, as it is seen from outside
		b:Wedge(
			0.012,
			cell * long,
			cell * thick,
			spot * at(x * cell, cell * (0.34 - long / 2), -0.004, 0, 0, turn) * SIDEWAYS,
			color,
			ON
		)
	end
	tip(sway(seed, 1) * 0.1, 0.74, 0.2, 180 + sway(seed, 2) * 16, COLORS.Root)
	if level >= 3 then
		tip(0.3, 0.46, 0.14, 180 - 22 + sway(seed, 3) * 8, COLORS.RootDark)
		tip(-0.28, 0.54, 0.13, 180 + 20 + sway(seed, 4) * 8, COLORS.Root:Lerp(COLORS.RootDark, 0.5))
	end
end

-- A red glint in a crack, like a heart far away
local function pulse(b: Kit.Sketch, spot: CFrame, cell: number, level: number, seed: number)
	local lean = sway(seed, 1) * 20
	if level >= 3 then
		b:Block(cell * 0.2, cell * 0.7, 0.006, spot * at(0, 0, 0.002, 0, 0, lean), CRACK, ON)
	end
	-- Two lobes, as a heart has
	local here = spot * at(0, sway(seed, 2) * cell * 0.1, 0)
	b:Block(cell * 0.26, cell * 0.26, 0.01, here * at(0, 0, -0.001, 0, 0, 45), COLORS.Shard, LIT)
	if level >= 3 then
		b:Ball(cell * 0.14, here * at(0, cell * 0.03, -0.006), COLORS.ShardHot, LIT)
	end
end

local Hints: { [string]: InnerTypes.Hint } = {
	Draught = draught,
	Glitter = glitter,
	Drip = drip,
	Bone = bone,
	Glow = glow,
	Spores = spores,
	Roots = roots,
	Pulse = pulse,
}

return table.freeze(Hints)
