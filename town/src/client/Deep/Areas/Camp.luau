--!strict
-- The camp (level 0): the little folk who live there, the shelf of finds and what lies around. DeepWorld's buildCamp
-- puts up the hall itself and calls Build.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampConfig = require(Shared.Config.Deep.Camp)
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)

local DeepModels = require(script.Parent.Parent.DeepModels)

type Piece = DeepModels.Piece
type Quality = DeepModels.Quality
type Put = (pieces: { Piece }, base: CFrame, parent: Instance) -> { BasePart }

local box, egg, drum, piece, turn = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Piece, DeepModels.Turn
local shade = DeepModels.Shade
local rgb = Color3.fromRGB

local WOOD, DARK_WOOD = rgb(134, 96, 62), rgb(84, 60, 44)
local IRON, DARK = rgb(86, 88, 98), rgb(30, 26, 26)
local LAMP = rgb(255, 206, 120)
local CLOTHS = { rgb(214, 98, 74), rgb(88, 146, 168), rgb(230, 178, 84), rgb(132, 168, 96) }
local SHELF = CampConfig.Shelf
local LEVELS = #DeepConfig.Levels

local Camp = {}

local finds = 0
local tokens: Folder? = nil
local shelfFrame = CFrame.identity

-- Folk --------------------------------------------------------------------------------------------------------------

