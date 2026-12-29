--!strict
-- Makes a battlefield (WAR.md, "Battlefields") out of the numbers of Shared/World/Battlefield: ground and ponds in Terrain, trees and
-- rocks of its region, the castle with a gate that breaks, and an unseen ring so that nobody gets lost behind the hills. One at a
-- time; the next one takes its place. All of it is under workspace.Battlefield, the castle under workspace.Battlefield.Castle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ground = require(script.Parent.Ground)
local Kit = require(script.Parent.Kit)
local Realms = require(script.Parent.Realms)
local Shared = ReplicatedStorage.Shared
local Battlefield = require(Shared.World.Battlefield)
local FieldConfig = require(Shared.Config.FieldConfig)
local IslandConfig = require(Shared.Config.IslandConfig)
local Models = require(Shared.Models)
local WorldConfig = require(Shared.Config.WorldConfig)

export type Built = {
	Folder: Model,
	Castle: Model?,
	BreakGate: () -> (),
	Destroy: () -> (),
}

local CHUNK: number = IslandConfig.Chunk
local REACH: number = FieldConfig.Reach
local NATURE = "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local FARM = 34 -- studs: the long side of a bed of crops
local ATTRIBUTES = { "BattleRegion", "BattleNight", "BattleAbove" }

-- What grows there: the model, how often, and its size times FieldConfig.Scenery.Size
type Plant = { string | number }
local WILD: { [string]: { Plant } } = {
	Home = { { "Oak", 5, 1 }, { "Oak2", 4, 1 }, { "Birch", 3, 0.9 }, { "Bush", 4, 1.2 }, { "Boulder", 1, 0.9 } },
	Fen = { { "Birch", 4, 0.9 }, { "Reeds", 6, 1.3 }, { "Bush", 4, 1.2 }, { "Log", 2, 1.2 }, { "Oak2", 1, 0.8 } },
	Frostcrown = { { "Pine", 9, 1.1 }, { "Rock", 3, 1.2 }, { "Boulder", 2, 1.2 } },
	Downs = { { "Bush", 6, 1.2 }, { "Oak", 2, 0.9 }, { "Lavender", 4, 1.4 }, { "Boulder", 2, 1 } },
	Rest = { { "Birch", 4, 1 }, { "Oak", 3, 1 }, { "Rock", 3, 1.4 }, { "Fern", 3, 1.4 } },
	Elderwood = { { "Pine", 6, 1.2 }, { "Oak", 5, 1.2 }, { "Fern", 5, 1.5 }, { "Stump", 2, 1.2 }, { "Log", 1, 1.3 } },
	RedSteps = { { "Rock", 5, 1.5 }, { "Boulder", 4, 1.4 }, { "Bush", 2, 0.9 }, { "Stump", 1, 1 } },
	Shallows = { { "Rock", 4, 1.2 }, { "Reeds", 4, 1.2 }, { "Bush", 4, 1.1 }, { "Boulder", 2, 1 } },
}
-- And low things where the armies stand
local LOW: { [string]: { string } } = {
	Home = { "Flowers", "Daisy", "Tuft", "Poppy" },
	Fen = { "Tuft", "Reeds", "Tuft" },
	Frostcrown = { "Pebbles" },
	Downs = { "Lavender", "Tuft", "Poppy" },
	Rest = { "Daisy", "Tuft", "Fern" },
	Elderwood = { "Fern", "Tuft" },
	RedSteps = { "Pebbles" },
	Shallows = { "Pebbles", "Tuft" },
}

local FieldBuilder = {}

local written: { Region3 } = {}

local function clearGround()
	for _, region in written do
		workspace.Terrain:FillBlock(region.CFrame, region.Size, Enum.Material.Air)
	end
	table.clear(written)
end

local function writeGround(field: Battlefield.Field)
	local fresh = os.clock()
	local squares: { { number } } = {}
	for x = field.X - REACH, field.X + REACH - 1, CHUNK do
		for z = field.Z - REACH, field.Z + REACH - 1, CHUNK do
			local far = (x + CHUNK / 2 - field.X) ^ 2 + (z + CHUNK / 2 - field.Z) ^ 2
			table.insert(squares, { x, z, far })
		end
	end
	table.sort(squares, function(a: { number }, b: { number }): boolean
		return a[3] < b[3]
	end)
	for _, square in squares do
		local region, channels = Ground.Voxels(square[1], square[2], field)
		workspace.Terrain:WriteVoxelChannels(region, 4, channels)
		table.insert(written, region)
		if os.clock() - fresh > FieldConfig.Prepare then
			task.wait()
			fresh = os.clock()
		end
	end
