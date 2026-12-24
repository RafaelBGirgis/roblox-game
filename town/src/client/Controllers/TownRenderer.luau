--!strict
-- Draws every town on its giant: land, buildings, damage, flood water, and lights at night.
--
-- All parts live on this client only, in workspace.Towns (not in the character: changing parts under a Humanoid is
-- expensive), and are welded to the body so they follow every animation. The state is compared with what stands there
-- and only the differences are built, a limited number of parts per frame. Growing bodies are followed in place.
--
-- How much is drawn follows StyleConfig.Quality: chosen by device and frame rate, or by the player (SetQuality). Other
-- towns get their level by distance and rank, so that a crowd of giants never costs more than the quality allows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Cave = require(Shared.Cave)
local BuildingConfig = require(Shared.Config.BuildingConfig)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)

local Town = script.Parent.Parent.Town
local BuildingModels = require(Town.BuildingModels)
local CaveRock = require(Town.CaveRock)
local Crumble = require(Town.Crumble)
local Deck = require(Town.Deck)
local Festive = require(Town.Festive)
local Kit = require(Town.Kit)
local Quality = require(Town.Quality)
local Sight = require(Town.Sight)

type DistrictId = Types.DistrictId
type TownState = Types.TownState

type Land = {
	Handle: Kit.Handle,
	Flood: Kit.Handle?,
	Level: number,
	Cave: string?, -- all that the look of its rock depends on, in a district with a cave
	DrawnAt: number,
	FloodCave: string?, -- the caves the water was put in
	Festive: Kit.Handle?,
	Festival: string?, -- what Festive was put up for
	FestiveLevel: number,
	FestiveDug: string?,
}
type Placed = {
	Handle: Kit.Handle,
	LightsAt: number,
	Tilt: CFrame, -- how far it leans over with the health it has now
	-- What it looks like. It is drawn again only when one of these changes.
	Kind: string,
	District: DistrictId,
	Plot: number,
	Stage: number,
	Condition: BuildingModels.Condition,
	Culture: Types.CultureId?,
	Golem: string?, -- of statues only
	Level: number,
	Health: number,
}
type Rendered = {
	TownId: number,
	Mine: boolean,
	Host: Model?,
	DeadHost: Model?, -- its joints are gone; wait for the next body
	Connections: { RBXScriptConnection },
	Folder: Folder?,
	Scale: number,
	Level: number,
	LevelSince: number,
	Epoch: number, -- goes up whenever everything was taken down
	Dirty: boolean,
	Lands: { [DistrictId]: Land },
	Placed: { [number]: Placed },
	Pops: { [number]: number }, -- building id → when it popped up
	Shakes: { [number]: number },
	Lights: { [BasePart]: PointLight },
	Relight: boolean, -- something was built since the lights were placed
	Bared: { [Instance]: number }, -- accessory parts and decals → their own transparency
	Flood: number, -- units of water shown
	FloodShown: number, -- where the water was last put
	MillAngle: number,
	Moved: number, -- when sails and boats were last moved
	Dressed: number, -- when hats were last looked at
	Hidden: { [DistrictId]: boolean }, -- districts that cannot be seen from here: kept, but out of the world
	DoorShutAt: number?, -- since when the doors of the chest are shut
	Guesses: { [DistrictId]: { [number]: Guess } }, -- cells this player has just dug or filled
	DripAt: number,
}
-- What the server will most likely say in a moment, so that rock gives way under the finger at once
type Guess = { Open: boolean, Until: number, Heard: boolean } -- Heard: its event has come, and needs no more chips

local TownRenderer = { Priority = 20 }

local DETAIL = StyleConfig.Detail
local POP_SECONDS = 0.55
local SHAKE_SECONDS = 0.6
local CAVE = StyleConfig.Cave

local towns: { [number]: Rendered } = {}
local root: Folder
local store: any
local budget = 0
local chosen: Quality.Name | "Auto" = "Auto"
local picker: Quality.Picker
local quality: StyleConfig.Quality = StyleConfig.Quality.Medium

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

-- Taking down -----------------------------------------------------------------------------------------------------

local function clear(town: Rendered)
	for _, connection in town.Connections do
		connection:Disconnect()
	end
	for thing, transparency in town.Bared do
		(thing :: any).Transparency = transparency
	end
	-- What is out of sight does not go with the folder
	for districtId in town.Hidden do
		local land = town.Lands[districtId]
		for _, handle in { land and land.Handle, land and land.Flood, land and land.Festive } :: { any } do
			Kit.Destroy(handle)
		end
	end
	for _, placed in town.Placed do
		if town.Hidden[placed.District] then
			Kit.Destroy(placed.Handle)
		end
	end
	if town.Folder then
		town.Folder:Destroy()
	end
	town.Connections = {}
	town.Bared = {}
	town.Lands = {}
	town.Placed = {}
	town.Pops = {}
	town.Shakes = {}
	town.Guesses = {}
	town.Lights = {}
	town.Folder = nil
	town.Host = nil
	town.Flood = 0
	town.Epoch += 1
	town.Dirty = true
end

-- Building --------------------------------------------------------------------------------------------------------

local function conditionOf(building: Types.Building): BuildingModels.Condition
	if building.Health < TownConfig.BrokenBelow then
		return "Broken"
	elseif building.Health < StyleConfig.DamagedBelow then
		return "Damaged"
	end
	return "Good"
end

-- How far a building under construction shows itself, in steps
local function stageOf(building: Types.Building): number
	if building.Progress >= 1 then
		return 1
	end
	return math.floor(building.Progress * StyleConfig.BuildStages) / StyleConfig.BuildStages
end

