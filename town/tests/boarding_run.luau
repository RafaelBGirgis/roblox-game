-- The parts of boarding that touch Roblox, run with stand-ins: BoardingService through a whole boarding, with orders from
-- honest and dishonest clients, and the screen of BoardingView on many sizes of screen.
--     cd town && lune run tests/boarding_run.luau [folder for html pictures of the screen]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Pictures = require("./pictures")

local Vector3, Vector2, UDim2 = roblox.Vector3, roblox.Vector2, roblox.UDim2
local MOUNTS = {
	["src/shared/Util"] = "../src/shared/Util",
}

local shared
local function node(path)
	return setmetatable({ Path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif key == "WaitForChild" then
				return function(self, name)
					return self[name]
				end
			end
			local child = `{path}/{key}`
			return node(MOUNTS[child] or child)
		end,
	})
end
shared = node("src/shared")

-- Instances as plain tables: enough to build a screen and to look at it afterwards
local function signal()
	local list = {}
	return {
		Connect = function(_, action)
			table.insert(list, action)
		end,
		Fire = function(_, ...)
			for _, action in list do
				action(...)
			end
		end,
	}
end
local function newInstance(class)
	local values = { ClassName = class, Children = {}, Visible = true, ZIndex = 1, Signals = {} }
	local item = {}
	return setmetatable(item, {
		__index = function(_, key)
			if key == "IsA" then
				return function(_, name)
					return name == class or (name == "GuiObject" and string.sub(class, 1, 2) ~= "UI")
				end
			elseif key == "FindFirstChild" or key == "FindFirstChildOfClass" then
				return function(_, name)
					for _, child in values.Children do
						if child.Name == name or child.ClassName == name then
							return child
						end
					end
					return nil
				end
			elseif key == "GetAttribute" then
				return function()
					return nil
				end
			elseif key == "ClearAllChildren" then
				return function()
					values.Children = {}
				end
			elseif key == "GetPropertyChangedSignal" then
				return function(_, name)
					values.Signals[name] = values.Signals[name] or signal()
					return values.Signals[name]
				end
			elseif key == "SetAttribute" then
				return function() end
			elseif key == "InputBegan" or key == "InputEnded" or key == "Activated" then
				values.Signals[key] = values.Signals[key] or signal()
				return values.Signals[key]
			end
			return values[key]
		end,
		__newindex = function(_, key, value)
			values[key] = value
			if values.Signals[key] then
				values.Signals[key]:Fire()
			end
			if key == "Parent" and value then
				table.insert(value.Children, item)
			end
		end,
	})
end

local clock = 100
local handlers, news, notes = {}, {}, {}
local loaded = {}
local environment
local function load(target)
	local path = target.Path .. ".luau"
	if loaded[path] == nil then
		local scope = table.clone(environment)
		scope.script = target
		loaded[path] = {
			luau.load(fs.readFile(path), { debugName = path, environment = scope, injectGlobals = true })(),
		}
	end
	return loaded[path][1]
end
loaded["src/shared/Remotes.luau"] = {
	{
		OnServerEvent = function(name, action)
			handlers[name] = action
		end,
		FireClient = function(_, _, text)
			table.insert(notes, text)
		end,
		FireAllClients = function(name, payload)
			table.insert(news, { Name = name, Payload = payload })
		end,
	},
}
local seed = 7
local services = {}
environment = {
	require = load,
	game = {
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return {
					Shared = shared,
					WaitForChild = function()
						return shared
					end,
				}
			elseif name == "TweenService" then
				return {
					Create = function(_, item, _, goal)
						return {
							Play = function()
								for key, value in goal do
									item[key] = value
								end
							end,
						}
					end,
				}
			end
			return services[name] or {}
		end,
	},
	Instance = { new = newInstance },
	TweenInfo = { new = function() end },
	Random = {
		new = function()
			return {
				NextNumber = function()
					seed = (seed * 48271) % 2147483647
					return seed / 2147483647
				end,
			}
		end,
	},
	task = {
		spawn = function(callback, ...)
			coroutine.wrap(callback)(...)
		end,
	},
	os = {
		clock = function()
			return clock
		end,
	},
}
for name, value in roblox do
	environment[name] = environment[name] or value
end
Pictures.Add(services, environment)

