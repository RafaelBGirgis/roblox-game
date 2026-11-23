--!strict
-- Type/range checks for values that arrive from clients. Every remote handler should run its
-- arguments through these before using them. Each returns true only for a valid value.
local Validate = {}

-- A real number (rejects NaN and ±inf, which exploiters send to break math).
function Validate.Number(value: unknown, min: number?, max: number?): boolean
	if typeof(value) ~= "number" then
		return false
	end
	local n = value :: number
	if n ~= n or n == math.huge or n == -math.huge then
		return false
	end
	if min ~= nil and n < min then
		return false
	end
	if max ~= nil and n > max then
		return false
	end
	return true
end

-- A whole number within [min, max] (both optional).
function Validate.Integer(value: unknown, min: number?, max: number?): boolean
	if not Validate.Number(value, min, max) then
		return false
	end
	local n = value :: number
	return math.floor(n) == n
end

-- A string no longer than maxLength bytes (default 200).
function Validate.String(value: unknown, maxLength: number?): boolean
	if typeof(value) ~= "string" then
		return false
	end
	return #(value :: string) <= (maxLength or 200)
end

-- A boolean.
function Validate.Boolean(value: unknown): boolean
	return typeof(value) == "boolean"
end

-- An Instance of class `className` (IsA check) that is still in the game.
function Validate.Instance(value: unknown, className: string): boolean
	if typeof(value) ~= "Instance" then
		return false
	end
	local instance = value :: Instance
	return instance:IsA(className) and instance:IsDescendantOf(game)
end

-- One of the keys of `lookup` (e.g. a config table of seed IDs).
function Validate.Key(value: unknown, lookup: { [string]: any }): boolean
	return typeof(value) == "string" and lookup[value :: string] ~= nil
end

return table.freeze(Validate)
