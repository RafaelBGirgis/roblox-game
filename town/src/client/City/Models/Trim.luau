--!strict
-- Small things that many buildings share. All sizes in cells; `cframe` is where the thing stands or hangs.
local CityStyle = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.CityStyle)
local Ctx = require(script.Parent.Ctx)

type C = Ctx.Ctx
local at, v = Ctx.At, Vector3.new

local Trim = {}

-- Doors with a round top, flat on a wall that looks to -Z. 2 parts.
function Trim.Door(ctx: C, width: number, height: number, cframe: CFrame, color: string)
	local straight = height - width / 2
	ctx:Block("Door", v(width, straight, 0.12), cframe * at(0, straight / 2, 0), color)
	ctx:Cylinder("Door", v(width, 0.12, width), cframe * at(0, straight, 0, 90), color)
end

-- A round window. 1 part, 2 with a frame.
function Trim.Porthole(ctx: C, width: number, cframe: CFrame, frame: string?)
	if frame then
		ctx:Cylinder("Frame", v(width * 1.35, 0.1, width * 1.35), cframe * at(0, 0, 0.02, 90), frame)
	end
	local glass = ctx:Cylinder("Window", v(width, 0.14, width), cframe * at(0, 0, 0, 90), "Window")
	glass:SetAttribute("Window", true)
end

-- A cap for round towers, like a hat of felt: brim, crown and a golden button. `cframe` is the top of the wall. 3 parts,
-- 1 from far away. Its height is 0.9 x width.
function Trim.Cap(ctx: C, width: number, cframe: CFrame, roof: string)
	if ctx.Rank < 3 then
		ctx:Ball("Roof", v(width * 1.3, width * 1.7, width * 1.3), cframe * at(0, 0, 0), roof)
		return
	end
	local dark = if CityStyle.Colors[roof .. "Dark"] then roof .. "Dark" else roof
	ctx:Ball("Brim", v(width * 1.45, width * 0.36, width * 1.45), cframe * at(0, width * 0.04, 0), dark)
	ctx:Ball("Roof", v(width * 1.16, width * 1.7, width * 1.16), cframe * at(0, width * 0.02, 0), roof)
	ctx:Ball("Tip", Vector3.one * width * 0.2, cframe * at(0, width * 0.88, 0), "Gold")
end

-- A pole with a flag that waves. 2 parts. The flag flies towards +X of `cframe`.
function Trim.Flag(ctx: C, height: number, size: number, cframe: CFrame, color: string?)
	ctx:Cylinder("Pole", v(0.09, height, 0.09), cframe * at(0, height / 2, 0), "WoodLight")
	local top = height - size * 0.32
	local cloth = ctx:Block("Flag", v(size, size * 0.62, 0.06), cframe * at(size / 2, top, 0), color or CityStyle.Flag)
	ctx:Sway(cloth, Vector3.yAxis, 16, cframe * at(0, top, 0))
end

-- A round lantern that always burns, on a bracket. `cframe` is on the wall. 2 parts.
function Trim.Lamp(ctx: C, cframe: CFrame)
	ctx:Block("Bracket", v(0.07, 0.07, 0.3), cframe * at(0, 0.18, -0.12), "IronDark")
	ctx:Ball("Lamp", Vector3.one * 0.26, cframe * at(0, 0, -0.24), "Glow")
end

-- Glowing mushrooms for the foot of a wall in a cave. 2 parts.
function Trim.GlowCap(ctx: C, size: number, cframe: CFrame)
	ctx:Cylinder("Stem", v(size * 0.36, size * 0.8, size * 0.36), cframe * at(0, size * 0.4, 0), "MushroomStem")
	ctx:Ball("Cap", v(size, size * 0.6, size), cframe * at(0, size * 0.8, 0), "GlowTeal")
end

function Trim.Barrel(ctx: C, size: number, cframe: CFrame)
	ctx:Cylinder("Barrel", v(size * 0.78, size, size * 0.78), cframe * at(0, size / 2, 0), "Wood")
	ctx:Cylinder("Hoop", v(size * 0.86, size * 0.16, size * 0.86), cframe * at(0, size * 0.5, 0), "IronDark")
end

function Trim.Moss(ctx: C, x: number, y: number, z: number, cframe: CFrame)
	ctx:Ball("Moss", v(x, y, z), cframe, "Moss")
end

return table.freeze(Trim)
