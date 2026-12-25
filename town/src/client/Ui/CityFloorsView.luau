--!strict
-- The floors of a cave to choose from (CityFloors): keys at the side of the city view, and the golem cut open, where every
-- cave shows its floors. Draws only what it is told; CityBuildView holds it.

local Theme = require(script.Parent.Theme)
local CityFloors = require(script.Parent.CityFloors)
local CityLayout = require(script.Parent.CityLayout)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)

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

local STONE = Color3.fromRGB(190, 168, 134)
local ROCK = Color3.fromRGB(158, 136, 108)
local HOLLOW = Color3.fromRGB(66, 54, 46)
local WOOD = Color3.fromRGB(196, 138, 84)
local GRASS = Color3.fromRGB(112, 152, 78)
local GLOW = Color3.fromRGB(255, 196, 92)

local CityFloorsView = {}

local function colorOf(floor: Floor): Color3
	return if floor.Look == "Here"
		then Theme.Persimmon
		elseif floor.Look == "New" then (if floor.Can
			then Theme.Leaf:Lerp(Theme.Stone, 0.35)
			else Theme.Stone:Lerp(HOLLOW, 0.4))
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
			entry.Name.Text = `Floor {floor.Number}`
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
		Body: Frame, -- the stone around it
		Hollow: Frame,
		Name: TextLabel,
		Lock: TextLabel,
		Dot: Frame,
		Keys: { [string]: Kit.Key },
	}
	local golem = Kit.Box({ Name = "Golem", Size = UDim2.fromScale(1, 1), Visible = false, Parent = page })
	local trunk = Kit.new("Frame", { Name = "Trunk", BackgroundColor3 = ROCK, Parent = golem })
	Kit.Corner(trunk, 18)
	local eyes: { Frame } = {}
	for index = 1, 2 do
		local eye = Kit.new("Frame", { Name = `Eye{index}`, BackgroundColor3 = GLOW, ZIndex = 4, Parent = golem })
		Kit.Corner(eye, 5)
		eyes[index] = eye
	end
	local holes: { [string]: Hole } = {}
	local rooms: { Room } = {}
	local space: Rect? = nil

	local function newHole(id: string): Hole
		local body = Kit.new("Frame", { Name = `{id}Body`, BackgroundColor3 = ROCK, Parent = golem })
		Kit.Corner(body, 14)
		local hollow = Kit.new("Frame", { Name = id, BackgroundColor3 = HOLLOW, ZIndex = 2, Parent = golem })
		Kit.Corner(hollow, 11)
		local function label(name: string, size: number): TextLabel
			return Kit.Label({
				Name = name,
				Heading = name == "Name",
				TextSize = size,
				TextColor3 = Theme.OnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = true,
				LineHeight = 0.9,
				ZIndex = 5,
				Parent = hollow,
			})
		end
		local dot = Kit.new("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -6, 0, 6),
			Size = UDim2.fromOffset(16, 16),
			ZIndex = 8,
			Visible = false,
			Parent = hollow,
		})
		Kit.Corner(dot, 8)
		Kit.Icon("Alert", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(10, 10), Parent = dot })
		return { Body = body, Hollow = hollow, Name = label("Name", 13), Lock = label("Lock", 12), Dot = dot, Keys = {} }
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
		Layout.Place(trunk, cut.Trunk)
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
			local deck = cut.Decks[room.Id] == true
			Layout.Place(hole.Body, { X = spot.X - 4, Y = spot.Y - 4, W = spot.W + 8, H = spot.H + 8 })
			hole.Body.BackgroundColor3 = if deck then GRASS else ROCK
			Layout.Place(hole.Hollow, spot)
			hole.Hollow.BackgroundTransparency = if deck and room.Open then 1 else 0
			hole.Hollow.BackgroundColor3 = if deck then Theme.Stone else HOLLOW
			hole.Dot.Visible = room.Open and (room.Alert or room.Wanted)
			hole.Dot.BackgroundColor3 = if room.Alert then Theme.Berry else Theme.Persimmon
			local list: { Floor } = room.Floors or {}
			hole.Name.Visible = not room.Open or (cut.Stacked and not deck)
			hole.Name.Text = room.Name
			hole.Name.Position = UDim2.fromOffset(3, if room.Open then 1 else spot.H / 2 - 17)
			hole.Name.Size = UDim2.new(1, -6, 0, 16)
			hole.Lock.Visible = not room.Open
			hole.Lock.Text = `at {room.People} people`
			hole.Lock.Position = UDim2.fromOffset(2, spot.H / 2 + 1)
			hole.Lock.Size = UDim2.new(1, -4, 0, 14)
			local used: { [string]: boolean } = {}
			if room.Open then
				local spots = CityLayout.CutFloors(spot, math.max(1, #list), cut.Stacked and not deck)
				for index, floor in list do
					used[floor.Id] = true
					local key = hole.Keys[floor.Id]
					if key == nil then
						key = Kit.Key({
							Name = floor.Id,
							Text = "",
							TextSize = 14,
							Radius = 8,
							ZIndex = 3,
							Parent = hole.Hollow,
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
					key.SetText(
						if floor.Look == "New"
							then (if cut.Stacked then `+ Floor {floor.Number}` else "+")
							elseif deck then room.Name
							elseif cut.Stacked then (if #list > 1 then `Floor {floor.Number}` else "Go here")
							elseif floor.Number == 1 then room.Name
							else tostring(floor.Number)
					)
					key.SetColor(if floor.Look == "Open" and not deck then WOOD:Lerp(HOLLOW, 0.25) else colorOf(floor))
				end
			end
			for id, key in hole.Keys do
				key.Root.Visible = used[id] == true
			end
		end
		-- His eyes, over the cave in his head
		for index, eye in eyes do
			local skull = cut.Rooms.Skull
			eye.Visible = skull ~= nil and cut.Stacked
			if skull then
				Layout.Place(eye, {
					X = skull.X + (if index == 1 then 8 else skull.W - 24),
					Y = skull.Y + 4,
					W = 16,
					H = 10,
				})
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
