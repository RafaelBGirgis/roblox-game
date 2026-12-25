--!strict
-- Barrels, benches, lamps and flower beds from Blender between the houses of the player's own town. Where they stand
-- follows from the cells and the buildings alone (Plan), so a town looks the same every time; only the nearest are drawn.
-- They are figures as the tiny people are, and CityPeople, which knows where everybody looks, calls Step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local PROPS = require(Shared.Config.StreetPropsConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local Meshed = require(script.Parent.Models.Meshed)
local PeopleFigure = require(script.Parent.PeopleFigure)

type GridId = KingdomTypes.GridId
type KingdomState = KingdomTypes.KingdomState

export type Spot = { Id: string, Grid: GridId, Cell: number, Key: string, At: Vector3, Yaw: number }
export type Street = {
	Spots: { [GridId]: { Spot } },
	Looks: { [GridId]: string }, -- what the spots of a district were worked out from
	Drawn: { [string]: { Spot: Spot, Figure: PeopleFigure.Figure } },
	Planned: number,
	Looked: number,
}
type Ride = (figure: PeopleFigure.Figure, id: GridId) -> ()

local StreetProps = {}

local CELL = GridConfig.Cell
local FREE, ROAD = 46, 114 -- "." and "r"
local SIDES = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local WHITE = Color3.new(1, 1, 1)
local hash = Kit.Hash

function StreetProps.New(): Street
	return { Spots = {}, Looks = {}, Drawn = {}, Planned = -math.huge, Looked = -math.huge }
end

local function pick(list: { string }, dice: number): string
	return list[1 + math.floor(dice * #list) % #list]
end

-- Everything a district has room for. Beside a building or a road no tree ever grows (DeckLand), so nothing is in the way.
function StreetProps.Plan(state: KingdomState, id: GridId): { Spot }
	local spots: { Spot } = {}
	local grid, land = GridConfig.Grids[id], state.Land[id]
	if land == nil or grid.Kind ~= "Deck" then
		return spots
	end
	local cells = land.Cells
	local owner = Grid.Owner(id, state.Buildings)
	for cell = 1, grid.Columns * grid.Rows do
		if string.byte(cells, cell) ~= FREE or owner[cell] or Grid.IsWay(id, cell) then
			continue
		end
		local column, row = Grid.At(id, cell)
		local beside: KingdomTypes.Building? = nil
		local road = false
		local toX, toZ = 0, 0
		for _, side in SIDES do
			local c, r = column + side[1], row + side[2]
			if not Grid.Within(id, c, r) then
				continue
			end
			local other = Grid.Cell(id, c, r)
			local building = owner[other]
			if building and beside == nil then
				beside = building
				toX, toZ = side[1], side[2]
			elseif string.byte(cells, other) == ROAD then
				road = true
				if beside == nil then
					toX, toZ = side[1], side[2]
				end
			end
		end
		local dice = hash(cell * 1.71 + grid.Columns * 3)
		local key: string? = nil
		if road and beside == nil and (column + row * 2) % PROPS.LampEvery == 0 then
			key = pick(PROPS.Lamps, hash(cell + 31))
		elseif beside and dice < PROPS.BesideBuilding then
			local list = PROPS.BesideKind[beside.Kind] or PROPS.Beside[CityConfig[beside.Kind].Group]
			key = if list then pick(list, hash(cell * 2.3 + 7)) else nil
		elseif road and beside == nil and dice < PROPS.AlongRoad then
			key = pick(PROPS.Road, hash(cell * 2.3 + 7))
		end
		if key then
			-- The back to the house, the front to the road
			local face = if beside then math.atan2(toX, toZ) else math.atan2(-toX, -toZ)
			table.insert(spots, {
				Id = `{id}.{cell}.{key}`,
				Grid = id,
				Cell = cell,
				Key = key,
				At = Grid.Place(id, cell) + Vector3.new(toX, 0, toZ) * CELL * PROPS.Shift,
				Yaw = face + math.rad((hash(cell + 3) * 2 - 1) * PROPS.Turn),
			})
		end
	end
	return spots
end

local function plan(street: Street, state: KingdomState)
	local built: { [GridId]: { string } } = {}
	for _, building in state.Buildings do
		local id = building.Grid
		built[id] = built[id] or {}
		table.insert(built[id], `{building.Kind}{building.Plot}.{building.Turn}`)
	end
	for id, land in state.Land do
		local look = `{land.Cells}{if built[id] then table.concat(built[id], ",") else ""}`
		if street.Looks[id] ~= look then
			street.Looks[id] = look
			street.Spots[id] = StreetProps.Plan(state, id)
		end
	end
end

local function drop(street: Street, id: string)
	PeopleFigure.Destroy(street.Drawn[id].Figure)
	street.Drawn[id] = nil
end

function StreetProps.Clear(street: Street)
	for id in street.Drawn do
		drop(street, id)
	end
	street.Looked = -math.huge
end

-- `eyes`: where the camera looks, for each district in sight, from that district's body part in body units. `ride` puts a
-- figure on its district.
function StreetProps.Step(
	street: Street,
	state: KingdomState,
	quality: string,
	eyes: { [GridId]: Vector3 },
	ride: Ride,
	now: number
)
	if now - street.Looked < PROPS.Seconds then
		return
	end
	street.Looked = now
	local most = PROPS.Most[quality] or 0
	if most > 0 and now - street.Planned >= PROPS.PlanSeconds then
		street.Planned = now
		plan(street, state)
	end
	local near: { { Spot: Spot, Far: number } } = {}
	for id, eye in eyes do
		for _, spot in street.Spots[id] or {} do
			local far = (spot.At - eye).Magnitude
			table.insert(near, { Spot = spot, Far = if street.Drawn[spot.Id] then far * PROPS.Keep else far })
		end
	end
	table.sort(near, function(a: { Spot: Spot, Far: number }, b: { Spot: Spot, Far: number }): boolean
		return if a.Far == b.Far then a.Spot.Id < b.Spot.Id else a.Far < b.Far
	end)
	local wanted: { [string]: boolean } = {}
	for index = 1, math.min(most, #near) do
		wanted[near[index].Spot.Id] = true
	end
	for id, drawn in street.Drawn do
		if wanted[id] then
			-- The golem may have got another body
			ride(drawn.Figure, drawn.Spot.Grid)
			PeopleFigure.SetLook(drawn.Figure, 3)
		else
			drop(street, id)
		end
	end
	local made = 0
	for index = 1, math.min(most, #near) do
		local spot = near[index].Spot
		if street.Drawn[spot.Id] then
			continue
		end
		local pieces = Meshed.Pieces(spot.Key)
		if pieces == nil then
			-- Not there yet. There is nothing plain in their place.
			continue
		end
		local figure = PeopleFigure.New()
		PeopleFigure.Dress(figure, PeopleFigure.FromMeshes(pieces, CELL, CFrame.identity, WHITE))
		ride(figure, spot.Grid)
		PeopleFigure.Move(figure, spot.At.X, spot.At.Y, spot.At.Z, 0, spot.Yaw, 0)
		PeopleFigure.SetLook(figure, 3)
		street.Drawn[spot.Id] = { Spot = spot, Figure = figure }
		made += 1
		if made >= PROPS.PerStep then
			-- The rest at the next look, which comes sooner
			street.Looked = now - PROPS.Seconds + 0.1
			break
		end
	end
end

return table.freeze(StreetProps)