end

local function slopeAt(field: Battlefield.Field, x: number, z: number): number
	local dx = field.HeightAt(x + 5, z) - field.HeightAt(x - 5, z)
	local dz = field.HeightAt(x, z + 5) - field.HeightAt(x, z - 5)
	return math.sqrt(dx * dx + dz * dz) / 10
end

-- The crops of a field that is seen from above
local function farm(folder: Instance, field: Battlefield.Field)
	local above = FieldConfig.Above
	if field.Spec.Above ~= true or not above.FarmRegions[field.Region] then
		return
	end
	local dice = Kit.Dice(31)
	for _, plot in above.Farms do
		local data = Models.Data("WorldHome", plot.Grows)
		local size = FARM / math.max(data.Size.X, data.Size.Z)
		local wide, long = data.Size.X * size + 3, data.Size.Z * size + 3
		for column = 1, plot.Wide do
			for row = 1, plot.Long do
				local x = field.X + plot.X + (column - (plot.Wide + 1) / 2) * wide
				local z = field.Z + plot.Z + (row - (plot.Long + 1) / 2) * long
				Models.Place(
					folder,
					"WorldHome",
					plot.Grows,
					CFrame.new(x, field.HeightAt(x, z), z)
						* CFrame.Angles(0, if dice.Range(0, 1) < 0.5 then 0 else math.pi, 0),
					size,
					{ Tint = above.CropTints[plot.Grows] }
				)
			end
		end
	end
end

local function inFarm(field: Battlefield.Field, x: number, z: number): boolean
	if field.Spec.Above == true and FieldConfig.Above.FarmRegions[field.Region] then
		for _, plot in FieldConfig.Above.Farms do
			if math.abs(x - field.X - plot.X) < 62 and math.abs(z - field.Z - plot.Z) < 48 then
				return true
			end
		end
	end
	return false
end

local function plant(folder: Instance, field: Battlefield.Field)
	local sourceX = field.SourceOf(field.X, field.Z)
	local dice = Kit.Dice(math.floor(math.abs(sourceX)) + 11)
	local list = WILD[field.Region] or WILD.Home
	local sum = 0
	for _, row in list do
		sum += row[2] :: number
	end
	local flat = field.Spec.Flat or FieldConfig.Flat
	local castle = field.Castle
	local above = field.Spec.Above == true
	local woods = FieldConfig.Above.Woods
	local count = 0
	local function free(x: number, z: number, room: number): boolean
		for _, start in field.Starts do
			-- Behind them is the camera
			local back = math.sign(start.X - field.X)
			local dx, dz = (x - start.X) * back, z - start.Z
			if
				room > 20
				and math.abs(dz) < FieldConfig.Clear
				and dx > -FieldConfig.Clear
				and dx < FieldConfig.Clear * 2
			then
				return false
			end
		end
		if room > 20 and above and (math.abs(z - field.Z) < FieldConfig.Above.Open or inFarm(field, x, z)) then
			return false
		end
		local road = field.Spec.Road
		if road and math.abs(x - field.X) < road + room then
			return false
		end
		return castle == nil or (x - castle.X) ^ 2 + (z - castle.Z) ^ 2 > (castle.Radius + room) ^ 2
	end
	local from = if above then woods.From else flat + 20
	for _ = 1, if above then woods.Tries else FieldConfig.Scenery.Tries do
		if count >= (if above then woods.Most else FieldConfig.Scenery.Most) then
			break
		end
		local turn, out = dice.Range(0, math.pi * 2), math.sqrt(dice.Range((from / 640) ^ 2, 1)) * 640
		local x, z = field.X + math.cos(turn) * out, field.Z + math.sin(turn) * out
		-- In groves, with open land between them
		local grove = math.noise(x / 95, 1.7, z / 95) + dice.Range(-0.25, 0.25)
		local height = field.HeightAt(x, z)
		if grove < 0.02 or height < WorldConfig.WaterLevel + 2 or slopeAt(field, x, z) > 0.75 or not free(x, z, 40) then
			continue
		end
		local pick = dice.Range(0, sum)
		local row = list[1]
		for _, one in list do
			row = one
			pick -= one[2] :: number
			if pick <= 0 then
				break
			end
		end
		local size = (row[3] :: number) * FieldConfig.Scenery.Size * dice.Range(0.8, 1.2)
		Models.Place(
			folder,
			NATURE,
			row[1] :: string,
			CFrame.new(x, height - 0.4, z) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0),
			size,
			{ Shadow = above or count % 3 == 0 }
		)
		count += 1
	end
	local low = LOW[field.Region] or LOW.Home
	for _ = 1, 70 do
		local turn, out = dice.Range(0, math.pi * 2), math.sqrt(dice.Range(0, 1)) * (flat + 60)
		local x, z = field.X + math.cos(turn) * out, field.Z + math.sin(turn) * out
		local height = field.HeightAt(x, z)
		if height > WorldConfig.WaterLevel + 2 and free(x, z, 10) then
			Models.Place(
				folder,
				NATURE,
				dice.Pick(low),
				CFrame.new(x, height, z) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0),
				dice.Range(1.1, 1.7)
			)
		end
	end
