--!strict
-- The tiny people. They walk the streets between front doors, wave when a request is done, run and tumble in a quake,
-- cheer while their giant gathers, and dance around the Town Square when he rests. During a festival everybody dances
-- the way that festival is danced. In dug caves (Shared/Cave) they walk, hop and climb wherever the player has made room,
-- use what stands there, gather round the heart and come running when somebody digs (client/Town/CavePaths, CaveWalk).
-- Residents walk among them in their own coat and hat, with their name overhead.
--
-- Each one is welded to the body and moved by changing that one weld, in the body's own space, so nobody ever lags
-- behind however fast the giant runs. Purely for looks: nothing here is told to the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
local CavePeopleConfig = require(Shared.Config.CavePeopleConfig)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local Town = script.Parent.Parent.Town
local CaveLadders = require(Town.CaveLadders)
local CavePaths = require(Town.CavePaths)
local CaveWalk = require(Town.CaveWalk)
local Deck = require(Town.Deck)
local Kit = require(Town.Kit)

type DistrictId = Types.DistrictId
type TownState = Types.TownState

type Activity = "Live" | "Panic" | "Wave" | "Cheer" | "Dance"

type Person = {
	Handle: Kit.Handle,
	Resident: string?, -- key of ResidentConfig
	District: DistrictId,
	Seed: number,
	Mode: "Walk" | "Enter" | "Stay" | "Leave",
	At: number, -- how far along the street
	Goal: number,
	Way: number, -- 1 or -1 along the street
	Door: Vector3?, -- where the walk ends, off the street
	Inside: number, -- 0 on the street .. 1 at the door
	Until: number, -- end of a stay
	Plot: number?, -- the building walked to
	Spot: Vector3?, -- a dancer's own place, instead of the door
	ToSquare: boolean, -- on the way to dance
	Place: Vector3, -- units, from the ground's middle
	Yaw: number,
	ArmsUp: boolean,
	Duck: number, -- radians they bend under a low ceiling
	Walk: CaveWalk.Walker?, -- in a cave district, instead of the street
}

-- A dug cave of one town
type Hollow = {
	District: DistrictId,
	Given: string?, -- as the state had it
	Dug: string,
	Houses: number, -- a number that changes with the buildings
	Graph: CavePaths.Graph,
	Dirty: boolean, -- the town's state has changed
	Built: number, -- when the paths were last worked out
	Ladders: { [number]: Kit.Handle },
	Shown: boolean,
	Picks: { Kit.Handle }, -- made when somebody first digs
	PicksOut: number, -- how many of them are to be seen
}

type Crowd = {
	People: { Person },
	Epoch: number,
	Scale: number,
	Detail: number,
	Dance: string, -- how they dance now
	PanicUntil: number,
	PanicFrom: number,
	WaveUntil: number,
	StillSince: number,
	Elapsed: number,
	Counted: number, -- when the number of people was last checked
	Squares: { [DistrictId]: Types.Building }, -- where each district dances
	Hollows: { [DistrictId]: Hollow },
}

local PeopleController = { Priority = 30 }

local STYLE = StyleConfig.People
local COUNT_SECONDS = 0.5
local ORDER: { DistrictId } = { "LeftShoulder", "RightShoulder", "Back", "Head", "Chest" }
local CAVES = CavePeopleConfig

local crowds: { [number]: Crowd } = {}
local caveDistricts: { DistrictId } = {}
local starts: { [DistrictId]: string } = {} -- what is dug before anybody has touched it
for districtId in DistrictConfig do
	local shape = Cave.Shape(districtId)
	if shape then
		table.insert(caveDistricts, districtId)
		starts[districtId] = Cave.Start(shape)
	end
end
local store: any
local renderer: any
local random = Random.new()

-- Streets ---------------------------------------------------------------------------------------------------------

