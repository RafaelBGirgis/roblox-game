--!strict
-- Draws the kingdoms on their golems: the rock and ground of the ten grids, roads, water, walls and all buildings.
--
--     CityRenderer.Start(folder)                     once; everything it makes goes into `folder`
--     CityRenderer.SetState(host, state)             the whole KingdomState of the golem `host`
--     CityRenderer.Patch(host, patch)                what changed (Shared/KingdomPatch): only that is drawn anew
--     CityRenderer.Guess(host, grid, cells, tool)    show a stroke at once, before the server has answered
--     CityRenderer.SetFocus(grid?)                   where the player builds: only this grid is drawn in full
--     CityRenderer.SetView("Foot" | "Above")         behind the hero, or over the city (as long as nobody says so: over it)
--
-- Floors above each other (STOREYS.md): on foot all of them are there. From above the one in focus is bright, those under it
-- are dimmed by one dark pane right below it, those over it are gone, and the rock goes up to its ceiling. Nothing that is
-- dimmed is changed, so all is as it was when the pane goes.
--
-- All parts live on this client, outside the character, welded to the body and without mass. What the camera cannot see is
-- not in the world. The parts of a golem never exceed the numbers in Config/LandStyle: Detail shares them out, and
-- whatever is built is counted. Nothing is built twice: land is changed part by part (Kit.Redraw), a building is
-- replaced only when its own look changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local CavernStyle = require(Shared.Config.CavernStyle)
local CityConfig = require(Shared.Config.CityConfig)
local CityStyle = require(Shared.Config.CityStyle)
local Golem = require(Shared.Golem)
local GolemMass = require(Shared.GolemMass)
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local Carve = require(Shared.Carve)
local GridConfig = require(Shared.Config.GridConfig)
local LinkConfig = require(Shared.Config.LinkConfig)
local Inside = require(Shared.Inside)
local KingdomTypes = require(Shared.KingdomTypes)
local LandStyle = require(Shared.Config.LandStyle)
local StoreyConfig = require(Shared.Config.StoreyConfig)
local StoreyStyle = require(Shared.Config.StoreyStyle)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)

local City = script.Parent
local CaveLand = require(City.CaveLand)
local CavernLand = require(City.CavernLand)
local CavernLines = require(City.CavernLines)
local ChestMouth = require(City.ChestMouth)
local InnerLand = require(City.InnerLand)
local InnerLife = require(City.InnerLife)
local DeckLand = require(City.DeckLand)
local Mountain = require(City.Mountain)
local StoreyLand = require(City.StoreyLand)
local Detail = require(City.Detail)
local Land = require(City.Land)
local LandParts = require(City.LandParts)
local Links = require(City.Links)
local Models = require(City.Models)
local Shade = require(City.Models.Shade)
local Crumble = require(City.Parent.Town.Crumble)
local Kit = require(City.Parent.Town.Kit)

type GridId = GridConfig.GridId
type KingdomState = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type QualityName = LandStyle.QualityName

-- One part of a building with where it belongs, so that a growing body can take it along
type Bit = { Part: BasePart, Weld: Weld?, Size: Vector3, C0: CFrame, C1: CFrame }
type Mover = { Weld: Weld, C0: CFrame, Axis: Vector3, Sways: boolean, Phase: number }
type Placed = {
	Model: Model,
	Root: BasePart,
	Weld: Weld,
	Bits: { Bit },
	Offset: CFrame, -- from the model's place to its root, in studs at BuiltAt
	BuiltAt: number, -- the scale it was built for
	Shown: number, -- the scale it has now
	Movers: { Mover },
	Windows: { BasePart },
	Glows: BasePart?, -- something that shines, for a light
	Night: boolean,
	Count: number, -- parts in the world
	Tilt: CFrame,
	Health: number,
	-- What it looks like. It is built again only when one of these changes.
	Look: string,
	Detail: Detail.Name,
	Grid: GridId,
	Kind: string,
	Plot: number,
	Turn: number,
	Away: boolean, -- out of the world until its grid is seen again
}
-- A picture of land that is being thought up, a slice per frame
type Job = { Thread: thread, Sketch: Kit.Sketch, View: Land.View, Look: string, Level: number }
type LandDrawn = {
	View: Land.View?, -- what its picture was drawn from
	Handle: Kit.Handle,
	Level: number,
	Look: string, -- everything its picture depends on
	DrawnAt: number,
	Away: boolean, -- out of the world until reconcile brings it back
	Change: LandParts.Change?, -- what is still to be done
	Flood: Kit.Handle?,
	FloodLook: string?,
	Glows: { [string]: CavernLand.Glow }?, -- the real lights of a cavern
}
type Guess = { Tool: string, Until: number }
type MarkGuess = { On: boolean, Until: number }
-- The chalk on the rock of one grid, and the cell that is being dug
type Marked = { Handle: Kit.Handle, Stale: boolean, DrawnAt: number }
-- The levels of a cavern's ceiling on its floor, while somebody asks for them (CavernLand.ShowCeilings)
type Tinted = { Handle: Kit.Handle, Grid: GridId, Look: string }
-- What the view from above needs of floors above each other: the pane under the one in focus, and the feet of stairs that go
-- on to a floor which is not shown
type Overlay = { Handle: Kit.Handle, Look: string }
type Dug = { Handle: Kit.Handle, Grid: GridId, Cell: number, Step: number, Spot: string }
type Town = {
	Id: number,
	Host: Model,
	Mine: boolean,
	State: KingdomState,
	Folder: Folder,
	Scale: number,
	Lands: { [GridId]: LandDrawn },
	Jobs: { [GridId]: Job },
	Memos: { [GridId]: { Key: string, Memo: Land.Memo } },
	Marked: { [GridId]: Marked },
	MarkGuesses: { [GridId]: { [number]: MarkGuess } },
	MarksAt: number, -- when the chalk was looked at last
	ScaledAt: number, -- when it was last fitted to the body's size
	Resize: boolean, -- houses still have the size from before
	Fits: { GridId }, -- grids that still have the size and the houses' places from before the golem grew
	Remark: boolean, -- the marks may look different
	Dug: Dug?,
	Tinted: Tinted?,
	Overlays: { [string]: Overlay },
	Rocks: { [GridId]: Carve.Land },
	DiggingAt: number, -- when the share of the cell was told
	Placed: { [number]: Placed },
	Pops: { [number]: number }, -- buildings that spring into place, and since when
	Spots: { [GridId]: string }, -- which buildings stand on a grid, for the look of its land; nil: read again
	Taken: { [GridId]: { [number]: string } },
	Stands: { [GridId]: { Land.Stand } }, -- goes with Spots
	Links: Links.Set,
	Costs: { [GridId]: { [number]: number } }, -- parts of its land by level, as last counted
	Guesses: { [GridId]: { [number]: Guess } },
	Seen: { [GridId]: boolean },
	OutSince: { [GridId]: number }, -- when it left the picture
	DoorShutAt: number?,
	InsideAt: number?, -- when the player was last in the inside view
	Near: boolean,
	Plan: Detail.Plan?,
	Replan: boolean,
	Sculpted: boolean, -- the shell its land was last drawn for
	Squeeze: number, -- lowered when a plan turned out too dear
	Relaxed: boolean, -- and tried in full once more, now that everything has been built and its cost is known
	Parts: number, -- in the world now
	Stuck: boolean, -- land waits for room that nobody makes
	Dirty: boolean,
	Restock: boolean, -- some building may look different; otherwise only land has changed
	Lights: { [BasePart]: PointLight },
	Relight: boolean,
	Movers: { Mover },
	Remove: boolean, -- the movers have to be gathered again
	MovedAt: number,
	Turned: number, -- what spins has turned so far; faster on the run
}

local CityRenderer = {}

local CELL = GridConfig.Cell
local CAVERN_LOOKS = 14 -- between the top of a cavern's rock and its floor
local CAVE_LOOKS = 12 -- between the face of the rock and the middle of a room, for picking
local ORDER: { GridId } = {}
for id in GridConfig.Grids do
	table.insert(ORDER, id)
end
table.sort(ORDER, function(a: GridId, b: GridId): boolean
	return GridConfig.Grids[a].Order < GridConfig.Grids[b].Order
end)

local GUESSED: { [string]: string } = { Fill = "0", Floor = "2", Road = "r", Water = "w", Wall = "#", Clear = "." }
local LANTERNS: { [string]: boolean } =
	{ CaveLamp = true, Lantern = true, HeartForge = true, GlowCaps = true, Keep = true }
local LOOK_SECONDS = 0.1

local root: Instance? = nil
local towns: { [number]: Town } = {}
local quality: QualityName = "Medium"
local focus: GridId? = nil
local budget = 0
local lookAt = 0
-- How many parts a model has by its detail, for every kind, level and place; learnt while building
local modelCosts: { [string]: { [number]: { [string]: number } } } = {}
local GUESS_COST: { [string]: number } = { Full = 16, Simple = 5, Block = 2, Speck = 1, None = 0 }
local LAND_COST: { [string]: { [number]: number } } = {
	Cave = { [0] = 14, [1] = 16, [2] = 45, [3] = 75, [4] = 110 },
	Deck = { [0] = 10, [1] = 25, [2] = 85, [3] = 115, [4] = 250 },
	Mountain = { [0] = 20, [1] = 90, [2] = 150, [3] = 230, [4] = 350 },
	Cavern = { [0] = 12, [1] = 100, [2] = 140, [3] = 270, [4] = 330 },
	Storey = { [0] = 8, [1] = 35, [2] = 65, [3] = 105, [4] = 130 },
	Shelf = { [0] = 10, [1] = 45, [2] = 80, [3] = 125, [4] = 180 },
}
local MOUTH = LandStyle.ChestMouth.Cost
local MOUTH_COST: { [number]: number } = { [0] = MOUTH, [1] = MOUTH, [2] = MOUTH, [3] = MOUTH, [4] = MOUTH }

local function clock(): number
	return os.clock()
end

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

-- The stage a hero walks on (client/Inside/Stage)
local function isStage(host: Instance): boolean
	return host:GetAttribute("Stage") == true
end

-- A cavern on a golem's body: it is not there. Of the chest's a lit hollow is drawn (ChestMouth), of the others and of all
-- storeys nothing, and of neither its buildings, people or marks.
local function isMouth(host: Instance, id: GridId): boolean
	return Inside.IsStaged(id) and not isStage(host)
end

-- Whether a grid is there for the eye while the player looks at `work` on the stage. The floors of the caverns lie side by
-- side under the decks: from one of them only that one is to be seen, and from a deck only decks. With a cavern go its
-- storeys: all of them on foot, from above none that is higher than the one that is looked at.
local function isWith(id: GridId, work: GridId): boolean
	if not Inside.IsStaged(work) then
		return not Inside.IsStaged(id)
	end
	return id == work
		or (
			Grid.Storeys(id) == Grid.Storeys(work)
			and (CavernLand.View() == "Foot" or Grid.HighOf(id) < Grid.HighOf(work))
		)
end

-- The body part that carries a grid, and where the R15 part would be from its centre (body units). Rivals have one part
-- for a whole limb.
local function carrierOf(host: Model, id: GridId): (BasePart?, CFrame)
	local name = GridConfig.Grids[id].BodyPart
	if Inside.IsStaged(id) then
		if isStage(host) then
			name = Inside.Carrier(id)
		elseif id ~= ChestMouth.Id then
			return nil, CFrame.identity
		end
	end
	local part = host:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		return part, CFrame.identity
	end
	local side = if string.sub(name, 1, 4) == "Left" then "Left" else "Right"
	local limb = if string.find(name, "Arm")
		then side .. "Arm"
		elseif string.find(name, "Leg") then side .. "Leg"
		else nil
	local whole = if limb then host:FindFirstChild(limb) else nil
	if limb and whole and whole:IsA("BasePart") then
		return whole, Golem.InLimb(limb, name)
	end
	return nil, CFrame.identity
