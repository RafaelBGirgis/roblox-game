--!strict
-- What shows in the wall beside a place that has not been found yet, by InnerConfig.Places[..].Hint.
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local function plain(b: Kit.Sketch, spot: CFrame, cell: number, _level: number, _seed: number)
	b:Ball(cell * 0.3, spot, Color3.new(1, 1, 1), { Level = 1, Tag = "Lit" })
end

local Hints: { [string]: InnerTypes.Hint } = {
	Draught = plain,
	Glitter = plain,
	Drip = plain,
	Bone = plain,
	Glow = plain,
	Spores = plain,
	Roots = plain,
	Pulse = plain,
}

return table.freeze(Hints)
