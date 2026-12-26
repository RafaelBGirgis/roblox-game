-- The giants' stair up the Frostcrown and the stone piles beside it: every pile stands in sight, on the ground and clear of
-- the ramps; the ramps join; stone stands under the outer end of a landing.
--     cd town && lune run tests/stair_run.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")
local Stage = require("./world_stage")
local Land = Loader.Require("src/shared/World/Land.luau")
local Vector3 = roblox.Vector3

local failures = 0
local function check(ok: boolean, text: string)
	if not ok then
		failures += 1
		print(`FAIL  {text}`)
	end
end

local stair = Stage.Build({ Frostcrown = true }).Root:FindFirstChild("Frostcrown"):FindFirstChild("Stair")
local piles, piers, names = 0, {}, {}
for _, part in stair:GetDescendants() do
	names[part.Name] = (names[part.Name] or 0) + 1
	if part.Name == "WayCairn" then
		piles += 1
		local at, half = part.CFrame.Position, part.Size / 2
		local top, foot = at.Y + half.Y, at.Y - half.Y
		local lowest, highest = math.huge, -math.huge
		for turn = 0, 15 do
			local angle = turn / 16 * math.pi * 2
			for _, share in { 0, 0.5, 0.85 } do
				local ground =
					Land.HeightAt(at.X + math.cos(angle) * half.X * share, at.Z + math.sin(angle) * half.X * share)
				lowest, highest = math.min(lowest, ground), math.max(highest, ground)
			end
		end
		local name = `the pile at {at.X // 1}, {at.Z // 1}`
		print(
			string.format(
				"%s: top %.1f over the highest ground, foot %.1f over the lowest",
				name,
				top - highest,
				foot - lowest
			)
		)
		check(top - highest > part.Size.Y * 0.4, `{name} is under the snow`)
		local held = lowest
		for _, rock in stair:GetDescendants() do
			if
				rock.Name == "Boulder"
				and math.abs(rock.CFrame.Position.X - at.X) < 3
				and math.abs(rock.CFrame.Position.Z - at.Z) < 3
			then
				check(rock.CFrame.Position.Y - rock.Size.Y / 2 < lowest, `the rock under {name} hovers`)
				held = rock.CFrame.Position.Y + rock.Size.Y / 2
			end
		end
		check(foot < held + 0.5, `{name} hovers`)
		check(Land.StairGap(at.X, at.Z) > half.X, `{name} stands on the stair`)
	elseif part.Name == "Pier" and part:IsA("BasePart") and part.CanCollide then
		table.insert(piers, part)
	end
end
for _, pier in piers do
	local foot, lowest = pier.CFrame.Position.Y - pier.Size.Y / 2, math.huge
	for _, x in { -0.5, 0, 0.5 } do
		for _, z in { -0.5, 0, 0.5 } do
			local corner = pier.CFrame:PointToWorldSpace(Vector3.new(x * pier.Size.X, 0, z * pier.Size.Z))
			lowest = math.min(lowest, Land.HeightAt(corner.X, corner.Z))
		end
	end
	local at = pier.CFrame.Position
	check(foot < lowest, `the pier at {at.X // 1}, {at.Z // 1} ends {foot - lowest} over the ground`)
end
check(piles == 13, `{piles} stone piles`)

for index, ramp in Land.Stair do
	local flat = (ramp.To - ramp.From) * Vector3.new(1, 0, 1)
	local next = Land.Stair[index + 1]
	if next and next.Landing then
		-- Its end lies no higher than the landing
		local slope = (ramp.To.Y - ramp.From.Y) / flat.Magnitude
		check(slope * ramp.Tail < 0, `ramp {index} sticks out of its landing`)
		check(math.abs(slope) * -ramp.Tail < 3, `a high step up to the landing after ramp {index}`)
	end
	if ramp.Landing and next then
		-- Nor does the next ramp begin above it
		local away = (next.To - next.From) * Vector3.new(1, 0, 1)
		local begins = next.From.Y - (next.To.Y - next.From.Y) / away.Magnitude * next.Head
		check(begins < ramp.To.Y + 0.5, `ramp {index + 1} begins {begins - ramp.To.Y} over landing {index}`)
	end
	if ramp.Landing then
		local out = ramp.To + flat.Unit * (ramp.Tail - 3)
		local held = false
		for _, pier in piers do
			local at = pier.CFrame:PointToObjectSpace(Vector3.new(out.X, pier.CFrame.Position.Y, out.Z))
			local top, foot = pier.CFrame.Position.Y + pier.Size.Y / 2, pier.CFrame.Position.Y - pier.Size.Y / 2
			if math.abs(at.X) <= pier.Size.X / 2 and math.abs(at.Z) <= pier.Size.Z / 2 and top > out.Y - 8 then
				held = foot < Land.HeightAt(out.X, out.Z)
			end
		end
		check(held, `nothing under the outer end of landing {index}`)
	end
end
print(`{piles} stone piles, {#piers} piers; {failures} failures`)
if failures > 0 then
	for name, count in names do
		print(name, count)
	end
end
process.exit(if failures > 0 then 1 else 0)
