-- How far from the land the building camera stands on a full-grown golem, on a phone and on a big screen, against the distances
-- from which CityRenderer draws it. Run from the town folder: lune run tests/preview/view_reach.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")
local Vector2 = roblox.Vector2
local Load = Rig.Loader.Require
local CityMath = Load("src/client/Ui/CityMath.luau")
local CityUi = Load("src/shared/Config/CityUiConfig.luau")
local Ui = Load("src/shared/Config/UiConfig.luau")
local Style = Load("src/shared/Config/LandStyle.luau")
local GridConfig = Load("src/shared/Config/GridConfig.luau")
local Town = Load("src/shared/Config/TownConfig.luau")

local biggest = Town.Tiers[#Town.Tiers].Scale
local screens = {
	{ Name = "phone", View = Vector2.new(844, 390), Free = Vector2.new(560, 270) },
	{ Name = "upright phone", View = Vector2.new(390, 844), Free = Vector2.new(370, 420) },
	{ Name = "computer", View = Vector2.new(1920, 1080), Free = Vector2.new(1500, 800) },
}
local failed = 0
for id, grid in GridConfig.Grids do
	for _, screen in screens do
		local fov = if grid.Kind == "Cave" then Ui.CaveFieldOfView else CityUi.DeckFieldOfView
		CityMath.SetWhole(true)
		local unit = CityMath.UnitsPerPixel(id, screen.View.Y, Vector2.new(0, 0), screen.Free)
		local far = unit * screen.View.Y / 2 / math.tan(math.rad(fov) / 2) * Ui.CaveZoomMax * biggest
		local reach = if grid.Kind == "Deck"
			then Style.OtherFar
			elseif id == "Chest" then Style.CaveWithin
			else Style.LimbWithin
		local ok = grid.Kind == "Deck" or far < reach
		failed += if ok then 0 else 1
		print(
			string.format(
				"%s %-14s %-14s %5.0f studs away, limit %d",
				if ok then "PASS" else "FAIL",
				id,
				screen.Name,
				far,
				reach
			)
		)
	end
end
print(if failed == 0 then "VIEW REACH: all fine" else `VIEW REACH: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