-- About 7 studs tall, facing -Z: a round body under a big head, and the tool of the trade.
function Camp.Folk(key: string): { Piece }
	local folk: CampConfig.Folk? = nil
	for _, one in CampConfig.Folk do
		if one.Key == key then
			folk = one
		end
	end
	if folk == nil then
		return {}
	end
	local coat, hat, skin = folk.Coat, folk.Hat, CampConfig.Skin
	local list: { Piece } = {
		box(-0.9, 0.4, -0.2, 1.3, 0.8, 1.9, DARK_WOOD),
		box(0.9, 0.4, -0.2, 1.3, 0.8, 1.9, DARK_WOOD),
		egg(0, 2.5, 0, 4, 3.8, 3.4, coat),
		box(0, 2, 0, 3.7, 0.5, 3.3, shade(coat, -0.35)),
		egg(0, 5, -0.1, 3.4, 2.9, 3.1, skin, { Role = "Sway" }),
		piece("Ball", -0.7, 5.2, -1.5, Vector3.one * 0.6, DARK),
		piece("Ball", 0.7, 5.2, -1.5, Vector3.one * 0.6, DARK),
		egg(0, 4.6, -1.6, 0.9, 0.7, 0.9, shade(skin, -0.18)),
		egg(-2.2, 2.9, -0.2, 1, 2.6, 1.1, shade(coat, 0.12), { Role = "Sway", Turn = turn(0, 0, -14) }),
		piece("Ball", 0, 9.2, 0, Vector3.one * 0.7, CampConfig.Spark, { Neon = true, Role = "Float" }),
	}
	local function add(more: { Piece })
		table.move(more, 1, #more, #list + 1, list)
	end
	if key == "Smith" then
		add({
			-- A flat cap, an apron, and a hammer over the shoulder
			drum(0, 6.5, 0, 1.8, 0.7, hat),
			box(0, 6.3, -1.5, 2.6, 0.3, 1.2, shade(hat, -0.2)),
			box(0, 2.4, -1.6, 2.6, 2.6, 0.4, rgb(92, 70, 56)),
			egg(2.2, 3.4, -0.4, 1, 2.6, 1.1, shade(coat, 0.12), { Turn = turn(-50, 0, 14) }),
			drum(2.7, 5, -1.2, 0.25, 4, WOOD, { Turn = turn(-20, 0, 0) }),
			box(2.7, 7, -0.5, 1.4, 1.3, 2.4, IRON, { Turn = turn(-20, 0, 0) }),
		})
	elseif key == "Keeper" then
		add({
			-- A helmet with a lamp, a scarf, and a lantern on a pole
			egg(0, 6.2, 0, 3.6, 1.9, 3.4, hat),
			box(0, 5.7, 0, 4.2, 0.35, 4, shade(hat, -0.2)),
			piece("Ball", 0, 6.6, -1.6, Vector3.one * 0.9, LAMP, { Neon = true, Role = "Lamp" }),
			box(0, 3.9, -0.2, 3, 0.7, 3, rgb(214, 98, 74)),
			egg(2.2, 2.9, -0.2, 1, 2.6, 1.1, shade(coat, 0.12), { Role = "Sway", Turn = turn(0, 0, 14) }),
			drum(3, 4.2, -0.4, 0.22, 8.4, DARK_WOOD),
			box(3, 8.2, -1.1, 0.3, 0.3, 1.6, DARK_WOOD),
			box(3, 7.2, -1.8, 1, 1.5, 1, LAMP, { Neon = true, Role = "Sway" }),
		})
	else
		add({
			-- A tall soft hat, an apron, and a ladle
			drum(0, 6.5, 0, 1.5, 0.8, shade(hat, -0.12)),
			egg(0, 7.6, 0, 3.4, 2.2, 3.2, hat, { Role = "Sway" }),
			box(0, 2.4, -1.6, 2.4, 2.6, 0.4, hat),
			egg(2.2, 3.3, -0.5, 1, 2.6, 1.1, shade(coat, 0.12), { Role = "Sway", Turn = turn(-35, 0, 14) }),
			drum(2.6, 4.6, -1.4, 0.2, 3.4, WOOD, { Turn = turn(-25, 0, 0) }),
			egg(2.6, 6.2, -0.7, 1.3, 0.8, 1.3, IRON),
		})
	end
	return list
end

-- The shelf ---------------------------------------------------------------------------------------------------------

local function nicheAt(level: number, index: number): (number, number)
	return (index - 2) * SHELF.Wide, SHELF.Foot + (LEVELS - level) * SHELF.Row
end

-- A row for each level, the first on top; its lamp at the left has the colour of that level.
function Camp.Shelf(): { Piece }
	local wide, tall = SHELF.Wide * 3 + 2, LEVELS * SHELF.Row
	local list: { Piece } = {
		box(0, SHELF.Foot + tall / 2, 1.4, wide, tall + 1, 1, DARK),
		box(-wide / 2, (SHELF.Foot + tall) / 2 + 0.5, 0, 1.2, SHELF.Foot + tall + 1, 4.4, DARK_WOOD),
		box(wide / 2, (SHELF.Foot + tall) / 2 + 0.5, 0, 1.2, SHELF.Foot + tall + 1, 4.4, DARK_WOOD),
		box(-SHELF.Wide / 2, SHELF.Foot + tall / 2, 0.4, 0.6, tall, 3, DARK_WOOD),
		box(SHELF.Wide / 2, SHELF.Foot + tall / 2, 0.4, 0.6, tall, 3, DARK_WOOD),
		piece("Wedge", 0, SHELF.Foot + tall + 2.6, 0.4, Vector3.new(3.6, 3.2, wide / 2 + 1), WOOD, {
			Turn = turn(0, 90, 0),
		}),
		piece("Wedge", 0, SHELF.Foot + tall + 2.6, 0.4, Vector3.new(3.6, 3.2, wide / 2 + 1), WOOD, {
			Turn = turn(0, -90, 0),
		}),
	}
	-- The wedges meet in the middle
	list[6].At = CFrame.new(-wide / 4 - 0.5, SHELF.Foot + tall + 2.6, 0.4) * turn(0, 90, 0)
	list[7].At = CFrame.new(wide / 4 + 0.5, SHELF.Foot + tall + 2.6, 0.4) * turn(0, -90, 0)
	for row = 0, LEVELS do
		table.insert(list, box(0, SHELF.Foot + row * SHELF.Row, 0, wide + 1.6, 0.7, 4.8, WOOD))
	end
	for level = 1, LEVELS do
		local _, y = nicheAt(level, 1)
		local glow = DeepConfig.Levels[level].Glow
		table.insert(list, piece("Ball", -wide / 2, y + SHELF.Row / 2, -2.5, Vector3.one * 1.3, glow, { Neon = true }))
	end
	return list
end

-- What stands in a niche: the guardian's find is round, the group's a gem, the secret room's a coin.
function Camp.Token(level: number, index: number): { Piece }
	local x, y = nicheAt(level, index)
	local glow = DeepConfig.Levels[level].Glow
	local mid = y + 2.7
	local stand = drum(x, y + 0.7, -0.4, 1.5, 0.7, DARK_WOOD)
	if index == 1 then
		return { stand, piece("Ball", x, mid + 0.2, -0.4, Vector3.one * 3.2, glow, { Neon = true }) }
	elseif index == 2 then
		return { stand, box(x, mid + 0.3, -0.4, 2.4, 2.4, 2.4, glow, { Neon = true, Turn = turn(45, 0, 45) }) }
	end
	return {
		stand,
		piece("Cylinder", x, mid + 0.2, -0.4, Vector3.new(0.9, 3.2, 3.2), glow, {
			Neon = true,
			Turn = turn(0, 90, 0),
		}),
	}
end

local function drawTokens()
	local holder = tokens
	if holder == nil or holder.Parent == nil then
		tokens = nil
		return
	end
	holder:ClearAllChildren()
	for level = 1, LEVELS do
		for index = 1, 3 do
			if DeepSim.HasFind(finds, level, index) then
				for _, one in Camp.Token(level, index) do
					DeepModels.Make(one, shelfFrame, holder)
				end
			end
		end
	end
end

-- State.Finds; the shelf shows them from now on.
function Camp.SetFinds(new: number)
	if new ~= finds then
		finds = new
		drawTokens()
	end
end

-- Things around ---------------------------------------------------------------------------------------------------

local function pot(): { Piece }
	return {
		box(-2.4, 4, 0, 0.4, 8.6, 0.4, DARK_WOOD, { Turn = turn(0, 0, -17) }),
		box(2.4, 4, 0, 0.4, 8.6, 0.4, DARK_WOOD, { Turn = turn(0, 0, 17) }),
		box(0, 4, 2.2, 0.4, 8.6, 0.4, DARK_WOOD, { Turn = turn(-17, 0, 0) }),
		egg(0, 3, 0, 5, 3.6, 5, DARK),
		drum(0, 4.3, 0, 2.1, 0.5, rgb(206, 150, 70), { Neon = true }),
		piece("Ball", 0.4, 7.4, 0, Vector3.one * 1.8, rgb(240, 236, 226), { Clear = 0.6, Role = "Float" }),
	}
end

local function bedroll(color: Color3): { Piece }
	return {
		box(0, 0.4, 0, 4.4, 0.8, 9, color),
		piece("Cylinder", 0, 1.2, 4.6, Vector3.new(4.6, 2.2, 2.2), shade(color, -0.2)),
		box(0, 1, -3.4, 3.2, 0.7, 2, rgb(236, 228, 208)),
	}
end

local function stores(): { Piece }
	local list: { Piece } = {}
	for _, at in { { -3.4, 0 }, { 3, 1.6 } } do
		table.insert(list, drum(at[1], 3, at[2], 2.6, 6, WOOD))
		table.insert(list, drum(at[1], 1.6, at[2], 2.75, 0.6, IRON))
		table.insert(list, drum(at[1], 4.6, at[2], 2.75, 0.6, IRON))
	end
	table.insert(list, box(0.4, 2.4, -5.6, 5, 4.8, 5, shade(WOOD, 0.12), { Turn = turn(0, 18, 0) }))
	table.insert(list, box(0.4, 2.4, -5.6, 5.3, 0.7, 5.3, DARK_WOOD, { Turn = turn(0, 18, 0) }))
	table.insert(list, box(0.8, 6.4, -5.4, 3.4, 3.2, 3.4, WOOD, { Turn = turn(0, -24, 0) }))
	table.insert(list, piece("Ball", 0.8, 8.6, -5.4, Vector3.one * 1.6, LAMP, { Neon = true, Role = "Pulse" }))
	return list
end

-- Rails along Z, with a tub of ore on them.
local function cart(): { Piece }
	local list: { Piece } = {
		box(-2.6, 0.5, 0, 0.6, 0.6, 34, IRON),
		box(2.6, 0.5, 0, 0.6, 0.6, 34, IRON),
		box(0, 3.6, -4, 6.4, 4, 9, rgb(120, 84, 60)),
		box(0, 5.5, -4, 7, 0.6, 9.6, IRON),
		egg(0, 6, -4, 5.4, 2.6, 8, rgb(226, 128, 74)),
		piece("Ball", 1, 7, -5.4, Vector3.one * 1.5, rgb(255, 170, 90), { Neon = true, Role = "Pulse" }),
		box(0, 0.7, 16.6, 6.6, 1.4, 1, DARK_WOOD),
	}
	for _, z in { -11, 0, 11 } do
		table.insert(list, box(0, 0.2, z, 8, 0.4, 1.6, DARK_WOOD))
	end
	for _, z in { -7, -1 } do
		table.insert(list, piece("Cylinder", 0, 1.5, z, Vector3.new(6.6, 2.2, 2.2), DARK))
	end
	return list
end

-- From a pole here to one `length` away along -Z, `high` above the ground.
local function bunting(length: number, high: number, flags: number): { Piece }
	local list: { Piece } = {
		drum(0, high / 2, 0, 0.45, high, DARK_WOOD),
		drum(0, high / 2, -length, 0.45, high, DARK_WOOD),
		box(0, high - 0.6, -length / 2, 0.25, 0.25, length, rgb(214, 198, 160)),
	}
	for index = 1, flags do
		local share = (index - 0.5) / flags
		table.insert(
			list,
			box(0, high - 2.2, -length * share, 0.25, 3, 2.4, CLOTHS[index % #CLOTHS + 1], { Role = "Sway" })
		)
	end
	return list
end

local function table_(): { Piece }
	return {
		box(0, 3, 0, 8, 0.6, 4.6, WOOD),
		box(-3.2, 1.4, 0, 0.7, 2.8, 3.6, DARK_WOOD),
		box(3.2, 1.4, 0, 0.7, 2.8, 3.6, DARK_WOOD),
		drum(-1.8, 3.6, 0.2, 1, 0.6, rgb(236, 228, 208)),
		drum(1.6, 3.6, -0.4, 1, 0.6, rgb(236, 228, 208)),
	}
end

local function rack(): { Piece }
	return {
		box(-4, 4.5, 0, 0.7, 9, 0.7, DARK_WOOD),
		box(4, 4.5, 0, 0.7, 9, 0.7, DARK_WOOD),
		box(0, 8.8, 0, 9.4, 0.6, 0.8, WOOD),
		box(-2.2, 6.6, 0, 0.5, 3.8, 0.5, IRON, { Role = "Sway" }),
		box(0, 6.2, 0, 1.4, 4.6, 0.4, IRON, { Role = "Sway" }),
		box(2.2, 6.8, 0, 0.5, 3.4, 0.5, WOOD, { Role = "Sway" }),
		box(0, 1.2, -4, 7, 2.4, 3, DARK_WOOD),
		box(0, 2.3, -4, 6, 0.4, 2.2, rgb(96, 170, 214), { Neon = true, Clear = 0.3 }),
	}
end

local function lever(): { Piece }
	return {
		box(0, 1, 0, 3.4, 2, 3.4, IRON),
		drum(0, 4.4, -0.8, 0.3, 5.4, DARK_WOOD, { Turn = turn(-22, 0, 0) }),
		piece("Ball", 0, 7, -1.9, Vector3.one * 1.3, rgb(214, 98, 74)),
		drum(4.4, 0.9, 0.6, 2.2, 1.8, rgb(214, 198, 160)),
	}
end

local function light(): { Piece }
	return {
		box(0, 0.9, 0, 1.6, 1.8, 1.6, IRON),
		piece("Ball", 0, 2.5, 0, Vector3.one * 1.8, LAMP, { Neon = true, Role = "Pulse" }),
	}
end

type Thing = { X: number, Z: number, ToX: number, ToZ: number, Pieces: { Piece } }

-- The first come first where not everything is drawn
local function things(): { Thing }
	local list: { Thing } = {}
	local function at(x: number, z: number, toX: number, toZ: number, pieces: { Piece })
		table.insert(list, { X = x, Z = z, ToX = toX, ToZ = toZ, Pieces = pieces })
	end
	at(-9, -16, 0, 0, pot())
	at(-22, 58, 22, 58, bunting(44, 31, 7)) -- a gate before the stair
	at(-66, 48, 0, 0, bedroll(CLOTHS[1]))
	at(24, -40, 6, -62, cart())
	at(-74, 14, 0, 0, stores())
	at(-68, -24, 0, 0, bedroll(CLOTHS[2]))
	at(60, 44, 0, 0, bedroll(CLOTHS[3]))
	at(-28, 8, -16, -2, table_())
	at(50, 30, 30, 20, rack())
	at(-22, -56, 0, -62, lever())
	at(-70, -8, -46, -42, bunting(41, 26, 6))
	at(50, -44, 78, -12, bunting(42, 26, 6))
	at(44, 38, 0, 0, light())
	at(-38, -40, 0, 0, light())
	at(-24, -8, 0, 0, light())
	at(58, -66, 0, 0, light())
	return list
end

-- Building ----------------------------------------------------------------------------------------------------------

local function frameAt(x: number, z: number, toX: number, toZ: number): CFrame
	return DeepModels.Facing(DeepPlace.ToWorld(0, x, z), toX - x, toZ - z)
end

-- `put` is DeepWorld's, so that what sways and floats does. `later`: what may be built a frame or two on.
function Camp.Build(home: Folder, put: Put, later: { () -> () }, quality: Quality)
	local start = DeepConfig.Camp.Start
	for _, folk in CampConfig.Folk do
		local model = Instance.new("Model")
		model.Name = folk.Name
		put(Camp.Folk(folk.Key), frameAt(folk.X, folk.Z, start.X, start.Z), model)
		model.Parent = home
	end

	shelfFrame = frameAt(SHELF.X, SHELF.Z, 0, 0)
	local shelf = Instance.new("Model")
	shelf.Name = "Shelf"
	put(Camp.Shelf(), shelfFrame, shelf)
	local holder = Instance.new("Folder")
	holder.Name = "Finds"
	holder.Parent = shelf
	shelf.Parent = home
	tokens = holder
	drawTokens()

	local left = CampConfig.Parts[quality] or 0
	for _, thing in things() do
		local count = #thing.Pieces
		if count <= left then
			left -= count
			table.insert(later, function()
				put(thing.Pieces, frameAt(thing.X, thing.Z, thing.ToX, thing.ToZ), home)
			end)
		end
	end
end

return Camp