local failures = 0
local function check(ok, what)
	if not ok then
		failures += 1
		print("FAIL  " .. what)
	end
end

-- Service -------------------------------------------------------------------------------------------------------------

local BoardingConfig = load(shared.Config.BoardingConfig)
local BoardingSim = load(shared.Sim.BoardingSim)
local Grid = load(shared.Grid)
local GridConfig = load(shared.Config.GridConfig)
local BoardingService = load(node("src/server/Services/BoardingService"))

local function golem(id, x, player, army)
	local land = {}
	for grid in GridConfig.Grids do
		land[grid] = { Cells = Grid.Start(grid), Found = "" }
	end
	local state = {
		TownId = id,
		Name = `Town {id}`,
		Land = land,
		Open = { Chest = true, LeftShoulder = true, RightShoulder = true },
		Buildings = table.create(20, { Kind = "Bench", Grid = "Chest", Plot = 1, Turn = 0, Health = 0, Progress = 0 }),
		Goods = {},
		Coins = 0,
		People = { Settlers = 10 },
		Castle = { Rank = 0 },
		Army = army or {},
		Expeditions = {},
	}
	return {
		State = state,
		Player = player,
		Host = {
			GetAttribute = function(self)
				return self.Doors
			end,
			SetAttribute = function(self, name, value)
				assert(name == "ChestDoor", name)
				self.Doors = value
			end,
		},
		Position = Vector3.new(x, 0, 0),
		Look = Vector3.new(0, 0, -1),
		Scale = 4,
	}
end

local function last(name)
	for index = #news, 1, -1 do
		if news[index].Name == name then
			return news[index].Payload
		end
	end
	return nil
end
local function heard(kind)
	for _, one in news do
		if one.Name == "BoardingEvents" then
			for _, event in one.Payload do
				if event.Kind == kind then
					return event
				end
			end
		end
	end
	return nil
end

BoardingService:Start()
local ann, bob = { UserId = 1 }, { UserId = 2 }
local first, second = golem(1, 0, ann, { Spears = 8, Climbers = 4 }), golem(2, 200, bob, nil)
BoardingService:Join(first)
BoardingService:Join(second)
BoardingService:Restart()
local function run(seconds)
	for _ = 1, seconds * 30 do
		local winner = BoardingService:Step(1 / 30)
		if winner then
			return winner
		end
	end
	return nil
end
local order = handlers.BoardingOrder
run(BoardingConfig.AfterSeconds + 0.2)
-- Nonsense does nothing, and is not worth an answer
for _, bad in { 5, "Spears", { "Dragons" }, { 0 / 0 }, {}, { Spears = true } } do
	order(ann, "Board", bad)
