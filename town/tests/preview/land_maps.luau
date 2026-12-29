-- A grown kingdom, drawn by hand with a few strokes of the brush: a castle with walls and a moat on the crown, fields on the
-- left shoulder, a market town on the right one, workshops on the back, and halls with floors in the caves.
--   Maps.State(Grid, CityConfig, Maps.Full, townId?) gives its KingdomState and what did not fit.
local Maps = {}

-- One grid being drawn. Columns from 1; rows of a deck from the front, rows of a cave from the bottom.
local Pen = {}
Pen.__index = Pen

function Pen:Put(column, row, letter)
	if self.Grid.Within(self.Id, column, row) then
		local cell = self.Grid.Cell(self.Id, column, row)
		if self.Start[cell] ~= "x" then
			self.Cells[cell] = letter
		end
	end
end

function Pen:Box(c1, r1, c2, r2, letter)
	for row = math.min(r1, r2), math.max(r1, r2) do
		for column = math.min(c1, c2), math.max(c1, c2) do
			self:Put(column, row, letter)
		end
	end
end

-- A hall with a floor as flat as a table and an arched ceiling
function Pen:Hall(c1, r1, c2, r2)
	for column = c1, c2 do
		local rim = math.min(column - c1, c2 - column)
		self:Box(column, r1, column, r2 - math.max(0, 2 - rim), "1")
	end
end

-- Through all corners, `wide` cells
function Pen:Line(letter, wide, points)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local steps = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]), 1)
		for step = 0, steps do
			local column = math.floor(a[1] + (b[1] - a[1]) * step / steps + 0.5)
			local row = math.floor(a[2] + (b[2] - a[2]) * step / steps + 0.5)
			self:Box(column, row, column + wide - 1, row + wide - 1, letter)
		end
	end
end

function Pen:Text()
	for cell = 1, #self.Cells do
		if self.Start[cell] == "x" or self.Grid.IsWay(self.Id, cell) or self.Grid.IsHeart(self.Id, cell) then
			self.Cells[cell] = self.Start[cell]
		end
	end
	return table.concat(self.Cells)
end

function Pen:Fits(kind, cell, turn)
	local grid = self.Grid
	if grid.Of(self.Id).Kind == "Deck" then
		self.State.Land[self.Id].Cells = self:Text()
		return grid.Fits(self.State, self.Id, kind, cell, turn)
	end
	local fit = self.Config[kind].Fit
	local cells = grid.Footprint(self.Id, kind, cell, 0)
	if #cells ~= fit.W * fit.H then
		return false, "over the edge"
	end
	local columns = grid.Of(self.Id).Columns
	for index, one in cells do
		if self.Cells[one] == "0" or self.Used[one] or grid.IsWay(self.Id, one) or grid.IsHeart(self.Id, one) then
			return false, "no room"
		end
		local hangs = self.Config[kind].Hangs
		if
			index <= fit.W
			and not hangs
			and self.Cells[one] ~= "2"
			and one > columns
			and self.Cells[one - columns] ~= "0"
		then
			return false, "nothing to stand on"
		end
		if hangs and self.Cells[one + columns] ~= "0" then
			return false, "nothing to hang from"
		end
	end
	return true
end

function Pen:Add(kind, column, row, turn, level)
	local cell = self.Grid.Cell(self.Id, column, row)
	local fits, why = self:Fits(kind, cell, turn or 0)
	if not fits then
		table.insert(self.Problems, `{self.Id} {kind} {column},{row}: {why}`)
		return false
	end
	local state = self.State
	local most = self.Config[kind].MaxLevel
	table.insert(state.Buildings, {
		Id = state.NextId,
		Kind = kind,
		Grid = self.Id,
		Plot = cell,
		Turn = turn or 0,
		Level = if most then math.min(level or 1 + state.NextId * 7 % 3, most) else 1,
		Health = 1,
		Progress = 1,
		Work = 1,
	})
	state.NextId += 1
	for _, one in self.Grid.Footprint(self.Id, kind, cell, turn or 0) do
		self.Used[one] = true
	end
	return true
end

