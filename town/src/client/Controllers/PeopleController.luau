--!strict
-- The tiny people. They walk the streets between front doors, wave when a request is done, run and tumble in a quake,
-- cheer while their giant gathers, and dance around the Town Square when he rests. During a festival everybody dances
-- the way that festival is danced. In the chest they climb between the floors and like to stand by the heart. Residents walk among them in their own coat and hat, with their name overhead.
--
-- Each one is welded to the body and moved by changing that one weld, in the body's own space, so nobody ever lags
-- behind however fast the giant runs. Purely for looks: nothing here is told to the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local Town = script.Parent.Parent.Town
local Deck = require(Town.Deck)
local Hollow = require(Town.Hollow)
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
}

local PeopleController = { Priority = 30 }

local STYLE = StyleConfig.People
local COUNT_SECONDS = 0.5
local ORDER: { DistrictId } = { "LeftShoulder", "RightShoulder", "Back", "Head", "Chest" }
local HEART = 0 -- in place of a plot: the ground under the heart

local crowds: { [number]: Crowd } = {}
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

do
	-- Straight in front of the heart, on the top floor's walk
	local street = Deck.Street("Chest")
	local before = Hollow.HeartGround + Vector3.new(0, 0, -Hollow.HeartRing)
	local best, bestDistance = 0, math.huge
	for i = 0, 400 do
		local along = street.Length * i / 400
		local distance = (pointAt(street, along) - before).Magnitude
		if distance < bestDistance then
			best, bestDistance = along, distance
		end
	end
	doors.Chest[HEART] = { Door = before, Along = best }
end

-- The middle of a plot, or of the heart's place
local function centreOf(districtId: DistrictId, plot: number): Vector3
	return if districtId == "Chest" and plot == HEART
		then Hollow.HeartGround
		else DistrictConfig[districtId].Plots[plot]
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
local function sketch(detail: number, residentId: string?): Kit.Sketch
	local b = Kit.Sketch()
	local resident = if residentId then ResidentConfig[residentId] else nil
	local h = STYLE.HeightUnits * (if resident then STYLE.ResidentSize else 1)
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