local function pointAt(street: Deck.Street, along: number): Vector3
	local points = street.Points
	local rest = if street.Closed then along % street.Length else math.clamp(along, 0, street.Length)
	for i = 1, #points - (if street.Closed then 0 else 1) do
		local from, to = points[i], points[i % #points + 1]
		local length = (to - from).Magnitude
		if rest <= length then
			return from:Lerp(to, rest / length)
		end
		rest -= length
	end
	return points[if street.Closed then 1 else #points]
end

-- Per plot: where its door is, and the nearest point of the street
type DoorInfo = { Door: Vector3, Along: number }
local doors: { [DistrictId]: { DoorInfo } } = {}
for districtId, district in DistrictConfig do
	if district.Cave then
		continue -- no streets in there
	end
	local street = Deck.Street(districtId)
	local list: { DoorInfo } = {}
	for plot, place in district.Plots do
		local door = place + Body.Facing(districtId, plot) * 0.175
		local best, bestDistance = 0, math.huge
		for i = 0, 200 do
			local along = street.Length * i / 200
			local distance = (pointAt(street, along) - door).Magnitude
			if distance < bestDistance then
				best, bestDistance = along, distance
			end
		end
		list[plot] = { Door = door, Along = best }
	end
	doors[districtId] = list
end

-- Making people ---------------------------------------------------------------------------------------------------

local function pick(list: { Color3 }): Color3
	return list[random:NextInteger(1, #list)]
end

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 200, 60)

type HatMaker = (b: Kit.Sketch, h: number, coat: Color3) -> ()

-- 2 parts each, the one that makes the outline first: only that one is drawn at low quality
local hats: { [string]: HatMaker } = {
	Tall = function(b, h, coat)
		b:Drum(h * 0.36, h * 0.44, Kit.At(0, h * 1.12, 0), coat:Lerp(StyleConfig.Dark, 0.65), { Level = 2 })
		b:Drum(h * 0.62, h * 0.07, Kit.At(0, h * 0.92, 0), coat:Lerp(StyleConfig.Dark, 0.65), { Level = 3 })
	end,
	Wide = function(b, h)
		b:Drum(h * 0.86, h * 0.07, Kit.At(0, h * 0.92, 0, 6), StyleConfig.Straw, { Level = 2 })
		b:Blob(h * 0.4, h * 0.3, h * 0.4, Kit.At(0, h * 0.98, 0), StyleConfig.Straw, { Level = 3 })
	end,
	Hood = function(b, h, coat)
		b:Blob(h * 0.56, h * 0.56, h * 0.5, Kit.At(0, h * 0.8, h * 0.08), coat:Lerp(WHITE, 0.15), { Level = 2 })
		b:Drum(h * 0.52, h * 0.1, Kit.At(0, h * 0.56, 0), coat:Lerp(WHITE, 0.5), { Level = 3 })
	end,
	Cap = function(b, h, coat)
		b:Blob(h * 0.5, h * 0.34, h * 0.5, Kit.At(0, h * 0.9, h * 0.02), coat:Lerp(WHITE, 0.25), { Level = 2 })
		b:Block(
			h * 0.4,
			h * 0.05,
			h * 0.24,
			Kit.At(0, h * 0.86, -h * 0.28),
			coat:Lerp(StyleConfig.Dark, 0.4),
			{ Level = 3 }
		)
	end,
	Crown = function(b, h)
		b:Drum(h * 0.44, h * 0.2, Kit.At(0, h * 1.0, 0), GOLD, { Level = 2 })
		b:Ball(h * 0.17, Kit.At(0, h * 1.13, 0), Color3.fromRGB(226, 70, 80), { Level = 3 })
	end,
	Flower = function(b, h)
		b:Blob(h * 0.66, h * 0.13, h * 0.66, Kit.At(0, h * 0.97, 0, 10), Color3.fromRGB(255, 150, 190), { Level = 2 })
		b:Ball(h * 0.2, Kit.At(0, h * 1.03, 0), GOLD, { Level = 3 })
	end,
}

-- Coat and head; from medium quality a hat (or hair), at high quality arms to wave with. Residents never go bareheaded.
local function sketch(detail: number, residentId: string?, size: number): Kit.Sketch
	local b = Kit.Sketch()
	local resident = if residentId then ResidentConfig[residentId] else nil
	local h = STYLE.HeightUnits * size
	local shirt = if resident
		then Color3.fromRGB(resident.Color[1], resident.Color[2], resident.Color[3])
		else pick(STYLE.Shirts)
	-- A resident's coat is long and wide
	b:Drum(h * (if resident then 0.46 else 0.38), h * 0.58, Kit.At(0, h * 0.29, 0), shirt, { Level = 1 })
	b:Ball(h * 0.42, Kit.At(0, h * 0.74, 0), pick(STYLE.Skins), { Level = 1 })
	if resident then
		(hats[resident.Hat] or hats.Cap)(b, h, shirt)
	elseif random:NextNumber() < 0.5 then
		b:Drum(h * 0.5, h * 0.12, Kit.At(0, h * 0.9, 0), pick(STYLE.Hats), { Level = 3 })
	else
		b:Blob(h * 0.46, h * 0.26, h * 0.46, Kit.At(0, h * 0.86, h * 0.03), pick(STYLE.Hats), { Level = 3 })
	end
	b.Pivots.Arms = Kit.At(0, h * 0.46, 0)
	b:Block(
		h * 0.72,
		h * 0.13,
		h * 0.13,
		Kit.At(0, h * 0.46, 0),
		shirt:Lerp(WHITE, 0.25),
		{ Joint = "Arms", Level = 4 }
	)
	Kit.Reduce(b, detail)
	return b
end

-- At three heights, so that names in a crowd stay readable
local function nameOffset(residentId: string, scale: number): Vector3
	local step = ResidentConfig[residentId].Order % 3
	return Vector3.new(0, (STYLE.HeightUnits * 1.55 + step * 0.075) * scale, 0)
end

-- Shown by the engine only while the camera is near
local function addName(handle: Kit.Handle, residentId: string, scale: number)
	local resident = ResidentConfig[residentId]
	local sign = Instance.new("BillboardGui")
	sign.Name = "Name"
	sign.Size = UDim2.fromOffset(120, 18)
	sign.StudsOffsetWorldSpace = nameOffset(residentId, scale)
	sign.MaxDistance = STYLE.NameWithinUnits * scale
	sign.LightInfluence = 0
	sign.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 15
	label.Text = resident.Name
	label.TextColor3 = Color3.fromRGB(resident.Color[1], resident.Color[2], resident.Color[3]):Lerp(WHITE, 0.72)
	label.TextStrokeColor3 = StyleConfig.Dark
	label.TextStrokeTransparency = 0
	label.Parent = sign
	sign.Parent = handle.Root.Part
end

local function finishedIn(state: TownState, districtId: DistrictId): { Types.Building }
	local list = {}
	for _, building in state.Buildings do
		if building.District == districtId and building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow then
			table.insert(list, building)
		end
	end
	return list
end

local function squareIn(state: TownState, districtId: DistrictId): Types.Building?
	for _, building in state.Buildings do
		if
			building.District == districtId
			and building.Kind == "Square"
			and building.Progress >= 1
			and building.Health >= TownConfig.BrokenBelow
		then
			return building
		end
	end
	return nil
end

local function walkTo(person: Person, along: number)
	local street = Deck.Street(person.District)
	person.Goal = along
	person.Way = if along >= person.At then 1 else -1
	if street.Closed and math.abs(along - person.At) > street.Length / 2 then
		person.Way = -person.Way
	end
	-- From a doorstep, step back onto the street first
	person.Mode = if person.Inside > 0 then "Leave" else "Walk"
end

-- A door to visit, or just a stroll when nothing is built yet
local function newErrand(person: Person, state: TownState)
	local buildings = finishedIn(state, person.District)
	person.ToSquare = false
	person.Spot = nil
	if person.Inside <= 0 then
		person.Door = nil
	end
	if #buildings > 0 and random:NextNumber() < 0.8 then
		local plot = buildings[random:NextInteger(1, #buildings)].Plot
		person.Plot = plot
		walkTo(person, doors[person.District][plot].Along)
	else
		person.Plot = nil
		walkTo(person, random:NextNumber() * Deck.Street(person.District).Length)
	end
end

local function spawnPerson(
	crowd: Crowd,
	view: any,
	state: TownState,
	districtId: DistrictId,
	residentId: string?
): Person?
	local bodyPart = Body.Part(view.Host, districtId)
	local hollow = crowd.Hollows[districtId]
	if bodyPart == nil or (hollow == nil and DistrictConfig[districtId].Cave ~= nil) then
		return nil
	end
	-- Low tunnels are no place for big hats
	local size = if residentId then (if hollow then CAVES.ResidentSize else STYLE.ResidentSize) else 1
	local handle = Kit.Build(
		sketch(view.Level, residentId, size),
		if residentId then "Resident" else "Person",
		view.Scale,
		Body.DeckOffset(districtId, 1),
		bodyPart
	)
	for _, item in handle.Items do
		item.Part.CastShadow = false
	end
	if residentId then
		addName(handle, residentId, view.Scale)
	end
	handle.Model.Parent = view.Folder
	local along = if hollow then 0 else random:NextNumber() * Deck.Street(districtId).Length
	local person: Person = {
		Handle = handle,
		Resident = residentId,
		District = districtId,
		Seed = random:NextNumber() * 100,
		Mode = "Walk",
		At = along,
		Goal = along,
		Way = 1,
		Inside = 0,
		Until = 0,
		ToSquare = false,
		Place = if hollow then Vector3.zero else pointAt(Deck.Street(districtId), along),
		Yaw = 0,
		ArmsUp = false,
		Duck = 0,
	}
	if hollow then
		person.Walk = CaveWalk.New(hollow.Graph, random:NextNumber(), random :: any)
	else
		newErrand(person, state)
	end
	return person
end

-- How many figures each district should show: those with more finished buildings get more
local function share(crowd: Crowd, state: TownState, total: number, dancing: boolean): { [DistrictId]: number }
	local weights: { [DistrictId]: number } = {}
	local counts: { [DistrictId]: number } = {}
	for districtId in DistrictConfig do
		if state.Unlocked[districtId] then
			local weight = 0.6
			for _, building in finishedIn(state, districtId) do
				weight += if BuildingConfig[building.Kind].Decor then CAVES.DecorDraws else 1
			end
			local hollow = crowd.Hollows[districtId]
			if hollow then
				weight += #hollow.Graph.Ground * CAVES.GroundDraws
			end
			if dancing and squareIn(state, districtId) then
				weight += STYLE.Dancers
			elseif dancing and DistrictConfig[districtId].Cave then
				weight += STYLE.Dancers / 3 -- around the heart
			end
			weights[districtId] = weight
			counts[districtId] = 0
		end
	end
	for _ = 1, total do
		local best: DistrictId? = nil
		local most = 0
		for districtId, weight in weights do
			local claim = weight / (counts[districtId] + 1)
			if claim > most then
				best, most = districtId, claim
			end
		end
		if best then
			counts[best] += 1
		end
	end
	return counts
end

local function clearCrowd(crowd: Crowd)
	for _, person in crowd.People do
		Kit.Destroy(person.Handle)
	end
	crowd.People = {}
	for _, hollow in crowd.Hollows do
		for _, ladder in hollow.Ladders do
			Kit.Destroy(ladder)
		end
		for _, tool in hollow.Picks do
			Kit.Destroy(tool)
		end
	end
	crowd.Hollows = {}
end

local function recount(crowd: Crowd, view: any, state: TownState, dancing: boolean)
	table.clear(crowd.Squares)
	for districtId in DistrictConfig do
		local square = squareIn(state, districtId)
		if square then
			crowd.Squares[districtId] = square
		end
	end
	-- Residents first: every one of them on the own town, or the first few on a slow phone. They spread over the districts in the order they came.
	local limit = view.People
	local homes: { DistrictId } = {}
	for _, districtId in ORDER do
		if state.Unlocked[districtId] then
			table.insert(homes, districtId)
		end
	end
	local missing: { [string]: DistrictId } = {}
	local named = 0
	local most = if not view.Mine
		then limit
		elseif view.Level > 2 then math.huge
		else math.max(limit, STYLE.ResidentsLow)
	if limit > 0 and #homes > 0 then
		for i, id in state.Residents or {} do
			if ResidentConfig[id] and named < most then
				missing[id] = homes[(i - 1) % #homes + 1]
				named += 1
			end
		end
	end
	local total =
		math.clamp(math.ceil(math.floor(state.Population) / STYLE.PerVisible) - named, 0, math.max(limit - named, 0))
	local wanted = share(crowd, state, total, dancing)
	for i = #crowd.People, 1, -1 do
		local person = crowd.People[i]
		local id = person.Resident
		local stays = false
		if id then
			stays = missing[id] ~= nil and state.Unlocked[person.District] == true
			if stays then
				missing[id] = nil
			end
		else
			local left = wanted[person.District] or 0
			stays = left > 0
			wanted[person.District] = if stays then left - 1 else wanted[person.District]
		end
		if not stays then
			Kit.Destroy(person.Handle)
			table.remove(crowd.People, i)
		end
	end
	for id, districtId in missing do
		local person = spawnPerson(crowd, view, state, districtId, id)
		if person then
			table.insert(crowd.People, person)
		end
	end
	for districtId, short in wanted do
		for _ = 1, short do
			local person = spawnPerson(crowd, view, state, districtId)
			if person then
				table.insert(crowd.People, person)
			end
		end
	end
end

-- Moving ----------------------------------------------------------------------------------------------------------

local function advance(person: Person, state: TownState, activity: Activity, now: number, dt: number)
	local street = Deck.Street(person.District)
	local speed = STYLE.WalkUnits * (0.8 + 0.4 * Kit.Hash(person.Seed))
	if activity == "Panic" then
		speed *= STYLE.PanicSpeedup
	elseif person.ToSquare then
		speed *= 2
	end

	if person.Mode == "Walk" then
		local left = if street.Closed
			then (person.Goal - person.At) * person.Way % street.Length
			else math.abs(person.Goal - person.At)
		local stride = speed * dt
		if left <= stride then
			person.At = person.Goal
			if activity == "Panic" then
				-- No plan, just away
				walkTo(person, random:NextNumber() * street.Length)
			elseif person.Plot then
				person.Mode = "Enter"
			else
				person.Mode = "Stay"
				person.Until = now + random:NextNumber(0.6, 2.5)
			end
		else
			person.At = person.At + stride * person.Way
			if street.Closed then
				person.At %= street.Length
			end
		end
	elseif person.Mode == "Enter" then
		person.Inside = math.min(1, person.Inside + speed * dt / 0.12)
		if person.Inside >= 1 then
			person.Mode = "Stay"
			person.Until = now + random:NextNumber(1.5, 6)
		end
	elseif person.Mode == "Leave" then
		person.Inside = math.max(0, person.Inside - speed * dt / 0.12)
		if person.Inside <= 0 then
			person.Mode = "Walk"
			person.Door = nil
		end
	elseif now >= person.Until and activity ~= "Dance" then
		newErrand(person, state)
	end

	local plot = person.Plot
	if plot and person.Door == nil then
		person.Door = person.Spot or doors[person.District][plot].Door
	end
end

local function headToSquare(person: Person, plot: number, index: number)
	local angle = index * 2.4 -- spreads any number of dancers evenly
	person.ToSquare = true
	person.Plot = plot
	local centre = DistrictConfig[person.District].Plots[plot]
	-- On the square's paving
	person.Spot = centre + Vector3.new(math.cos(angle) * 0.14, 0.032, math.sin(angle) * 0.14)
	if person.Inside <= 0 then
		person.Door = nil -- otherwise leave the old doorstep first
	end
	walkTo(person, doors[person.District][plot].Along)
end

-- The way to look out at the world
local function outwardFrom(districtId: DistrictId, place: Vector3): Vector3
	return if districtId == "Back"
		then Vector3.zAxis
		elseif DistrictConfig[districtId].Cave then -Vector3.zAxis
		else place
end

-- What a dancer does on the spot: arms up or not, how they are held, and how far to hop and to lean
local function danceMoves(dance: string, beat: number, now: number, along: number): (boolean, CFrame, number, number)
	local h = STYLE.HeightUnits
	local raised = CFrame.new(0, h * 0.42, 0)
	if dance == "Sway" then
		-- Mouths full, they only rock from side to side
		return false, CFrame.identity, 0, math.sin(beat * 0.4) * 0.16
	elseif dance == "Lift" then
		return true,
			raised * CFrame.Angles(0, 0, math.sin(beat * 0.35) * 0.35),
			math.max(0, math.sin(beat * 0.35)) * h * 0.15,
			0
	elseif dance == "Jump" then
		return true,
			raised * CFrame.Angles(math.sin(beat * 1.6) * 0.5, 0, 0),
			math.abs(math.sin(beat * 0.8)) ^ 0.7 * h * 0.9,
			0
	elseif dance == "Wave" then
		-- A wave runs through the crowd
		return true,
			raised * CFrame.Angles(0, 0, math.sin(beat * 1.6) * 0.6),
			math.max(0, math.sin(now * 3 - along * 5)) * h * 0.7,
			0
	end
	local up = math.sin(beat * 0.5) > 0
	local arms = if up
		then raised * CFrame.Angles(0, 0, math.sin(beat) * 0.4)
		else CFrame.Angles(0, 0, math.sin(beat) * 0.5)
	return up, arms, math.abs(math.sin(beat)) * h * 0.4, math.sin(beat) * 0.12
end

local function turnTo(person: Person, yaw: number, dt: number)
	-- Smoothly, the short way round
	local difference = (yaw - person.Yaw + math.pi) % (2 * math.pi) - math.pi
	person.Yaw += difference * math.min(1, dt * 12)
end

local function pose(crowd: Crowd, person: Person, view: any, activity: Activity, now: number, dt: number)
	local street = Deck.Street(person.District)
	local place = pointAt(street, person.At)
	if person.Door and person.Inside > 0 then
		place = place:Lerp(person.Door, person.Inside)
	end
	local moved = place - person.Place
	person.Place = place

	local beat = now * 7 + person.Seed
	local yaw = person.Yaw
	local hop, tilt = 0, 0
	local arms = CFrame.identity
	local h = STYLE.HeightUnits
	local raised = CFrame.new(0, h * 0.42, 0)
	local up = false
	local walking = moved.X * moved.X + moved.Z * moved.Z > 1e-9
	if walking then
		yaw = math.atan2(-moved.X, -moved.Z)
		hop = math.abs(math.sin(beat * 1.3)) * h * 0.12
	end
	if activity == "Panic" then
		up = true
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 4) * 0.5)
		hop = math.abs(math.sin(beat * 2.2)) * h * 0.4
		-- Some lose their footing and roll over
		if Kit.Hash(person.Seed + 5) < 0.45 then
			local t = (now - crowd.PanicFrom - Kit.Hash(person.Seed + 9) * 0.7) / 0.8
			if t > 0 and t < 1 then
				tilt = -t * 2 * math.pi
				hop = math.sin(t * math.pi) * h * 1.6
			end
		end
	elseif activity == "Wave" then
		up = true
		-- Look up and out at whoever is watching
		local outward = outwardFrom(person.District, place)
		yaw = math.atan2(-outward.X, -outward.Z) + math.sin(beat * 0.3) * 0.3
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 1.8) * 0.6)
		hop = math.abs(math.sin(beat)) * h * 0.5
	elseif activity == "Cheer" and not walking then
		up = true
		arms = raised
		hop = math.max(0, math.sin(beat)) * h * 0.6
	elseif activity == "Dance" then
		local dance = crowd.Dance
		local ring = person.ToSquare and person.Inside >= 1 and person.Plot ~= nil
		if ring and (dance == "Ring" or dance == "Splash") then
			-- Hand in hand around the square
			local centre = DistrictConfig[person.District].Plots[person.Plot :: number]
			local from = place - centre
			local turn = CFrame.Angles(0, now * 0.5, 0)
			local round = turn:VectorToWorldSpace(Vector3.new(from.X, 0, from.Z))
			place = centre + round + Vector3.new(0, from.Y, 0)
			yaw = math.atan2(round.X, round.Z) -- they look at the middle
		elseif not walking then
			yaw = if dance == "Turn" then now * 2.2 + person.Seed else yaw
		end
		if walking then
			up = dance ~= "Turn" and dance ~= "Sway"
			arms = if up then raised else arms
		else
			up, arms, hop, tilt = danceMoves(dance, beat, now, place.X)
			if dance == "Lift" then
				local outward = outwardFrom(person.District, place)
				yaw = math.atan2(-outward.X, -outward.Z)
			end
		end
	end

	turnTo(person, yaw, dt)

	-- They swim with their heads above water
	local ground = place.Y + math.max(0, view.Flood - h * 0.35)
	local middle = h * 0.5
	local offset = CFrame.new(place.X, ground + hop, place.Z) * CFrame.Angles(0, person.Yaw, 0)
	if tilt ~= 0 then
		offset *= CFrame.new(0, middle, 0) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, -middle, 0)
	end
	Kit.Nudge(person.Handle, offset.Rotation + offset.Position * view.Scale)
	if up or person.ArmsUp then
		Kit.Turn(person.Handle, "Arms", arms)
	end
	person.ArmsUp = up or arms ~= CFrame.identity
end

-- Caves -----------------------------------------------------------------------------------------------------------

-- A tiny pick, held at the end of its handle
local function pickSketch(level: number): Kit.Sketch
	local b = Kit.Sketch()
	local h = STYLE.HeightUnits
	b:Block(h * 0.09, h * 0.75, h * 0.09, Kit.At(0, h * 0.32, 0), StyleConfig.Land.Wood, { Level = 1 })
	b:Block(h * 0.09, h * 0.12, h * 0.5, Kit.At(0, h * 0.68, 0), StyleConfig.Iron, { Level = 1 })
	Kit.Reduce(b, level)
	return b
end

local function takePick(hollow: Hollow, view: any): Kit.Handle?
	if not view.Mine or hollow.PicksOut >= CAVES.Diggers then
		return nil
	end
	hollow.PicksOut += 1
	local tool = hollow.Picks[hollow.PicksOut]
	if tool == nil then
		local bodyPart = Body.Part(view.Host, hollow.District)
		if bodyPart == nil then
			return nil
		end
		tool = Kit.Build(pickSketch(view.Level), "Pick", view.Scale, Body.DeckOffset(hollow.District, 1), bodyPart)
		hollow.Picks[hollow.PicksOut] = tool
	end
	Kit.Show(tool, view.Folder)
	return tool
end

local function poseInCave(
	crowd: Crowd,
	hollow: Hollow,
	person: Person,
	walker: CaveWalk.Walker,
	view: any,
	activity: Activity,
	now: number,
	dt: number
)
	local x, y, z = walker.X, walker.Y, walker.Z
	local movedX, movedZ = x - person.Place.X, z - person.Place.Z
	person.Place = Vector3.new(x, y, z)
	local h = STYLE.HeightUnits
	local beat = now * 7 + person.Seed
	local raised = CFrame.new(0, h * 0.42, 0)
	local spare = CaveWalk.Headroom(walker, hollow.Graph)
	local walking = movedX * movedX + movedZ * movedZ > 1e-9
	local midair = walker.Next ~= walker.Cell and (walker.Kind == "Hop" or walker.Kind == "Jump")
	local doing: CaveWalk.Act? = if walker.Mode == "Stay" then walker.Doing else nil
	local yaw = person.Yaw
	local hop, tilt, lean = 0, 0, 0 -- up, forwards and to the side
	local arms, up = CFrame.identity, false
	local tool: Kit.Handle? = nil
	local whole: CFrame? = nil -- instead of standing upright

	if walker.Mode == "Drop" or walker.Mode == "Escape" then
		up = true
		yaw = 0
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 3) * 0.35)
	elseif walker.Climbing then
		-- They look at the rungs and reach for the next one
		up = true
		yaw = math.pi
		local reach = math.sin(y * 60)
		arms = raised * CFrame.new(0, 0, -h * 0.1) * CFrame.Angles(0, 0, reach * 0.55)
		lean = reach * 0.09
	elseif midair then
		up = true
		yaw = if walking then math.atan2(-movedX, -movedZ) else yaw
		arms = raised
	elseif activity == "Panic" then
		up = true
		yaw = if walking then math.atan2(-movedX, -movedZ) else yaw
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 4) * 0.5)
		hop = math.abs(math.sin(beat * 2.2)) * h * 0.4
		if Kit.Hash(person.Seed + 5) < 0.45 then
			local t = (now - crowd.PanicFrom - Kit.Hash(person.Seed + 9) * 0.7) / 0.8
			if t > 0 and t < 1 then
				tilt = -t * 2 * math.pi
				hop = math.sin(t * math.pi) * h * 1.6
			end
		end
	elseif doing == "Sleep" then
		-- Across the bed, breathing
		whole = CFrame.new(x, y + h * 0.2 + math.sin(now * 1.6 + person.Seed) * 0.002, z)
			* CFrame.Angles(0, 0, if walker.Taste > 0.5 then math.pi / 2 else -math.pi / 2)
			* CFrame.new(0, -h * 0.5, 0)
	elseif activity == "Wave" then
		up = true
		yaw = math.sin(beat * 0.3) * 0.3
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 1.8) * 0.6)
		hop = math.abs(math.sin(beat)) * h * 0.5
	elseif now < walker.CheerUntil and doing ~= "Door" and doing ~= "Swing" then
		-- Something moved in the rock over there
		up = true
		yaw = math.atan2(x - walker.CheerX, 0.06)
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 1.6) * 0.4)
		hop = math.abs(math.sin(beat * 1.1)) * h * 0.6
	elseif doing == nil then
		if walking then
			yaw = math.atan2(-movedX, -movedZ)
			hop = math.abs(math.sin(beat * 1.3)) * h * 0.12
			if walker.Act == "Party" and activity == "Dance" and crowd.Dance ~= "Turn" and crowd.Dance ~= "Sway" then
				up = true
				arms = raised
			end
		end
	elseif doing == "Pick" then
		-- Back slowly, down fast
		local t = (now * CAVES.SwingsPerSecond + person.Seed) % 1
		local swing = if t < 0.65 then -1.35 + 1.75 * t / 0.65 else 0.4 - 1.75 * (t - 0.65) / 0.35
		up = true
		yaw = if walker.SpotSide > 0 then -math.pi / 2 else math.pi / 2
		arms = CFrame.new(0, h * 0.1 + swing * h * 0.1, -h * 0.2)
		tilt = swing * 0.12
		tool = takePick(hollow, view)
		if tool then
			Kit.Nudge(
				tool,
				CFrame.new(Vector3.new(x, y, z) * view.Scale)
					* CFrame.Angles(0, person.Yaw, 0)
					* CFrame.new(Vector3.new(0, h * 0.42, -h * 0.24) * view.Scale)
					* CFrame.Angles(swing, 0, 0)
			)
		end
	elseif doing == "Party" and activity == "Dance" then
		local dance = crowd.Dance
		if dance == "Turn" then
			yaw = now * 2.2 + person.Seed
		else
			-- To whoever looks in, most of them; the others to the heart
			yaw = if walker.Taste < 0.7 then (walker.Taste - 0.35) * 1.4 else math.pi - x
		end
		up, arms, hop, tilt = danceMoves(dance, beat, now, x)
	elseif doing == "Swing" then
		local ropes = spare + h
		whole = CFrame.new(x, y + ropes, z)
			* CFrame.Angles(math.sin(now * CAVES.SwayPace + walker.SpotId) * CAVES.Sway, 0, 0)
			* CFrame.new(0, -ropes, 0)
		yaw = 0
		up = true
		arms = CFrame.new(0, h * 0.2, 0)
	elseif activity == "Cheer" and doing ~= "Door" then
		up = true
		arms = raised
		hop = math.max(0, math.sin(beat)) * h * 0.6
	elseif doing == "Heart" then
		-- They warm their hands
		yaw = math.atan2(x, z - CAVES.HeartZ)
		up = walker.Taste > 0.4
		arms = if up
			then CFrame.new(0, h * 0.12, -h * 0.18) * CFrame.Angles(0, 0, math.sin(beat * 0.3) * 0.12)
			else arms
		tilt = math.sin(beat * 0.15) * 0.05
	elseif doing == "Read" then
		yaw = math.pi
		up = true
		arms = CFrame.new(0, h * 0.06, -h * 0.2)
		tilt = -0.06 + math.sin(beat * 0.12) * 0.05
	elseif doing == "Water" then
		yaw = math.pi
		up = true
		arms = CFrame.new(0, h * 0.02, -h * 0.2) * CFrame.Angles(0, 0, math.sin(beat * 0.5) * 0.3)
		tilt = -0.16 - math.sin(beat * 0.25) * 0.1
	elseif doing == "Sit" then
		yaw = math.pi + (walker.Taste - 0.5) * 0.9
		tilt = math.sin(beat * 0.2) * 0.07
	elseif doing == "Look" then
		yaw = math.pi + math.sin(beat * 0.15) * 0.3
		tilt = 0.08 -- it is above them, or it is wonderful
	elseif doing == "Idle" and walker.Taste < 0.6 then
		yaw = math.sin(person.Seed) * 0.6 -- having a look at the world out there
	end

	turnTo(person, yaw, dt)
	-- Big hats bow in low tunnels
	local duck = 0
	if person.Resident and not walker.Climbing and whole == nil then
		local tall = h * CAVES.ResidentSize * CAVES.HatRoom
		if h + spare < tall then
			duck = math.acos((h + spare) / tall)
		end
	end
	person.Duck += (duck - person.Duck) * math.min(1, dt * 10)

	-- They swim with their heads above water, as far as the ceiling lets them
	local lift = math.clamp(view.Flood * StyleConfig.FloodInside - h * 0.35 - y, 0, spare)
	local offset: CFrame
	if whole then
		offset = whole
	else
		offset = CFrame.new(x, y + lift + math.min(hop, spare - lift), z) * CFrame.Angles(0, person.Yaw, 0)
		if person.Duck > 0.01 then
			offset *= CFrame.Angles(-person.Duck, 0, 0)
		end
		if tilt ~= 0 or lean ~= 0 then
			local middle = h * 0.5
			offset *= CFrame.new(0, middle, 0) * CFrame.Angles(tilt, 0, lean) * CFrame.new(0, -middle, 0)
		end
	end
	Kit.Nudge(person.Handle, offset.Rotation + offset.Position * view.Scale)
	if up or person.ArmsUp then
		Kit.Turn(person.Handle, "Arms", arms)
	end
	person.ArmsUp = up or arms ~= CFrame.identity