-- What health does between the steps in condition: the lower, the further over. One weld, so it can change every hit.
local function tiltOf(building: Types.Building): CFrame
	local health = building.Health
	if health >= StyleConfig.DamagedBelow or health < TownConfig.BrokenBelow or building.Progress < 1 then
		return CFrame.identity
	end
	local lost = (StyleConfig.DamagedBelow - health) / (StyleConfig.DamagedBelow - TownConfig.BrokenBelow)
	local side = if building.Id % 2 == 0 then 1 else -1
	return CFrame.Angles(0, 0, math.rad(StyleConfig.MostLean * lost * side))
end

-- Hats, hair, wings and shoulder pets that a district would grow through go away on this screen.
local function hideAccessories(town: Rendered, state: TownState)
	local host = town.Host
	if host == nil then
		return
	end
	for _, accessory in host:GetChildren() do
		local handle = if accessory:IsA("Accessory") then accessory:FindFirstChild("Handle") else nil
		-- Layered clothing hugs the body and stays under the moss
		if
			handle == nil
			or not handle:IsA("BasePart")
			or town.Bared[handle]
			or handle:FindFirstChildOfClass("WrapLayer")
		then
			continue
		end
		for districtId, district in DistrictConfig do
			local bodyPart = if state.Unlocked[districtId] then Body.Part(host, districtId) else nil
			if bodyPart == nil or district.Inside then
				continue
			end
			local at = bodyPart.CFrame:ToObjectSpace(handle.CFrame)
			local size = handle.Size / 2
			local half = (at.RightVector:Abs() * size.X + at.UpVector:Abs() * size.Y + at.LookVector:Abs() * size.Z)
				/ town.Scale
			local middle = at.Position / town.Scale - district.Deck
			local low, high = -0.12, 0.8
			if districtId == "Back" then
				low, high = -1.1, 0.8
			end
			local overlapX = district.Size.X / 2 + half.X - math.abs(middle.X)
			local overlapZ = district.Size.Y / 2 + half.Z - math.abs(middle.Z)
			local overlapY = math.min(high, middle.Y + half.Y) - math.max(low, middle.Y - half.Y)
			if math.min(overlapX, overlapY, overlapZ) > 0.08 then
				for _, thing in { handle :: Instance, table.unpack(handle:GetDescendants()) } do
					if thing:IsA("BasePart") or thing:IsA("Decal") then
						town.Bared[thing] = thing.Transparency
						thing.Transparency = 1
					end
				end
				break
			end
		end
	end
end

-- A few real lights, on the player's own town only: lantern towers first, then one lamp per district
local function placeLights(town: Rendered)
	if not town.Mine then
		return
	end
	if quality.Lights == 0 and next(town.Lights) == nil then
		return
	end
	local wanted: { [BasePart]: boolean } = {}
	local count = 0
	local function want(handle: Kit.Handle)
		for _, item in handle.Items do
			if item.Spec.Tag == "Glow" and count < quality.Lights then
				wanted[item.Part] = true
				count += 1
				return
			end
		end
	end
	-- No daylight gets into the caves: lamps and glowing things in there shine by day as well, those with a real light
	-- first the lamps the player hung. The heart has a light of its own.
	local always: { [BasePart]: boolean } = {}
	for _, kinds in { { CaveLamp = true, Lantern = true }, { HeartForge = true, GlowCaps = true } } do
		for _, placed in town.Placed do
			if
				count >= math.min(CAVE.Lights, quality.Lights)
				or not (kinds :: { [string]: boolean })[placed.Kind]
				or DistrictConfig[placed.District].Cave == nil
				or town.Hidden[placed.District]
			then
				continue
			end
			for _, item in placed.Handle.Items do
				if item.Spec.Tag == "Lit" or item.Spec.Tag == "Glow" then
					wanted[item.Part], always[item.Part] = true, true
					count += 1
					break
				end
			end
		end
	end
	local lanterns = 0
	for _, placed in town.Placed do
		if
			placed.Kind == "Lantern"
			and lanterns < 2
			and not town.Hidden[placed.District]
			and not DistrictConfig[placed.District].Cave
		then
			lanterns += 1
			want(placed.Handle)
		end
	end
	for districtId, land in town.Lands do
		if not town.Hidden[districtId] then
			want(land.Handle)
		end
	end
	for part, light in town.Lights do
		if not wanted[part] then
			light:Destroy()
			town.Lights[part] = nil
		end
	end
	for part in wanted do
		local light = town.Lights[part]
		if light == nil then
			light = Instance.new("PointLight")
			light.Color = StyleConfig.Lamp.Color
			light.Brightness = StyleConfig.Lamp.Brightness
			light.Shadows = false
			light.Parent = part
			town.Lights[part] = light
		end
		light.Range = StyleConfig.Lamp.RangeUnits * town.Scale
		light.Enabled = always[part] == true or isNight()
		light:SetAttribute("Always", always[part] == true)
	end
end

-- A district's caves as this player should see them: what the server says, with the cells dug a moment ago.
local function dugOf(town: Rendered, state: TownState, districtId: DistrictId): (string, string)
	local shape = Cave.Shape(districtId) :: Cave.Shape
	local caves = state.Caves and state.Caves[districtId]
	local dug = if caves and Cave.Valid(shape, caves.Dug) then caves.Dug else Cave.Start(shape)
	local guesses = town.Guesses[districtId]
	if guesses then
		local now = os.clock()
		for cell, guess in guesses do
			local column, row = Cave.At(shape, cell)
			if now > guess.Until or Cave.IsOpen(shape, dug, column, row) == guess.Open then
				if now > guess.Until or guess.Heard then
					guesses[cell] = nil
				end
			else
				dug = Cave.Set(dug, cell, guess.Open)
			end
		end
	end
	return dug, if caves and type(caves.Found) == "string" then caves.Found else ""
end