-- Along the ground of a cave from a column on, each beside the last
function Pen:Row(column, row, kinds)
	for _, name in kinds do
		if type(name) == "number" then
			column += name
			continue
		end
		local wide = self.Config[name].Fit.W
		self:Add(name, column + wide // 2, row)
		column += wide
	end
end

-- A quarter: the kinds in turn, wherever they fit with their door at a road
function Pen:Quarter(c1, r1, c2, r2, kinds, most)
	local grid = self.Grid
	local cells = {}
	local index, placed = 1, 0
	for row = r1, r2 do
		for column = c1, c2 do
			if placed >= (most or 99) then
				return
			end
			for try = 0, 2 do
				local kind = kinds[(index - 1 + try) % #kinds + 1]
				local cell = grid.Cell(self.Id, column, row)
				if self.Used[cell] or self.Cells[cell] ~= "." then
					break
				end
				self.State.Land[self.Id].Cells = self:Text()
				local turn, good = 0, false
				for t = 0, 3 do
					local doors = 0
					for _, front in grid.Front(self.Id, kind, cell, t) do
						doors += if self.Cells[front] == "r" then 1 else 0
					end
					-- A quarter keeps to its terrace: houses that stand across a step are put there by name
					local level = grid.Foot == nil or grid.Foot(self.Id, kind, cell, t) == 0
					if doors > 0 and level and grid.Fits(self.State, self.Id, kind, cell, t) then
						turn, good = t, true
						break
					end
				end
				if good then
					self:Add(kind, column, row, turn)
					index += try + 1
					placed += 1
					table.insert(cells, cell)
					break
				end
			end
		end
	end
end

-- Small things on free ground that nobody needs
function Pen:Scatter(kinds, most)
	local grid = self.Grid
	local placed = 0
	for each = 1, #self.Cells do
		local cell = each * 101 % #self.Cells + 1
		if placed < most and self.Cells[cell] == "." and not self.Used[cell] then
			local kind = kinds[placed % #kinds + 1]
			if self:Fits(kind, cell, 0) then
				local column, row = grid.At(self.Id, cell)
				self:Add(kind, column, row, 0)
				placed += 1
			end
		end
	end
end

local HOMES = { "House", "House", "Tavern", "House", "Bakery", "House" }

Maps.Full = {
	Chest = function(p)
		-- The heart's cavern stays as it was born, with a way to either shoulder and one down
		p:Hall(1, 36, 13, 38)
		p:Box(11, 32, 13, 37, "1")
		p:Hall(28, 36, 40, 38)
		p:Box(28, 32, 30, 37, "1")
		p:Box(20, 36, 21, 40, "1")
		p:Box(20, 20, 21, 30, "1")
		-- The long hall
		p:Hall(6, 20, 36, 24)
		p:Row(8, 20, { "Market", "Tavern" })
		p:Row(24, 20, { "HeartForge", 1, "Toolsmith" })
		-- Homes on the left: three floors in one hall
		p:Hall(2, 7, 14, 17)
		p:Box(2, 11, 11, 11, "2")
		p:Box(4, 15, 14, 15, "2")
		p:Box(7, 17, 8, 20, "1")
		p:Row(2, 7, { "House", "House", "House", "Bookshelf" })
		p:Row(2, 11, { "House", "Bunk", "House" })
		-- Cellars in the middle
		p:Hall(17, 12, 27, 16)
		p:Box(20, 15, 21, 20, "1")
		p:Box(14, 12, 18, 13, "1")
		p:Row(17, 12, { "MushroomCellar", 1, "MushroomCellar" })
		-- Mines on the right, four floors deep
		p:Hall(30, 4, 39, 17)
		p:Box(30, 8, 36, 8, "2")
		p:Box(33, 12, 39, 12, "2")
		p:Box(27, 12, 31, 13, "1")
		p:Row(30, 4, { "CoalPit", "House" })
		p:Row(30, 8, { "ClayPit" })
		p:Row(34, 12, { "Quarry" })
		p:Box(34, 16, 35, 20, "1")
		-- The deep road to the legs
		p:Box(5, 1, 36, 2, "1")
		p:Box(15, 2, 16, 8, "1")
		p:Hall(17, 6, 27, 9)
		p:Box(14, 7, 18, 8, "1")
		p:Row(19, 6, { "Bathhouse", "DripWell" })
		p:Box(28, 4, 30, 5, "1")
		p:Box(28, 1, 29, 5, "1")
		p:Row(15, 29, { "GlowCaps" })
		p:Row(2, 36, { 1, "House", 1, "Statue" })
		p:Row(31, 36, { "House", 1, "GlowCaps" })
	end,
	LeftShoulder = function(p)
		-- Hill farms: lanes along the terraces, the old street over the top, and a brook from a pond near the summit that
		-- falls from terrace to terrace and over the rim at the back
		Maps.HillLanes(p, false)
		p:Box(16, 20, 17, 21, "w")
		p:Line("w", 1, { { 17, 21 }, { 17, 34 } })
		p:Add("Windmill", 14, 15, 1)
		p:Add("GrainFarm", 13, 21, 0)
		p:Quarter(1, 1, 30, 34, { "House", "GrainFarm", "House", "HerbGarden", "RainBarrel", "House", "Sheepfold" }, 24)
		p:Scatter({ "Tree", "Tree", "Fern", "Flowerbed" }, 12)
	end,
	RightShoulder = function(p)
		-- A market town: the square with its fountain on the summit, houses terrace by terrace below it
		Maps.HillLanes(p, true)
		p:Box(12, 15, 19, 21, "r")
		p:Box(15, 16, 17, 16, ".")
		p:Add("Fountain", 16, 16, 0)
		p:Quarter(10, 11, 21, 24, { "Market", "Tavern", "Storehouse", "WayfarersHall" }, 6)
		p:Quarter(1, 1, 30, 34, HOMES, 34)
		p:Scatter({ "Lantern", "Tree", "Flowerbed", "Bench", "Banner", "Tree" }, 20)
	end,
	LeftArm = function(p)
		p:Box(10, 1, 10, 14, "1")
		p:Hall(3, 8, 16, 12)
		p:Hall(2, 2, 16, 6)
		p:Row(5, 8, { "OreMine", 1, "House" })
		p:Row(3, 2, { "Quarry" })
		p:Row(11, 2, { "OreMine" })
	end,
	RightArm = function(p)
		p:Box(10, 5, 11, 14, "1")
		p:Hall(3, 9, 16, 12)
		p:Hall(3, 2, 15, 6)
		p:Row(4, 9, { "House", 5, "House" })
		p:Row(4, 2, { "OreMine", 1, "CoalPit" })
	end,
	Back = function(p)
		-- The stream falls from terrace to terrace between the hills, and goes round the last one
		p:Line("w", 2, { { 24, 1 }, { 24, 21 }, { 31, 21 }, { 31, 30 } })
		p:Line("r", 1, { { 2, 12 }, { 41, 12 } })
		p:Line("r", 1, { { 8, 4 }, { 8, 30 } })
		p:Line("r", 1, { { 8, 4 }, { 38, 4 }, { 38, 25 } })
		p:Line("r", 1, { { 22, 4 }, { 22, 12 } })
		p:Line("r", 1, { { 2, 25 }, { 41, 25 } })
		p:Quarter(1, 14, 42, 16, { "Brickworks", "Sawmill", "Toolsmith", "Weaver", "Brewery", "SoapMaker" }, 7)
		p:Quarter(1, 6, 42, 10, { "Bakery", "Cookhouse", "School", "Jeweller", "Armory", "EchoHall" }, 9)
		p:Quarter(1, 22, 42, 29, { "Springs", "House", "Sheepfold", "House", "HerbGarden" }, 14)
		p:Quarter(1, 1, 42, 20, { "House" }, 14)
		p:Scatter({ "Tree", "Fern", "Lantern", "Flowerbed" }, 18)
	end,
	LeftLeg = function(p)
		p:Box(10, 3, 11, 12, "1")
		p:Hall(2, 2, 17, 6)
		p:Row(3, 2, { "MushroomCellar", 3, "CoalPit" })
		p:Hall(3, 8, 9, 11)
		p:Row(4, 8, { "House" })
	end,
	RightLeg = function(p)
		p:Box(10, 3, 10, 12, "1")
		p:Hall(3, 2, 16, 5)
		p:Hall(11, 7, 17, 10)
		p:Row(4, 2, { "CoalPit", 1, "Quarry" })
		p:Row(13, 7, { "DripWell" })
	end,
	Skull = function(p)
		p:Box(12, 1, 12, 20, "1")
		p:Hall(3, 2, 20, 7)
		p:Hall(4, 11, 19, 17)
		p:Box(4, 14, 11, 14, "2")
		p:Row(4, 2, { "EchoHall", 4, "School" })
		p:Row(4, 11, { "House", "House" })
		p:Row(5, 14, { "House", "Bunk" })
		p:Row(14, 11, { "Jeweller" })
	end,
	Crown = function(p)
		-- The castle on the summit: the Keep within a wall on its brim, the moat round the summit's foot. A stream leaves
		-- the moat on either side, falls from terrace to terrace and over the rim. Streets along the two terraces below.
		p:Ring(12, 11, 24, 23, 1)
		p:Line("w", 1, { { 25, 10 }, { 34, 10 } })
		p:Line("w", 1, { { 11, 24 }, { 11, 33 } })
		p:Line("#", 1, { { 13, 12 }, { 23, 12 }, { 23, 22 }, { 13, 22 }, { 13, 12 } })
		p:Line("r", 1, { { 18, 21 }, { 18, 28 } })
		p:Line("r", 1, { { 7, 29 }, { 27, 29 } })
		p:Line("r", 1, { { 18, 28 }, { 18, 29 } })
		p:Line("r", 1, { { 8, 29 }, { 8, 25 }, { 6, 25 }, { 6, 14 } })
		p:Line("r", 1, { { 27, 29 }, { 27, 26 }, { 29, 26 }, { 29, 13 } })
		p:Line("r", 1, { { 13, 8 }, { 24, 8 } })
		p:Line("r", 1, { { 18, 9 }, { 18, 4 } })
		p:Line("r", 1, { { 10, 5 }, { 27, 5 } })
		p:Line("r", 1, { { 13, 26 }, { 23, 26 } })
		p:Add("Gatehouse", 18, 22, 2)
		p:Add("Keep", 18, 17, 0, 4)
		p:Quarter(8, 3, 28, 9, { "House", "Tavern", "House", "Jeweller" }, 9)
		p:Quarter(4, 12, 10, 28, { "House", "House", "Bakery" }, 6)
		p:Quarter(25, 11, 31, 28, { "House", "Armory", "House" }, 6)
		p:Quarter(6, 25, 29, 31, { "House", "Tavern", "House" }, 9)
		p:Scatter({ "Tree", "Banner", "Lantern", "Tree", "Statue" }, 12)
	end,
}

-- The lanes of a shoulder's mountain (GridConfig.Mountains): the street between the two ways over the summit, a lane on
-- each side of the lowest terrace and a ring on the second one. Stairs come by themselves where a road crosses a step.
function Maps.HillLanes(p, mirrored)
	local function m(column)
		return if mirrored then 31 - column else column
	end
	local function line(points)
		for _, point in points do
			point[1] = m(point[1])
		end
		p:Line("r", 1, points)
	end
	line({ { 2, 18 }, { 29, 18 } })
	line({ { 5, 8 }, { 5, 27 } })
	line({ { 27, 10 }, { 27, 26 } })
	line({ { 9, 10 }, { 9, 26 }, { 22, 26 }, { 22, 10 }, { 9, 10 } })
	line({ { 15, 6 }, { 15, 10 } })
	line({ { 15, 26 }, { 15, 30 } })
	line({ { 6, 6 }, { 24, 6 } })
	line({ { 6, 30 }, { 24, 30 } })
end

-- What a player paints with the water brush: only where Grid.CanPaint lets it
function Pen:Paint(c1, r1, c2, r2)
	local grid = self.Grid
	for row = math.min(r1, r2), math.max(r1, r2) do
		for column = math.min(c1, c2), math.max(c1, c2) do
			if grid.Within(self.Id, column, row) and not grid.OnHill(self.Id, grid.Cell(self.Id, column, row)) then
				self:Put(column, row, "w")
			end
		end
	end
end

-- A ring of water `wide` cells broad whose inner edge is the box
function Pen:Ring(c1, r1, c2, r2, wide)
	self:Paint(c1 - wide, r1 - wide, c2 + wide, r1 - 1)
	self:Paint(c1 - wide, r2 + 1, c2 + wide, r2 + wide)
	self:Paint(c1 - wide, r1, c1 - 1, r2)
	self:Paint(c2 + 1, r1, c2 + wide, r2)
end

-- Moats and streams `wide` cells broad, as a player lays them: round the foot of the summit on the Crown, with the Keep
-- and its walls on it, and over the mountains of the shoulders from rim to rim, falling from terrace to terrace
function Maps.Moat(wide)
	local more = wide - 1
	return {
		Chest = function() end,
		LeftShoulder = function(p)
			p:Paint(14, 1, 14 + more, 17)
			p:Paint(14, 17, 17 + more, 17 + more)
			p:Paint(17, 17, 17 + more, 34)
			p:Line("r", 1, { { 16, 18 }, { 25, 18 } }) -- a bridge
		end,
		RightShoulder = function(p)
			for step = 0, 3 do
				p:Paint(18 - step, 1 + step, 18 - step + more, 2 + step + more)
			end
			p:Paint(15, 5, 15 + more, 17)
			p:Paint(15, 17, 30, 17 + more)
		end,
		Crown = function(p)
			-- Round the summit's foot, on the second terrace
			p:Ring(12, 11, 24, 23, wide)
			p:Line("#", 1, { { 13, 12 }, { 23, 12 }, { 23, 22 }, { 13, 22 }, { 13, 12 } })
			p:Line("r", 1, { { 18, 21 }, { 18, 28 } })
			p:Add("Gatehouse", 18, 22, 2)
			p:Add("Keep", 18, 17, 0, 4)
		end,
	}
end

-- The day it was born, with the shoulder still empty
Maps.Empty = {
	Chest = function(p)
		p:Row(15, 29, { "GlowCaps" })
	end,
	LeftShoulder = function() end,
}

-- A whole kingdom's state. `land` is a table like Maps.Full; grids that are left out are not open yet.
function Maps.State(Grid, CityConfig, land, townId)
	local state = {
		Version = 2,
		TownId = townId or 7,
		Name = "Test",
		Land = Grid.NewLand(),
		Open = {},
		Buildings = {},
		Tier = 3,
		Golem = "Fieldstone",
		Goods = {},
		Mood = 1,
		Flood = 0,
		NextId = 1,
		People = {},
		Culture = {},
		Expeditions = {},
		Marks = {},
		DigRate = 1,
	}
	local problems = {}
	for id in land do
		state.Open[id] = true
	end
	local order = {}
	for id in land do
		table.insert(order, id)
	end
	table.sort(order, function(a, b)
		return Grid.Of(a).Order < Grid.Of(b).Order
	end)
	for _, id in order do
		local start = string.split(Grid.Start(id), "")
		local pen = setmetatable({
			Id = id,
			Grid = Grid,
			Config = CityConfig,
			State = state,
			Start = start,
			Cells = table.clone(start),
			Used = {},
			Problems = problems,
		}, Pen)
		land[id](pen)
		state.Land[id].Cells = pen:Text()
	end
	return state, problems
end

-- Cells to be dug, for pictures: a new room beside the long hall and a shaft
function Maps.Mark(Grid, state)
	local marks = {}
	local function box(c1, r1, c2, r2)
		for row = r1, r2 do
			for column = c1, c2 do
				local cell = Grid.Cell("Chest", column, row)
				if string.sub(state.Land.Chest.Cells, cell, cell) == "0" then
					table.insert(marks, cell)
				end
			end
		end
	end
	box(8, 25, 9, 25)
	box(4, 26, 13, 29)
	box(37, 21, 39, 23)
	state.Marks = { Chest = marks }
	state.DigRate = 1.5
	state.Digging = { Grid = "Chest", Cell = Grid.Cell("Chest", 37, 21), Share = 0.6 }
end

return Maps
