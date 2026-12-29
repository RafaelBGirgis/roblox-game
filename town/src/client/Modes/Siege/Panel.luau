--!strict
-- The small screen of a siege, in the free column at the left: the five stones, hearts and grip, falls left, ropes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CONFIG = require(Shared.Config.Modes.Siege)
local SiegeSim = require(Shared.Sim.War.SiegeSim)

local Ui = script.Parent.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui.Kit)
local Theme = require(Ui.Theme)

export type Panel = {
	Place: (x: number, y: number, w: number, h: number) -> (),
	Show: (state: SiegeSim.Packed, me: SiegeSim.Shown?) -> (),
	Destroy: () -> (),
}

local ROWS = { "ShoulderL", "ShoulderR", "KneeL", "KneeR", "Crown" }
local WIDTH, HEIGHT = 172, 170

local Panel = {}

function Panel.new(parent: Instance): Panel
	local frame = Kit.Panel({ Name = "Siege", Size = UDim2.fromOffset(WIDTH, HEIGHT), Parent = parent })
	local bars: { [string]: Kit.Bar } = {}
	local names: { [string]: TextLabel } = {}
	for index, id in ROWS do
		local y = 8 + (index - 1) * 22
		names[id] = Kit.Label({
			Text = CONFIG.Stones[id].Name,
			TextSize = 13,
			Position = UDim2.fromOffset(12, y),
			Size = UDim2.fromOffset(92, 18),
			Parent = frame,
		})
		bars[id] = Kit.Bar({
			Position = UDim2.fromOffset(106, y + 5),
			Size = UDim2.fromOffset(54, 9),
			Parent = frame,
		}, Theme.Honey)
	end
	local first = Kit.Label({
		TextSize = 13,
		Position = UDim2.fromOffset(12, 121),
		Size = UDim2.fromOffset(WIDTH - 24, 18),
		Parent = frame,
	})
	local second = Kit.Label({
		TextSize = 13,
		TextColor3 = Theme.TextSoft,
		Position = UDim2.fromOffset(12, 142),
		Size = UDim2.fromOffset(WIDTH - 24, 18),
		Parent = frame,
	})
	return {
		Place = function(x: number, y: number, w: number, h: number)
			frame.Position = UDim2.fromOffset(x, y + math.max(0, math.min(12, h - HEIGHT)))
			frame.Visible = w >= WIDTH - 1 and h >= HEIGHT - 1
		end,
		Show = function(state: SiegeSim.Packed, me: SiegeSim.Shown?)
			local stones = state.Giant.Stones
			local open = stones.KneeL + stones.KneeR + stones.ShoulderL + stones.ShoulderR <= 0
			for _, id in ROWS do
				local shut = id == "Crown" and not open
				bars[id].Set(stones[id] / CONFIG.Stones[id].Health, if shut then Theme.Idle else Theme.Honey)
				names[id].TextColor3 = if stones[id] <= 0 then Theme.Good elseif shut then Theme.TextSoft else Theme.Text
			end
			first.Text = if me then `Your hearts: {me.Hearts} of {CONFIG.Hearts}` else "You are the golem"
			first.TextColor3 = if me and me.Hearts <= 1 then Theme.Bad else Theme.Text
			second.Text = `Falls left: {state.Falls}   Ropes: {state.Ropes}`
		end,
		Destroy = function()
			frame:Destroy()
		end,
	}
end

return Panel