local function caveLook(town: Rendered, state: TownState, districtId: DistrictId): (CaveRock.Look, string)
	local shape = Cave.Shape(districtId) :: Cave.Shape
	local dug, found = dugOf(town, state, districtId)
	local taken: { [number]: boolean } = {}
	local spots = {}
	for _, building in state.Buildings do
		if building.District == districtId and BuildingConfig[building.Kind] then
			local left, right, bottom, top = Cave.Footprint(shape, building.Kind, building.Plot)
			for column = left, right do
				for row = bottom, top do
					taken[Cave.Cell(shape, column, row)] = true
				end
			end
			table.insert(spots, building.Kind .. building.Plot)
		end
	end
	local golem = state.Golem or GolemConfig.Default
	return { Golem = golem, TownId = state.TownId, Dug = dug, Found = found, Taken = taken },
		`{golem}|{dug}|{found}|{table.concat(spots, ",")}`
end

-- Other golems' rock is drawn a level simpler than their houses.
local function landLevel(town: Rendered, districtId: DistrictId): number
	return if DistrictConfig[districtId].Cave and not town.Mine then math.max(1, town.Level - 1) else town.Level
end

-- Compares the state with what stands on the body. Returns true when everything is up to date; false when this
-- frame's budget ran out first.
local function reconcile(town: Rendered, state: TownState): boolean
	local host, folder = town.Host, town.Folder
	if host == nil or folder == nil then
		return true
	end
	local settled = true
	for districtId, district in DistrictConfig do
		if town.Hidden[districtId] then
			continue -- caught up with when it is seen again
		end
		local night = isNight() or district.Inside == true
		local land = town.Lands[districtId]
		local level = landLevel(town, districtId)
		if not state.Unlocked[districtId] and not district.Cave then
			if land then
				Kit.Destroy(land.Handle)
				if land.Flood then
					Kit.Destroy(land.Flood)
				end
				if land.Festive then
					Kit.Destroy(land.Festive)
				end
				town.Lands[districtId] = nil
			end
			continue
		end
		local look: CaveRock.Look?, cave: string? = nil, nil
		if district.Cave then
			look, cave = caveLook(town, state, districtId)
		end
		if land and land.Level == level and land.Cave ~= cave then
			-- Somebody is digging: only the parts around the change are touched
			if os.clock() - land.DrawnAt < CAVE.RedrawSeconds then
				settled = false
				continue
			end
			budget -= Kit.Redraw(land.Handle, Deck.Sketch(districtId, level, look))
			land.Cave, land.DrawnAt = cave, os.clock()
		elseif land == nil or land.Level ~= level then
			if budget <= 0 then
				return false
			end
			local bodyPart = Body.Part(host, districtId)
			if bodyPart == nil then
				return false
			end
			local handle = Deck.Build(districtId, town.Scale, level, bodyPart, nil, look)
			Kit.SetNight(handle, night)
			handle.Model.Parent = folder
			budget -= #handle.Items
			town.Relight = true
			if land then
				Kit.Destroy(land.Handle)
				land.Handle, land.Level, land.Cave, land.DrawnAt = handle, level, cave, os.clock()
			else
				town.Lands[districtId] =
					{ Handle = handle, Level = level, Cave = cave, DrawnAt = os.clock(), FestiveLevel = 0 }
			end
		end
	end

	local seen: { [number]: boolean } = {}
	local culture = TownSim.MainCulture(state)
	local level = town.Level
	for _, building in state.Buildings do
		seen[building.Id] = true
		if town.Hidden[building.District] then
			continue
		end
		local inside = DistrictConfig[building.District].Inside == true
		local stage, condition = stageOf(building), conditionOf(building)
		local golem = if building.Kind == "Statue" then state.Golem else nil
		local placed = town.Placed[building.Id]
		if placed and placed.Health ~= building.Health then
			-- Every blow shows at once, and moving one weld is all it takes
			if placed.Health - building.Health > StyleConfig.HitFrom and level >= 2 then
				town.Shakes[building.Id] = os.clock()
			end
			placed.Health = building.Health
			placed.Tilt = tiltOf(building)
			if town.Shakes[building.Id] == nil and town.Pops[building.Id] == nil then
				Kit.Nudge(placed.Handle, placed.Tilt)
			end
		end
		if
			placed
			and placed.Condition == condition
			and placed.Stage == stage
			and placed.Level == level
			and placed.Culture == culture
			and placed.Golem == golem
			and placed.Kind == building.Kind
			and placed.Plot == building.Plot
			and placed.District == building.District
		then
			continue
		end
		if not state.Unlocked[building.District] then
			continue
		end
		if budget <= 0 then
			return false
		end
		local bodyPart = Body.Part(host, building.District)
		if bodyPart == nil then
			return false
		end
		-- A few degrees off straight, so that streets look settled rather than stamped
		local small = BuildingConfig[building.Kind] and BuildingConfig[building.Kind].Decor
		local turn = if small then 0 else (Kit.Hash(building.Id * 3.7) - 0.5) * 12
		local origin = Body.PlotOffset(building.District, building.Plot, 1) * CFrame.Angles(0, math.rad(turn), 0)
		local look: BuildingModels.Look = {
			Culture = culture,
			Variant = building.Id,
			Progress = stage,
			Condition = condition,
			Level = level,
			Inside = inside,
			Golem = state.Golem,
		}
		local handle = BuildingModels.Build(building.Kind, look, town.Scale, origin, bodyPart)
		local tilt = tiltOf(building)
		if tilt ~= CFrame.identity then
			Kit.Nudge(handle, tilt)
		end
		Kit.SetNight(handle, inside or (if placed then placed.Handle.Night else isNight()))
		handle.Model.Parent = folder
		budget -= #handle.Items
		town.Relight = true
		if placed then
			Kit.Destroy(placed.Handle)
		end
		town.Placed[building.Id] = {
			Handle = handle,
			LightsAt = 0,
			Tilt = tilt,
			Kind = building.Kind,
			District = building.District,
			Plot = building.Plot,
			Stage = stage,
			Condition = condition,
			Culture = culture,
			Golem = golem,
			Level = level,
			Health = building.Health,
		}
	end
	for id, placed in town.Placed do
		if not seen[id] then
			Kit.Destroy(placed.Handle)
			town.Placed[id] = nil
			town.Relight = true
		end
	end

	-- Festivals go up district by district, and come down all at once
	local festival = if level >= 2 then state.Festival else nil
	for districtId, land in town.Lands do
		if town.Hidden[districtId] then
			continue
		end
		-- In a cave the strings hang where the walls are
		local dug = if festival and DistrictConfig[districtId].Cave then dugOf(town, state, districtId) else nil
		if
			land.Festival == festival and (festival == nil or (land.FestiveLevel == level and land.FestiveDug == dug))
		then
			continue
		end
		local festive = land.Festive
		if festival == nil then
			if festive then
				Kit.Destroy(festive)
			end
			land.Festive, land.Festival = nil, nil
			continue
		end
		if budget <= 0 then
			return false
		end
		local bodyPart = Body.Part(host, districtId)
		if bodyPart == nil then
			return false
		end
		local confetti = if town.Mine then quality.Confetti else 0
		local handle = Festive.Build(districtId, festival, town.Scale, level, confetti, bodyPart, nil, dug)
		handle.Model.Parent = folder
		budget -= #handle.Items
		if festive then
			Kit.Destroy(festive)
		end
		land.Festive, land.Festival, land.FestiveLevel, land.FestiveDug = handle, festival, level, dug
	end
	if town.Relight then
		town.Relight = false
		placeLights(town)
	end
	return settled
