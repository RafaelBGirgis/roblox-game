--!strict
-- The key of a hero (HERO.md) that changes between the view on foot and the view from above. It stands beside the HUD's own
-- two keys, which say "Back out" and "Plan city" meanwhile (CityHud.SetHero), and is there only while the player is inside.
local Ui = script.Parent.Parent:WaitForChild("Ui")
local CityLayout = require(Ui.CityLayout)
local Kit = require(Ui.Kit)
local Layout = require(Ui.Layout)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)

export type Actions = { View: () -> () }
export type Hud = {
	SetShown: (shown: boolean) -> (),
	SetView: (above: boolean) -> (),
}

local InsideHud = {}

function InsideHud.new(actions: Actions): Hud
	local view: Kit.Key
	local shown = false
	local mount = Screen.Mount("TownInside", 7, function(width: number, height: number, input: Screen.Input)
		if view == nil then
			return -- Screen.Mount measures only after this function has made the key
		end
		local touch = input == "Touch"
		local hud = CityLayout.Hud(width, height, touch, false)
		Layout.Place(view.Root, CityLayout.HeroKey(hud, touch))
	end)
	mount.Root.Visible = false
	view = Kit.Key({
		Name = "View",
		Text = "From above",
		TextSize = 15,
		Radius = 16,
		Color = Theme.Sky,
		Parent = mount.Root,
	}, actions.View)

	return {
		SetShown = function(now: boolean)
			if now ~= shown then
				shown = now
				mount.Root.Visible = now
			end
		end,
		SetView = function(above: boolean)
			view.SetText(if above then "On foot" else "From above")
		end,
	}
end

return InsideHud
