--!strict
-- The card of the deed that is going on: its name, what to do now, how far that is, and the seconds left.
local Kit = require(script.Parent.Kit)
local MapLayout = require(script.Parent.MapLayout)
local Theme = require(script.Parent.Theme)

local DeedView = {}

export type Card = {
	Name: string,
	Text: string,
	Share: number,
	Seconds: number,
	Tone: "Going" | "Done" | "Dropped",
}

local WIDTH, HEIGHT = 250, 84

function DeedView.new(root: Frame)
	local panel = Kit.Panel({
		Name = "Deed",
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
		Parent = root,
	})
	local name = Kit.Label({
		Name = "Name",
		Heading = true,
		TextSize = 17,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(WIDTH - 70, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	local seconds = Kit.Label({
		Name = "Seconds",
		TextSize = 14,
		TextColor3 = Theme.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(WIDTH - 58, 8),
		Size = UDim2.fromOffset(46, 20),
		Parent = panel,
	})
	local text = Kit.Label({
		Name = "Text",
		TextSize = 14,
		TextColor3 = Theme.TextSoft,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, 30),
		Size = UDim2.fromOffset(WIDTH - 24, 32),
		Parent = panel,
	})
	local bar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.fromOffset(12, HEIGHT - 18),
		Size = UDim2.fromOffset(WIDTH - 24, 8),
		Parent = panel,
	}, Theme.Honey)

	local view = {}

	function view.Apply(w: number, h: number, touch: boolean)
		local at = MapLayout.Deed(w, h, touch, WIDTH, HEIGHT)
		panel.Position = UDim2.fromOffset(at.X, at.Y)
	end

	-- nil hides the card.
	function view.Set(card: Card?)
		panel.Visible = card ~= nil
		if card == nil then
			return
		end
		name.Text = card.Name
		text.Text = card.Text
		local color = if card.Tone == "Done"
			then Theme.Leaf
			elseif card.Tone == "Dropped" then Theme.Berry
			else Theme.Honey
		bar.Set(card.Share, color)
		seconds.Text = if card.Tone == "Going" then `{math.max(0, math.ceil(card.Seconds))} s` else ""
		seconds.TextColor3 = if card.Seconds <= 10 then Theme.Bad else Theme.TextSoft
	end

	return view
end

return DeedView