end

local function closeIn(folder: Instance, field: Battlefield.Field)
	local many = 28
	local radius = field.Radius + 14
	for index = 1, many do
		local turn = index / many * math.pi * 2
		local frame = CFrame.new(field.X, 0, field.Z) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 120, radius)
		local wall = Kit.Box(
			folder,
			frame,
			Vector3.new(2 * math.pi * radius / many + 8, 400, 4),
			WHITE,
			{ Name = "Edge", Transparency = 1, Collide = true }
		)
		wall.CanQuery = false
	end
end

-- The castle, as big as the land round it, and planks in its gate
local function raise(folder: Model, field: Battlefield.Field): (Model?, Model?)
	local castle = field.Castle
	if castle == nil then
		return nil, nil
	end
	local model = Instance.new("Model")
	model.Name = "Castle"
	local inner = Kit.Folder(model, castle.Id)
	local foot = Vector3.new(castle.X, 0, castle.Z)
	Realms.Castle(inner, castle.Id, CFrame.lookAt(foot, Vector3.new(castle.GateX, 0, castle.GateZ)))
	Kit.Grow(inner, foot, FieldConfig.Zoom)
	model.Parent = folder

	local gate = Instance.new("Model")
	gate.Name = "Gate"
	local wide, high = 40, 34
	local at = CFrame.new(castle.GateX, 0, castle.GateZ)
	for index = 0, 6 do
		local shade = 0.9 + (index % 3) * 0.08
		Kit.Box(
			gate,
			at * CFrame.new(0, high / 2, (index - 3) * wide / 7),
			Vector3.new(3, high, wide / 7 - 0.3),
			Color3.fromRGB(math.floor(112 * shade), math.floor(78 * shade), math.floor(50 * shade)),
			{ Name = "Plank", Material = Enum.Material.Wood, Shadow = true }
		)
	end
	for _, y in { 7, 26 } do
		Kit.Box(
			gate,
			at * CFrame.new(-1.8, y, 0),
			Vector3.new(1, 2.6, wide),
			Color3.fromRGB(74, 76, 82),
			{ Name = "Iron", Material = Enum.Material.Metal }
		)
	end
	Kit.Box(
		gate,
		at * CFrame.new(0, high / 2, 0),
		Vector3.new(8, high, wide + 2),
		WHITE,
		{ Name = "Solid", Transparency = 1, Collide = true }
	)
	gate.Parent = folder
	return model, gate
end

-- Takes a few seconds, and yields
function FieldBuilder.Build(field: Battlefield.Field): Built
	local old = workspace:FindFirstChild("Battlefield")
	if old then
		old:Destroy()
	end
	clearGround()
	local folder = Instance.new("Model")
	folder.Name = "Battlefield"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	closeIn(Kit.Folder(folder, "Edges"), field)
	plant(Kit.Folder(folder, "Wild"), field)
	farm(Kit.Folder(folder, "Farm"), field)
	local castle, gate = raise(folder, field)
	folder.Parent = workspace
	writeGround(field)
	workspace:SetAttribute("BattleRegion", field.Region)
	workspace:SetAttribute("BattleNight", field.Spec.Night == true)
	workspace:SetAttribute("BattleAbove", field.Spec.Above == true)

	return {
		Folder = folder,
		Castle = castle,
		BreakGate = function()
			if gate then
				gate:Destroy()
				gate = nil
			end
		end,
		Destroy = function()
			-- The ground stays until the next one is written: nobody sees it
			folder:Destroy()
			for _, name in ATTRIBUTES do
				workspace:SetAttribute(name, nil)
			end
		end,
	}
end

return table.freeze(FieldBuilder)
