--!strict
-- What city planning adds to the picture of building mode: two keys on the view (check mode, and "12 planned"), and three
-- pages of the panel: a planned building's card, the list of plans, and the line of problems of check mode.
-- CityBuildView makes it and hands its setters on; CityController decides what they show.
local CityCheck = require(script.Parent.CityCheck)
local CityLayout = require(script.Parent.CityLayout)
local CityWords = require(script.Parent.CityWords)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
local Theme = require(script.Parent.Theme)

export type PlanCard = {
	Title: string, -- "Planned: House"
	Text: string, -- when it will be built, or what it waits for
	Cost: { CityWords.CostPart },
	CanBuild: boolean, -- it can be paid at this moment
}

export type PlanList = {
	Count: number,
	Text: string,
	Cost: { CityWords.CostPart }, -- all of them together
	Waits: boolean, -- they are only laid out
}

export type Check = {
	Title: string, -- "Check: Left Shoulder"
	Text: string, -- "9 fine, 2 slow."
	Problems: { CityCheck.Problem }, -- the worst first; at most three are shown
}

export type Actions = {
	Check: () -> (), -- into check mode, and out of it
	Plans: () -> (), -- the list of plans
	PlanBuild: () -> (), -- build the plan whose card is open now
	PlanCancel: () -> (),
	ClosePlan: () -> (),
	PlansGo: () -> (), -- "Build them", or "Wait"
	PlansClear: () -> (),
	Problem: (buildingId: number) -> (), -- to a building of the line, with its card open
}

local COLORS: { [string]: Color3 } = {
	Broken = Theme.Berry,
	Stopped = Theme.Berry,
	Slow = Theme.Persimmon,
	Waiting = Theme.Sky,
}

local CityPlanView = {}