end

local function liveInCave(
	crowd: Crowd,
	hollow: Hollow,
	person: Person,
	walker: CaveWalk.Walker,
	activity: Activity,
	index: number,
	now: number,
	dt: number
)
	local graph = hollow.Graph
	if activity == "Dance" then
		if walker.Act ~= "Party" then
			local square = crowd.Squares[person.District]
			CaveWalk.Party(walker, graph, if square then square.Id else nil, index, random :: any)
		end
	elseif activity == "Panic" then
		if walker.Mode ~= "Go" and walker.Mode ~= "Leave" then
			CaveWalk.Scare(walker, graph, random :: any)
		end
	elseif walker.Act == "Party" and activity == "Live" then
		CaveWalk.Errand(walker, graph, random :: any)
	end
	local pace = STYLE.WalkUnits * (0.8 + 0.4 * Kit.Hash(person.Seed))
	if activity == "Panic" then
		pace *= STYLE.PanicSpeedup
	end
	CaveWalk.Step(walker, graph, activity, now, dt, pace, random :: any)
end

-- Builds the ladders that are new and takes down those that are gone; the others stay as they are.
local function setLadders(hollow: Hollow, view: any)
	local bodyPart = Body.Part(view.Host, hollow.District)
	if bodyPart == nil then
		return
	end
	local wanted: { [number]: boolean } = {}
	for _, ladder in hollow.Graph.Ladders do
		wanted[ladder.Key] = true
		if hollow.Ladders[ladder.Key] == nil then
			local origin = Body.DeckOffset(hollow.District, 1) * CFrame.new(ladder.X, ladder.Y, CAVES.LadderZ)
			local handle = Kit.Build(CaveLadders.Sketch(ladder, view.Level), "Ladder", view.Scale, origin, bodyPart)
			handle.Model.Parent = view.Folder
			hollow.Ladders[ladder.Key] = handle
		end
	end
	for key, handle in hollow.Ladders do
		if not wanted[key] then
			Kit.Destroy(handle)
			hollow.Ladders[key] = nil
		end
	end