end

-- Keeping up with the body ----------------------------------------------------------------------------------------

local function attach(town: Rendered, host: Model)
	local folder = Instance.new("Folder")
	folder.Name = `Town_{town.TownId}`
	folder.Parent = root
	town.Host = host
	town.Folder = folder
	town.Scale = Body.Scale(host)
	town.Dirty = true
	table.insert(
		town.Connections,
		host.AncestryChanged:Connect(function()
			if town.Host == host and not host:IsDescendantOf(workspace) then
				clear(town)
			end
		end)
	)
	table.insert(
		town.Connections,
		host:GetAttributeChangedSignal("BodyScale"):Connect(function()
			if town.Host ~= host then
				return
			end
			town.Scale = Body.Scale(host)
			for _, land in town.Lands do
				Kit.SetScale(land.Handle, town.Scale)
				if land.Flood then
					Kit.SetScale(land.Flood, town.Scale)
					town.FloodShown = -2 -- put it back at its height
				end
				if land.Festive then
					Kit.SetScale(land.Festive, town.Scale)
				end
			end
			for _, placed in town.Placed do
				Kit.SetScale(placed.Handle, town.Scale)
				Kit.Nudge(placed.Handle, placed.Tilt)
			end
			for _, light in town.Lights do
				light.Range = StyleConfig.Lamp.RangeUnits * town.Scale
			end
		end)
	)
	local humanoid = host:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Death breaks the body's joints, ours among them
		table.insert(
			town.Connections,
			humanoid.Died:Connect(function()
				town.DeadHost = host
				clear(town)
			end)
		)
	end
end

-- Is everything still welded to the body that is there now?
local function intact(town: Rendered, host: Model): boolean
	for districtId, land in town.Lands do
		local weld = land.Handle.Root.Weld
		if weld == nil or weld.Parent == nil or weld.Part0 ~= Body.Part(host, districtId) then
			return false
		end
	end
	return true
end

local function distanceTo(town: Rendered): number
	local camera = workspace.CurrentCamera
	local part = if town.Host then Body.Part(town.Host, "LeftShoulder") else nil
	if camera == nil or part == nil then
		return math.huge
	end
	return (camera.CFrame.Position - part.Position).Magnitude
end

type Other = { Town: Rendered, Distance: number, Claim: number }

-- How detailed each town should be. The own one follows the quality; the others share what is left, nearest first.
local function chooseLevels()
	local others: { Other } = {}
	for _, town in towns do
		if town.Mine then
			if town.Level ~= quality.Level then
				town.Level = quality.Level
				town.Dirty = true
			end
		elseif town.Host then
			local distance = distanceTo(town)
			-- Whoever is drawn well now keeps that against a giant who is only a little nearer
			table.insert(others, {
				Town = town,
				Distance = distance,
				Claim = distance * (1 - DETAIL.Slack * (town.Level - 1) / 3),
			})
		end
	end
	table.sort(others, function(a: Other, b: Other): boolean
		return a.Claim < b.Claim
	end)
	local now = os.clock()
	for rank, other in others do
		local town, distance = other.Town, other.Distance
		-- Closer than the border to gain detail, a little further than it to lose detail
		local function within(limit: number, level: number): boolean
			return distance < limit * (if town.Level >= level then 1 + DETAIL.Slack else 1)
		end
		local level = quality.Near[rank] or 1
		if level >= 3 and not within(DETAIL.MediumWithin, 3) then
			level = 2
		end
		if level >= 2 and not within(DETAIL.SimpleWithin, 2) then
			level = 1
		end
		if level ~= town.Level and (now - town.LevelSince > DETAIL.HoldSeconds or town.Level > quality.Level) then
			town.Level = level
			town.LevelSince = now
			town.Dirty = true
		end
	end
end

