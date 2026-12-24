--!strict
-- The tiny people. They walk the streets between front doors, wave when a request is done, run and tumble in a quake,
-- cheer while their giant gathers, and dance around the Town Square when he rests.
--
-- Each one is welded to the body and moved by changing that one weld, in the body's own space, so nobody ever lags
-- behind however fast the giant runs. Purely for looks: nothing here is told to the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local Town = script.Parent.Parent.Town
local Deck = require(Town.Deck)
local Kit = require(Town.Kit)

type DistrictId = Types.DistrictId
type TownState = Types.TownState

type Activity = "Live" | "Panic" | "Wave" | "Cheer" | "Dance"

type Person = {
	Handle: Kit.Handle,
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

-- Making people ---------------------------------------------------------------------------------------------------

local function pick(list: { Color3 }): Color3
	return list[random:NextInteger(1, #list)]
end

-- 4 parts: coat, head, hat (or hair) and a pair of arms
local function sketch(): Kit.Sketch
	local b = Kit.Sketch()
	local h = STYLE.HeightUnits
	local shirt = pick(STYLE.Shirts)
	b:Drum(h * 0.38, h * 0.58, Kit.At(0, h * 0.29, 0), shirt)
	b:Ball(h * 0.42, Kit.At(0, h * 0.74, 0), pick(STYLE.Skins))
	if random:NextNumber() < 0.5 then
		b:Drum(h * 0.5, h * 0.12, Kit.At(0, h * 0.9, 0), pick(STYLE.Hats))
	else
		b:Blob(h * 0.46, h * 0.26, h * 0.46, Kit.At(0, h * 0.86, h * 0.03), pick(STYLE.Hats))
	end
	b.Pivots.Arms = Kit.At(0, h * 0.46, 0)
	b:Block(
		h * 0.72,
		h * 0.13,
		h * 0.13,
		Kit.At(0, h * 0.46, 0),
		shirt:Lerp(Color3.new(1, 1, 1), 0.25),
		{ Joint = "Arms" }
	)
	return b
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

local function spawnPerson(view: any, state: TownState, districtId: DistrictId): Person?
	local bodyPart = Body.Part(view.Host, districtId)
	if bodyPart == nil then
		return nil
	end
	local handle = Kit.Build(sketch(), "Person", view.Scale, Body.DeckOffset(districtId, 1), bodyPart)
	for _, item in handle.Items do
		item.Part.CastShadow = false
	end
	handle.Model.Parent = view.Folder
	local along = random:NextNumber() * Deck.Street(districtId).Length
	local person: Person = {
		Handle = handle,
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
			if dancing and squareIn(state, districtId) then
				weight += STYLE.Dancers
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

local function recount(crowd: Crowd, view: any, state: TownState, mine: boolean, dancing: boolean)
	local total = 0
	if mine or view.Level >= 3 then
		local limit = if mine then STYLE.MaxMine else STYLE.MaxNear
		total = math.clamp(math.ceil(math.floor(state.Population) / STYLE.PerVisible), 0, limit)
	end
	local wanted = share(state, total, dancing)
	for i = #crowd.People, 1, -1 do
		local person = crowd.People[i]
		local left = wanted[person.District] or 0
		if left > 0 then
			wanted[person.District] = left - 1
		else
			Kit.Destroy(person.Handle)
			table.remove(crowd.People, i)
		end
	end
	for districtId, missing in wanted do
		for _ = 1, missing do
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
	person.Spot = centre + Vector3.new(math.cos(angle) * 0.14, 0.032, math.sin(angle) * 0.14)
	if person.Inside <= 0 then
		person.Door = nil -- otherwise leave the old doorstep first
	end
	walkTo(person, doors[person.District][plot].Along)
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
		local outward = if person.District == "Back" then Vector3.zAxis else place
		yaw = math.atan2(-outward.X, -outward.Z) + math.sin(beat * 0.3) * 0.3
		arms = raised * CFrame.Angles(0, 0, math.sin(beat * 1.8) * 0.6)
		hop = math.abs(math.sin(beat)) * h * 0.5
	elseif activity == "Cheer" and not walking then
		up = true
		arms = raised
		hop = math.max(0, math.sin(beat)) * h * 0.6
	elseif activity == "Dance" and not walking then
		up = math.sin(beat * 0.5) > 0
		arms = if up
			then raised * CFrame.Angles(0, 0, math.sin(beat) * 0.4)
			else CFrame.Angles(0, 0, math.sin(beat) * 0.5)
		hop = math.abs(math.sin(beat)) * h * 0.35
		yaw = now * 2.2 + person.Seed
		tilt = math.sin(beat) * 0.12
	end

	-- Turn smoothly, the short way round
	local difference = (yaw - person.Yaw + math.pi) % (2 * math.pi) - math.pi
	person.Yaw += difference * math.min(1, dt * 12)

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

local function activityOf(crowd: Crowd, position: Vector3, resting: boolean, now: number): Activity
	if now < crowd.PanicUntil then
		return "Panic"
	elseif now < crowd.WaveUntil then
		return "Wave"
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
	local mine = store.Mine() :: TownState?
	for townId, state in store.All() :: { [number]: TownState } do
		local crowd = crowds[townId]
		if crowd == nil then
			crowd = {
				People = {},
				Epoch = -1,
				Scale = 0,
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
		if view == nil or chest == nil or view.Epoch ~= crowd.Epoch then
			-- The town was taken down, and these people with it
			clearCrowd(crowd)
			crowd.Epoch = if view then view.Epoch else -1
			crowd.Counted = 0
			continue
		end
		local isMine = mine ~= nil and mine.TownId == townId
		if not isMine and view.Level < 3 and #crowd.People == 0 then
			continue
		end
		if view.Scale ~= crowd.Scale then
			crowd.Scale = view.Scale
			for _, person in crowd.People do
				Kit.SetScale(person.Handle, view.Scale)
			end
		end

		local distance = if camera then (camera.CFrame.Position - chest.Position).Magnitude else 0
		crowd.Elapsed += dt
		if crowd.Elapsed < 1 / (if distance < STYLE.NearWithin then STYLE.NearRate else STYLE.FarRate) then
			continue
		end
		local elapsed = math.min(crowd.Elapsed, 0.25)
		crowd.Elapsed = 0

		if chest.AssemblyLinearVelocity.Magnitude > STYLE.StillSpeed then
			crowd.StillSince = now
		end
		local resting = now - crowd.StillSince > STYLE.RestSeconds
		local activity = activityOf(crowd, chest.Position, resting, now)

		if now - crowd.Counted > COUNT_SECONDS then
			crowd.Counted = now
			recount(crowd, view, state, isMine, activity == "Dance")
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