end

-- The rock is not what it was: everybody finds their feet again, and those near by come to look.
local function dugAnew(crowd: Crowd, hollow: Hollow, before: string, view: any, now: number)
	local walkers: { CaveWalk.Walker } = {}
	for _, person in crowd.People do
		if person.Walk and person.District == hollow.District then
			CaveWalk.Adapt(person.Walk, hollow.Graph, random :: any)
			table.insert(walkers, person.Walk)
		end
	end
	local cells: { number } = {}
	local opened = 0
	for cell = 1, #before do
		local new = string.byte(hollow.Dug, cell)
		if string.byte(before, cell) ~= new then
			table.insert(cells, cell)
			opened += if new == 49 then 1 else -1
		end
	end
	if view.Mine and #walkers > 0 and #cells > 0 and #cells <= CAVES.NewCaveCells then
		CaveWalk.Notice(walkers, hollow.Graph, cells, opened > 0, now)
	end
end

-- Follows what is dug and built in a town's caves. Without a change this only compares.
local function keepHollows(crowd: Crowd, view: any, state: TownState, now: number)
	for _, districtId in caveDistricts do
		local hollow = crowd.Hollows[districtId]
		local hidden = view.Hidden[districtId] == true
		if not state.Unlocked[districtId] or (hollow == nil and hidden and view.People == 0) then
			continue
		end
		local caves = state.Caves
		local own = if caves then caves[districtId] else nil
		local given = if own then own.Dug else nil
		local rebuilt = false
		if
			hollow == nil or ((hollow.Dirty or hollow.Given ~= given) and now - hollow.Built >= CAVES.RebuildSeconds)
		then
			local shape = Cave.Shape(districtId) :: Cave.Shape
			local dug = if hollow and hollow.Given == given
				then hollow.Dug
				elseif given and Cave.Valid(shape, given) then given
				else starts[districtId]
			local houses = 0
			for _, building in state.Buildings do
				if building.District == districtId then
					local stands = building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
					houses = (houses * 31 + building.Id * 1009 + building.Plot * 7 + (if stands then 3 else 0)) % 2 ^ 40
				end
			end
			if hollow == nil then
				hollow = {
					District = districtId,
					Given = given,
					Dug = dug,
					Houses = houses,
					Graph = CavePaths.Build(shape, dug, state.Buildings, districtId),
					Dirty = false,
					Built = now,
					Ladders = {},
					Shown = false,
					Picks = {},
					PicksOut = 0,
				}
				crowd.Hollows[districtId] = hollow
			else
				hollow.Given, hollow.Dirty = given, false
				if dug ~= hollow.Dug or houses ~= hollow.Houses then
					local before = hollow.Dug
					hollow.Dug, hollow.Houses, hollow.Built = dug, houses, now
					hollow.Graph = CavePaths.Build(shape, dug, state.Buildings, districtId)
					dugAnew(crowd, hollow, before, view, now)
					rebuilt = true
				end
			end
		end
		if hidden == hollow.Shown then
			hollow.Shown = not hidden
			for _, ladder in hollow.Ladders do
				Kit.Show(ladder, if hidden then nil else view.Folder)
			end
			rebuilt = true -- with what has changed in the meantime
		end
		if rebuilt and not hidden then
			setLadders(hollow, view)
		end
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------