local function check(town: Rendered)
	-- The server did not agree to a dig, or never heard of it: the rock goes back
	for _, guesses in town.Guesses do
		for _, guess in guesses do
			if os.clock() > guess.Until then
				town.Dirty = true
			end
		end
	end
	local host = store.HostOf(town.TownId) :: Model?
	if host and (Body.Part(host, "LeftShoulder") == nil or Body.Part(host, "Head") == nil) then
		host = nil -- still loading
	end
	if town.Host and (town.Host ~= host or not intact(town, town.Host)) then
		clear(town)
	end
	if host == nil or host == town.DeadHost then
		return
	end
	if town.Host == nil then
		attach(town, host)
	end
	local night, now = isNight(), os.clock()
	local state = store.Get(town.TownId) :: TownState?
	if state and now - town.Dressed > 1 then
		town.Dressed = now
		hideAccessories(town, state)
	end

	-- Windows light up one house at a time
	for id, placed in town.Placed do
		if placed.Handle.Night == night or DistrictConfig[placed.District].Inside then
			placed.LightsAt = 0
		elseif placed.LightsAt == 0 then
			placed.LightsAt = now + Kit.Hash(id * 1.3) * StyleConfig.Lamp.SwitchSeconds
		elseif now >= placed.LightsAt then
			Kit.SetNight(placed.Handle, night)
		end
	end
	for districtId, land in town.Lands do
		if land.Handle.Night ~= night and not DistrictConfig[districtId].Inside then
			Kit.SetNight(land.Handle, night)
		end
	end
	if not town.Relight then -- otherwise they are about to be placed anew, and some went with their lamps
		for _, light in town.Lights do
			light.Enabled = night or light:GetAttribute("Always") == true
		end
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------

-- Water runs down through the caves and stands in the lowest of them.
local function floodCave(
	town: Rendered,
	state: TownState,
	districtId: DistrictId,
	land: Land,
	wet: boolean,
	depth: number
)
	local bodyPart = if town.Host then Body.Part(town.Host, districtId) else nil
	if not wet or depth <= 0 or bodyPart == nil then
		if land.Flood then
			Kit.Destroy(land.Flood)
			land.Flood, land.FloodCave = nil, nil
		end
		return
	end
	-- In steps nobody notices, so that the water is not put in anew every frame
	local step = math.ceil(depth * 150)
	local look = `{step}|{land.Cave}`
	if land.Flood and land.FloodCave == look then
		return
	end
	local b = Kit.Sketch()
	CaveRock.Water(b, districtId, dugOf(town, state, districtId), step / 150)
	if land.Flood then
		Kit.Redraw(land.Flood, b)
	else
		local flood = Kit.Build(b, "Flood", town.Scale, Body.DeckOffset(districtId, 1), bodyPart)
		flood.Model.Parent = town.Folder
		land.Flood = flood
	end
	land.FloodCave = look
end

local function showFlood(town: Rendered, state: TownState, dt: number)
	local goal = state.Flood * StyleConfig.FloodDepthUnits
	if state.Flood < 0.02 then
		goal = -0.03 -- under the grass
	end
	if math.abs(goal - town.Flood) > 0.0005 then
		town.Flood += (goal - town.Flood) * math.min(1, dt * 1.5)
	end
	local wet = town.Flood > -0.012 and town.Level >= 2
	local height = town.Flood + math.sin(os.clock() * 1.7) * 0.003
	local moved = math.abs(height - town.FloodShown) > 0.0008
	for districtId, land in town.Lands do
		local fresh = false
		if town.Hidden[districtId] then
			continue
		end
		if DistrictConfig[districtId].Cave then
			floodCave(town, state, districtId, land, wet, town.Flood * StyleConfig.FloodInside)
			continue
		end
		if wet and land.Flood == nil and town.Host then
			local bodyPart = Body.Part(town.Host, districtId)
			if bodyPart then
				local flood = Deck.BuildFlood(districtId, town.Scale, bodyPart)
				flood.Model.Parent = town.Folder
				land.Flood = flood
				fresh = true
			end
		elseif not wet and land.Flood then
			Kit.Destroy(land.Flood)
			land.Flood = nil
		end
		if land.Flood then
			if not (fresh or moved) then
				continue
			end
			Kit.Nudge(land.Flood, CFrame.new(0, height * town.Scale, 0))
		end
	end
	if moved then
		town.FloodShown = height
	end
end

