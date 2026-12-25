--!strict
-- Which parts of the city's models cast a shadow. The models say which would: all of those do on High, only the big ones on
-- Medium, none on Low, because every caster is drawn about four times more and a full town has hundreds. CityRenderer
-- switches it with the quality.
local CollectionService = game:GetService("CollectionService")

local TAGS = { Big = "CityShadeBig", Small = "CityShade" }
local BIG = 3.5 -- cells; a part whose longest side is at least this casts one on Medium too

export type Level = "High" | "Medium" | "Low"

local Shade = {}
local casts: { [string]: boolean } = { Big = true, Small = true }

-- `cell`: how long a cell is in studs, for this model
function Shade.Cast(part: BasePart, cell: number)
	local size = part.Size
	local kind = if math.max(size.X, size.Y, size.Z) >= BIG * cell then "Big" else "Small"
	CollectionService:AddTag(part, TAGS[kind])
	part.CastShadow = casts[kind]
end

function Shade.Set(level: Level)
	for kind, wanted in { Big = level ~= "Low", Small = level == "High" } do
		if wanted ~= casts[kind] then
			casts[kind] = wanted
			for _, part in CollectionService:GetTagged(TAGS[kind]) do
				if part:IsA("BasePart") then
					part.CastShadow = wanted
				end
			end
		end
	end
end

return Shade