local function gathering(position: Vector3): boolean
	local function near(places: { Vector3 }): boolean
		for _, place in places do
			if Vector2.new(position.X - place.X, position.Z - place.Z).Magnitude < WorldConfig.GatherRadius then
				return true
			end
		end
		return false
	end
	return near(WorldConfig.Groves) or near(WorldConfig.Outcrops)
end

local function activityOf(crowd: Crowd, state: TownState, position: Vector3, resting: boolean, now: number): Activity
	if now < crowd.PanicUntil then
		return "Panic"
	elseif now < crowd.WaveUntil then
		return "Wave"
	elseif state.Festival then
		return "Dance"
	elseif gathering(position) then
		return "Cheer"
	elseif resting then
		return "Dance"
	end
	return "Live"
end

local function liveOnStreet(
	crowd: Crowd,
	person: Person,
	state: TownState,
	activity: Activity,
	index: number,
	now: number,
	dt: number
)
	if activity == "Dance" then
		local square = crowd.Squares[person.District]
		if square and not person.ToSquare then
			headToSquare(person, square.Plot, index)
		end
	elseif activity == "Panic" and person.Mode ~= "Walk" and person.Mode ~= "Leave" then
		person.Plot, person.Spot, person.ToSquare = nil, nil, false
		walkTo(person, random:NextNumber() * Deck.Street(person.District).Length)
	elseif person.ToSquare and activity == "Live" then
		newErrand(person, state) -- the party is over
	end
	-- They stand still to wave; otherwise life goes on
	if activity ~= "Wave" then
		advance(person, state, activity, now, dt)
	end
