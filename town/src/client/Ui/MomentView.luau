--!strict
-- Something worth stopping for: a ribbon with a title, a line of text and often a picture, one at a time.
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

-- With a picture the text stands beside it, otherwise in the middle.
export type Moment = {
	Over: string,
	Title: string,
	Sub: string,
	Seconds: number,
	Color: Color3,
	Confetti: boolean,
	Icon: string?,
	Person: { Coat: Color3, Hat: string }?,
}

local MomentView = {}

function MomentView.new(root: Frame)
	local view = {}

	-- A tap sends it away early.
	local banner = Kit.Box({ Name = "Banner", Visible = false, ZIndex = 6, Parent = root })
	local ribbon = Kit.Panel({
		Name = "Ribbon",
		Edge = Theme.OnColor,
		Radius = 22,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = banner,
	})
	local bannerScale = Kit.new("UIScale", { Parent = ribbon })
	local portrait = Kit.new("Frame", {
		Name = "Portrait",
		BackgroundColor3 = Color3.fromRGB(255, 226, 160),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = ribbon,
	})
	Kit.Corner(portrait, 16)
	local portraitIcon = Kit.Box({
		Name = "Icon",
		Position = UDim2.fromScale(0.12, 0.12),
		Size = UDim2.fromScale(0.76, 0.76),
		Parent = portrait,
	})
	local bannerTop = Kit.Label({
		Name = "Over",
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 232, 186),
		Parent = ribbon,
	})
	local bannerTitle = Kit.Label({ Name = "Title", Heading = true, TextColor3 = Theme.OnColor, Parent = ribbon })
	local bannerSub = Kit.Label({
		Name = "Sub",
		TextColor3 = Theme.OnColor,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = ribbon,
	})
	local dismissed = false
	local dismiss: TextButton = Kit.new("TextButton", {
		Name = "Dismiss",
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = ribbon,
	})
	dismiss.Activated:Connect(function()
		dismissed = true
	end)

	-- Paper confetti from both ends of the ribbon.
	local function confetti(amount: number)
		local colors = { Theme.Honey, Theme.Leaf, Theme.Sky, Theme.OnColor, Theme.Berry }
		for index = 1, amount do
			local left = index % 2 == 0
			local scrap = Kit.new("Frame", {
				BackgroundColor3 = colors[index % #colors + 1],
				Size = UDim2.fromOffset(math.random(6, 11), math.random(8, 14)),
				Position = UDim2.fromScale(if left then 0.05 else 0.95, 0.5),
				Rotation = math.random(0, 360),
				Parent = banner,
			})
			local out = math.random(-60, 420) / 1000
			local x = if left then 0.05 + out else 0.95 - out
			local up = Kit.Tween(scrap, 0.4, {
				Position = UDim2.new(x, 0, 0.5, -math.random(50, 120)),
				Rotation = math.random(-360, 360),
			})
			up.Completed:Once(function()
				local down = Kit.Tween(scrap, math.random(12, 20) / 10, {
					Position = UDim2.new(x, math.random(-30, 30), 0.5, math.random(120, 240)),
					Rotation = math.random(-500, 500),
					BackgroundTransparency = 1,
				}, Enum.EasingStyle.Sine)
				down.Completed:Once(function()
					scrap:Destroy()
				end)
			end)
		end
	end

	local function dress(moment: Moment)
		local size = banner.Size
		local width, height = size.X.Offset, size.Y.Offset
		local pictured = moment.Icon ~= nil or moment.Person ~= nil
		local left, align = 12, Enum.TextXAlignment.Center
		if pictured then
			local side = if width < 320 then 48 else 64
			portrait.Size = UDim2.fromOffset(side, side)
			portrait.Position = UDim2.new(0, 12, 0.5, 0)
			left, align = 12 + side + 11, Enum.TextXAlignment.Left
			if moment.Person then
				Icons.DrawPerson(portraitIcon, moment.Person.Coat, moment.Person.Hat)
			elseif moment.Icon then
				Icons.Draw(portraitIcon, moment.Icon)
			end
		end
		portrait.Visible = pictured
		local room = width - left - 12
		local titleSize =
			math.clamp(math.floor(room / (math.max(1, #moment.Title) * 0.58)), 12, if pictured then 26 else 34)
		local titleHeight = titleSize + 4
		local subSize = if room < 200 then 12 else 14
		local lines = math.clamp(math.ceil(#moment.Sub * subSize * 0.54 / room), 1, 3)
		local top = math.max(5, (height - 16 - titleHeight - lines * subSize * 1.25) / 2)
		for label, place in
			{
				[bannerTop] = { top, 16 },
				[bannerTitle] = { top + 16, titleHeight },
				[bannerSub] = { top + 17 + titleHeight, height - top - 19 - titleHeight },
			} :: { [TextLabel]: { number } }
		do
			label.TextXAlignment = align
			label.Position = UDim2.fromOffset(left, place[1])
			label.Size = UDim2.new(1, -left - 12, 0, place[2])
		end
		bannerTitle.TextSize, bannerSub.TextSize = titleSize, subSize
		bannerTop.Text, bannerTitle.Text, bannerSub.Text = moment.Over, moment.Title, moment.Sub
		ribbon.BackgroundColor3 = moment.Color
	end

	function view.Dismiss()
		dismissed = true
	end

	-- Yields until the moment has passed.
	function view.Show(moment: Moment, still: boolean)
		dismissed = false
		banner.Visible = true
		dress(moment)
		bannerScale.Scale = if still then 1 else 0.4
		if not still then
			if moment.Confetti then
				confetti(36)
			end
			Kit.Tween(bannerScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		local over = os.clock() + moment.Seconds
		while os.clock() < over and not dismissed do
			task.wait(0.1)
		end
		banner.Visible = false
	end

	function view.Apply(where: Layout.Rect)
		Layout.Place(banner, where)
	end

	return view
end

return MomentView