-- What turns and bobs, by kind of building. `t` is time, `mill` the angle that the giant's speed drives.
local movers: { [string]: (handle: Kit.Handle, t: number, mill: number, speed: number) -> () } = {
	Windmill = function(handle, _t, mill)
		Kit.Turn(handle, "Sails", CFrame.Angles(0, 0, mill))
	end,
	Dock = function(handle, t)
		Kit.Turn(
			handle,
			"Boat",
			CFrame.new(0, math.sin(t * 1.9) * 0.006, 0)
				* CFrame.Angles(math.sin(t * 1.5) * 0.07, 0, math.cos(t * 1.9) * 0.1)
		)
	end,
	Springs = function(handle, t, _mill, speed)
		local bounce = 0.004 + math.min(speed, 60) * 0.00025
		for index, joint in { "BobA", "BobB", "BobC" } do
			Kit.Turn(handle, joint, CFrame.new(0, math.sin(t * (5 + index)) * bounce, 0))
		end
	end,
	SunTemple = function(handle, t)
		Kit.Turn(handle, "Sun", CFrame.Angles(0, 0, t * 0.5))
	end,
	RainOrgan = function(handle, t)
		Kit.Turn(handle, "Cloud", CFrame.new(math.sin(t * 0.7) * 0.03, math.sin(t * 1.3) * 0.015, 0))
	end,
	StarDome = function(handle, t)
		Kit.Turn(handle, "Orbit", CFrame.Angles(0, t * 0.8, 0) * CFrame.Angles(0, 0, 0.18))
	end,
	DripWell = function(handle, t)
		-- Hangs, lets go, falls into the water
		local beat = t * 0.6 % 1
		local fall = math.max(0, beat - 0.55) / 0.45
		Kit.Turn(handle, "Drop", CFrame.new(0, -0.15 * fall * fall, 0))
	end,
	HeartForge = function(handle, t, _mill, speed)
		local beat = t * (0.9 + math.min(speed, 80) / 40) % 1
		Kit.Turn(handle, "Hammer", CFrame.Angles(0, 0, -math.sin(math.min(1, beat * 1.4) * math.pi) * 0.9))
	end,
	EchoHall = function(handle, t)
		Kit.Turn(handle, "SingA", CFrame.new(0, math.abs(math.sin(t * 2.2)) * 0.014, 0))
		Kit.Turn(handle, "SingB", CFrame.new(0, math.abs(math.cos(t * 2.2)) * 0.014, 0))
	end,
	Swing = function(handle, t, _mill, speed)
		Kit.Turn(handle, "Seat", CFrame.Angles(math.sin(t * 2.4) * (0.22 + math.min(speed, 60) * 0.006), 0, 0))
	end,
	Banner = function(handle, t, _mill, speed)
		local flutter = 0.05 + math.min(speed, 60) * 0.003
		Kit.Turn(handle, "Cloth", CFrame.Angles(math.sin(t * 1.6) * flutter, 0, math.sin(t * 1.1) * 0.03))
	end,
	CaveLamp = function(handle, t, _mill, speed)
		Kit.Turn(handle, "Lamp", CFrame.Angles(0, 0, math.sin(t * 1.8) * (0.05 + math.min(speed, 60) * 0.004)))
	end,
	Pond = function(handle, t)
		-- Admiral goes round
		Kit.Turn(handle, "Fish", CFrame.Angles(0, t * 0.7, 0))
	end,
	KiteTower = function(handle, t, _mill, speed)
		-- The faster he runs, the further they stream behind
		local wind = math.min(speed, 80) / 80
		local flutter = math.sin(t * (2 + wind * 5)) * 0.09
		Kit.Turn(handle, "Kites", CFrame.Angles(wind * 0.35 + flutter * 0.5, math.sin(t * 0.8) * 0.2, flutter))
	end,
	DreamGarden = function(handle, t)
		Kit.Turn(
			handle,
			"Moon",
			CFrame.new(0, math.sin(t * 0.8) * 0.012, 0) * CFrame.Angles(0, 0, math.sin(t * 0.6) * 0.12)
		)
	end,
}

-- Where a point of a district is in the world now; `at` in body units from its deck
local function worldAt(town: Rendered, districtId: DistrictId, at: Vector3): CFrame?
	local deck = if town.Host then Body.DeckCFrame(town.Host, districtId) else nil
	return if deck then deck * CFrame.new(at * town.Scale) else nil
end

local function drip(town: Rendered, state: TownState, dice: number)
	for districtId, district in DistrictConfig do
		if district.Cave and not town.Hidden[districtId] and town.Lands[districtId] then
			local from, far = CaveRock.Drip(districtId, dugOf(town, state, districtId), dice)
			local place = if from then worldAt(town, districtId, from) else nil
			if place then
				Crumble.Drip(place.Position, far * town.Scale, 0.022 * town.Scale, StyleConfig.Land.Water)
			end
		end
	end
end

-- Chips and dust out of the cells of a cave, wherever they can be seen
local function crumble(town: Rendered, districtId: DistrictId, cells: { number }, fill: boolean)
	local shape = Cave.Shape(districtId)
	if shape == nil or town.Hidden[districtId] or town.Host == nil then
		return
	end
	local state = store.Get(town.TownId) :: TownState?
	local kind = GolemConfig.Kinds[state and state.Golem or GolemConfig.Default] or GolemConfig.Kinds.Fieldstone
	local chips = CAVE.Crumble.Chips[landLevel(town, districtId)]
	if chips == 0 then
		return
	end
	for index, cell in cells do
		if index > CAVE.Crumble.Cells then
			break
		end
		local place = worldAt(town, districtId, CaveRock.Spot(districtId, cell))
		if place then
			Crumble.Cell(place, shape.Cell.X * town.Scale, kind.Stone, chips, fill)
		end
	end
end

-- "Dug" and "Secret" events. What this player dug has crumbled already, when the finger touched it.
local function onDug(town: Rendered, event: Types.TownEvent)
	local districtId = event.District
	if districtId == nil or Cave.Shape(districtId) == nil then
		return
	end
	town.Dirty = true
	if event.Kind == "Secret" then
		local color = (CAVE.Treasure :: { [string]: Color3 })[event.Id or ""] :: Color3?
		local cell = event.Amount
		local place = if cell
				and color
				and not town.Hidden[districtId]
			then worldAt(town, districtId, CaveRock.Spot(districtId, cell))
			else nil
		if place and color and town.Level >= 2 then
			Crumble.Flash(place, 0.16 * town.Scale, color)
		end
		return
	end
	local fill = event.Amount == 0
	local guesses = town.Guesses[districtId]
	local fresh = {}
	for _, cell in event.Cells or {} do
		local guess = guesses and guesses[cell]
		if guess and guess.Open ~= fill and not guess.Heard then
			guess.Heard = true
		else
			table.insert(fresh, cell)
		end
	end
	crumble(town, districtId, fresh, fill)
end

