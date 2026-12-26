--!strict
-- The floors of a cave to choose from (CityFloors): keys at the side of the city view, and the golem himself, with a sign
-- on every part and its floors beside it. Draws only what it is told; CityBuildView holds it.

local Theme = require(script.Parent.Theme)
local CityFloors = require(script.Parent.CityFloors)
local CityLayout = require(script.Parent.CityLayout)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
local Skin = require(script.Parent.Skin)

type Rect = Layout.Rect
export type Floor = CityFloors.Floor
export type Room = {
	Id: string,
	Name: string,
	Open: boolean,
	People: number,
	Alert: boolean,
	Wanted: boolean,
	Floors: { Floor }?, -- from above
}
export type Actions = {
	Go: (grid: string) -> (),
	NewFloor: (grid: string) -> (),
}

local EDGE = 6 -- the wooden edge of the page
local DARK = Theme.Stone:Lerp(Theme.Shade, 0.5) -- wood in the shade: not open yet

local CityFloorsView = {}

local function colorOf(floor: Floor): Color3
	return if floor.Look == "Here"
		then Theme.Persimmon
		elseif floor.Look == "New" then (if floor.Can then Theme.Leaf:Lerp(Theme.Stone, 0.35) else DARK)
		else Theme.Stone
end

function CityFloorsView.new(root: Instance, page: Instance, actions: Actions)
	local view = {}

	-- At the side ------------------------------------------------------------------------------------------------------------

	type Side = { Key: Kit.Key, Mark: TextLabel, Name: TextLabel, Text: TextLabel, Floor: Floor }
	local side = Kit.Box({ Name = "Floors", ZIndex = 3, Visible = false, Parent = root })
	local keys: { Side } = {}
	local floors: { Floor } = {}
	local area: Rect? = nil
	local covered = false

	local function press(floor: Floor)
		if floor.Look == "New" then
			actions.NewFloor(floor.Id)
		elseif floor.Look == "Open" then
			actions.Go(floor.Id)
		end
	end

	local function arrange()
		local where = area
		side.Visible = where ~= nil and #floors > 1 and not covered
		if where == nil then
			return
		end
		Layout.Place(side, where)
		local spots = CityLayout.FloorSpots(where, #floors)
		local wide = where.W >= 100
		for index, entry in keys do
			local spot = spots[index]
			entry.Key.Root.Visible = spot ~= nil
			if spot then
				Layout.Place(entry.Key.Root, spot)
				entry.Mark.Size = UDim2.new(0, if wide then 34 else spot.W, 1, 0)
				entry.Name.Visible, entry.Text.Visible = wide, wide
				entry.Name.Size = UDim2.fromOffset(spot.W - 42, 16)
				local text = entry.Floor.Text
				local lines = Pieces.Width(text, 12) > spot.W - 42
				entry.Name.Position = UDim2.fromOffset(36, if lines then 2 else 7)
				entry.Text.Position = UDim2.fromOffset(36, if lines then 17 else 24)
				entry.Text.Size = UDim2.fromOffset(spot.W - 42, if lines then 28 else 14)
			end
		end
	end

	local function newKey(index: number): Side
		local entry: Side
		local key = Kit.Key({ Name = `Floor{index}`, Radius = 11, Parent = side }, function()
			press(entry.Floor)
		end)
		local function label(name: string, size: number, heading: boolean): TextLabel
			return Kit.Label({
				Name = name,
				Heading = heading,
				TextSize = size,
				TextColor3 = Theme.OnColor,
				TextWrapped = name == "Text",
				LineHeight = 0.9,
				Parent = key.Face,
			})
		end
		local mark = label("Mark", 20, true)
		mark.TextXAlignment = Enum.TextXAlignment.Center
		entry = {
			Key = key,
			Mark = mark,
			Name = label("Name", 14, true),
			Text = label("Text", 12, false),
			Floor = nil :: any,
		}
		return entry
	end

	-- `where` is nil in a layout without room for them, as outside.
	function view.Apply(where: Rect?)
		area = where
		arrange()
	end

	function view.SetFloors(list: { Floor })
		floors = list
		for index, floor in list do
			local entry = keys[index]
			if entry == nil then
				entry = newKey(index)
				keys[index] = entry
			end
			entry.Floor = floor
			entry.Mark.Text = if floor.Look == "New" then "+" else tostring(floor.Number)
			entry.Name.Text = `{floor.Name or "Floor"} {floor.Number}`
			entry.Text.Text = floor.Text
			entry.Key.SetColor(colorOf(floor))
			entry.Key.SetFocus(floor.Look == "Here")
		end
		arrange()
	end

	-- What lies over the view for a moment, such as the tiles on a small phone, takes their place.
	function view.SetCovered(by: Rect?)
		covered = by ~= nil and area ~= nil and CityLayout.Overlap(by, area)
		arrange()
	end

	-- The golem cut open -----------------------------------------------------------------------------------------------------

	type Hole = {
		Room: Frame,
		Plate: Frame, -- instead of its keys while it is closed
		Name: TextLabel,
		Lock: TextLabel,
		Dot: Frame,
		Keys: { [string]: Kit.Key },
	}
	local golem = Kit.Box({
		Name = "Golem",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = page,
	})
	-- On a narrow page he is larger than it: the edge of the page stays whole
	local window = Kit.Box({
		Name = "Window",
		Position = UDim2.fromOffset(EDGE, EDGE),
		Size = UDim2.new(1, -EDGE * 2, 1, -EDGE * 2),
		ClipsDescendants = true,
		Parent = golem,
	})
	local body = Kit.Box({ Name = "Body", Parent = window })
	if Skin.Has("Piece", "Body") then
		Skin.Back(body, "Body", 0)
	end
	local holes: { [string]: Hole } = {}
	local rooms: { Room } = {}
	local space: Rect? = nil

	local function newHole(id: string): Hole
		local room = Kit.Box({ Name = id, ZIndex = 2, Parent = golem })
		local plate =
			Kit.new("Frame", { Name = "Plate", BackgroundColor3 = DARK, Size = UDim2.fromScale(1, 1), Parent = room })
		Kit.Paint(plate)
		local function label(name: string, size: number, y: number): TextLabel
			return Kit.Label({
				Name = name,
				Heading = name == "Name",
				TextSize = size,
				TextColor3 = if name == "Name" then Theme.OnColor else Theme.TextSoft,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.new(0, 3, 0.5, y),
				Size = UDim2.new(1, -6, 0, 16),
				ZIndex = 5,
				Parent = plate,
			})
		end
		local dot = Kit.new("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -6, 0, 5),
			Size = UDim2.fromOffset(16, 16),
			ZIndex = 8,
			Visible = false,
			Parent = room,
		})
		Kit.Corner(dot, 8)
		Kit.Icon("Alert", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(10, 10), Parent = dot })
		return {
			Room = room,
			Plate = plate,
			Name = label("Name", 13, -17),
			Lock = label("Lock", 12, -1),
			Dot = dot,
			Keys = {},
		}
	end

	local function draw()
		local all = space
		golem.Visible = all ~= nil and #rooms > 0
		if all == nil or #rooms == 0 then
			return
		end
		local counts: { [string]: number } = {}
		for _, room in rooms do
			counts[room.Id] = if room.Open and room.Floors then math.max(1, #room.Floors) else 1
		end
		local cut = CityLayout.Cut({ X = 0, Y = 0, W = all.W, H = all.H }, counts)
		body.Visible = cut.Picture ~= nil
		if cut.Picture then
			local at = cut.Picture
			Layout.Place(body, { X = at.X - EDGE, Y = at.Y - EDGE, W = at.W, H = at.H })
		end
		for id, hole in holes do
			hole.Room.Visible = cut.Rooms[id] ~= nil -- packed rock can be taken off again
		end
		for _, room in rooms do
			local spot = cut.Rooms[room.Id]
			if spot == nil then
				continue
			end
			local hole = holes[room.Id]
			if hole == nil then
				hole = newHole(room.Id)
				holes[room.Id] = hole
			end
			Layout.Place(hole.Room, spot)
			hole.Plate.Visible = not room.Open
			hole.Name.Text = room.Name
			hole.Lock.Text = `at {room.People} people`
			hole.Dot.Visible = room.Open and (room.Alert or room.Wanted)
			hole.Dot.BackgroundColor3 = if room.Alert then Theme.Berry else Theme.Persimmon
			local list: { Floor } = room.Floors or {}
			if cut.Single[room.Id] and #list > 1 then
				list = { list[#list] }
			end
			local used: { [string]: boolean } = {}
			if room.Open then
				local spots = CityLayout.CutFloors(spot, math.max(1, #list), cut.Tall)
				for index, floor in list do
					used[floor.Id] = true
					local key = hole.Keys[floor.Id]
					if key == nil then
						key = Kit.Key({
							Name = floor.Id,
							Text = "",
							TextSize = 14,
							ZIndex = 3,
							Parent = hole.Room,
						}, function()
							for _, now in rooms do
								for _, entry in now.Floors or {} do
									if entry.Id == floor.Id then
										if entry.Look == "New" then
											actions.NewFloor(entry.Id)
										else
											actions.Go(entry.Id)
										end
										return
									end
								end
							end
						end)
						hole.Keys[floor.Id] = key
					end
					Layout.Place(key.Root, spots[index])
					-- The key with the name: a cave's own floor, and of shelves the one that is looked at
					local ground = index == #list
					if key.Label then
						key.Label.TextSize = if ground then 14 else 18
					end
					key.SetText(
						if floor.Look == "New" and not ground
							then "+"
							elseif ground then room.Name
							else tostring(floor.Number)
					)
					key.SetColor(colorOf(floor))
				end
			end
			for id, key in hole.Keys do
				key.Root.Visible = used[id] == true
			end
		end
	end

	-- `where` is the page's place; nil while the older map is shown instead of this one.
	function view.PlaceGolem(where: Rect?)
		space = where
		draw()
	end

	function view.SetRooms(list: { Room })
		rooms = list
		draw()
	end

	return view
end

return CityFloorsView
