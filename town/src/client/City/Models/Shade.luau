--!strict
-- Which parts of the city's models cast a shadow. The models say which would: all of those do on High, only the big ones on
-- Medium, none on Low, because every caster is drawn about four times more and a full town has hundreds. CityRenderer
-- switches it with the quality.
local MARK = "Shade"
local BIG = 3.5 -- cells; a part whose longest side is at least this casts one on Medium too

export type Level = "High" | "Medium" | "Low"

local Shade = {}
local casts: { [string]: boolean } = { Big = true, Small = true }

-- `cell`: how long a cell is in studs, for this model
function Shade.Cast(part: BasePart, cell: number)
	local size = part.Size
	local kind = if math.max(size.X, size.Y, size.Z) >= BIG * cell then "Big" else "Small"
	part:SetAttribute(MARK, kind)
	part.CastShadow = casts[kind]
end

-- For all models from now on, and for those under `root`.
function Shade.Set(level: Level, root: Instance?)
	casts = { Big = level ~= "Low", Small = level == "High" }
	for _, part in if root then root:GetDescendants() else {} do
		if part:IsA("BasePart") then
			local kind = part:GetAttribute(MARK)
			if typeof(kind) == "string" then
				part.CastShadow = casts[kind] == true
			end
		end
	end
end

return Shade