local function animate(town: Rendered, state: TownState, dt: number)
	local now = os.clock()
	for id, started in town.Pops do
		local placed = town.Placed[id]
		local t = (now - started) / POP_SECONDS
		if placed == nil or t >= 1 then
			town.Pops[id] = nil
			if placed then
				Kit.SetScale(placed.Handle, town.Scale)
				Kit.Nudge(placed.Handle, placed.Tilt)
			end
		elseif town.Level < 4 or DistrictConfig[placed.District].Inside then
			-- One weld instead of every part: a hop
			local hop = math.abs(math.sin(t * math.pi * 2)) * (1 - t) * 0.16
			Kit.Nudge(placed.Handle, CFrame.new(0, hop * town.Scale, 0) * placed.Tilt)
		else
			-- Springs past its size and settles
			local grow = 1 - math.cos(t * math.pi * 3.5) * (1 - t) ^ 2 * 0.5
			Kit.SetScale(placed.Handle, town.Scale, grow)
		end
	end
	for id, started in town.Shakes do
		local placed = town.Placed[id]
		local t = (now - started) / SHAKE_SECONDS
		if placed == nil or t >= 1 then
			town.Shakes[id] = nil
			if placed then
				Kit.Nudge(placed.Handle, placed.Tilt)
			end
		else
			local swing = math.sin(t * 34 + id) * (1 - t) * 0.2
			Kit.Nudge(placed.Handle, placed.Tilt * CFrame.Angles(swing * 0.5, 0, swing))
		end
	end
	showFlood(town, state, dt)
	if town.Mine and town.Level >= 3 and now >= town.DripAt then
		town.DripAt = now + CAVE.DripEvery[1] + Kit.Hash(now) * (CAVE.DripEvery[2] - CAVE.DripEvery[1])
		drip(town, state, Kit.Hash(now * 1.7))
	end

	if town.Level < 2 or now - town.Moved < 1 / quality.MotionRate - 0.002 then
		return
	end
	if not town.Mine and (town.Level < 3 or distanceTo(town) > StyleConfig.MovingBitsWithin) then
		return
	end
	local since = math.min(now - town.Moved, 0.1)
	town.Moved = now
	local part = if town.Host then Body.Part(town.Host, "LeftShoulder") else nil
	local speed = if part then math.min(part.AssemblyLinearVelocity.Magnitude, 120) else 0
	local turns = StyleConfig.MillTurnsPerSecond + speed * StyleConfig.MillTurnsPerSpeed
	town.MillAngle = (town.MillAngle + since * turns * 2 * math.pi) % (2 * math.pi)
	for id, placed in town.Placed do
		local move = movers[placed.Kind]
		if move and next(placed.Handle.JointRoots) and not town.Hidden[placed.District] then
			move(placed.Handle, now + id, town.MillAngle + id, speed)
		end
	end
	for _, land in town.Lands do
		if land.Festive then
			local sway = CFrame.new(0, math.sin(now * 0.9) * 0.06, 0) * CFrame.Angles(0, math.sin(now * 0.3) * 0.4, 0)
			Kit.Turn(land.Festive, "Float", sway)
		end
	end
end

-- What the body or its doors hide goes out of the world, and comes back when it can be seen
local function look(town: Rendered)
	local host, camera = town.Host, workspace.CurrentCamera
	local chest = if host then Body.Part(host, "Chest") else nil
	if host == nil or camera == nil or chest == nil then
		return
	end
	local now = os.clock()
	local eye = camera.CFrame.Position
	local turn, rise = Sight.Angles(chest.CFrame, eye)
	local stated = host:GetAttribute("ChestDoor")
	local door = if typeof(stated) == "number" then stated else GolemConfig.DoorAjar
	if door >= StyleConfig.Sight.DoorShut then
		town.DoorShutAt = nil
	elseif town.DoorShutAt == nil then
		town.DoorShutAt = now
	end
	local shutAt = town.DoorShutAt
	if shutAt and now - shutAt < StyleConfig.Sight.DoorSeconds then
		door = GolemConfig.DoorAjar -- still closing
	end
	local near = (eye - chest.CFrame.Position).Magnitude < StyleConfig.Sight.ChestWithin
	for _, districtId in { "Chest", "Back" } :: { DistrictId } do
		local before = not town.Hidden[districtId]
		local seen = if districtId == "Chest"
			then near and Sight.Chest(turn, rise, door, before)
			else Sight.Back(turn, rise, before)
		if seen == before then
			continue
		end
		town.Hidden[districtId] = if seen then nil else true
		town.Dirty, town.Relight = true, true
		local parent = if seen then town.Folder else nil
		local land = town.Lands[districtId]
		if land then
			Kit.Show(land.Handle, parent)
			if land.Flood then
				Kit.Show(land.Flood, parent)
				town.FloodShown = -2
			end
			if land.Festive then
				Kit.Show(land.Festive, parent)
			end
		end
		for _, placed in town.Placed do
			if placed.District == districtId then
				Kit.Show(placed.Handle, parent)
				Kit.Nudge(placed.Handle, placed.Tilt)
			end
		end
	end
end

local function useQuality(name: Quality.Name)
	quality = StyleConfig.Quality[name]
	for _, town in towns do
		town.Dirty = true
	end
	chooseLevels()
	local mine = store.Mine() :: TownState?
	local town = if mine then towns[mine.TownId] else nil
	if town then
		placeLights(town)
	end
end

local function step(dt: number)
	if chosen == "Auto" and Quality.Step(picker, dt) then
		useQuality(Quality.Name(picker))
	end
	budget = quality.PartsPerFrame
	for _, town in towns do
		look(town)
	end
	local mine = store.Mine() :: TownState?
	local first = if mine then towns[mine.TownId] else nil
	if first and mine and first.Dirty then
		first.Dirty = not reconcile(first, mine)
	end
	Crumble.Step(dt)
	for townId, town in towns do
		local state = store.Get(townId) :: TownState?
		if state == nil or town.Host == nil then
			continue
		end
		if town.Dirty and town ~= first then
			town.Dirty = not reconcile(town, state)
		end
		animate(town, state, dt)
	end
end

-- Public ----------------------------------------------------------------------------------------------------------

export type View = {
	Host: Model,
	Mine: boolean,
	Folder: Folder,
	Scale: number,
	Level: number,
	Epoch: number,
	Flood: number,
	Hidden: { [DistrictId]: boolean }, -- nobody can be seen there from here
	People: number, -- how many figures may be out
	PeopleRate: number, -- moves per second when near
}