function CityPlanView.new(root: Frame, pages: { [string]: Frame }, actions: Actions)
	local view = {}
	local layout: CityLayout.Build? = nil
	local planCount = 0
	local covered: Layout.Rect? = nil

	-- On the view ------------------------------------------------------------------------------------

	local check = Kit.Key({
		Name = "Check",
		Icon = "Check",
		IconSize = 24,
		Radius = 12,
		Color = Theme.Stone,
		Parent = root,
	}, actions.Check)
	check.Root.ZIndex = 3
	check.Root.Visible = false
	local checkHint = Kit.Label({
		Name = "KeyHint",
		Heading = true,
		Text = "C",
		TextSize = 12,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, -5, 0, 12),
		Visible = false,
		ZIndex = 20,
		Parent = check.Face,
	})
	local planned = Kit.Key({
		Name = "Plans",
		Text = "1 planned",
		TextSize = 14,
		Radius = 12,
		Color = Theme.Stone,
		Parent = root,
	}, actions.Plans)
	planned.Root.ZIndex = 3
	planned.Root.Visible = false

	local function showPlanned()
		local over = covered
		planned.Root.Visible = planCount > 0
			and not (over ~= nil and layout ~= nil and CityLayout.Overlap(over, layout.Plans))
	end

	-- Something is unfolded over the view (the request, in the city view): the list's key makes room for it.
	function view.SetCovered(over: Layout.Rect?)
		covered = over
		showPlanned()
	end

	-- `check`: whether the key of check mode is there yet; `count`: how many plans there are.
	function view.SetCorner(showCheck: boolean, checking: boolean, count: number, waits: boolean)
		check.Root.Visible = showCheck
		check.SetColor(if checking then Theme.Persimmon else Theme.Stone)
		check.SetFocus(checking)
		planCount = count
		showPlanned()
		planned.SetText(`{count} planned`)
		planned.SetColor(if waits then Theme.Honey:Lerp(Theme.Shade, 0.25) else Theme.Stone)
	end

	local function close(page: Frame, onPress: () -> ())
		Kit.Key({
			Name = "Close",
			Icon = "Close",
			IconSize = 16,
			Color = Theme.Stone,
			Position = UDim2.new(1, -52, 0, 6),
			ZIndex = 4,
			Parent = page,
		}, onPress)
	end

	local function title(page: Frame, x: number): TextLabel
		return Kit.Label({
			Name = "Title",
			Heading = true,
			TextSize = 18,
			Position = UDim2.fromOffset(x, 6),
			Size = UDim2.new(1, -x - 58, 0, 20),
			Parent = page,
		})
	end

	local function words(page: Frame, x: number): TextLabel
		return Kit.Label({
			Name = "Text",
			TextSize = 12.5,
			TextWrapped = true,
			LineHeight = 0.95,
			TextColor3 = Theme.TextSoft,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(x, 28),
			Size = UDim2.new(1, -x - 58, 0, 28),
			Parent = page,
		})
	end

	-- Keys side by side over the foot of a page.
	local function arrange(keys: { { Key: Kit.Key, Share: number } })
		local current = layout
		if current == nil then
			return
		end
		local sum = 0
		for _, entry in keys do
			sum += entry.Share
		end
		local w = current.Panel.W
		local x, room = 8, math.min(w - 16 - (#keys - 1) * 6, sum * 170)
		for _, entry in keys do
			local width = room * entry.Share / sum
			entry.Key.Root.Position = UDim2.new(0, math.round(x), 1, -54)
			entry.Key.Root.Size = UDim2.fromOffset(math.round(width), 48)
			x += width + 6
		end
	end

	local function costRow(box: Frame, sign: string, lead: string?, cost: { CityWords.CostPart }): string
		local current = layout
		for _, part in cost do
			sign ..= `{part.Good}{math.ceil(part.Amount)}/{math.floor(part.Have)}`
		end
		if current == nil or box:GetAttribute("Sign") == sign then
			return sign
		end
		box:SetAttribute("Sign", sign)
		box:ClearAllChildren()
		local items: { Pieces.Item } = {}
		if lead then
			table.insert(items, { Text = lead, Color = Theme.TextSoft })
		end
		for _, item in Pieces.CostItems(cost, true) do
			table.insert(items, item)
		end
		if #cost == 0 then
			table.insert(items, { Text = "It costs nothing.", Color = Pieces.Good })
		end
		Pieces.Row(box, items, 0, 0, current.Panel.W - 24, 13)
		return sign
	end

	-- A planned building ---------------------------------------------------------------------------------

	local planPage = pages.Plan
	close(planPage, actions.ClosePlan)
	local badge = Kit.new("Frame", {
		Name = "Badge",
		BackgroundColor3 = Theme.Sky,
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.fromOffset(36, 36),
		Parent = planPage,
	})
	Kit.Corner(badge, 10)
	Kit.Icon("Plus", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(20, 20), Parent = badge })
	local planTitle = title(planPage, 54)
	local planText = words(planPage, 54)
	local planCost = Kit.Box({
		Name = "Cost",
		Position = UDim2.fromOffset(12, 60),
		Size = UDim2.new(1, -24, 0, 20),
		Parent = planPage,
	})
	local planBuild = Kit.Key({
		Name = "BuildNow",
		Icon = "Hammer",
		IconSize = 20,
		Text = "Build now",
		TextSize = 15,
		Color = Theme.Leaf,
		Parent = planPage,
	}, actions.PlanBuild)
	local planCancel = Kit.Key({
		Name = "Cancel",
		Text = "Cancel plan",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = planPage,
	}, actions.PlanCancel)

	function view.SetPlan(info: PlanCard)
		planTitle.Text = info.Title
		planText.Text = info.Text
		costRow(planCost, "", nil, info.Cost)
		planBuild.SetEnabled(info.CanBuild)
		arrange({ { Key = planBuild, Share = 1.25 }, { Key = planCancel, Share = 1 } })
	end

	-- All plans ------------------------------------------------------------------------------------------

	local listPage = pages.Plans
	close(listPage, actions.ClosePlan)
	local listTitle = title(listPage, 12)
	local listText = words(listPage, 12)
	local listCost = Kit.Box({
		Name = "Cost",
		Position = UDim2.fromOffset(12, 60),
		Size = UDim2.new(1, -24, 0, 20),
		Parent = listPage,
	})
	local go = Kit.Key({
		Name = "Go",
		Text = "Build them",
		TextSize = 15,
		Color = Theme.Leaf,
		Parent = listPage,
	}, actions.PlansGo)
	local clear = Kit.Key({
		Name = "Clear",
		Text = "Clear plans",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = listPage,
	}, actions.PlansClear)

	function view.SetPlans(info: PlanList)
		listTitle.Text = `{info.Count} planned`
		listText.Text = info.Text
		costRow(listCost, tostring(info.Count), "All: ", info.Cost)
		go.SetText(if info.Waits then "Build them" else "Wait")
		go.SetColor(if info.Waits then Theme.Leaf else Theme.Stone)
		arrange({ { Key = go, Share = 1.25 }, { Key = clear, Share = 1 } })
	end

	-- Check mode -----------------------------------------------------------------------------------------

	local checkPage = pages.Check
	close(checkPage, actions.Check)
	local checkTitle = title(checkPage, 12)
	local checkText = words(checkPage, 12)
	local well = Kit.Label({
		Name = "Well",
		Heading = true,
		Text = "Nothing to fix here!",
		TextSize = 15,
		TextColor3 = Pieces.Good,
		Position = UDim2.new(0, 12, 1, -50),
		Size = UDim2.new(1, -24, 0, 40),
		Visible = false,
		Parent = checkPage,
	})
	local problems: { Kit.Key } = {}
	local shownProblems: { CityCheck.Problem } = {}
	local led: { [number]: number } = {} -- where each key led last
	for index = 1, 3 do
		problems[index] = Kit.Key({
			Name = `Problem{index}`,
			Text = "",
			TextSize = 13,
			Radius = 12,
			Color = Theme.Berry,
			Parent = checkPage,
		}, function()
			local problem = shownProblems[index]
			if problem then
				local id = CityCheck.Next(problem, led[index])
				led[index] = id
				actions.Problem(id)
			end
		end)
		problems[index].Root.Visible = false
		local label = problems[index].Label
		if label then
			label.LineHeight = 0.95
		end
	end

	-- In the city view the line is a slim bar: words, up to three keys and the one that closes it, side by side; on a
	-- narrow screen the keys have a line of their own.
	local closeCheck = checkPage:FindFirstChild("Close") :: GuiObject
	local function cityCheck(room: Layout.Rect, shown: { { Key: Kit.Key, Share: number } })
		local w, h = room.W, room.H
		local two = h >= 100
		local tall = 46
		closeCheck.Position = UDim2.new(1, -6 - Theme.Tap, 0, if two then 6 else (h - Theme.Tap) / 2)
		local wordsW = if two then w - Theme.Tap - 24 else math.clamp(w * 0.3, 170, 230)
		local x, keysW = 6, w - 12
		if not two then
			x = 10 + wordsW + 6
			keysW = w - x - Theme.Tap - 12
		end
		checkTitle.Position, checkTitle.Size = UDim2.fromOffset(12, 5), UDim2.fromOffset(wordsW, 18)
		checkTitle.TextSize = 15
		checkText.Position, checkText.Size = UDim2.fromOffset(12, 23), UDim2.fromOffset(wordsW, 28)
		checkText.TextSize = 12
		checkText.LineHeight = 1
		local each = math.min(170, (keysW - (#shown - 1) * 4) / math.max(1, #shown))
		for index, entry in shown do
			entry.Key.Root.Position =
				UDim2.fromOffset(math.round(x + (index - 1) * (each + 4)), if two then h - 6 - tall else (h - tall) / 2)
			entry.Key.Root.Size = UDim2.fromOffset(math.floor(each), tall)
		end
		well.Position = UDim2.fromOffset(if two then 12 else x, if two then h - 6 - tall else (h - tall) / 2)
		well.Size = UDim2.fromOffset(keysW, tall)
	end

	function view.SetCheck(info: Check)
		checkTitle.Text = info.Title
		checkText.Text = info.Text
		local current = layout
		table.clear(shownProblems)
		local shown: { { Key: Kit.Key, Share: number } } = {}
		for index, key in problems do
			local problem = info.Problems[index]
			key.Root.Visible = problem ~= nil
			if problem then
				shownProblems[index] = problem
				key.SetText(`{problem.Name}\n{problem.Text}`)
				key.SetColor(COLORS[problem.Look] or Theme.Persimmon)
				table.insert(shown, { Key = key, Share = 1 })
			end
		end
		well.Visible = #shown == 0
		if current and current.City then
			cityCheck(current.Panel, shown)
		else
			arrange(shown)
		end
	end

	function view.Apply(new: CityLayout.Build, input: "Touch" | "Gamepad" | "Keys")
		layout = new
		Layout.Place(check.Root, new.Check)
		Layout.Place(planned.Root, new.Plans)
		checkHint.Visible = input == "Keys"
		showPlanned()
		if not new.City then
			-- As the caves have them, whatever a city view made of them
			closeCheck.Position = UDim2.new(1, -52, 0, 6)
			checkTitle.Position, checkTitle.Size = UDim2.fromOffset(12, 6), UDim2.new(1, -70, 0, 20)
			checkTitle.TextSize = 18
			checkText.Position, checkText.Size = UDim2.fromOffset(12, 28), UDim2.new(1, -70, 0, 28)
			checkText.TextSize, checkText.LineHeight = 12.5, 0.95
			well.Position, well.Size = UDim2.new(0, 12, 1, -50), UDim2.new(1, -24, 0, 40)
		end
		planCost:SetAttribute("Sign", nil)
		listCost:SetAttribute("Sign", nil)
	end

	return view
end

return CityPlanView
