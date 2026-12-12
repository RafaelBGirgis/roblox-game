--!strict
-- Display formatting shared by server messages and client UI.
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

-- 1234 → "1.23K", 15 → "15", 2500000 → "2.5M"
function Format.Number(value: number): string
	if value ~= value then
		return "0"
	end
	local negative = value < 0
	local n = math.abs(value)
	local tier = 1
	while n >= 1000 and tier < #SUFFIXES do
		n /= 1000
		tier += 1
	end
	local text: string
	if n >= 100 or (tier == 1 and n == math.floor(n)) then
		text = tostring(math.floor(n))
	else
		-- Small fractional values (e.g. +0.5/s income) and abbreviated values keep a decimal or two.
		local decimals = if n >= 10 or tier == 1 then 1 else 2
		local factor = 10 ^ decimals
		-- The small nudge stops 1150 showing as "1.14K" (1.15 x 100 is 114.99999... in floating point).
		text = string.format(`%.{decimals}f`, math.floor(n * factor + 1e-6) / factor)
		text = (string.gsub(text, "0+$", ""))
		text = (string.gsub(text, "%.$", ""))
	end
	return (if negative then "-" else "") .. text .. SUFFIXES[tier]
end

-- 75 → "1:15", 3725 → "1:02:05"
function Format.Time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local r = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, r)
	end
	return string.format("%d:%02d", m, r)
end

return table.freeze(Format)
