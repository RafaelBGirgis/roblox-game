--!strict
-- The two keys of a hero (HERO.md): "Back outside", and the one that changes between the view on foot and the view from
-- above. They stand beside the HUD's own Inside and Outside keys and are there only while the player is inside.
local Ui = script.Parent.Parent:WaitForChild("Ui")
local CityLayout = require(Ui.CityLayout)
local Kit = require(Ui.Kit)
local Layout = require(Ui.Layout)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)

export type Actions = { Leave: () -> (), View: () -> () }
export type Hud = {
	SetShown: (shown: boolean) -> (),
	SetView: (above: boolean) -> (),
}

local InsideHud = {}

local GAP = 8

function InsideHud.new(actions: Actions): Hud
	local leave: Kit.Key, view: Kit.Key
	local shown = false
	local mount = Screen.Mount("TownInside", 7, function(width: number, height: number, input: Screen.Input)
		if leave == nil or view == nil then
			return -- Screen.Mount measures only after this function has made the keys
		end
		local touch = input == "Touch"
		local hud = CityLayout.Hud(width, height, touch, false)
		local inside, build = hud.Inside, hud.Build
		if touch then
			-- A second row or column of the same keys, on the side away from the edge of the screen
			local beside = inside.X ~= build.X
			if beside then
				Layout.Place(leave.Root, { X = inside.X, Y = inside.Y - GAP - inside.H, W = inside.W, H = inside.H })
				Layout.Place(view.Root, { X = build.X, Y = build.Y - GAP - build.H, W = build.W, H = build.H })
			else
				Layout.Place(leave.Root, { X = inside.X - GAP - inside.W, Y = inside.Y, W = inside.W, H = inside.H })
				Layout.Place(view.Root, { X = build.X - GAP - build.W, Y = build.Y, W = build.W, H = build.H })
			end
		else
			-- Over the two keys in the middle
			local tall = 46
			Layout.Place(leave.Root, { X = inside.X, Y = inside.Y - GAP - tall, W = inside.W, H = tall })
			Layout.Place(view.Root, { X = build.X, Y = build.Y - GAP - tall, W = build.W, H = tall })
		end
	end)
	mount.Root.Visible = false
	leave = Kit.Key({
		Name = "Leave",
		Text = "Back outside",
		TextSize = 15,
		Radius = 16,
		Color = Theme.Persimmon,
		Parent = mount.Root,
	}, actions.Leave)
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
