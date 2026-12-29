--!strict
-- What DetailController decides, without Roblox: which square a part is in, and whether it is drawn from where
-- the camera is. Pure, so tests/detail_test.luau and tests/detail_run.luau use the same answers.
local DetailConfig = require(script.Parent.Config.DetailConfig)

export type Verdict = "Shown" | "Hidden" | "Mixed"

local Rules = {}

-- Studs of distance for each stud of a part's longest side, beyond which it looks smaller than `degrees`.
function Rules.FactorOf(degrees: number): number
	return 1 / math.tan(math.rad(math.clamp(degrees, 0.05, 45)))
end

-- What scenery is drawn at, of a quality of Ui/Settings. Phones are one step lower than what the player chose; with "Auto"
-- it is `measured`, what this device manages.
function Rules.Level(quality: string, measured: string, touch: boolean): string
	if quality == "Auto" then
		return measured
	end
	return if touch then DetailConfig.TouchStep[quality] or quality else quality
end

-- Whether scenery of this size casts a shadow at a level of Rules.Level. Every caster is drawn about four times more.
function Rules.Casts(level: string, longest: number): boolean
	return longest >= (DetailConfig.ShadowFrom[level] or 0)
end

-- Whether the server gives scenery of this size its mesh for a player so far away (Shared/Models): all of it near by, and what
-- is drawn on Medium
function Rules.Dresses(distance: number, longest: number): boolean
	if distance <= DetailConfig.DressNear then
		return true
	end
	return distance <= DetailConfig.DressFar
		and distance <= Rules.Reach(longest, Rules.FactorOf(DetailConfig.Degrees.Medium))
end

-- Whether a tree wears its simple mesh (DetailConfig.FarShapes); `far`: it wears it now
function Rules.Simple(level: string, distance: number, longest: number, far: boolean): boolean
	local from = longest * (DetailConfig.FarFrom[level] or DetailConfig.FarFrom.Medium)
	return distance > (if far then from / DetailConfig.FarSlack else from)
end

-- The factor for a quality of Ui/Settings; phones are one step lower.
function Rules.Factor(quality: string, touch: boolean): number
	local level = if touch then DetailConfig.TouchStep[quality] or quality else quality
	return Rules.FactorOf(DetailConfig.Degrees[level] or DetailConfig.Degrees.High)
end

function Rules.Longest(x: number, y: number, z: number): number
	return math.max(x, y, z)
end

-- Parts that are never left out, whatever stands around them: solid things a golem can run into.
function Rules.Keeps(longest: number, collides: boolean): boolean
	return collides and longest > DetailConfig.SolidStuds
end

function Rules.Cell(x: number, z: number): (number, number)
	local size = DetailConfig.CellStuds
	return math.floor(x / size), math.floor(z / size)
end

function Rules.CellKey(ix: number, iz: number): number
	return (ix + 32768) * 65536 + (iz + 32768)
end

-- How far away a part of this size is drawn. Never less for a bigger one.
function Rules.Reach(longest: number, factor: number): number
	local from, to = DetailConfig.BigFrom, DetailConfig.BigTo
	return longest * factor * (1 + DetailConfig.BigMore * math.clamp((longest - from) / (to - from), 0, 1))
end

-- Whether half of the grass is left out.
function Rules.ThinsGrass(quality: string, touch: boolean): boolean
	return touch or quality == "Low"
end

-- Whether a part is of the half that is left out: `model` is what Shared/Models wrote on it. Always the same ones.
function Rules.IsSpare(model: any, x: number, z: number): boolean
	if type(model) ~= "string" or not DetailConfig.Blades[model] then
		return false
	end
	local value = math.sin(math.floor(x * 4) * 12.9898 + math.floor(z * 4) * 78.233) * 43758.5453
	return value - math.floor(value) < 0.5
end

-- For how many seconds ahead a camera of this speed (studs a second) is foreseen.
function Rules.Lead(speed: number): number
	return if speed * DetailConfig.LeadSeconds > DetailConfig.LeadStuds
		then DetailConfig.LeadStuds / speed
		else DetailConfig.LeadSeconds
end

-- One verdict on a square from two places: a part is drawn if it is drawn from either.
function Rules.Either(a: Verdict, b: Verdict): Verdict
	if a == "Shown" or b == "Shown" then
		return "Shown"
	end
	return if a == b then a else "Mixed"
end

-- Whether a part is left out now. It comes back where it looks as big as the quality asks,
-- and goes a little further out, so a camera that sways does not make it flicker.
function Rules.Hides(hidden: boolean, distance: number, longest: number, factor: number): boolean
	local reach = Rules.Reach(longest, factor)
	if hidden then
		return distance > reach
	end
	return distance > reach * (1 + DetailConfig.Hysteresis)
end

-- For a whole square: `flat` is the distance on the map from the camera to its middle, `low` and `high` how far the camera
-- is above or below its lowest and highest part, `least` and `most` the longest sides of its smallest and biggest part.
-- "Shown" and "Hidden" are true for every part in it, whatever it was before; "Mixed" means: look at each.
function Rules.CellVerdict(
	flat: number,
	low: number,
	high: number,
	least: number,
	most: number,
	factor: number
): Verdict
	local half = DetailConfig.CellStuds * math.sqrt(2) / 2
	local nearest = math.max(flat - half, 0)
	if low * high > 0 then -- the camera is above or below all of it
		local gap = math.min(math.abs(low), math.abs(high))
		nearest = math.sqrt(nearest * nearest + gap * gap)
	end
	if nearest > Rules.Reach(most, factor) * (1 + DetailConfig.Hysteresis) then
		return "Hidden"
	end
	local tall = math.max(math.abs(low), math.abs(high))
	local farthest = math.sqrt((flat + half) ^ 2 + tall * tall)
	if farthest <= Rules.Reach(least, factor) then
		return "Shown"
	end
	return "Mixed"
end

-- Whether the camera has moved enough to look again.
function Rules.Moved(dx: number, dy: number, dz: number): boolean
	local studs = DetailConfig.MoveStuds
	return dx * dx + dy * dy + dz * dz >= studs * studs
end

return table.freeze(Rules)