local function squareIn(state: TownState, districtId: DistrictId): number?
	for _, building in finishedIn(state, districtId) do
		if building.Kind == "Square" then
			return building.Plot
		end
	end
	return if districtId == "Chest" then HEART else nil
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
	if person.District == "Chest" and random:NextNumber() < STYLE.HeartVisits then
		-- Somewhere around the front of it, looking up
		local angle = random:NextNumber(-1.25, 1.25)
		local reach = Hollow.HeartRing
		person.Plot = HEART
		person.Spot = Hollow.HeartGround + Vector3.new(math.sin(angle) * reach, 0, -math.cos(angle) * reach)
		walkTo(person, doors.Chest[HEART].Along)
	elseif #buildings > 0 and random:NextNumber() < 0.8 then
		local plot = buildings[random:NextInteger(1, #buildings)].Plot
		person.Plot = plot
		walkTo(person, doors[person.District][plot].Along)
	else
		person.Plot = nil
		walkTo(person, random:NextNumber() * Deck.Street(person.District).Length)
	end
end

local function spawnPerson(view: any, state: TownState, districtId: DistrictId, residentId: string?): Person?
	local bodyPart = Body.Part(view.Host, districtId)
	if bodyPart == nil then
		return nil
	end
	local handle = Kit.Build(
		sketch(view.Level, residentId),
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
	local along = random:NextNumber() * Deck.Street(districtId).Length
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
		Place = pointAt(Deck.Street(districtId), along),
		Yaw = 0,
		ArmsUp = false,
	}
	newErrand(person, state)
	return person
end

-- How many figures each district should show: those with more finished buildings get more
local function share(state: TownState, total: number, dancing: boolean): { [DistrictId]: number }
	local weights: { [DistrictId]: number } = {}
	local counts: { [DistrictId]: number } = {}
	for districtId in DistrictConfig do
		if state.Unlocked[districtId] then
			local weight = 0.6 + #finishedIn(state, districtId)
			local square = if dancing then squareIn(state, districtId) else nil
			if square then
				weight += if square == HEART then STYLE.Dancers / 3 else STYLE.Dancers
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
end

local function recount(crowd: Crowd, view: any, state: TownState, dancing: boolean)
	-- Residents first: every one of them, on the own town. They spread over the districts in the order they came.
	local limit = view.People
	local homes: { DistrictId } = {}
	for _, districtId in ORDER do
		if state.Unlocked[districtId] then
			table.insert(homes, districtId)
		end
	end
	local missing: { [string]: DistrictId } = {}
	local named = 0
	if limit > 0 and #homes > 0 then
		for i, id in state.Residents or {} do
			if ResidentConfig[id] and (named < limit or view.Mine) then
				missing[id] = homes[(i - 1) % #homes + 1]
				named += 1
			end
		end
	end
	local total =
		math.clamp(math.ceil(math.floor(state.Population) / STYLE.PerVisible) - named, 0, math.max(limit - named, 0))
	local wanted = share(state, total, dancing)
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
		local person = spawnPerson(view, state, districtId, id)
		if person then
			table.insert(crowd.People, person)
		end
	end
	for districtId, short in wanted do
		for _ = 1, short do
			local person = spawnPerson(view, state, districtId)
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
			person.Until = now + random:NextNumber(1.5, 6) * (if person.Plot == HEART then 1.6 else 1)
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
	local centre = centreOf(person.District, plot)
	local reach = if plot == HEART then Hollow.HeartRing else 0.14
	local lift = if plot == HEART then 0 else 0.032 -- the square's paving
	person.Spot = centre + Vector3.new(math.cos(angle) * reach, lift, math.sin(angle) * reach)
	if person.Inside <= 0 then
		person.Door = nil -- otherwise leave the old doorstep first
	end
	walkTo(person, doors[person.District][plot].Along)
end

-- The way to look out at the world
local function outwardFrom(districtId: DistrictId, place: Vector3): Vector3
	return if districtId == "Back" then Vector3.zAxis elseif districtId == "Chest" then -Vector3.zAxis else place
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
	local climbing = moved.Y * moved.Y > moved.X * moved.X + moved.Z * moved.Z
	local inside = DistrictConfig[person.District].Inside == true
	if inside and climbing then
		yaw = math.pi -- up or down, they look at the rungs
		hop = 0
	elseif inside and not walking and person.Plot == HEART and person.Inside >= 1 then
		local to = Hollow.HeartGround - place
		yaw = math.atan2(-to.X, -to.Z)
	elseif walking then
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
			local centre = centreOf(person.District, person.Plot :: number)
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
		elseif dance == "Sway" then
			-- Mouths full, they only rock from side to side
			tilt = math.sin(beat * 0.4) * 0.16
		elseif dance == "Lift" then
			up = true
			local outward = outwardFrom(person.District, place)
			yaw = math.atan2(-outward.X, -outward.Z)
			arms = raised * CFrame.Angles(0, 0, math.sin(beat * 0.35) * 0.35)
			hop = math.max(0, math.sin(beat * 0.35)) * h * 0.15
		elseif dance == "Jump" then
			up = true
			arms = raised * CFrame.Angles(math.sin(beat * 1.6) * 0.5, 0, 0)
			hop = math.abs(math.sin(beat * 0.8)) ^ 0.7 * h * 0.9
		elseif dance == "Wave" then
			up = true
			arms = raised * CFrame.Angles(0, 0, math.sin(beat * 1.6) * 0.6)
			hop = math.max(0, math.sin(now * 3 - place.X * 5)) * h * 0.7 -- a wave runs through the crowd
		else
			up = math.sin(beat * 0.5) > 0
			arms = if up
				then raised * CFrame.Angles(0, 0, math.sin(beat) * 0.4)
				else CFrame.Angles(0, 0, math.sin(beat) * 0.5)
			hop = math.abs(math.sin(beat)) * h * 0.4
			tilt = math.sin(beat) * 0.12
		end
	end

	-- Turn smoothly, the short way round
	local difference = (yaw - person.Yaw + math.pi) % (2 * math.pi) - math.pi
	person.Yaw += difference * math.min(1, dt * 12)

	-- They swim with their heads above water
	local ground = place.Y + math.max(0, view.Flood - h * 0.35)
	if inside then
		-- Only the lowest floor is under water, and deeper
		ground = math.max(place.Y, view.Flood * StyleConfig.FloodInside - h * 0.35)
	end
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
		if view.People == 0 and #crowd.People == 0 then
			continue
		end
		if view.Scale ~= crowd.Scale then
			crowd.Scale = view.Scale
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

		if chest.AssemblyLinearVelocity.Magnitude > STYLE.StillSpeed then
			crowd.StillSince = now
		end
		local resting = now - crowd.StillSince > STYLE.RestSeconds
		local activity = activityOf(crowd, state, chest.Position, resting, now)
		local festival = if state.Festival then StyleConfig.Festivals[state.Festival] else nil
		crowd.Dance = if festival then festival.Moves else "Turn"

		if now - crowd.Counted > COUNT_SECONDS then
			crowd.Counted = now
			recount(crowd, view, state, activity == "Dance")
		end

		for index, person in crowd.People do
			if activity == "Dance" then
				local plot = squareIn(state, person.District)
				if plot and not person.ToSquare then
					headToSquare(person, plot, index)
				end
			elseif activity == "Panic" and person.Mode ~= "Walk" and person.Mode ~= "Leave" then
				person.Plot, person.Spot, person.ToSquare = nil, nil, false
				walkTo(person, random:NextNumber() * Deck.Street(person.District).Length)
			elseif person.ToSquare and activity == "Live" then
				newErrand(person, state) -- the party is over
			end
			-- They stand still to wave; otherwise life goes on
			if activity ~= "Wave" then
				advance(person, state, activity, now, elapsed)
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
			pose(crowd, person, view, activity, now, elapsed)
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
