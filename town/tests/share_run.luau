-- Who gets how many parts (client/City/Detail): the land the camera works on always shows its roads, whatever the other
-- parts of the golem need. Run from the town folder: lune run tests/share_run.luau
local process = require("@lune/process")
local Loader = require("./roblox_loader")

local Detail = Loader.Require("src/client/City/Detail.luau")
local COSTS = {
	Back = { [0] = 10, [1] = 74, [2] = 85, [3] = 115, [4] = 250 },
	LeftShoulder = { [0] = 20, [1] = 134, [2] = 150, [3] = 230, [4] = 350 },
	RightShoulder = { [0] = 20, [1] = 134, [2] = 150, [3] = 230, [4] = 350 },
	Crown = { [0] = 61, [1] = 210, [2] = 250, [3] = 273, [4] = 350 },
}
local HOUSES = { Back = 83, LeftShoulder = 62, RightShoulder = 62, Crown = 47 }

local failed = 0
local function check(ok, what)
	failed += if ok then 0 else 1
	print(`{if ok then "PASS" else "FAIL"}  {what}`)
end

for quality, parts in { High = 1350, Medium = 1000, Low = 340 } do
	for focus in COSTS do
		local lands, buildings = {}, {}
		for id, cost in COSTS do
			table.insert(lands, { Id = id, Focus = id == focus, Cost = cost })
			for _ = 1, HOUSES[id] do
				table.insert(buildings, {
					Id = #buildings + 1,
					Focus = id == focus,
					Size = 9,
					Cost = { Full = 16, Simple = 5, Block = 2, Speck = 1, None = 0 },
				})
			end
		end
		local plan = Detail.Share(quality, parts, true, lands, buildings, nil)
		check(plan.Parts <= parts, `{quality}, {focus}: {plan.Parts} of {parts} parts`)
		if quality ~= "Low" then
			check(plan.Lands[focus] >= 1, `{quality}, {focus}: its roads are drawn`)
			local proper = 0
			for _, ask in buildings do
				local detail = plan.Buildings[ask.Id]
				proper += if ask.Focus and (detail == "Simple" or detail == "Full") then 1 else 0
			end
			check(
				proper >= HOUSES[focus] * 0.9,
				`{quality}, {focus}: {proper} of {HOUSES[focus]} are houses, not boxes`
			)
		end
	end
end
process.exit(if failed == 0 then 0 else 1)