end

local function townOf(host: Instance): Town?
	for _, town in towns do
		if town.Host == host then
			return town
		end
	end
	return nil
end

-- Taking down --------------------------------------------------------------------------------------------------------

local function dropTint(town: Town)
	local tinted = town.Tinted
	if tinted then
		Kit.Destroy(tinted.Handle)
		town.Tinted = nil
	end
end

local function dropOverlays(town: Town)
	for name, overlay in town.Overlays do
		Kit.Destroy(overlay.Handle)
		town.Overlays[name] = nil
	end
end

local function dropMarks(town: Town, id: GridId)
	if town.Tinted and town.Tinted.Grid == id then
		dropTint(town)
	end
	local marked = town.Marked[id]
	if marked then
		Kit.Destroy(marked.Handle)
		town.Marked[id] = nil
	end
	local dug = town.Dug
	if dug and dug.Grid == id then
		Kit.Destroy(dug.Handle)
		town.Dug = nil
	end
	town.Remark = true
end

local function dropLand(town: Town, id: GridId)
	town.Jobs[id] = nil
	town.Memos[id] = nil
	dropMarks(town, id)
	local land = town.Lands[id]
	if land then
		InnerLife.Drop(land.Handle)
		Kit.Destroy(land.Handle)
		if land.Flood then
			Kit.Destroy(land.Flood)
		end
		town.Lands[id] = nil
	end
end

local function dropBuilding(town: Town, id: number)
	local placed = town.Placed[id]
	if placed then
		-- Bits of a house under construction are not in the model yet
		for _, bit in placed.Bits do
			bit.Part:Destroy()
		end
		placed.Model:Destroy()
		town.Placed[id] = nil
		town.Relight, town.Remove = true, true
	end
end

local function clear(town: Town)
	for id in GridConfig.Grids do
		dropLand(town, id)
	end
	for id in town.Placed do
		dropBuilding(town, id)
	end
	dropOverlays(town)
	Links.Clear(town.Links)
	town.Lights = {}
	town.Movers = {}
	town.Parts = 0
	town.Dirty, town.Replan, town.Relight, town.Restock = true, true, true, true
end

local function landParts(town: Town, id: GridId): number
	local land = town.Lands[id]
	if land == nil or land.Away then
		return 0
	end
	return #land.Handle.Items + InnerLife.Count(land.Handle) + (if land.Flood then #land.Flood.Items else 0)
end