end

local function step(dt: number)
	local now = os.clock()
	local camera = workspace.CurrentCamera
	for townId, state in store.All() :: { [number]: TownState } do
		local crowd = crowds[townId]
		if crowd == nil then
			crowd = {
				People = {},
				Epoch = -1,
				Scale = 0,
				Detail = 0,
				Dance = "Turn",
				PanicUntil = 0,
				PanicFrom = 0,
				WaveUntil = 0,
				StillSince = now,
				Elapsed = 0,
				Counted = 0,
				Squares = {},
				Hollows = {},
			}
			crowds[townId] = crowd
		end
		local view = renderer.GetView(townId)
		local chest = if view then Body.Part(view.Host, "LeftShoulder") else nil
		if view == nil or chest == nil or view.Epoch ~= crowd.Epoch or view.Level ~= crowd.Detail then
			-- The town was taken down, and these people with it, or is drawn in another quality
			clearCrowd(crowd)
			crowd.Epoch = if view then view.Epoch else -1
			crowd.Detail = if view then view.Level else 0
			crowd.Counted = 0
			continue
		end
		if view.Scale ~= crowd.Scale then
			crowd.Scale = view.Scale
			for _, hollow in crowd.Hollows do
				for _, ladder in hollow.Ladders do
					Kit.SetScale(ladder, view.Scale)
				end
				for _, tool in hollow.Picks do
					Kit.SetScale(tool, view.Scale)
				end
			end
			for _, person in crowd.People do
				Kit.SetScale(person.Handle, view.Scale)
				local sign = person.Handle.Root.Part:FindFirstChildOfClass("BillboardGui")
				if sign then
					sign.MaxDistance = STYLE.NameWithinUnits * view.Scale
					sign.StudsOffsetWorldSpace = nameOffset(person.Resident :: string, view.Scale)
				end
			end
		end

		local distance = if camera then (camera.CFrame.Position - chest.Position).Magnitude else 0
		crowd.Elapsed += dt
		if crowd.Elapsed < 1 / (if distance < STYLE.NearWithin then view.PeopleRate else STYLE.FarRate) then
			continue
		end
		local elapsed = math.min(crowd.Elapsed, 0.25)
		crowd.Elapsed = 0
		keepHollows(crowd, view, state, now)
		if view.People == 0 and #crowd.People == 0 then
			continue
		end

		if chest.AssemblyLinearVelocity.Magnitude > STYLE.StillSpeed then
			crowd.StillSince = now
		end
		-- Not while the golem sits: its player digs and builds then, and wants to see the town live
		local resting = now - crowd.StillSince > STYLE.RestSeconds and view.Host:GetAttribute("Sitting") ~= true
		local activity = activityOf(crowd, state, chest.Position, resting, now)
		local festival = if state.Festival then StyleConfig.Festivals[state.Festival] else nil
		crowd.Dance = if festival then festival.Moves else "Turn"

		if now - crowd.Counted > COUNT_SECONDS then
			crowd.Counted = now
			recount(crowd, view, state, activity == "Dance")
		end

		for _, hollow in crowd.Hollows do
			hollow.PicksOut = 0
		end
		for index, person in crowd.People do
			local walker = person.Walk
			local hollow = if walker then crowd.Hollows[person.District] else nil
			if walker and hollow then
				liveInCave(crowd, hollow, person, walker, activity, index, now, elapsed)
			else
				liveOnStreet(crowd, person, state, activity, index, now, elapsed)
			end
			local model = person.Handle.Model
			if view.Hidden[person.District] then
				-- Life goes on where nobody can see it, but is not drawn
				if model.Parent then
					Kit.Show(person.Handle, nil)
				end
				continue
			elseif model.Parent == nil then
				Kit.Show(person.Handle, view.Folder)
			end
			if walker and hollow then
				poseInCave(crowd, hollow, person, walker, view, activity, now, elapsed)
			else
				pose(crowd, person, view, activity, now, elapsed)
			end
		end
		for _, hollow in crowd.Hollows do
			for i = hollow.PicksOut + 1, #hollow.Picks do
				if hollow.Picks[i].Model.Parent then
					Kit.Show(hollow.Picks[i], nil)
				end
			end
		end
	end
end

function PeopleController:Init(controllers: { [string]: any })
	store = controllers.TownStore
	renderer = controllers.TownRenderer
	store.Event:Connect(function(townId: number, event: Types.TownEvent)
		local crowd = crowds[townId]
		if crowd == nil then
			return
		end
		local now = os.clock()
		if event.Kind == "Quake" then
			crowd.PanicFrom = now
			crowd.PanicUntil = now + STYLE.PanicSeconds * math.clamp(0.5 + (event.Amount or 0.5), 0.5, 1.5)
		elseif event.Kind == "RequestDone" or event.Kind == "TierUp" or event.Kind == "DistrictUnlocked" then
			crowd.WaveUntil = now + STYLE.WaveSeconds
		end
	end)
	store.Changed:Connect(function(townId: number)
		local crowd = crowds[townId]
		if crowd then
			for _, hollow in crowd.Hollows do
				hollow.Dirty = true
			end
		end
	end)
	store.Removed:Connect(function(townId: number)
		local crowd = crowds[townId]
		if crowd then
			clearCrowd(crowd)
			crowds[townId] = nil
		end
	end)
end

function PeopleController:Start()
	RunService.RenderStepped:Connect(step)
end

return PeopleController
