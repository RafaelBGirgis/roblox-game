--!strict
-- The keys of the caravan war (CARAVANS.md): one for each market, with what a convoy there would bring. It shows what it is told
-- and reports taps.
local Ui = script.Parent.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui.Kit)
local Layout = require(Ui.Layout)
local Theme = require(Ui.Theme)

export type Offer = { Realm: string, Name: string, Gold: number, Seconds: number }

local WIDE, KEY, WORD, GAP = 172, 46, 20, 6
local LOW, LOW_GAP = 44, 2 -- on the smallest phones, held upright: only the keys

local Panel = {}

-- How big it is with so many keys, where so much height is free
function Panel.Size(count: number, room: number): (number, number, boolean)
	local height = WORD + count * (KEY + GAP) - GAP
	if height <= room then
		return WIDE, height, false
	end
	return WIDE, count * (LOW + LOW_GAP) - LOW_GAP, true
end

function Panel.new(root: GuiObject, send: (realm: string) -> ())
	local panel = {}
	local box = Kit.Box({ Name = "Convoys", Parent = root })
	local word = Kit.Label({
		Name = "Word",
		Heading = true,
		TextSize = 14,
		TextColor3 = Theme.Text,
		Size = UDim2.fromOffset(WIDE, WORD),
		Parent = box,
	})
	Kit.Outline(word)
	local keys: { [string]: Kit.Key } = {}

	-- `why`: what keeps the wagons at home now; nil when they can go. `low`: no room for the line above, so the keys say it
	function panel.Set(offers: { Offer }, title: string, why: string?, low: boolean)
		word.Text = why or title
		word.Visible = not low
		local top, tall, gap = if low then 0 else WORD, if low then LOW else KEY, if low then LOW_GAP else GAP
		local seen: { [string]: boolean } = {}
		for index, offer in offers do
			seen[offer.Realm] = true
			local key = keys[offer.Realm]
			if key == nil then
				key = Kit.Key({
					Name = offer.Realm,
					Icon = "Caravan",
					IconSize = 22,
					Text = "",
					TextSize = 14,
					Color = Theme.Leaf,
					Parent = box,
				}, function()
					send(offer.Realm)
				end)
				keys[offer.Realm] = key
			end
			key.SetText(if low and why then why else `{offer.Name} +{offer.Gold}`)
			key.SetEnabled(why == nil)
			Layout.Place(key.Root, { X = 0, Y = top + (index - 1) * (tall + gap), W = WIDE, H = tall })
		end
		for realm, key in keys do
			if not seen[realm] then
				key.Root:Destroy()
				keys[realm] = nil
			end
		end
	end

	function panel.Place(where: Layout.Rect)
		Layout.Place(box, where)
	end

	function panel.Destroy()
		box:Destroy()
	end

	return panel
end

return Panel