local function markParts(town: Town): number
	local total = 0
	for id, marked in town.Marked do
		total += if town.Seen[id] then #marked.Handle.Items else 0
	end
	for _, overlay in town.Overlays do
		total += #overlay.Handle.Items
	end
	local dug = town.Dug
	return total + (if dug and town.Seen[dug.Grid] then #dug.Handle.Items else 0)
end

local function countParts(town: Town): number
	local total = markParts(town) + Links.Count(town.Links)
	for id in town.Lands do
		if town.Seen[id] then
			total += landParts(town, id)
		end
	end
	for _, placed in town.Placed do
		if not placed.Away then
			total += placed.Count
		end
	end
	return total
end

-- Land ---------------------------------------------------------------------------------------------------------------

-- A grid's cells as this player should see them: what the server says, with the strokes of a moment ago.
local function cellsOf(town: Town, id: GridId): string
	local land = town.State.Land[id]
	local cells = if land and Grid.Valid(id, land.Cells) then land.Cells else Grid.Start(id)
	local guesses = town.Guesses[id]
	if guesses then
		local now = clock()
		for cell, guess in guesses do
			if now > guess.Until or string.sub(cells, cell, cell) == guess.Tool then
				guesses[cell] = nil
			else
				cells = Grid.Set(cells, cell, guess.Tool)
			end
		end
		if next(guesses) == nil then
			town.Guesses[id] = nil
		end
	end
	return cells
end

local function readSpots(town: Town, id: GridId): string
	local spots = town.Spots[id]
	if spots == nil then
		local taken: { [number]: string } = {}
		local list: { string } = {}
		-- The ground each building of a deck covers, for the stone base under it on a slope
		local stands: { Land.Stand }? = if GridConfig.Grids[id].Kind == "Deck" then {} else nil
		for _, building in town.State.Buildings do
			if building.Grid == id and CityConfig[building.Kind] then
				local stand = { C1 = math.huge, C2 = 0, R1 = math.huge, R2 = 0, Plot = building.Plot }
				for _, cell in Grid.Footprint(id, building.Kind, building.Plot, building.Turn) do
					taken[cell] = building.Kind
					if stands then
						local column, row = Grid.At(id, cell)
						stand.C1, stand.C2 = math.min(stand.C1, column), math.max(stand.C2, column)
						stand.R1, stand.R2 = math.min(stand.R1, row), math.max(stand.R2, row)
					end
				end
				if stands then
					table.insert(stands, stand)
				end
				table.insert(list, `{building.Kind}{building.Plot}.{building.Turn}`)
			end
		end
		spots = table.concat(list, ",")
		town.Spots[id], town.Taken[id], town.Stands[id] = spots, taken, stands
	end
	return spots
end

local NOBODY: { [number]: string } = {}

-- Whether the golem's shell is a sculpture: it brings its own rock under the decks (DeckLand)
local function sculpted(town: Town): boolean
	local shell = town.Host:FindFirstChild(Golem.Folder)
	return shell ~= nil and shell:GetAttribute(Golem.Sculpted) == true
end

-- A cavern's nooks with their ceilings (CARVING.md), as this player should see them. It is asked for often and changes
-- seldom, so the last answer is kept.
local function rockOf(town: Town, id: GridId): string?
	local land = town.State.Land[id]
	if land == nil or not Carve.Is(id) then
		return nil
	end
	local cells = cellsOf(town, id)
	local known = town.Rocks[id]
	if known == nil or known.Cells ~= cells or known.Rock ~= land.Rock then
		known = { Cells = cells, Found = "", Rock = land.Rock }
		town.Rocks[id] = known
	end
	return Carve.Rock(id, known)
end

-- The cells of a grid with a door into the rock: the ways to the shelves that are there
local function gatesOf(town: Town, id: GridId): { number }
	local gates: { number } = {}
	for link, config in LinkConfig.Links do
		if config.Look == "Gate" and (town.State.Links or {})[link] then
			for _, place in { Grid.LinkEnds(link) } do
				if place.Grid == id then
					table.insert(gates, place.Cell)
				end
			end
		end
	end
	table.sort(gates)
	return gates
end

local function viewOf(town: Town, id: GridId): (Land.View, string)
	local state = town.State
	if isMouth(town.Host, id) then
		return {
			Id = id,
			Cells = "",
			Found = "",
			Golem = state.Golem,
			TownId = town.Id,
			Taken = NOBODY,
			Paved = false,
		},
			`mouth|{state.Golem}`
	end
	local land = state.Land[id]
	local spots = readSpots(town, id)
	if StoreyLand.Is(id) then
		-- Its posts stand on the floors under it, and where the rock ends its edge is open
		local stack = Grid.Storeys(id)
		local below: { { Id: GridId, Cells: string, Taken: { [number]: string } } } = {}
		local rock = rockOf(town, stack[1]) or ""
		local sign = { `{state.Golem}|{(state.Tier or 1) >= LandStyle.PavedTier}|{cellsOf(town, id)}|{spots}|{rock}` }
		for index = (table.find(stack, id) or 1) - 1, 1, -1 do
			local under = stack[index]
			if index == 1 or state.Open[under] then
				local stands = readSpots(town, under)
				local cells = cellsOf(town, under)
				table.insert(below, { Id = under, Cells = cells, Taken = town.Taken[under] })
				table.insert(sign, `{cells}|{stands}`)
			end
		end
		return {
			Id = id,
			Cells = cellsOf(town, id),
			Rock = rock,
			Found = "",
			Golem = state.Golem,
			TownId = town.Id,
			Taken = town.Taken[id],
			Paved = (state.Tier or 1) >= LandStyle.PavedTier,
			Below = below,
		},
			table.concat(sign, "|")
	end
	local gates = gatesOf(town, id)
	local next = Mountain.NextShelf(id)
	local lower = next ~= nil and state.Open[next] == true and Mountain.SpillsOver(next, cellsOf(town, next))
	local view: Land.View = {
		Id = id,
		Cells = cellsOf(town, id),
		Rock = rockOf(town, id),
		Ceiling = if CavernLand.Is(id) then CavernLand.Ceiling() else nil,
		Found = if land and type(land.Found) == "string" then land.Found else "",
		Golem = state.Golem,
		Sculpted = sculpted(town),
		TownId = town.Id,
		Taken = town.Taken[id],
		Paved = (state.Tier or 1) >= LandStyle.PavedTier,
		Inner = (state :: any).Inner,
		Stands = town.Stands[id],
		Meshed = Mountain.Meshed(),
		Gates = gates,
		Lower = lower,
	}
	return view,
		`{view.Golem}|{view.Cells}|{view.Found}|{spots}|{view.Paved}|{view.Sculpted}|{view.Meshed}|{InnerLand.Sign(view)}|{view.Rock or ""}|{view.Ceiling}|{lower}|{table.concat(
			gates,
			","
		)}`
end

-- Starts to think up the picture of a grid. What it shares with the last one is taken over.
local function newJob(town: Town, view: Land.View, look: string, level: number): Job
	local key = `{level}{view.Golem}{view.Paved}{view.Sculpted}{view.Meshed}`
	local known = town.Memos[view.Id]
	if known == nil or known.Key ~= key then
		known = { Key = key, Memo = Land.Memo() }
		town.Memos[view.Id] = known
	end
	local memo = known.Memo
	Land.Restart(memo) -- an unfinished picture may have been left behind
	local b = Kit.Sketch()
	b.Detail = math.max(level, 1)
	local mouth = isMouth(town.Host, view.Id)
	local thread = coroutine.create(function()
		if mouth then
			ChestMouth.Draw(b, view.Golem, town.Host:GetAttribute("OwnChest") == true)
		elseif CavernLand.Is(view.Id) then
			CavernLand.Draw(b, view, level, memo)
		elseif StoreyLand.Is(view.Id) then
			StoreyLand.Draw(b, view, level, memo)
		elseif GridConfig.Grids[view.Id].Kind == "Cave" then
			CaveLand.Draw(b, view, level, memo)
		else
			DeckLand.Draw(b, view, level, memo)
		end
		Land.Done(b, memo)
	end)
	return { Thread = thread, Sketch = b, View = view, Look = look, Level = level }
end

local function originOf(host: Instance, id: GridId, limb: CFrame): CFrame
	local grid = GridConfig.Grids[id]
	if isMouth(host, id) then
		return limb * ChestMouth.Origin()
	end
	-- A cavern lies around the middle of its own floor (Grid.Place), not where its mouth shows on the body
	if CavernLand.Is(id) then
		return limb
	elseif StoreyLand.Is(id) then
		return limb * CFrame.new(0, Grid.HighOf(id) * CELL, 0)
	end
	return limb * (if grid.Kind == "Cave" then CaveLand.Turn(id) else CFrame.new(grid.Center))
end

local function drawFlood(town: Town, id: GridId, land: LandDrawn, view: Land.View)
	local flood = if isMouth(town.Host, id) or StoreyLand.Is(id) then 0 else town.State.Flood or 0
	-- In steps nobody notices
	local step = if flood < 0.02 or land.Level < 1 then 0 else math.ceil(flood * 10)
	local cave = GridConfig.Grids[id].Kind == "Cave"
	local look = if step == 0 then nil elseif cave then `{step}|{land.Look}` else `{step}`
	if look == land.FloodLook then
		return
	end
	local carrier, limb = carrierOf(town.Host, id)
	if look == nil or carrier == nil then
		if land.Flood then
			Kit.Destroy(land.Flood)
			land.Flood, land.FloodLook = nil, nil
		end
		return
	end
	local depth = step / 10 * StyleConfig.FloodDepthUnits
	local b = Kit.Sketch()
	b.Detail = 1
	if cave then
		CaveLand.Flood(b, view, depth * StyleConfig.FloodInside)
	else
		DeckLand.Flood(b, view)
	end
	local handle = land.Flood
	if handle == nil then
		handle = Kit.Build(b, "Flood", town.Scale, originOf(town.Host, id, limb), carrier)
		handle.Model.Parent = town.Folder
		land.Flood = handle
	elseif cave then
		Kit.Redraw(handle, b)
	end
	if not cave and handle then
		Kit.Nudge(handle, CFrame.new(0, depth * town.Scale, 0))
	end
	land.FloodLook = look
end

-- Brings the land of a grid nearer to how it should look. False when there is something left for the next frame.
local function drawLand(town: Town, id: GridId, level: number, limit: number): boolean
	local carrier, limb = carrierOf(town.Host, id)
	if carrier == nil then
		return true
	end
	local land = town.Lands[id]
	if land and land.Away then
		if budget <= 0 or countParts(town) + #land.Handle.Items > limit then
			town.Stuck = town.Stuck or budget > 0
			return false
		end
		land.Away = false
		budget -= #land.Handle.Items * LandStyle.WakeCost
		Kit.Show(land.Handle, town.Folder)
		if land.Flood then
			Kit.Destroy(land.Flood)
			land.Flood, land.FloodLook = nil, nil -- drawn anew at its height
		end
	end
	local function change(): boolean
		local now = land and land.Change
		if land and now then
			if budget <= 0 then
				return false
			end
			local done, steps = LandParts.Apply(land.Handle, now, budget, limit - countParts(town))
			budget -= steps
			if not done then
				town.Stuck = town.Stuck or budget > 0
				return false
			end
			land.Change = nil
			if isMouth(town.Host, id) then
				ChestMouth.Light(land.Handle, town.Scale)
			elseif land.Glows then
				CavernLand.Light(land.Handle, land.Glows, town.Scale)
			end
		end
		return true
	end
	if land and land.Change and level < land.Level then
		-- What is being made is dearer than what is wanted by now. There may never be room for the rest of it.
		land.Change = nil
		land.Level = -1
	end
	if not change() then
		return false
	end
	local view, look = viewOf(town, id)
	local job = town.Jobs[id]
	if land and land.Level == level and land.Look == look then
		town.Jobs[id] = nil
		drawFlood(town, id, land, view)
		return true
	end
	-- An older stroke is drawn to its end, or fast painting would never be seen
	if job == nil or job.Level ~= level then
		if budget <= 0 or (land and land.Level == level and clock() - land.DrawnAt < LandStyle.RedrawSeconds) then
			return false
		end
		job = newJob(town, view, look, level)
		town.Jobs[id] = job
	end
	local work = job :: Job
	while coroutine.status(work.Thread) ~= "dead" do
		if budget <= 0 then
			return false
		end
		budget -= LandStyle.SketchCost
		local fine, problem = coroutine.resume(work.Thread)
		assert(fine, problem)
	end
	town.Jobs[id] = nil
	if town.Costs[id][level] ~= #work.Sketch.Specs then
		town.Costs[id][level] = #work.Sketch.Specs
	end
	if land == nil then
		local first = Kit.Sketch()
		first.Detail = work.Sketch.Detail
		-- The root of a thing stays as long as the thing does, so it is nothing that is seen: what a drawing begins with
		-- can be gone from the next one
		first.Key = "core"
		first:Block(0.05, 0.05, 0.05, CFrame.identity, Color3.new(), { Transparency = 1 })
		local handle = Kit.Build(first, id, town.Scale, originOf(town.Host, id, limb), carrier)
		handle.Model.Parent = town.Folder
		land = { Handle = handle, Level = level, Look = work.Look, DrawnAt = 0, Away = false } :: LandDrawn
		town.Lands[id] = land
	end
	local drawn = land :: LandDrawn
	drawn.Change = LandParts.Plan(drawn.Handle, work.Sketch)
	drawn.Level, drawn.Look, drawn.DrawnAt = level, work.Look, clock()
	drawn.View = work.View
	drawn.Glows = if not Inside.IsStaged(id) or isMouth(town.Host, id)
		then nil
		elseif StoreyLand.Is(id) then CavernLand.Glows(work.Sketch, work.View, level, StoreyStyle.Lights)
		else CavernLand.Glows(work.Sketch, work.View, level)
	if not change() or work.Look ~= look then
		return false
	end
	drawFlood(town, id, drawn, view)
	return true
end

-- Marks --------------------------------------------------------------------------------------------------------------

-- Whether what was marked in a cell is done: rock is dug, or a storey has its floor there
local function isDone(id: GridId, cells: string, cell: number): boolean
	if StoreyLand.Is(id) then
		return string.sub(cells, cell, cell) ~= "x"
	end
	return Grid.IsDug(cells, cell)
end

local function dugShare(town: Town): number
	local digging = town.State.Digging
	if digging == nil then
		return 0
	end
	-- They go on digging between two messages
	return math.clamp(digging.Share + (clock() - town.DiggingAt) * (town.State.DigRate or 0), 0, 1)
end

-- The cells of a grid with chalk around them, as this player should see them
local function marksOf(town: Town, id: GridId): { [number]: boolean }
	local marks: { [number]: boolean } = {}
	local listed = if town.State.Marks then town.State.Marks[id] else nil
	for _, cell in listed or {} :: { number } do
		marks[cell] = true
	end
	local guesses = town.MarkGuesses[id]
	if guesses then
		for cell, guess in guesses do
			if clock() > guess.Until or (marks[cell] == true) == guess.On then
				guesses[cell] = nil
			else
				marks[cell] = if guess.On then true else nil
			end
		end
		if next(guesses) == nil then
			town.MarkGuesses[id] = nil
		end
	end
	local cells = cellsOf(town, id)
	for cell in marks do
		if isDone(id, cells, cell) then
			marks[cell] = nil
		end
	end
	return marks
end

-- What is marked in a cavern, by nooks: to be dug, and to be raised
local function nooksMarked(
	town: Town,
	id: GridId,
	cells: { [number]: boolean }
): ({ [number]: boolean }, { [number]: boolean })
	local dig, raise = CavernLand.Nooks(id, cells), {} :: { [number]: boolean }
	local state = town.State :: any
	for _, nook in (if state.Carving then state.Carving[id] or {} else {}) :: { number } do
		dig[nook] = true
	end
	for _, nook in (if state.Raising then state.Raising[id] or {} else {}) :: { number } do
		raise[nook] = true
	end
	return dig, raise
end

local function drawMarks(town: Town, limit: number)
	local now = clock()
	town.Remark = false
	for id, grid in GridConfig.Grids do
		if
			(grid.Kind ~= "Cave" and not Inside.IsStaged(id))
			or not town.Mine
			or not town.Seen[id]
			or town.Lands[id] == nil
			or isMouth(town.Host, id)
		then
			continue
		end
		local marked = town.Marked[id]
		if marked and not marked.Stale then
			continue
		elseif marked and now - marked.DrawnAt < LandStyle.RedrawSeconds then
			town.Remark = true
			continue
		end
		local marks, raising = marksOf(town, id), nil
		if CavernLand.Is(id) then
			marks, raising = nooksMarked(town, id, marks)
		end
		if next(marks) == nil and (raising == nil or next(raising) == nil) then
			if marked then
				Kit.Destroy(marked.Handle)
				town.Marked[id] = nil
			end
			continue
		end
		local view = viewOf(town, id)
		local b = Kit.Sketch()
		b.Detail = 1
		local room = limit - countParts(town) + (if marked then #marked.Handle.Items else 0)
		local most = math.min(LandStyle.MarkParts[quality], room - 6)
		if most < 4 then
			town.Remark, town.Replan, town.Dirty = true, true, true
			continue
		end
		if CavernLand.Is(id) then
			CavernLand.Marks(b, view, marks, raising, most)
		elseif StoreyLand.Is(id) then
			StoreyLand.Marks(b, id, marks, most)
		else
			CaveLand.Marks(b, view, marks, most)
		end
		if marked then
			Kit.Redraw(marked.Handle, b)
			marked.Stale, marked.DrawnAt = false, now
		else
			local carrier, limb = carrierOf(town.Host, id)
			if carrier then
				local handle = Kit.Build(b, "Marks", town.Scale, originOf(town.Host, id, limb), carrier)
				handle.Model.Parent = town.Folder
				town.Marked[id] = { Handle = handle, Stale = false, DrawnAt = now }
			end
		end
	end
end

local function staleMarks(town: Town)
	for _, marked in town.Marked do
		marked.Stale = true
	end
	town.Remark = true
end

-- Where they dig, in columns and rows of cells
local function workAt(digging: any, id: GridId): Vector2
	local columns = GridConfig.Grids[id].Columns
	if digging.Nook then
		return Vector2.new(
			CavernLines.Middle((digging.Nook - 1) % (columns * 2) + 1),
			CavernLines.Middle((digging.Nook - 1) // (columns * 2) + 1)
		)
	end
	local column, row = Grid.At(id, digging.Cell)
	return Vector2.new(column, row)
end

-- The cell they work on breaks up in a few steps, each with chips that fly
-- Is the spot that is worked on open already? The server says so a moment later. A ceiling is raised over open floor: there
-- only the server ends the work.
local function isThrough(town: Town, id: GridId, digging: any): boolean
	if digging.Raise then
		return false
	end
	local rock = rockOf(town, id)
	if digging.Nook and rock then
		return Carve.LevelAt(rock, digging.Nook) > 0
	end
	return isDone(id, cellsOf(town, id), digging.Cell)
end

local function drawDigging(town: Town, limit: number)
	local digging = town.State.Digging
	local dug = town.Dug
	local id: GridId? = if digging then digging.Grid else nil
	if
		digging == nil
		or id == nil
		or not town.Mine
		or not town.Seen[id]
		or town.Lands[id] == nil
		or (GridConfig.Grids[id].Kind ~= "Cave" and not Inside.IsStaged(id))
		or isMouth(town.Host, id)
		or isThrough(town, id, digging)
	then
		if dug then
			Kit.Destroy(dug.Handle)
			town.Dug = nil
		end
		return
	end
	local step = math.min(3, math.floor(dugShare(town) * 4))
	-- In a cavern the work goes on nook by nook, and a second time under the ceiling
	local spot = `{digging.Nook}.{digging.Raise}`
	if dug and dug.Grid == id and dug.Cell == digging.Cell and dug.Step == step and dug.Spot == spot then
		return
	end
	local carrier, limb = carrierOf(town.Host, id)
	if carrier == nil or (dug == nil and limit - countParts(town) < 7) then
		return
	end
	local b = Kit.Sketch()
	b.Detail = 1
	if CavernLand.Is(id) then
		CavernLand.Digging(b, (viewOf(town, id)), workAt(digging, id), step, digging.Raise == true)
	elseif StoreyLand.Is(id) then
		StoreyLand.Laying(b, id, digging.Cell, step)
	else
		CaveLand.Digging(b, id, digging.Cell, step)
	end
	if dug and dug.Grid == id then
		Kit.Redraw(dug.Handle, b)
		dug.Cell, dug.Step, dug.Spot = digging.Cell, step, spot
	else
		if dug then
			Kit.Destroy(dug.Handle)
		end
		local handle = Kit.Build(b, "Digging", town.Scale, originOf(town.Host, id, limb), carrier)
		handle.Model.Parent = town.Folder
		town.Dug = { Handle = handle, Grid = id, Cell = digging.Cell, Step = step, Spot = spot }
	end
	CityRenderer.Crumble(town.Host, id, { digging.Cell }, false, 2)
end

-- They are there for a moment and do not count among the parts, or houses would go when they come
local function drawTint(town: Town)
	local id = focus
	if
		id == nil
		or not CavernLand.ShowsCeilings()
		or not town.Mine
		or not CavernLand.Is(id)
		or not town.Seen[id]
		or town.Lands[id] == nil
		or isMouth(town.Host, id)
	then
		dropTint(town)
		return
	end
	local tinted = town.Tinted
	local sign = rockOf(town, id) or cellsOf(town, id)
	if tinted and tinted.Grid == id and tinted.Look == sign then
		return
	end
	local b = Kit.Sketch()
	b.Detail = 1
	CavernLand.Ceilings(b, (viewOf(town, id)), CavernStyle.Tint.Most[quality])
	if tinted and tinted.Grid == id then
		Kit.Redraw(tinted.Handle, b)
		tinted.Look = sign
		return
	end
	dropTint(town)
	local carrier, limb = carrierOf(town.Host, id)
	if carrier then
		local handle = Kit.Build(b, "Ceilings", town.Scale, originOf(town.Host, id, limb), carrier)
		handle.Model.Parent = town.Folder
		town.Tinted = { Handle = handle, Grid = id, Look = sign }
	end
end

-- Floors above each other: how the cavern looks while one of them is looked at from above. Cheap to ask every frame:
-- something is built only when another floor is looked at.
local function drawOverlays(town: Town)
	local id = focus
	local above = id ~= nil and Inside.IsStaged(id) and CavernLand.View() == "Above" and isStage(town.Host)
	if not above or id == nil or not town.Seen[id] then
		if next(town.Overlays) then
			dropOverlays(town)
		end
		return
	end
	local carrier, limb = carrierOf(town.Host, id)
	if carrier == nil then
		return
	end
	local wanted: { [string]: boolean } = {}
	local function put(name: string, look: string?, at: GridId, draw: (Kit.Sketch) -> ())
		wanted[name] = true
		local known = town.Overlays[name]
		if known and known.Look == look then
			return
		elseif known then
			Kit.Destroy(known.Handle)
			town.Overlays[name] = nil
		end
		if look then
			local b = Kit.Sketch()
			b.Detail = 1
			draw(b)
			local handle = Kit.Build(b, name, town.Scale, originOf(town.Host, at, limb), carrier)
			handle.Model.Parent = town.Folder
			town.Overlays[name] = { Handle = handle, Look = look }
		end
	end
	put("Shade", if StoreyLand.Is(id) then id else nil, id, function(b: Kit.Sketch)
		StoreyLand.Shade(b, id)
	end)
	for _, storey in Grid.Storeys(id) do
		if StoreyLand.Is(storey) then
			local shown = town.State.Open[storey]
				and Grid.HighOf(storey) > Grid.HighOf(id)
				and StoreyConfig.Storeys[storey].Stairs.From == id
			local level = math.min(LandStyle.LandFocus[quality], 4)
			put(`Stairs{storey}`, if shown then `{level}` else nil, storey, function(b: Kit.Sketch)
				StoreyLand.Stub(b, storey, level)
			end)
		end
	end
	for name, overlay in town.Overlays do
		if not wanted[name] then -- of another cavern
			Kit.Destroy(overlay.Handle)
			town.Overlays[name] = nil
		end
	end
end

-- Buildings ----------------------------------------------------------------------------------------------------------

-- By Detail.Name; the same table every time
local function costOf(building: Building): { [string]: number }
	local levels = modelCosts[building.Kind]
	if levels == nil then
		levels = {}
		modelCosts[building.Kind] = levels
	end
	local key = building.Level * 2 + (if GridConfig.Grids[building.Grid].Kind == "Cave" then 1 else 0)
	local cost = levels[key]
	if cost == nil then
		cost = table.clone(GUESS_COST)
		levels[key] = cost
	end
	return cost
end

local function sizeOf(building: Building): number
	local fit = CityConfig[building.Kind].Fit
	return fit.W * fit.D * fit.H
end

-- How far over it leans with the health it has
local function tiltOf(building: Building): CFrame
	local health = building.Health
	if health >= StyleConfig.DamagedBelow or building.Progress < 1 then
		return CFrame.identity
	end
	local lost = math.min(1, (StyleConfig.DamagedBelow - health) / (StyleConfig.DamagedBelow - TownConfig.BrokenBelow))
	local side = if building.Id % 2 == 0 then 1 else -1
	return CFrame.Angles(0, 0, math.rad(StyleConfig.MostLean * lost * side))
end

local function lookOf(building: Building, detail: Detail.Name): string
	local stage = if building.Progress >= 1
		then StyleConfig.BuildStages
		else math.floor(building.Progress * StyleConfig.BuildStages)
	local broken = building.Health < TownConfig.BrokenBelow
	local meshed = Models.Stamp(building.Kind, detail) -- changes when the kind's meshes arrive, so it is built again
	return `{building.Kind}{building.Level}|{detail}|{stage}|{broken}|{building.Grid}{building.Plot}.{building.Turn}|{meshed}`
end

-- From the carrying part's centre to a building's ground, in body units. With its `kind` where it stands (Grid.Stand):
-- on a mountain a building across a step stands as high as its highest cell. Without one the ground of the cell.
local function placeOf(id: GridId, plot: number, turn: number, limb: CFrame, kind: string?): CFrame
	local facing = Grid.Facing(id, turn)
	local place = if kind then Grid.Stand(id, kind, plot, turn) else Grid.Place(id, plot)
	return limb * CFrame.new(place) * CFrame.Angles(0, math.atan2(-facing.X, -facing.Z), 0)
end

-- No sun reaches it: its windows are lit by day too
local function isDark(id: GridId): boolean
	return GridConfig.Grids[id].Kind ~= "Deck"
end

local function setNight(placed: Placed, night: boolean)
	placed.Night = night
	for _, part in placed.Windows do
		part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if not night
			then CityStyle.Colors.Window
			elseif isDark(placed.Grid) then CityStyle.Colors.WindowCave
			else CityStyle.Colors.WindowNight
	end
end

-- Puts a building where it belongs, at the body's present size. Its parts are out of the world or hang on welds already:
-- setting the CFrame of a part that is welded to the golem would move the golem. `later`: only its place, its parts keep their
-- size for now. `swell`: this many times its size, for a moment.
local function settle(town: Town, placed: Placed, fresh: boolean, later: boolean?, swell: number?)
	local carrier, limb = carrierOf(town.Host, placed.Grid)
	if carrier == nil then
		return
	end
	local shown = town.Scale * (swell or 1)
	if placed.Shown ~= shown and not later then
		local factor, change = shown / placed.BuiltAt, shown / placed.Shown
		placed.Shown = shown
		for _, bit in placed.Bits do
			bit.Part.Size = bit.Size * factor
			if bit.Weld then
				bit.Weld.C0, bit.Weld.C1 = scaled(bit.C0, factor), scaled(bit.C1, factor)
			end
		end
		for _, mover in placed.Movers do
			mover.C0 = scaled(mover.C0, change)
		end
	end
	local at = scaled(placeOf(placed.Grid, placed.Plot, placed.Turn, limb, placed.Kind), town.Scale) * placed.Tilt
	placed.Weld.C0 = at * scaled(placed.Offset, placed.Shown / placed.BuiltAt)
	if fresh then
		-- In place before the welds take hold
		placed.Root.CFrame = carrier.CFrame * placed.Weld.C0
		for _, bit in placed.Bits do
			local weld = bit.Weld
			if weld and weld.Part0 then
				bit.Part.CFrame = weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()
			end
		end
	end
end

-- Only the biggest part of a model, in its place and in the colour of its roof: that is what is seen of it from afar
local function speck(model: Model)
	local biggest: BasePart? = nil
	local most = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local size = part.Size.X * part.Size.Y * part.Size.Z
			if size > most then
				biggest, most = part, size
			end
		end
	end
	local top, roof = -math.huge, nil :: BasePart?
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Size.X * part.Size.Y * part.Size.Z > most * 0.12 then
			local height = part.CFrame.Position.Y + part.Size.Y / 2
			if height > top then
				top, roof = height, part
			end
		end
	end
	if biggest and roof then
		biggest.Color = roof.Color
	end
	local kept, first = biggest :: BasePart, model.PrimaryPart :: BasePart
	if kept ~= first then
		local offset = first.PivotOffset:Inverse() * first.CFrame:ToObjectSpace(kept.CFrame)
		for _, joint in kept:GetChildren() do
			if joint:IsA("Weld") then
				joint:Destroy()
			end
		end
		kept.Parent = model
		kept.PivotOffset = offset:Inverse()
		model.PrimaryPart = kept
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= kept then
			part:Destroy()
		end
	end
end

local CHAR = StyleConfig.Char
local BLACK = Color3.new(0, 0, 0)

local function build(town: Town, building: Building, detail: Detail.Name, look: string): boolean
	local carrier = carrierOf(town.Host, building.Grid)
	if carrier == nil or isMouth(town.Host, building.Grid) then
		return false
	end
	local cave = GridConfig.Grids[building.Grid].Kind == "Cave"
	local model = Models.Build(
		building.Kind,
		building.Level,
		if detail == "Speck" then "Block" else detail :: any,
		building.Id,
		CELL * town.Scale,
		if cave then "Cave" else "Deck"
	)
	if detail == "Speck" then
		speck(model)
	end
	local base = model.PrimaryPart :: BasePart
	local broken = building.Health < TownConfig.BrokenBelow
	local bits: { Bit } = {}
	local movers: { Mover } = {}
	local windows: { BasePart } = {}
	local glows: BasePart? = nil
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local weld = part:FindFirstChildOfClass("Weld")
		local identity = CFrame.identity
		table.insert(bits, {
			Part = part,
			Weld = weld,
			Size = part.Size,
			C0 = if weld then weld.C0 else identity,
			C1 = if weld then weld.C1 else identity,
		})
		if weld and not broken and building.Progress >= 1 then
			local spin, sway = part:GetAttribute("Spin"), part:GetAttribute("Sway")
			local axis = if typeof(spin) == "Vector3" then spin else sway
			if typeof(axis) == "Vector3" then
				table.insert(movers, {
					Weld = weld,
					C0 = weld.C0,
					Axis = axis,
					Sways = typeof(spin) ~= "Vector3",
					Phase = building.Id * 1.7,
				})
			end
		end
		if part:GetAttribute("Window") then
			table.insert(windows, part)
		elseif glows == nil and part.Material == Enum.Material.Neon then
			glows = part
		end
		if isDark(building.Grid) and part.Material == Enum.Material.Neon and not part:GetAttribute("Window") then
			part.Color = part.Color:Lerp(BLACK, CavernStyle.GlowDim)
		end
		if broken then
			part.Color = part.Color:Lerp(CHAR, 0.62)
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	if detail ~= "Speck" then
		costOf(building)[detail] = #bits
	end

	-- Under construction it grows part by part, from the ground up
	local count = #bits
	if building.Progress < 1 then
		local up: { Bit } = table.clone(bits)
		local pivot = model:GetPivot()
		local function height(bit: Bit): number
			return pivot:PointToObjectSpace(bit.Part.CFrame.Position).Y - bit.Size.Y / 2
		end
		table.sort(up, function(a: Bit, b: Bit): boolean
			return height(a) < height(b)
		end)
		count = math.max(1, math.ceil(#bits * building.Progress))
		local left = count - 1
		for _, bit in up do
			if bit.Part ~= base then
				if left <= 0 then
					bit.Part.Parent = nil
				end
				left -= 1
			end
		end
	end

	local weld = Instance.new("Weld")
	weld.Name = "Stand"
	weld.Part0, weld.Part1 = carrier, base
	local placed: Placed = {
		Model = model,
		Root = base,
		Weld = weld,
		Bits = bits,
		Offset = base.PivotOffset:Inverse(),
		BuiltAt = town.Scale,
		Shown = town.Scale,
		Movers = movers,
		Windows = if broken then {} else windows,
		Glows = if broken then nil else glows,
		Night = false,
		Count = count,
		Tilt = tiltOf(building),
		Health = building.Health,
		Look = look,
		Detail = detail,
		Grid = building.Grid,
		Kind = building.Kind,
		Plot = building.Plot,
		Turn = building.Turn,
		Away = false,
	}
	settle(town, placed, true)
	weld.Parent = base
	setNight(placed, isDark(building.Grid) or isNight())
	dropBuilding(town, building.Id)
	town.Placed[building.Id] = placed
	model.Parent = town.Folder
	budget -= count + LandStyle.BuildCost
	town.Relight, town.Remove = true, true
	return true
end

-- What to draw how well ----------------------------------------------------------------------------------------------

local function limitOf(town: Town): number
	if town.Mine then
		return (if UserInputService.TouchEnabled then LandStyle.Parts else LandStyle.ComputerParts)[quality]
	end
	return LandStyle.OtherParts[quality] // (if town.Near then 1 else 2)
end

-- Parts kept free for chalk and digging
local function markRoom(town: Town): number
	if not town.Mine then
		return 0
	end
	local room = if town.State.Digging then 7 else 0
	for id in town.State.Marks or {} do
		room += if town.Seen[id] then LandStyle.MarkParts[quality] else 0
	end
	return math.min(room, LandStyle.MarkParts[quality] + 7)
end

local function planFor(town: Town): Detail.Plan
	local lands: { Detail.LandAsk } = {}
	local buildings: { Detail.BuildingAsk } = {}
	local work = if town.Mine then focus else nil
	for _, id in ORDER do
		if town.Seen[id] then
			local costs = town.Costs[id]
			if costs == nil then
				costs = table.clone(
					LAND_COST[if GridConfig.Grids[id].Pack
						then "Shelf"
						elseif GridConfig.Mountains[id] then "Mountain"
						else GridConfig.Grids[id].Kind]
				)
				town.Costs[id] = costs
			end
			-- A level never counts as cheaper than the one below, or it would be passed over
			local cost: { [number]: number } = {}
			local last = 0
			for level = 0, 4 do
				last = math.max(last, costs[level])
				cost[level] = last
			end
			local mouth = isMouth(town.Host, id)
			table.insert(lands, { Id = id, Focus = id == work, Cost = if mouth then MOUTH_COST else cost })
		end
	end
	for _, building in town.State.Buildings do
		if town.Seen[building.Grid] and CityConfig[building.Kind] and not isMouth(town.Host, building.Grid) then
			table.insert(buildings, {
				Id = building.Id,
				Focus = building.Grid == work,
				Size = sizeOf(building),
				Cost = costOf(building),
			})
		end
	end
	return Detail.Share(
		quality,
		math.floor((limitOf(town) - markRoom(town) - Links.Count(town.Links)) * town.Squeeze),
		town.Mine,
		lands,
		buildings,
		town.Plan
	)
end

-- Compares the state with what stands on the body. False when there is something left for the next frame.
local function reconcile(town: Town): boolean
	if town.Replan or town.Plan == nil then
		town.Plan = planFor(town)
		budget -= LandStyle.PlanCost
		town.Replan, town.Restock = false, true
	end
	local plan = town.Plan :: Detail.Plan
	local state = town.State
	local limit = limitOf(town)
	town.Parts = countParts(town)

	-- A grid that has just come into sight may bring too much along: what is to be simpler anyway goes at once
	for id, placed in town.Placed do
		if town.Parts <= limit then
			break
		end
		local detail = plan.Buildings[id]
		if not placed.Away and detail and GUESS_COST[detail] < GUESS_COST[placed.Detail] then
			town.Parts -= placed.Count
			dropBuilding(town, id)
			town.Restock = true
		end
	end
	for id in town.Lands do
		if town.Seen[id] and plan.Lands[id] == nil then
			dropLand(town, id)
			town.Parts = countParts(town)
		end
	end
	local settled = true
	town.Stuck = false
	-- First what gets simpler, so that there is room
	for turn = 1, 2 do
		for _, id in ORDER do
			local level = plan.Lands[id]
			if level == nil or not town.Seen[id] then
				continue
			end
			local land = town.Lands[id]
			local before = landParts(town, id)
			if (land ~= nil and land.Level >= level) == (turn == 1) then
				settled = drawLand(town, id, level, limit) and settled
				town.Parts += landParts(town, id) - before
			end
		end
	end
	-- Room that land will still need
	local owed = 0
	for id, land in town.Lands do
		if land.Change and town.Seen[id] then
			owed += math.max(0, LandParts.Due(land.Handle, land.Change) - #land.Handle.Items)
		end
	end
	if not town.Restock and not town.Stuck and town.Parts <= limit then
		return settled
	end

	local known: { [number]: Building } = {}
	for _, building in state.Buildings do
		known[building.Id] = building
	end
	for id, placed in town.Placed do
		if known[id] == nil or (town.Seen[placed.Grid] and plan.Buildings[id] == "None") then
			if not placed.Away then
				town.Parts -= placed.Count
			end
			dropBuilding(town, id)
		end
	end

	local stocked = true
	-- Back into the world, a few per frame
	for _, placed in town.Placed do
		if placed.Away and town.Seen[placed.Grid] then
			if budget <= 0 or town.Parts + placed.Count > limit then
				stocked = false
				continue
			end
			settle(town, placed, true)
			placed.Away = false
			placed.Model.Parent = town.Folder
			budget -= math.ceil(placed.Count * LandStyle.WakeCost)
			town.Parts += placed.Count
			town.Relight, town.Remove = true, true
		end
	end
	for turn = 1, 2 do
		for _, building in state.Buildings do
			local detail = plan.Buildings[building.Id]
			if detail == nil or detail == "None" or not town.Seen[building.Grid] then
				continue
			end
			local placed = town.Placed[building.Id]
			if placed and placed.Away then
				continue
			end
			if placed and placed.Health ~= building.Health then
				-- One weld, so that every blow shows at once
				placed.Health, placed.Tilt = building.Health, tiltOf(building)
				settle(town, placed, false)
			end
			local look = lookOf(building, detail)
			if placed and placed.Look == look then
				continue
			end
			local simpler = placed ~= nil and GUESS_COST[placed.Detail] >= GUESS_COST[detail]
			if simpler ~= (turn == 1) then
				continue
			end
			if budget <= 0 then
				stocked = false
				continue
			end
			local before = if placed then placed.Count else 0
			local expected = costOf(building)[detail]
			if town.Parts - before + expected > limit - (if expected > before then owed else 0) then
				if (settled or town.Stuck) and stocked then
					-- Everything that gets simpler is done: the guesses were too low. By now they are better.
					town.Squeeze *= 0.985
					town.Replan = true
				end
				return false
			end
			if not build(town, building, detail, look) then
				return false
			end
			town.Parts += town.Placed[building.Id].Count - before
			if town.Parts > limit then
				-- Never more than allowed, not even for a moment
				town.Parts -= town.Placed[building.Id].Count
				dropBuilding(town, building.Id)
				town.Replan = true
				return false
			end
		end
	end
	if town.Parts > limit or town.Stuck then
		if (settled or town.Stuck) and stocked then
			town.Squeeze *= 0.985
			town.Replan = true
		end
		return false
	end
	town.Restock = not stocked
	if settled and stocked and town.Squeeze < 1 and not town.Relaxed then
		town.Squeeze, town.Relaxed, town.Replan = 1, true, true
		return false
	end
	return settled and stocked
end

-- The limit holds in every single frame: what is over it goes at once and comes back as soon as there is room.
-- True when something had to go.
local function trim(town: Town): boolean
	local limit = limitOf(town)
	local over = countParts(town) - limit
	if over <= 0 then
		return false
	end
	local plan = town.Plan
	-- First what is to be simpler anyway, then what is not being worked on, then the rest
	for turn = 1, 3 do
		for id, placed in town.Placed do
			if over <= 0 then
				break
			end
			local detail = if plan then plan.Buildings[id] else nil
			local simpler = detail == nil or GUESS_COST[detail] < GUESS_COST[placed.Detail]
			if not placed.Away and (turn == 3 or (turn == 2 and placed.Grid ~= focus) or simpler) then
				over -= placed.Count
				dropBuilding(town, id)
			end
		end
	end
	for index = #ORDER, 1, -1 do
		if over <= 0 then
			break
		end
		local id = ORDER[index]
		if town.Seen[id] and town.Lands[id] and id ~= focus then
			dropLand(town, id)
			over = countParts(town) - limit
		end
	end
	town.Parts = limit + over
	town.Restock = true
	return true
end

-- Lights and moving bits ---------------------------------------------------------------------------------------------

-- A few real lights on the player's own golem: lamps in the caves first, they shine by day as well
local function placeLights(town: Town)
	local wanted: { [BasePart]: boolean } = {} -- whether it shines by day
	local left = if town.Mine then LandStyle.Lights[quality] else 0
	for turn = 1, 3 do
		for _, placed in town.Placed do
			local part = placed.Glows
			if left <= 0 or part == nil or placed.Away or part.Parent == nil or wanted[part] ~= nil then
				continue
			end
			local cave = GridConfig.Grids[placed.Grid].Kind ~= "Deck" -- no sun in a cavern either
			local lantern = LANTERNS[placed.Model.Name] == true
			if (turn == 1 and lantern and cave) or (turn == 2 and lantern) or (turn == 3 and cave) then
				wanted[part] = cave
				left -= 1
			end
		end
	end
	for part, light in town.Lights do
		if wanted[part] == nil then
			light:Destroy()
			town.Lights[part] = nil
		end
	end
	for part, always in wanted do
		local light = town.Lights[part]
		if light == nil then
			light = Instance.new("PointLight")
			light.Color = StyleConfig.Lamp.Color
			light.Brightness = if always then StyleConfig.Lamp.CaveBrightness else StyleConfig.Lamp.Brightness
			light.Shadows = false
			light.Parent = part
			town.Lights[part] = light
		end
		local range = StyleConfig.Lamp.RangeUnits * town.Scale
		light.Range = if always then math.min(range, StyleConfig.Lamp.CaveRange) else range
		light.Enabled = always or isNight()
	end
end

local function gatherMovers(town: Town)
	table.clear(town.Movers)
	local most = if town.Mine then LandStyle.Spins[quality] elseif town.Near then LandStyle.Spins[quality] // 4 else 0
	for turn = 1, 2 do
		for _, placed in town.Placed do
			if not placed.Away and (placed.Grid == focus) == (turn == 1) then
				for _, mover in placed.Movers do
					if #town.Movers >= most then
						return
					end
					table.insert(town.Movers, mover)
				end
			end
		end
	end
end

local function moveBits(town: Town, now: number, dt: number)
	if #town.Movers == 0 then
		return
	end
	local part = town.Host:FindFirstChild("UpperTorso")
	local speed = if part and part:IsA("BasePart") then math.min(part.AssemblyLinearVelocity.Magnitude, 120) else 0
	town.Turned += dt * 2 * math.pi * (StyleConfig.MillTurnsPerSecond + speed * StyleConfig.MillTurnsPerSpeed)
	for _, mover in town.Movers do
		local axis = mover.Axis
		local turn = if mover.Sways then axis * math.rad(math.sin(now * 1.6 + mover.Phase)) else axis * town.Turned
		local angle = turn.Magnitude
		if angle > 0.0001 then
			mover.Weld.C0 = mover.C0 * CFrame.fromAxisAngle(turn / angle, angle % (2 * math.pi))
		end
	end
end

-- Buildings that were just finished or raised spring into place, as rubber would. Uses up its budget like other drawing.
local function popBuildings(town: Town, now: number)
	for id, since in town.Pops do
		local placed = town.Placed[id]
		local age = now - since
		if placed == nil or placed.Away or age >= StyleConfig.Pop.Seconds then
			town.Pops[id] = nil
			if placed and not placed.Away then
				settle(town, placed, false)
			end
			continue
		end
		local wave = math.exp(-StyleConfig.Pop.Calms * age) * math.cos(StyleConfig.Pop.Speed * age)
		settle(town, placed, false, nil, 1 - StyleConfig.Pop.Size * wave)
	end
end

-- Seeing -------------------------------------------------------------------------------------------------------------

local function show(town: Town, id: GridId, seen: boolean)
	town.Seen[id] = if seen then true else nil
	local land = town.Lands[id]
	if land and not seen then
		land.Away = true
		Kit.Show(land.Handle, nil)
		if land.Flood then
			Kit.Show(land.Flood, nil)
		end
	end
	if not seen then
		-- Whoever is seen again comes back in reconcile
		for _, placed in town.Placed do
			if placed.Grid == id and not placed.Away then
				placed.Away = true
				placed.Model.Parent = nil
			end
		end
		dropMarks(town, id)
	end
	town.Remark = true
	town.Replan, town.Dirty, town.Relight, town.Remove = true, true, true, true
	town.Squeeze, town.Relaxed = 1, false
end

-- The inside view: the player plans one of the own golem's caves. Only then are limbs and skull open; otherwise, and on
-- every other golem, they are solid rock, and the chest alone has an opening.
local function lookingInside(): boolean
	return focus ~= nil and GridConfig.Grids[focus].Kind == "Cave"
end

-- Whether this shelf of packed rock hangs over the one that is planned: it is out of sight meanwhile, with its rock
local function overhead(id: GridId): boolean
	local pack, here = GridConfig.Grids[id].Pack, if focus then GridConfig.Grids[focus].Pack else nil
	return pack ~= nil and here ~= nil and pack.Part == here.Part and pack.Level < here.Level
end

local function uncover(town: Town)
	local shell, kind = town.Host:FindFirstChild(Golem.Folder), town.Host:GetAttribute("GolemKind")
	if shell and typeof(kind) == "string" then
		local here = if focus then GridConfig.Grids[focus].Pack else nil
		GolemMass.Uncover(shell, kind, if here then here.Part else nil, if here then here.Level else 0)
	end
end

-- Which grids are in sight of the camera
local function look(town: Town, camera: Camera, now: number)
	local frame = camera.CFrame
	local size = camera.ViewportSize
	local tall = math.tan(math.rad(camera.FieldOfView) / 2)
	local half = Vector2.new(tall * size.X / math.max(size.Y, 1), tall)
	local scale = town.Scale
	local door = town.Host:GetAttribute("ChestDoor")
	local open = typeof(door) ~= "number" or door >= LandStyle.DoorShut
	if open then
		town.DoorShutAt = nil
	else
		town.DoorShutAt = town.DoorShutAt or now
		open = now - (town.DoorShutAt :: number) < LandStyle.DoorSeconds -- still closing
	end
	-- What is in a limb stays there until its stone has closed over it
	local inside = town.Mine and lookingInside()
	if inside then
		town.InsideAt = now
	end
	local limbs = if inside or now - (town.InsideAt or -math.huge) < LandStyle.DoorSeconds
		then LandStyle.LimbWithin
		else 0
	-- The hero's stage (HERO.md): the camera stands in the grids themselves, and the distances above, which are studs
	-- on a golem, mean nothing at its size. Whatever is in the picture there is seen.
	local stage = isStage(town.Host)
	local near = false
	for _, id in ORDER do
		local cavern, mouth = CavernLand.Is(id), isMouth(town.Host, id)
		-- What a cavern shows on the body is where its cave was
		local grid = if mouth then GridConfig.Caves[id] else GridConfig.Grids[id]
		local center = if cavern and not mouth
			then Vector3.zero
			elseif StoreyLand.Is(id) then Vector3.new(0, Grid.HighOf(id) * CELL, 0)
			else grid.Center
		local carrier, limb = carrierOf(town.Host, id)
		local before = town.Seen[id] == true
		local seen = false
		-- A mountain is there before its first house: without its slopes the golem would be flat on top. Not a shelf, whose
		-- rock has yet to be packed on
		local bare = GridConfig.Mountains[id] ~= nil and grid.Pack == nil and not stage
		if carrier and (town.State.Open[id] or bare) then
			local base = carrier.CFrame * scaled(limb, scale)
			local eye = base:PointToObjectSpace(frame.Position) / scale
			local distance = (eye - center).Magnitude * scale
			if id == "LeftShoulder" then
				near = stage or distance < LandStyle.OtherFar * (if town.Near then 1.1 else 1)
			end
			local slack = if before then 1.1 else 1
			seen = stage or (Detail.Faces(id, eye, before) and not (town.Mine and overhead(id)))
			local work = focus
			if GridConfig.Caverns and stage and work then
				seen = isWith(id, work)
			end
			if grid.Kind == "Cave" and not stage then
				local reach = if id == "Chest" then LandStyle.CaveWithin else limbs
				seen = seen and open and distance < reach * slack
			end
			if seen then
				local wide, long = grid.Columns * CELL / 2, grid.Rows * CELL / 2
				local middle = center + Vector3.new(0, if grid.Kind == "Cave" then long else 0, 0)
				local radius = math.sqrt(wide * wide + long * long) + 0.25
				local shown = Detail.InPicture(frame, half, base * (middle * scale), radius * scale)
				if shown then
					town.OutSince[id] = nil
				elseif before then
					local since = town.OutSince[id] or now
					town.OutSince[id] = since
					seen = now - since < LandStyle.HideSeconds
				else
					seen = false
				end
			end
		end
		if seen ~= before then
			show(town, id, seen)
		end
	end
	if near ~= town.Near then
		town.Near = near
		town.Replan, town.Dirty, town.Remove = true, true, true
		town.Squeeze, town.Relaxed = 1, false
	end
end

-- Is everything still welded to the body that is there now?
local function intact(town: Town): boolean
	for id, land in town.Lands do
		local weld = land.Handle.Root.Weld
		if weld == nil or weld.Parent == nil or weld.Part0 ~= carrierOf(town.Host, id) then
			return false
		end
	end
	return true
end

-- One grid at the body's new size: its land and the places of its houses in the same frame, or they would sink into it
local function fit(town: Town, id: GridId)
	local land = town.Lands[id]
	if land then
		Kit.SetScale(land.Handle, town.Scale)
		if isMouth(town.Host, id) then
			ChestMouth.Light(land.Handle, town.Scale)
		end
		if land.Flood then
			Kit.SetScale(land.Flood, town.Scale)
			land.FloodLook = nil
		end
	end
	for _, placed in town.Placed do
		if placed.Grid == id and not placed.Away then
			settle(town, placed, false, true) -- the others when they come back
		end
	end
end

local function rescale(town: Town)
	town.Scale = Body.Scale(town.Host)
	town.ScaledAt = clock()
	-- Those still waiting from the last time go first, the others in turn
	for _, id in ORDER do
		if not table.find(town.Fits, id) then
			table.insert(town.Fits, id)
		end
	end
	town.Resize = true
	for id in town.Marked do
		dropMarks(town, id)
	end
	dropOverlays(town)
	local dug = town.Dug
	if dug then
		dropMarks(town, dug.Grid)
	end
	town.Relight, town.Dirty = true, true
end

-- After rescale: grid by grid its land with its houses, then the parts of the houses, a few houses per frame. With
-- thousands of parts on the golem each joint takes long.
local function resize(town: Town)
	local began = os.clock()
	while #town.Fits > 0 do
		fit(town, table.remove(town.Fits, 1) :: GridId)
		if os.clock() - began > LandStyle.ResizeSeconds then
			return
		end
	end
	for id, placed in town.Placed do
		if not placed.Away and placed.Shown ~= town.Scale and town.Pops[id] == nil then
			if os.clock() - began > LandStyle.ResizeSeconds then
				return
			end
			settle(town, placed, false)
		end
	end
	town.Resize = false
end

-- One bridge or stairs per look, as fine as the picture allows
local function drawLinks(town: Town)
	if isStage(town.Host) then
		return
	end
	local detail = if town.Mine then LandStyle.Links.Detail[quality] else 0
	local built = if town.Mine or town.Near then town.State.Links else nil
	local concealed: { [string]: boolean }? = nil
	if built then
		-- No steps to a shelf that is hidden for planning, nor where both ends are out of sight
		for link in built do
			local config = LinkConfig.Links[link]
			if
				config
				and config.Own
				and config.Look ~= "Gate"
				and (
					(town.Mine and (overhead(config.A) or overhead(config.B)))
					or not (town.Seen[config.A] or town.Seen[config.B])
				)
			then
				concealed = concealed or {};
				(concealed :: { [string]: boolean })[link] = true
			end
		end
		if concealed then
			built = table.clone(built)
			for link in concealed do
				built[link] = nil
			end
		end
	end
	Links.Conceal(town.State.TownId, concealed)
	local changed = Links.Update(town.Links, built, detail, town.Scale, town.Folder, function(id: GridId)
		return (carrierOf(town.Host, id))
	end)
	if changed then
		town.Replan, town.Dirty = true, true
	end
end

-- Every frame --------------------------------------------------------------------------------------------------------

local checkedAt = 0
local ceilingDrawn: number? = nil

-- The rock goes up to the ceiling of a storey that is looked at from above. Cheap to ask: only another storey or another
-- heading of the camera changes anything.
local function cutRock()
	local storey = if focus and CavernLand.View() == "Above" then GridConfig.Grids[focus].Storey else nil
	local camera = workspace.CurrentCamera
	CavernLand.Cut(
		if storey then StoreyConfig.Needs[storey] else nil,
		if storey and camera then -camera.CFrame.LookVector else nil
	)
	local now = CavernLand.Ceiling()
	if now ~= ceilingDrawn then
		ceilingDrawn = now
		for _, town in towns do
			if isStage(town.Host) then
				town.Replan, town.Dirty = true, true
			end
		end
	end
end

-- Start connects it to RenderStepped; checks call it themselves.
function CityRenderer.Step(dt: number)
	local camera = workspace.CurrentCamera
	local now = clock()
	budget = LandStyle.BuiltPerFrame[quality]
	local looking = now - lookAt >= LOOK_SECONDS
	if looking then
		lookAt = now
		if GridConfig.Caverns then
			cutRock()
		end
	end
	local checking = now - checkedAt >= 0.3
	if checking then
		checkedAt = now
	end
	local night = isNight()
	for _, town in towns do
		if town.Host.Parent == nil then
			continue
		end
		if Body.Scale(town.Host) ~= town.Scale and now - town.ScaledAt >= LandStyle.ScaleSeconds then
			rescale(town)
		end
		if town.Resize then
			resize(town)
		end
		if checking then
			if not intact(town) then
				clear(town) -- a new body, or its joints broke
			end
			if town.Mine then
				uncover(town)
			end
			-- A sculpture takes a while to load; its land needs no earth of its own
			if sculpted(town) ~= town.Sculpted then
				town.Sculpted, town.Dirty = not town.Sculpted, true
			end
			for _, marked in town.MarkGuesses do
				for _, guess in marked do
					if now > guess.Until then
						staleMarks(town)
						break
					end
				end
			end
			for _, guesses in town.Guesses do
				for _, guess in guesses do
					town.Dirty = town.Dirty or now > guess.Until -- the server did not agree
				end
			end
			-- Windows light up one house at a time
			for id, placed in town.Placed do
				if placed.Night ~= night and not isDark(placed.Grid) and Kit.Hash(id * 1.3 + math.floor(now)) > 0.7 then
					setNight(placed, night)
				end
			end
			for _, light in town.Lights do
				town.Relight = town.Relight or light.Parent == nil
			end
		end
		if looking and camera then
			look(town, camera, now)
		end
		if looking then
			drawLinks(town)
		end
		Links.Follow(town.Links, town.Scale)
	end
	-- The player's own golem first
	for turn = 1, 2 do
		for _, town in towns do
			if town.Mine ~= (turn == 1) or town.Host.Parent == nil then
				continue
			end
			if town.Dirty then
				local done = reconcile(town)
				town.Dirty = trim(town) or not done
			end
			if town.Mine then
				local limit = limitOf(town)
				if town.Remark and now - town.MarksAt >= LandStyle.RedrawSeconds and not town.Dirty then
					town.MarksAt = now
					drawMarks(town, limit)
				end
				drawDigging(town, limit)
				drawTint(town)
				if GridConfig.Caverns then
					drawOverlays(town)
				end
			end
			if town.Relight and not town.Dirty then
				town.Relight = false
				placeLights(town)
			end
			if town.Remove then
				town.Remove = false
				gatherMovers(town)
			end
			if next(town.Pops) then
				popBuildings(town, now)
			end
			moveBits(town, now, dt)
			for id, land in town.Lands do
				local view = land.View
				if view and not land.Away and town.Seen[id] and GridConfig.Grids[id].Kind == "Cave" then
					InnerLife.Step(id, land.Handle, view, land.Level, now)
				end
			end
		end
	end
	Crumble.Step(dt)
end

-- Public -------------------------------------------------------------------------------------------------------------

function CityRenderer.Start(folder: Instance)
	assert(root == nil, "CityRenderer has been started already")
	root = folder
	Shade.Set(quality, folder)
	RunService.RenderStepped:Connect(CityRenderer.Step)
	local function arrived()
		for _, town in towns do
			town.Dirty, town.Restock = true, true
		end
	end
	Models.Arrived(arrived)
	Mountain.Arrived(arrived)
end

local function copied(state: KingdomState): KingdomState
	-- Its own copy of what a patch changes; the values themselves are only read
	local copy = table.clone(state)
	copy.Land = table.clone(state.Land)
	copy.Buildings = table.clone(state.Buildings)
	return copy
end

-- Whether a building fills other cells, and so changes the ground around it
local function moved(old: Building?, new: Building?): boolean
	return old == nil
		or new == nil
		or old.Kind ~= new.Kind
		or old.Plot ~= new.Plot
		or old.Turn ~= new.Turn
		or old.Grid ~= new.Grid
end

function CityRenderer.SetState(host: Model, state: KingdomState)
	local town = towns[state.TownId]
	if town and town.Host ~= host then
		CityRenderer.Remove(state.TownId)
		town = nil :: any
	end
	if town == nil then
		local folder = Instance.new("Folder")
		folder.Name = `City_{state.TownId}`
		folder.Parent = root
		local player = Players.LocalPlayer
		local fresh: Town = {
			Id = state.TownId,
			Host = host,
			Mine = player ~= nil and player.UserId == state.TownId,
			State = copied(state),
			Folder = folder,
			Scale = Body.Scale(host),
			Lands = {},
			Jobs = {},
			Memos = {},
			Marked = {},
			MarkGuesses = {},
			MarksAt = 0,
			ScaledAt = 0,
			Resize = false,
			Fits = {},
			Remark = true,
			DiggingAt = clock(),
			Placed = {},
			Pops = {},
			Spots = {},
			Taken = {},
			Stands = {},
			Costs = {},
			Links = {},
			Guesses = {},
			Rocks = {},
			Overlays = {},
			Seen = {},
			OutSince = {},
			Near = false,
			Replan = true,
			Squeeze = 1,
			Relaxed = false,
			Sculpted = false,
			Parts = 0,
			Stuck = false,
			Dirty = true,
			Restock = true,
			Lights = {},
			Relight = true,
			Movers = {},
			Remove = false,
			MovedAt = 0,
			Turned = 0,
		}
		towns[state.TownId] = fresh
		return
	end
	local count = #town.State.Buildings
	town.State = copied(state)
	town.DiggingAt = clock()
	staleMarks(town)
	table.clear(town.Spots)
	town.Dirty, town.Restock = true, true
	if #state.Buildings ~= count then
		town.Replan = true
		town.Squeeze, town.Relaxed = 1, false
	end
	local plan = town.Plan
	for _, building in state.Buildings do
		if plan and town.Seen[building.Grid] and plan.Buildings[building.Id] == nil then
			town.Replan = true
		end
	end
end

-- What changed, as Shared/KingdomPatch sends it. Do not call it with a state that is not there yet.
function CityRenderer.Patch(host: Model, patch: { [string]: any })
	local town = townOf(host)
	if town == nil then
		return
	end
	local state = town.State :: any
	for key, value in patch do
		if key ~= "Buildings" and key ~= "Land" and key ~= "Removed" and key ~= "Cleared" then
			state[key] = value
		end
	end
	for _, key in patch.Cleared or {} do
		state[key] = nil
	end
	for id, land in patch.Land or {} do
		state.Land[id] = land
	end
	if patch.Digging then
		town.DiggingAt = clock()
	end
	if patch.Marks or patch.Land then
		staleMarks(town)
	end
	if patch.Removed or patch.Buildings then
		town.Restock = true
		local places: { [number]: number } = {}
		local list = town.State.Buildings
		local gone: { [number]: boolean } = {}
		for _, id in patch.Removed or {} do
			gone[id] = true
		end
		for index = #list, 1, -1 do
			if gone[list[index].Id] then
				town.Spots[list[index].Grid] = nil
				table.remove(list, index)
				town.Replan, town.Squeeze, town.Relaxed = true, 1, false
			end
		end
		for index, building in list do
			places[building.Id] = index
		end
		for _, building in (patch.Buildings or {}) :: { Building } do
			local index = places[building.Id]
			local old = if index then list[index] else nil
			if moved(old, building) then
				town.Spots[building.Grid] = nil
				if old then
					town.Spots[old.Grid] = nil
				end
				town.Replan, town.Squeeze, town.Relaxed = true, 1, false
			elseif old and old.Level ~= building.Level then
				town.Replan = true
			end
			if index then
				list[index] = building
			else
				table.insert(list, building)
			end
		end
	end
	-- Goods and moods change all the time and are not seen here
	town.Dirty = town.Dirty
		or patch.Land ~= nil
		or patch.Buildings ~= nil
		or patch.Removed ~= nil
		or patch.Open ~= nil
		or patch.Flood ~= nil
		or patch.Golem ~= nil
		or patch.Tier ~= nil
		or patch.Cleared ~= nil
end

-- Behind the hero, or over the city. Whoever changes the view of the caverns alone (CavernLand.SetView) is followed too.
function CityRenderer.SetView(view: CavernLand.Look)
	if view ~= CavernLand.View() then
		CavernLand.SetView(view)
		lookAt = 0 -- other floors are seen at once
	end
end

-- Shows the levels of a cavern's ceiling on its floor, for who builds under it.
CityRenderer.ShowCeilings = CavernLand.ShowCeilings

-- Shows a stroke of the player's right away: chalk marks for "Dig" and "Unmark", and for "Floor" on a storey, changed land for
-- all others. If the
-- server does not agree it is taken back.
function CityRenderer.Guess(host: Model, id: GridId, cells: { number }, tool: string)
	local town = townOf(host)
	if town == nil then
		return
	end
	local cave = GridConfig.Grids[id].Kind == "Cave"
	local storey = StoreyLand.Is(id)
	if tool == "Dig" or tool == "Unmark" or (storey and tool == "Floor") then
		local marks = town.MarkGuesses[id] or {}
		town.MarkGuesses[id] = marks
		for _, cell in cells do
			marks[cell] = { On = tool ~= "Unmark", Until = clock() + StyleConfig.Cave.GuessSeconds }
		end
		staleMarks(town)
		return
	end
	local letter = if cave and tool == "Clear" then "1" else GUESSED[tool]
	if letter == nil then
		return
	end
	local guesses = town.Guesses[id] or {}
	town.Guesses[id] = guesses
	for _, cell in cells do
		if storey and tool == "Clear" then
			letter = Grid.Paints(town.State, id, cell, "Clear") -- a road back to floor, and floor away
		end
		guesses[cell] = { Tool = letter, Until = clock() + StyleConfig.Cave.GuessSeconds }
	end
	town.Dirty = true
	if tool == "Fill" then
		CityRenderer.Crumble(host, id, cells, true)
	end
end

-- Chips and dust out of the cells of a cave, wherever they can be seen: for cells that have just been dug ("Painted").
function CityRenderer.Crumble(host: Model, id: GridId, cells: { number }, fill: boolean?, most: number?)
	local town = townOf(host)
	local cavern = CavernLand.Is(id)
	if
		town == nil
		or not town.Seen[id]
		or (GridConfig.Grids[id].Kind ~= "Cave" and not cavern)
		or isMouth(host, id)
	then
		return
	end
	local carrier, limb = carrierOf(host, id)
	local land = town.Lands[id]
	local chips = if land then StyleConfig.Cave.Crumble.Chips[math.clamp(land.Level, 1, 4)] else 0
	chips = math.min(chips, most or chips)
	if carrier == nil or chips == 0 then
		return
	end
	local kind = GolemConfig.Kinds[town.State.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local turn = if GridConfig.Grids[id].Faces == "Back" then math.pi else 0
	for index, cell in cells do
		if index > StyleConfig.Cave.Crumble.Cells then
			break
		end
		-- In a cavern the chips fly up out of the rock
		local spot = if cavern
			then CFrame.new(Grid.Place(id, cell) + Vector3.new(0, CELL / 2, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
			else CFrame.new(CaveLand.Spot(id, cell)) * CFrame.Angles(0, turn, 0)
		local place = carrier.CFrame * scaled(limb * spot, town.Scale)
		Crumble.Cell(place, CELL * town.Scale, kind.Stone, chips, fill == true)
	end
end

function CityRenderer.Remove(townId: number)
	local town = towns[townId]
	if town then
		clear(town)
		town.Folder:Destroy()
		towns[townId] = nil
		Links.Conceal(townId, nil)
	end
end

-- A building's model while it stands in the world; its pivot is the middle of its ground.
function CityRenderer.BuildingModel(townId: number, id: number): Model?
	local town = towns[townId]
	local placed = if town then town.Placed[id] else nil
	return if placed and town.Seen[placed.Grid] then placed.Model else nil
end

-- Lets a building spring into place.
function CityRenderer.Pop(townId: number, id: number)
	local town = towns[townId]
	local placed = if town then town.Placed[id] else nil
	if town == nil or placed == nil or placed.Away or #placed.Bits > StyleConfig.Pop.MostParts then
		return
	end
	local count = 0
	for _ in town.Pops do
		count += 1
	end
	if count < StyleConfig.Pop.Most then
		town.Pops[id] = clock()
	end
end

-- The land of a grid as it is drawn now
function CityRenderer.LandModel(townId: number, id: GridId): Model?
	local town = towns[townId]
	local land = if town then town.Lands[id] else nil
	return if land and land.Handle then land.Handle.Model else nil
end

-- Whether a grid's land stands there in full, or nobody looks at it: then there is nothing to wait for
function CityRenderer.IsDrawn(townId: number, id: GridId): boolean
	local town = towns[townId]
	if town == nil then
		return false
	end
	local land = town.Lands[id]
	if town.Seen[id] ~= true then
		return land == nil or land.Away
	end
	return land ~= nil and land.Change == nil and town.Jobs[id] == nil
end

-- Where a cell's floor is in the world now, looking out of the cave or to the golem's front. Nil for a cavern on a body.
function CityRenderer.CellCFrame(host: Model, id: GridId, cell: number): CFrame?
	local carrier, limb = carrierOf(host, id)
	if carrier == nil or not Grid.IsCell(id, cell) or isMouth(host, id) then
		return nil
	end
	return carrier.CFrame * scaled(placeOf(id, cell, 0, limb), Body.Scale(host))
end

-- Can the player see a grid of this golem right now? People need not walk where nobody looks.
function CityRenderer.IsSeen(host: Model, id: GridId): boolean
	local town = townOf(host)
	return town ~= nil and town.Seen[id] == true and not isMouth(host, id)
end

-- For GolemController: how far the stones in front of a limb's or the skull's cave should be open, 0 or 100. They may only
-- open where the cave behind them is drawn. LimbDoors moves them.
function CityRenderer.DoorGoal(host: Model, id: GridId): number
	local town = townOf(host)
	if town == nil or town.Lands[id] == nil or not town.Seen[id] or town.DoorShutAt ~= nil then
		return 0
	end
	return if town.Host:GetAttribute("Stage") == true or (town.Mine and lookingInside()) then 100 else 0
end

-- Whether the player looks into just this cave. All limbs are open in the inside view, but only this one may put away the
-- stones that hang before it: they are the rock of its neighbours.
function CityRenderer.LooksInto(host: Model, id: GridId): boolean
	local town = townOf(host)
	return town ~= nil and town.Mine and focus == id
end

-- Parts in the world for a golem: what was counted, and what is allowed.
function CityRenderer.Count(townId: number): (number, number)
	local town = towns[townId]
	return if town then countParts(town) else 0, if town then limitOf(town) else 0
end

function CityRenderer.SetFocus(id: GridId?)
	if id == focus then
		return
	end
	focus = id
	if GridConfig.Caverns then
		cutRock()
		lookAt = 0 -- other floors are seen at once
	end
	for _, town in towns do
		if town.Mine then
			town.Replan, town.Dirty, town.Remove = true, true, true
			town.Squeeze, town.Relaxed = 1, false
		end
	end
end

function CityRenderer.SetQuality(name: QualityName)
	if name == quality then
		return
	end
	quality = name
	Shade.Set(name, root)
	for _, town in towns do
		town.Replan, town.Dirty, town.Relight, town.Remove = true, true, true, true
		town.Squeeze, town.Relaxed = 1, false
	end
end

-- Picking ------------------------------------------------------------------------------------------------------------

-- How far along a ray a box round the origin of `frame` is entered; nil when it is missed
local function hitBox(from: Vector3, along: Vector3, low: Vector3, high: Vector3): number?
	local enter, leave = 0, math.huge
	for axis = 1, 3 do
		local start = if axis == 1 then from.X elseif axis == 2 then from.Y else from.Z
		local pace = if axis == 1 then along.X elseif axis == 2 then along.Y else along.Z
		local a = if axis == 1 then low.X elseif axis == 2 then low.Y else low.Z
		local b = if axis == 1 then high.X elseif axis == 2 then high.Y else high.Z
		if math.abs(pace) < 1e-6 then
			if start < a or start > b then
				return nil
			end
		else
			local t1, t2 = (a - start) / pace, (b - start) / pace
			enter = math.max(enter, math.min(t1, t2))
			leave = math.min(leave, math.max(t1, t2))
		end
	end
	return if enter <= leave then enter else nil
end

-- What a ray from the camera meets on a golem: the grid, the cell, and the building there if there is one. Rock is met at
-- its face, a hollow in the middle of its room.
function CityRenderer.Pick(ray: Ray, host: Model): (GridId?, number?, number?)
	local town = townOf(host)
	if town == nil then
		return nil, nil, nil
	end
	local bestGrid: GridId?, bestCell: number?, bestBuilding: number? = nil, nil, nil
	local best = math.huge
	local along = ray.Direction.Unit
	local above = focus ~= nil and StoreyLand.Is(focus) and CavernLand.View() == "Above"
	for _, id in ORDER do
		local carrier, limb = carrierOf(host, id)
		if not town.Seen[id] or carrier == nil or isMouth(host, id) then
			continue
		elseif above and id ~= focus and Inside.IsStaged(id) then
			continue -- what lies dimmed under the floor that is looked at is not touched
		end
		local grid = GridConfig.Grids[id]
		local base = carrier.CFrame * scaled(limb, town.Scale)
		local from = base:PointToObjectSpace(ray.Origin) / town.Scale
		local dir = base:VectorToObjectSpace(along)
		if grid.Kind == "Cave" then
			local out = if grid.Faces == "Back" then 1 else -1
			if dir.Z * out > -0.05 then
				continue -- from behind
			end
			local cells = cellsOf(town, id)
			-- The first rock from the face to the middle of the room, which may be a room's ceiling; else what lies there
			local face, middle = CaveLand.Spot(id, 1).Z, grid.Center.Z
			for step = 0, CAVE_LOOKS do
				local t = (face + (middle - face) * step / CAVE_LOOKS - from.Z) / dir.Z
				local place = from + dir * t
				local cell = if t > 0 then Grid.CellAt(id, Vector3.new(place.X, place.Y, middle)) else nil
				if cell == nil or t >= best then
					continue
				end
				if not Grid.IsDug(cells, cell) or step == CAVE_LOOKS then
					best, bestGrid, bestCell, bestBuilding = t, id, cell, nil
					break
				end
			end
		elseif CavernLand.Is(id) then
			-- The top of the rock where the ray comes down onto it, else a side of it, else the floor
			if dir.Y > -0.02 then
				continue
			end
			local cells = cellsOf(town, id)
			for step = 0, CAVERN_LOOKS do
				local height = CavernStyle.WallHigh * CELL * (1 - step / CAVERN_LOOKS)
				local t = (height - from.Y) / dir.Y
				local place = from + dir * t
				local cell = if t > 0 then Grid.CellAt(id, place) else nil
				if cell and t < best and (not Grid.IsDug(cells, cell) or step == CAVERN_LOOKS) then
					best, bestGrid, bestCell, bestBuilding = t, id, cell, nil
					break
				end
			end
		elseif StoreyLand.Is(id) then
			-- Its floor; from above also where none is laid yet
			local t = (Grid.HighOf(id) * CELL - from.Y) / dir.Y
			local cell = if dir.Y < -0.02 and t > 0 then Grid.CellAt(id, from + dir * t) else nil
			if cell and t < best and (above or string.sub(cellsOf(town, id), cell, cell) ~= "x") then
				best, bestGrid, bestCell, bestBuilding = t, id, cell, nil
			end
		elseif dir.Y < -0.02 then
			local shelf = grid.Shelf
			for step = 0, if shelf then math.ceil(grid.Rows / shelf.Rows) - 1 else 0 do
				local height = grid.Center.Y - (if shelf then shelf.Drop * step else 0)
				local t = Grid.Meets(id, from, dir, step)
				if t <= 0 or t >= best then
					continue
				end
				local place = from + dir * t
				local cell = Grid.CellAt(id, Vector3.new(place.X, height, place.Z))
				if cell and string.sub(Grid.Start(id), cell, cell) ~= "x" then
					local _, row = Grid.At(id, cell)
					if Grid.Shelf(id, row) == step then
						best, bestGrid, bestCell, bestBuilding = t, id, cell, nil
					end
				end
			end
		end
		for _, building in town.State.Buildings do
			local entry = CityConfig[building.Kind]
			if building.Grid ~= id or entry == nil then
				continue
			end
			local stand = placeOf(id, building.Plot, building.Turn, CFrame.identity, building.Kind)
			local deep = if grid.Kind == "Cave" then math.min(entry.Fit.D, CityStyle.CaveDepth) else entry.Fit.D
			local w, d, h = entry.Fit.W * CELL / 2 * 0.94, deep * CELL / 2 * 0.94, entry.Fit.H * CELL * 0.85
			local bottom = if entry.Hangs then CELL - h else -Grid.Foot(id, building.Kind, building.Plot, building.Turn) -- its stone base as well
			local low, high = Vector3.new(-w, bottom, -d), Vector3.new(w, math.max(bottom, 0) + h, d)
			local t = hitBox(stand:PointToObjectSpace(from), stand:VectorToObjectSpace(dir), low, high)
			-- A little nearer than the ground it stands on
			if t and t < best + CELL * 0.5 then
				best, bestGrid, bestCell, bestBuilding = math.min(t, best), id, building.Plot, building.Id
			end
		end
	end
	return bestGrid, bestCell, bestBuilding
end

-- Ghosts -------------------------------------------------------------------------------------------------------------

type GhostShown = {
	Model: Model,
	Root: BasePart,
	Weld: Weld,
	Offset: CFrame,
	Key: string,
	Ok: boolean?,
	Tint: { BasePart },
}
local ghost: GhostShown? = nil

function CityRenderer.ClearGhost()
	local shown = ghost
	if shown then
		shown.Model:Destroy()
		ghost = nil
	end
end

-- A building that is being placed: see-through, green where it may stand and red where not. Call it as often as you like;
-- only its place changes. It rides on the golem like everything else.
function CityRenderer.Ghost(host: Model, kind: string, id: GridId, plot: number, turn: number, ok: boolean)
	local entry = CityConfig[kind]
	local carrier, limb = carrierOf(host, id)
	if entry == nil or carrier == nil or not Grid.IsCell(id, plot) or isMouth(host, id) then
		CityRenderer.ClearGhost()
		return
	end
	local scale = Body.Scale(host)
	local place: "Cave" | "Deck" = if GridConfig.Grids[id].Kind == "Cave" then "Cave" else "Deck"
	-- Another part of the body gets a new one: moving it over would drag the body along
	local key = `{kind}|{place}|{scale}|{carrier.Name}`
	local shown = ghost
	if shown == nil or shown.Key ~= key or shown.Weld.Part0 ~= carrier then
		CityRenderer.ClearGhost()
		local model = Models.Build(kind, 1, "Simple", 1, CELL * scale, place)
		model.Name = "Ghost"
		local base = model.PrimaryPart :: BasePart
		-- The ground it takes
		local plate = Instance.new("Part")
		local deep = if place == "Cave" then math.min(entry.Fit.D, CityStyle.CaveDepth) else entry.Fit.D
		plate.Size = Vector3.new(entry.Fit.W, 0.12, deep) * CELL * scale
		plate.CanCollide, plate.CanQuery, plate.CanTouch = false, false, false
		plate.Massless = true
		plate.RootPriority = -127
		plate.Name = "Ground"
		local joint = Instance.new("Weld")
		joint.Part0, joint.Part1 = base, plate
		joint.C0 = base.PivotOffset * CFrame.new(0, (if entry.Hangs then CELL else 0.012) * scale, 0)
		joint.Parent = plate
		plate.Parent = model
		local tint: { BasePart } = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CastShadow = false
				part.Transparency = if part == plate then 0.35 else 0.4
				table.insert(tint, part)
			end
		end
		local at = scaled(placeOf(id, plot, turn, limb, kind), scale)
		model:PivotTo(carrier.CFrame * at)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = carrier, base
		weld.C0 = at * base.PivotOffset:Inverse()
		weld.Parent = base
		model.Parent = root
		local fresh: GhostShown =
			{ Model = model, Root = base, Weld = weld, Offset = base.PivotOffset:Inverse(), Key = key, Tint = tint }
		ghost, shown = fresh, fresh
	end
	local now = shown :: GhostShown
	if now.Ok ~= ok then
		now.Ok = ok
		local color = if ok then LandStyle.Colors.Good else LandStyle.Colors.Bad
		for _, part in now.Tint do
			part.Color = color
			part.Material = if part.Name == "Ground" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	now.Weld.C0 = scaled(placeOf(id, plot, turn, limb, kind), scale) * now.Offset
end

return table.freeze(CityRenderer)
