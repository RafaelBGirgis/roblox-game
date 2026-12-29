--!strict
-- The map of a war (WAR.md): the painted land with kingdoms, squads and golems on it. A tap on it is an order for the squads
-- that are chosen. It shows what it is told and reports taps; ModeController knows the war.
local War = script.Parent
local Client = War.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local MapLayout = require(Client.Ui.MapLayout)
local Skin = require(Client.Ui.Skin)
local Theme = require(Client.Ui.Theme)
local WarIcons = require(War.WarIcons)
local WarLayout = require(War.WarLayout)
local WarScreen = require(War.WarScreen)

-- X and Z in the world
export type Dot =
	{ Key: string, X: number, Z: number, Color: Color3, Look: "Squad" | "Body" | "Mine", Chosen: boolean? }
export type Sign = {
	Key: string,
	X: number,
	Z: number,
	Color: Color3,
	Icon: string,
	Text: string?,
	Share: number?,
	Over: boolean?,
	Shift: number?, -- pixels to the side, beside another sign; its words are above it then
	Note: string?, -- a second line under it
	NoteColor: Color3?,
}
export type Line = { AX: number, AZ: number, BX: number, BZ: number, Color: Color3 }
export type Actions = {
	Close: () -> (),
	Tap: (x: number, z: number, reach: number) -> (), -- `reach`: studs under a thumb
	All: () -> (),
	Squad: (id: number) -> (),
	Follow: () -> (),
}

local THUMB = 22 -- pixels

local WarMap = {}

-- The painted land and what is on it, on a button of any size
function WarMap.Face(map: TextButton)
	local view = {}
	local function layer(name: string, order: number): Frame
		return Kit.Box({ Name = name, Size = UDim2.fromScale(1, 1), ZIndex = order, Parent = map })
	end
	local land, lineLayer, signLayer, dotLayer =
		layer("Land", 1), layer("Lines", 2), layer("Signs", 3), layer("Dots", 4)
	local painted = false
	function view.Paint()
		if painted then
			return
		end
		painted = true
		if Skin.HasWorld() then
			local picture: ImageLabel = Kit.new("ImageLabel", {
				Name = "World",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Parent = land,
			})
			Skin.Show(picture, "World", "World")
			picture.ScaleType = Enum.ScaleType.Stretch
			map.BackgroundColor3 = Theme.Paper
			return
		end
		-- Without pictures: the land in coloured tiles, a little at a time
		local MAP = (require(game:GetService("ReplicatedStorage").Shared.Config.TravelConfig) :: any).Map
		task.spawn(function()
			local from = os.clock()
			local tiles = MapLayout.Tiles(function()
				if os.clock() - from > 0.004 then
					task.wait()
					from = os.clock()
				end
			end)
			for index, tile in tiles do
				Kit.new("Frame", {
					Name = "Tile",
					BackgroundColor3 = MAP.Colors[tile.Ground],
					Position = UDim2.fromScale(tile.X / MAP.Columns, tile.Y / MAP.Rows),
					Size = UDim2.new(tile.W / MAP.Columns, 1, tile.H / MAP.Rows, 1),
					Parent = land,
				})
				if index % 60 == 0 then
					task.wait()
				end
			end
		end)
	end

	type MadeSign = { Root: Frame, Back: Frame, Text: TextLabel, Note: TextLabel, Icon: string }
	local signs: { [string]: MadeSign } = {}
	local dots: { [string]: Frame } = {}
	local lines: { Frame } = {}
	local size = { W = 1, H = 1 }
	function view.SetSize(w: number, h: number)
		size = { W = w, H = h }
	end

	local function sweep<T>(all: { [string]: T }, seen: { [string]: boolean }, rootOf: (one: T) -> Instance)
		for key, one in all do
			if not seen[key] then
				rootOf(one):Destroy()
				all[key] = nil
			end
		end
	end

	function view.SetSigns(list: { Sign })
		local seen: { [string]: boolean } = {}
		for _, sign in list do
			seen[sign.Key] = true
			local x, y = MapLayout.At(sign.X, sign.Z)
			local one = signs[sign.Key]
			if one == nil then
				local holder = Kit.Box({
					Name = "Sign",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(34, 34),
					ZIndex = if sign.Over then 2 else 1,
					Parent = signLayer,
				})
				local back: Frame = Kit.new("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), Parent = holder })
				Kit.Corner(back, 17)
				Kit.Stroke(back, Theme.Shade, 2)
				local picture = Kit.Box({
					Name = "Icon",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.7, 0.7),
					Parent = back,
				})
				WarIcons.Draw(picture, sign.Icon)
				local text = Kit.Label({
					Name = "Text",
					TextSize = 12,
					TextColor3 = Theme.OnColor,
					TextXAlignment = Enum.TextXAlignment.Center,
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 1, 0),
					Size = UDim2.fromOffset(96, 14),
					Parent = holder,
				})
				Kit.Outline(text, 1.5)
				local note = Kit.Label({
					Name = "Note",
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Center,
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 1, 13),
					Size = UDim2.fromOffset(96, 14),
					Visible = false,
					Parent = holder,
				})
				Kit.Outline(note, 1.5)
				local new: MadeSign = { Root = holder, Back = back, Text = text, Note = note, Icon = sign.Icon }
				signs[sign.Key], one = new, new
			end
			local now = one :: MadeSign
			now.Root.Position = UDim2.new(x, sign.Shift or 0, y, 0)
			now.Text.Position = if sign.Shift then UDim2.new(0.5, 0, 0, -14) else UDim2.new(0.5, 0, 1, 0)
			now.Back.BackgroundColor3 = sign.Color
			now.Text.Text = if sign.Share and sign.Share > 0 then `{math.floor(sign.Share * 100)}%` else sign.Text or ""
			now.Note.Visible = sign.Note ~= nil
			now.Note.Text = sign.Note or ""
			now.Note.TextColor3 = sign.NoteColor or Theme.OnColor
		end
		sweep(signs, seen, function(one: MadeSign): Instance
			return one.Root
		end)
	end

	function view.SetDots(list: { Dot })
		local seen: { [string]: boolean } = {}
		for _, dot in list do
			seen[dot.Key] = true
			local x, y = MapLayout.At(dot.X, dot.Z)
			local one: Frame? = dots[dot.Key]
			if not one then
				local wide = if dot.Look == "Squad" then 13 else 22
				local new: Frame = Kit.new("Frame", {
					Name = "Dot",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(wide, wide),
					ZIndex = if dot.Look == "Squad" then 1 else 2,
					Parent = dotLayer,
				})
				Kit.Corner(new, if dot.Look == "Squad" then 3 else 11)
				Kit.Stroke(new, Theme.Shade, 1.5)
				if dot.Look ~= "Squad" then
					WarIcons.Draw(
						Kit.Box({
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = UDim2.fromScale(0.8, 0.8),
							Parent = new,
						}),
						"Golem"
					)
				end
				dots[dot.Key], one = new, new
			end
			local now = one :: Frame
			now.Position = UDim2.fromScale(x, y)
			now.BackgroundColor3 = dot.Color
			local edge = now:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = if dot.Chosen then Theme.OnColor else Theme.Shade
				edge.Thickness = if dot.Chosen then 2.5 else 1.5
			end
		end
		sweep(dots, seen, function(one: Frame): Instance
			return one
		end)
	end

	-- Where the squads are going
	function view.SetLines(list: { Line })
		for index, line in list do
			local one = lines[index]
			if not one then
				one = Kit.new("Frame", {
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 0.25,
					Parent = lineLayer,
				}) :: Frame
				lines[index] = one
			end
			local ax, ay = MapLayout.At(line.AX, line.AZ)
			local bx, by = MapLayout.At(line.BX, line.BZ)
			local dx, dy = (bx - ax) * size.W, (by - ay) * size.H
			one.BackgroundColor3 = line.Color
			one.Position = UDim2.fromScale((ax + bx) / 2, (ay + by) / 2)
			one.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
			one.Rotation = math.deg(math.atan2(dy, dx))
			one.Visible = true
		end
		for index = #list + 1, #lines do
			lines[index].Visible = false
		end
	end
	return view