-- What the people need to know to live in a town; nil while it is not drawn. `Epoch` changes when it was taken down.
function TownRenderer.GetView(townId: number): View?
	local town = towns[townId]
	if town == nil or town.Host == nil or town.Folder == nil then
		return nil
	end
	return {
		Host = town.Host,
		Mine = town.Mine,
		Folder = town.Folder,
		Scale = town.Scale,
		Level = town.Level,
		Epoch = town.Epoch,
		Flood = town.Flood,
		Hidden = town.Hidden,
		People = if town.Mine then quality.People elseif town.Level >= 3 then quality.PeopleNear else 0,
		PeopleRate = quality.PeopleRate,
	}
end

-- "High", "Medium" or "Low" to fix how much is drawn, "Auto" to follow the frame rate (as it is at first).
function TownRenderer.SetQuality(level: Quality.Name | "Auto")
	assert(level == "Auto" or StyleConfig.Quality[level], "SetQuality takes High, Medium, Low or Auto")
	if level ~= chosen then
		chosen = level
		useQuality(if level == "Auto" then Quality.Name(picker) else level)
	end
end

-- What was asked for, and what is drawn right now: the same unless it is "Auto".
function TownRenderer.GetQuality(): (Quality.Name | "Auto", Quality.Name)
	return chosen, if chosen == "Auto" then Quality.Name(picker) else chosen :: Quality.Name
end

function TownRenderer.BuildingModel(townId: number, buildingId: number): Model?
	local town = towns[townId]
	local placed = if town then town.Placed[buildingId] else nil
	return if placed then placed.Handle.Model else nil
end

-- Rock of the player's own golem gives way (or closes again, with `fill`) right now, before the server has answered:
-- chips fly and the cells are drawn dug. The "Dug" event that follows is not shown a second time; if none comes, the
-- rock is back after StyleConfig.Cave.GuessSeconds. Call it once for the cells of each Dig that is sent.
function TownRenderer.Crumble(districtId: DistrictId, cells: { number }, fill: boolean?)
	local mine = if store then store.Mine() :: TownState? else nil
	local town = if mine then towns[mine.TownId] else nil
	if town == nil or Cave.Shape(districtId) == nil then
		return
	end
	local guesses = town.Guesses[districtId] or {}
	town.Guesses[districtId] = guesses
	for _, cell in cells do
		guesses[cell] = { Open = not fill, Until = os.clock() + CAVE.GuessSeconds, Heard = false }
	end
	town.Dirty = true
	crumble(town, districtId, cells, fill == true)
end

-- A finished building in the player's own colours: unparented, anchored, pivot at the middle of its ground. `inside`
-- gives it the way it stands in the chest.
function TownRenderer.PreviewModel(kind: string, scale: number, inside: boolean?): Model
	local mine = if store then store.Mine() :: TownState? else nil
	local culture = if mine then TownSim.MainCulture(mine) else nil
	local level = math.max(quality.Level, 3) -- cards show buildings large
	local style: BuildingModels.Look =
		{ Culture = culture, Level = level, Inside = inside, Golem = if mine then mine.Golem else nil }
	return BuildingModels.Build(kind, style, scale, CFrame.identity).Model
end

function TownRenderer:Init(controllers: { [string]: any })
	store = controllers.TownStore
	root = Instance.new("Folder")
	root.Name = "Towns"
	root.Parent = workspace

	-- Phones and tablets start in the middle; small ones stay there however smooth it runs, for the battery's sake
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- A viewport of 1 by 1 means the camera is not ready yet
	local phone = touch and (size.X < 2 or math.min(size.X, size.Y) < StyleConfig.AutoQuality.PhoneSide)
	picker = Quality.new(if touch then "Medium" else "High", if phone then "Medium" else "High")
	quality = StyleConfig.Quality[Quality.Name(picker)]

	store.Changed:Connect(function(townId: number, state: TownState)
		local town = towns[townId]
		if town then
			town.Dirty = true
			return
		end
		local mine = store.Mine() :: TownState?
		local isMine = mine ~= nil and mine.TownId == state.TownId
		local fresh: Rendered = {
			TownId = townId,
			Mine = isMine,
			Host = nil,
			DeadHost = nil,
			Connections = {},
			Folder = nil,
			Scale = 1,
			Level = if isMine then quality.Level else 1,
			LevelSince = 0,
			Epoch = 0,
			Dirty = true,
			Lands = {},
			Placed = {},
			Pops = {},
			Shakes = {},
			Lights = {},
			Relight = true,
			Bared = {},
			Hidden = {},
			Flood = 0,
			FloodShown = -2,
			MillAngle = 0,
			Moved = 0,
			Dressed = 0,
			Guesses = {},
			DripAt = 0,
		}
		towns[townId] = fresh
	end)
	store.Removed:Connect(function(townId: number)
		local town = towns[townId]
		if town then
			clear(town)
			towns[townId] = nil
		end
	end)
	store.Event:Connect(function(townId: number, event: Types.TownEvent)
		local town, id = towns[townId], event.BuildingId
		if town and (event.Kind == "Dug" or event.Kind == "Secret") then
			onDug(town, event)
		end
		if town == nil or id == nil or town.Level < 2 then
			return
		end
		if event.Kind == "Built" or event.Kind == "Repaired" then
			town.Pops[id] = os.clock()
		elseif event.Kind == "Damaged" or event.Kind == "Broken" then
			town.Shakes[id] = os.clock()
		end
	end)
end

function TownRenderer:Start()
	RunService.RenderStepped:Connect(step)
	while true do
		for _, town in towns do
			check(town)
		end
		chooseLevels()
		task.wait(DETAIL.CheckSeconds)
	end
end

return TownRenderer
