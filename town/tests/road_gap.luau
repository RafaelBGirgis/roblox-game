-- The road that is offered with a building in hand (Ui/CityGap.Missing), in a new town whose heart lies in a cavern: it is
-- offered at all, and once it is laid the building is joined to the town.
--   lune run tests/road_gap.luau
local process = require("@lune/process")
require("./roblox_loader").Caverns(true)
local Loader = require("./ui_stub").Loader

local CityGap = Loader.Require("src/client/Ui/CityGap.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")

local failed = 0
local function check(ok, what)
	print(`{if ok then "PASS" else "FAIL"}  {what}`)
	failed += if ok then 0 else 1
end

for _, id in { "Chest", "LeftShoulder" } do
	local offered, joined, most, words = 0, 0, 0, 0
	local state = KingdomSim.new(1, "Tester")
	state.Open[id] = true
	-- A new cavern has no room for a house away from its road: all of it is dug
	local before, house = string.gsub(state.Land[id].Cells, "0", "."), nil
	state.Land[id].Cells = before
	for cell = 1, Grid.Count(id) do
		if not Grid.Fits(state, id, "House", cell, 0) then
			continue
		end
		house = { Id = 9001, Kind = "House", Grid = id, Plot = cell, Turn = 0, Level = 1, Progress = 1 }
		table.insert(state.Buildings, house)
		local gap = CityGap.Find(state, house)
		local cells = CityGap.Missing(state, house, 3)
		if cells then
			offered += 1
			most = math.max(most, #cells)
			words += if string.find(CityGap.Words(house, gap), `{#cells} square`, 1, true) then 1 else 0
			local laid = before
			for _, one in cells do
				laid = Grid.Set(laid, one, "r")
			end
			state.Land[id].Cells = laid
			joined += if Grid.Reach(state)[house.Id] ~= nil then 1 else 0
			state.Land[id].Cells = before
		end
		table.remove(state.Buildings)
	end
	check(offered > 0 and most == 3, `{id}: a road is offered up to three squares away  ({offered} places)`)
	check(joined == offered, `{id}: once laid it joins the house  ({joined} of {offered})`)
	check(words == offered, `{id}: the words count the same squares`)
end
process.exit(if failed == 0 then 0 else 1)