end

function WarMap.new(root: Frame, actions: Actions)
	local view = {}
	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	Kit.Dim(shade, 0.45)
	local panel = Kit.Panel({ Name = "Panel", Carved = true, Active = true, Parent = shade })
	shade.Activated:Connect(function(input: InputObject)
		-- A click between two rows reaches the shade as well: only one beside the panel closes it
		if input then
			local at = Vector2.new(input.Position.X, input.Position.Y) - panel.AbsolutePosition
			local size = panel.AbsoluteSize
			if at.X >= 0 and at.Y >= 0 and at.X <= size.X and at.Y <= size.Y then
				return
			end
		end
		actions.Close()
	end)
	local title = Kit.Label({ Name = "Title", Heading = "Title", Text = "Map", TextSize = 24, Parent = panel })
	local close =
		Kit.Key({ Name = "Close", Icon = "Close", IconSize = 18, Color = Theme.Stone, Parent = panel }, actions.Close)
	local map: TextButton = Kit.new("TextButton", {
		Name = "Map",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ClipsDescendants = true,
		BackgroundColor3 = Theme.Sky,
		Parent = panel,
	})
	Kit.Corner(map)
	map.Activated:Connect(function(input: InputObject)
		local size = map.AbsoluteSize
		if input and size.X > 0 and size.Y > 0 then
			local at = Vector2.new(input.Position.X, input.Position.Y) - map.AbsolutePosition
			local x, z = MapLayout.World(at.X / size.X, at.Y / size.Y)
			local ax = MapLayout.World((at.X + THUMB) / size.X, at.Y / size.Y)
			actions.Tap(x, z, math.abs(ax - x))
		end
	end)
	local face = WarMap.Face(map)
	view.SetSigns, view.SetDots, view.SetLines = face.SetSigns, face.SetDots, face.SetLines
	local bar = WarScreen.Bar(panel, actions.All, actions.Squad)
	local follow = Kit.Key(
		{ Name = "MapFollow", Text = "With me", TextSize = 15, Color = Theme.Leaf, Parent = panel },
		actions.Follow
	)

	view.SetSquads = bar.Set

	function view.SetOpen(open: boolean)
		if open then
			face.Paint()
		end
		shade.Visible = open
	end

	function view.Apply(w: number, h: number)
		if w <= 0 then
			return
		end
		local now = WarLayout.Map(w, h, MapLayout.Ratio)
		local function put(thing: GuiObject, at: { X: number, Y: number, W: number, H: number })
			thing.Position, thing.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(at.W, at.H)
		end
		put(panel, now.Panel)
		put(map, now.Map)
		put(title, now.Title)
		put(close.Root, now.Close)
		put(follow.Root, now.Orders)
		bar.Apply(now.Bar, if w > h then 56 else 50, 50, w > h)
		face.SetSize(now.Map.W, now.Map.H)
	end
	return view
end

return WarMap