end
order(ann, "Explode", { "Spears" })
order({ UserId = 9 }, "Board", { "Spears" })
order({ UserId = 2 }, "Board", { "Spears" }) -- the right id, but not the player who fights
check(#notes == 0 and heard("Rope") == nil, "bad orders must be ignored")
order(ann, "Board", { "Spears" })
check(notes[1] == "Get closer to another golem.", `too far: {notes[1]}`)
second.Position = Vector3.new(20, 0, 0)
order(ann, "Board", { "Spears" })
run(0.3)
local rope = heard("Rope")
check(rope and rope.From == 1 and rope.To == 2, "ropes must fly")
check(rope and rope.Grid == "LeftShoulder", `they land on the near shoulder, not {rope and rope.Grid}`)
check(rope and #rope.Kinds == BoardingConfig.WaveSize, "a whole wave")
second.Position = Vector3.new(100, 0, 0)
run(0.5)
check(heard("Snap") ~= nil, "ropes must tear")
second.Position = Vector3.new(20, 0, 0)
local winner
for _ = 1, 120 do
	order(ann, "Board", { "Spears", "Climbers" })
	winner = winner or run(1)
end
check(winner == 1, "Ann must take the gem of a town without soldiers")
check(heard("Taken") ~= nil and last("BoardingState").Winner == 1, "everybody hears about it")
check(BoardingService:Step(1) == nil, "the winner is told once")
check(BoardingService:IsChestBoarded(2) and not BoardingService:IsChestBoarded(1), "whose chest is boarded")

local GolemConfig = load(shared.Config.GolemConfig)
check(second.Host.Doors == GolemConfig.DoorOpen and first.Host.Doors == GolemConfig.DoorShut, "its doors stand open")
BoardingService:Restart()
check(second.Host.Doors == GolemConfig.DoorShut, "a new round shuts them")
BoardingService:Leave(1)
BoardingService:Leave(2)
check(#last("BoardingState").Sides == 0, "an empty isle")

-- Two stone giants fight it out by themselves
table.clear(news)
BoardingService:Join(golem(-10, 0, nil))
BoardingService:Join(golem(-11, 20, nil))
BoardingService:Restart()
local ended = run(150)
check(heard("Rope") ~= nil, "stone giants must board")
print(`stone giants: {if ended then "a gem was taken" else "both held"}`)
BoardingService:Finish()
check(ended or #last("BoardingState").Sides == 2, "they are still there")
for _, side in last("BoardingState").Sides do
	check(ended or (side.Boarders == 0 and side.Grip == nil), "without a winner everybody goes home")
end
BoardingService:Leave(-10)
BoardingService:Leave(-11)

-- Screen --------------------------------------------------------------------------------------------------------------

local BattleLayout = load(node("src/client/Battle/BattleLayout"))
local BoardingLayout = load(node("src/client/Boarding/BoardingLayout"))
local BoardingView = load(node("src/client/Ui/BoardingView"))
-- As Screen gives them: layout pixels of the safe area
local SCREENS = {
	{ 568, 262, true },
	{ 640, 300, true },
	{ 667, 317, true },
	{ 732, 354, true },
	{ 844, 332, true },
	{ 926, 370, true },
	{ 320, 500, true },
	{ 360, 640, true },
	{ 390, 740, true },
	{ 430, 830, true },
	{ 768, 960, true },
	{ 1024, 700, true },
	{ 1180, 760, true },
	{ 1280, 660, false },
	{ 1400, 780, false },
	{ 1024, 720, false },
	{ 800, 560, false },
}

local function overlaps(a, b)
	return a.X < b.X + b.W - 0.5 and b.X < a.X + a.W - 0.5 and a.Y < b.Y + b.H - 0.5 and b.Y < a.Y + a.H - 0.5
end

local out = process.args[1]
local function hex(color)
	return string.format("#%02x%02x%02x", color.R * 255 // 1, color.G * 255 // 1, color.B * 255 // 1)
end
local function html(item)
	if item.Visible == false or string.sub(item.ClassName, 1, 2) == "UI" then
		return ""
	end
	local at, size = item.Position or UDim2.new(), item.Size or UDim2.new()
	local anchor = item.AnchorPoint or Vector2.zero
	local style = `position:absolute;box-sizing:border-box;left:calc({at.X.Scale * 100}% + {at.X.Offset}px);top:calc({at.Y.Scale * 100}% + {at.Y.Offset}px);`
		.. `width:calc({size.X.Scale * 100}% + {size.X.Offset}px);height:calc({size.Y.Scale * 100}% + {size.Y.Offset}px);`
		.. `transform:translate({-anchor.X * 100}%,{-anchor.Y * 100}%) rotate({item.Rotation or 0}deg);z-index:{item.ZIndex};`
	local color = item.BackgroundColor3
	if color and (item.BackgroundTransparency or 0) < 1 then
		local alpha = 1 - (item.BackgroundTransparency or 0)
		style ..= `background:{hex(color)}{string.format("%02x", alpha * 255 // 1)};`
	end
	if item.ClipsDescendants then
		style ..= "overflow:hidden;"
	end
	local corner = item:FindFirstChild("UICorner")
	if corner then
		local radius = corner.CornerRadius
		style ..= if radius.Scale > 0
			then `border-radius:{radius.Scale * 100}%;`
			else `border-radius:{radius.Offset}px;`
	end
	for _, child in item.Children do
		if child.ClassName == "UIStroke" and child.Enabled ~= false then
			style ..= `box-shadow:0 0 0 {child.Thickness}px {hex(child.Color)};`
		end
	end
	local inner = ""
	if item.ClassName == "TextLabel" and item.Text then
		local align = if item.TextXAlignment.Name == "Center" then "center" else "flex-start"
		local top = if item.TextYAlignment.Name == "Top" then "flex-start" else "center"
		style ..= `display:flex;justify-content:{align};align-items:{top};color:{hex(item.TextColor3)};` .. `font:{if item.FontFace.Weight.Name
				== "ExtraBold"
			then 800
			else 600} {item.TextSize * 0.93}px Merriweather,Nunito,sans-serif;` .. `white-space:{if item.TextWrapped
			then "normal"
			else "nowrap"};`
		inner = item.Text
	end
	for _, child in item.Children do
		inner ..= html(child)
	end
	return `<div style="{style}">{inner}</div>`
end

for _, screen in SCREENS do
	local w, h, touch = screen[1], screen[2], screen[3]
	local fight = BattleLayout.Fight(w, h, touch)
	local place = BoardingLayout.Place(w, h, fight)
	local name = `{w}x{h}`
	local own = { Board = place.Board, Home = place.Home }
	for index, rect in place.Kinds do
		own["Kind" .. index] = rect
	end
	local others = { Courage = fight.Courage, Clock = fight.Clock, Leave = fight.Leave, Points = fight.Points }
	others.Feed, others.Stick, others.Jump = fight.Feed, fight.Stick, fight.Jump
	for move, rect in fight.Moves do
		others[move] = rect
	end
	for id, rect in own do
		check(
			rect.X >= 0 and rect.Y >= 0 and rect.X + rect.W <= w and rect.Y + rect.H <= h,
			`{name} {id} leaves the screen`
		)
		check(rect.W >= 44 and rect.H >= 44, `{name} {id} is too small for a thumb`)
		for other, there in others do
			check(not overlaps(rect, there), `{name} {id} lies on {other}`)
		end
		for other, there in own do
			check(id == other or not overlaps(rect, there), `{name} {id} lies on {other}`)
		end
	end
	for index, rect in place.Lines do
		for other, there in own do
			check(not overlaps(rect, there), `{name} line {index} lies on {other}`)
		end
		for other, there in others do
			check(not overlaps(rect, there), `{name} line {index} lies on {other}`)
		end
	end

	-- The real view, in the middle of a fight
	local root = newInstance("Frame")
	root.Size = UDim2.fromOffset(w, h)
	local nothing = function() end
	local view = BoardingView.new(
		root,
		BoardingConfig.Trained,
		{ Board = nothing, Home = nothing, Toggle = nothing, Train = nothing, Close = nothing }
	)
	local hints = { Board = "G", Home = "H", Spears = "1", Archers = "2", Climbers = "3" }
	view.Apply(place, w, h, if touch then nil else hints)
	view.SetVisible(true)
	view.SetKind("Spears", 6, true)
	view.SetKind("Archers", 3, false)
	view.SetKind("Climbers", 0, true)
	view.SetBoard(true, 0, true)
	view.SetAway(5)
	view.SetLine(
		1,
		{ Text = "3 enemies aboard! Stomp to hurt and stun them.", Color = roblox.Color3.fromRGB(200, 62, 66) }
	)
	view.SetLine(2, { Text = "Taking Boulder Bo's gem!", Share = 0.6, Color = roblox.Color3.fromRGB(94, 153, 62) })
	if out then
		local frame = ""
		for id, rect in others do
			frame ..= `<div style="position:absolute;left:{rect.X}px;top:{rect.Y}px;width:{rect.W}px;height:{rect.H}px;background:#0002;border-radius:10px;font:11px sans-serif">{id}</div>`
		end
		fs.writeFile(`{out}/{name}.html`, `<body style="margin:0;background:#8fca6c">{frame}{html(root)}`)
		local courses = {}
		for _, kind in BoardingConfig.Trained do
			local config = BoardingConfig.Kinds[kind]
			table.insert(courses, {
				Kind = kind,
				Name = config.Name,
				Text = config.Text,
				Have = 2,
				Cost = "2 weapons, 6 bread, 30 coins",
				Can = kind ~= "Climbers",
				Why = if kind == "Climbers" then "Needs 4 cloth." else nil,
			})
		end
		view.SetVisible(false)
		view.ShowBarracks(6, 12, courses)
		fs.writeFile(`{out}/{name}-barracks.html`, `<body style="margin:0;background:#8fca6c">{html(root)}`)
	end
end

print(if failures == 0 then "PASS  boarding_run" else `{failures} checks failed`)
process.exit(if failures == 0 then 0 else 1)
