--!strict
-- What the hero's own machine builds to walk on (HERO.md, "The client"): which grids, which blocks of them are new and
-- which are gone, the trusses of a ladder, and the door a hero stands in. Pure: client/Inside/Ground makes the parts.
--
-- Everything has a name that holds its grid and the key Shared/Inside gave it. The same name is always the same thing,
-- so a change of the kingdom makes only what is new and removes only what is gone.
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local Inside = require(script.Parent.Inside)
local InsideConfig = require(script.Parent.Config.InsideConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState

export type Truss = { Center: Vector3, Size: Vector3 }
export type Wanted = {
	Solids: { [string]: Inside.Box },
	Climbs: { [string]: Inside.Climb },
	Doors: { [string]: Inside.Door },
}

local InsideGround = {}

local TRUSS = 2 -- studs: a TrussPart is this thick, and as long as a multiple of it

-- The grid the hero is in, after it the floors above and below it, and those behind its doors that are open: what must be solid now. Each once.
function InsideGround.Grids(state: State, grid: GridId): { GridId }
	local list: { GridId } = { grid }
	if state.Open[grid] ~= true then
		return list
	end
	-- All floors above each other at once: one walks from one to the other, and may fall
	for _, floor in Grid.Storeys(grid) do
		if floor ~= grid and state.Open[floor] then
			table.insert(list, floor)
		end
	end
	for _, door in Inside.Doors(state, grid) do
		if door.Open and not table.find(list, door.To.Grid) then
			table.insert(list, door.To.Grid)
		end
	end
	return list
end

-- A door's name says where it leads and whether it is open as well: a door that opens is another door.
local function doorName(door: Inside.Door): string
	local to = door.Arrive
	return `{door.Grid}/{door.Key}/{if door.Open then "open" else "shut"}/{to.X},{to.Y},{to.Z}`
end

-- Everything of one grid, by name
function InsideGround.Wanted(state: State, grid: GridId): Wanted
	local wanted: Wanted = { Solids = {}, Climbs = {}, Doors = {} }
	for _, box in Inside.Solids(state, grid) do
		wanted.Solids[`{grid}/{box.Key}`] = box
	end
	for _, climb in Inside.Climbs(state, grid) do
		wanted.Climbs[`{grid}/{climb.Key}`] = climb
	end
	for _, door in Inside.Doors(state, grid) do
		wanted.Doors[doorName(door)] = door
	end
	return wanted
end

-- What to make and what to remove so that `have` becomes `want`: two lists of names, in order
function InsideGround.Diff(have: { [string]: any }, want: { [string]: any }): ({ string }, { string })
	local add: { string }, drop: { string } = {}, {}
	for name in want do
		if have[name] == nil then
			table.insert(add, name)
		end
	end
	for name in have do
		if want[name] == nil then
			table.insert(drop, name)
		end
	end
	table.sort(add)
	table.sort(drop)
	return add, drop
end

-- The trusses that fill a ladder's block, side by side. A truss is two studs thick and a multiple of two long: one that
-- would be too short goes deeper into the ground it stands on, never higher than the ledge it leads to.
function InsideGround.Trusses(climb: Inside.Climb): { Truss }
	local size, center = climb.Size, climb.Center
	local tall = math.max(TRUSS, math.ceil(size.Y / TRUSS - 1e-6) * TRUSS)
	local top = center.Y + size.Y / 2
	local count = math.max(1, math.floor(size.X / TRUSS + 1e-6))
	local left = center.X - count * TRUSS / 2
	local trusses: { Truss } = {}
	for index = 1, count do
		table.insert(trusses, {
			Center = Vector3.new(left + (index - 0.5) * TRUSS, top - tall / 2, center.Z),
			Size = Vector3.new(TRUSS, tall, TRUSS),
		})
	end
	return trusses
end

-- The open door whose block a place is in, or nearly (InsideConfig.Reach)
function InsideGround.DoorAt(doors: { [string]: Inside.Door }, position: Vector3): Inside.Door?
	local reach = InsideConfig.Reach
	local found: Inside.Door? = nil
	for _, door in doors do
		local center, size = door.Center, door.Size
		if
			door.Open
			and math.abs(position.X - center.X) <= size.X / 2 + reach
			and math.abs(position.Y - center.Y) <= size.Y / 2 + reach
			and math.abs(position.Z - center.Z) <= size.Z / 2 + reach
			and (found == nil or door.Key < found.Key)
		then
			found = door
		end
	end
	return found
end

-- Is a grid a wall of rooms, seen from the front (a cave of KINGDOM.md), and to which side of Z is it open? A deck and a
-- cavern are floors.
function InsideGround.Wall(grid: GridId): (boolean, number)
	local config = GridConfig.Grids[grid]
	if (config.Kind :: string) ~= "Cave" then
		return false, -1
	end
	return true, if config.Faces == "Back" then 1 else -1
end

return table.freeze(InsideGround)
