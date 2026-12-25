local Loader = require("../roblox_loader")
local Land = Loader.Require("src/shared/World/Land.luau")
local a = require("@lune/process").args
for i = 1, #a, 2 do
	local x, z = tonumber(a[i]), tonumber(a[i + 1])
	local lo, hi = 1e9, -1e9
	for t = 0, 15 do
		for _, r in { 30, 60 } do
			local h = Land.HeightAt(x + math.cos(t * 0.4) * r, z + math.sin(t * 0.4) * r)
			lo = math.min(lo, h)
			hi = math.max(hi, h)
		end
	end
	print(
		x,
		z,
		string.format(
			"%.1f  %.1f..%.1f road %s %s",
			Land.HeightAt(x, z),
			lo,
			hi,
			tostring(Land.RoadAt(x, z)),
			tostring(Land.RegionAt(x, z))
		)
	)
end
