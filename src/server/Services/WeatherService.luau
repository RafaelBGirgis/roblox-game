--!strict
-- WeatherService: lighting, the day/night cycle and server-wide weather events.
-- Replicates state through workspace attributes for the client WeatherController:
--   Weather ("Clear" | WeatherConfig id), WeatherEndsAt (server time), IsNight (boolean).
-- During weather, growing plants roll the weather's mutation; at night they also roll Starlit.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Economy = require(Shared.Economy)
local SeedConfig = require(Shared.Config.SeedConfig)
local Remotes = require(Shared.Remotes)

local WeatherService = {}

local FarmService: any

local current = "Clear"
local startedAt = 0 -- server time when this server began
local endsAt = 0

local function setupLighting()
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(90, 90, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 160)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(200, 225, 255)
	atmosphere.Decay = Color3.fromRGB(120, 150, 200)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.StarCount = 3000
	sky.Parent = Lighting

	local bloom = Lighting:FindFirstChild("SkyBloom") :: BloomEffect? or Instance.new("BloomEffect")
	bloom.Name = "SkyBloom"
	bloom.Intensity = 0.4
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	sunRays.Intensity = 0.06
	sunRays.Spread = 0.6
	sunRays.Parent = Lighting

	local grade = Lighting:FindFirstChild("SkyGrade") :: ColorCorrectionEffect? or Instance.new("ColorCorrectionEffect")
	grade.Name = "SkyGrade"
	grade.Saturation = 0.12
	grade.Contrast = 0.06
	grade.Brightness = 0.02
	grade.Parent = Lighting

	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.55
	clouds.Color = Color3.new(1, 1, 1)
	clouds.Parent = workspace.Terrain
end

local function clockTime(serverTime: number): number
	-- Each server's day starts mid-morning: a newcomer usually gets a fresh server, and the first look should be bright.
	return (((serverTime - startedAt) / GameConfig.DayLengthSeconds) * 24 + 9) % 24
end

local function pickWeather(): string
	local total = 0
	for _, def in WeatherConfig.Types do
		total += def.Weight
	end
	local roll = math.random() * total
	for id, def in WeatherConfig.Types do
		roll -= def.Weight
		if roll <= 0 then
			return id
		end
	end
	return "Rain"
end

local function setWeather(id: string, duration: number)
	current = id
	endsAt = workspace:GetServerTimeNow() + duration
	workspace:SetAttribute("Weather", id)
	workspace:SetAttribute("WeatherEndsAt", endsAt)
	if id ~= "Clear" then
		local def = WeatherConfig.Types[id]
		Remotes.FireAllClients("News", `{def.DisplayName}! {def.Description}`, "Good")
	end
end

-- Starts a weather event now (also handy from the command bar when testing).
function WeatherService.Force(_self: any, id: string)
	local def = WeatherConfig.Types[id]
	if def then
		setWeather(id, def.DurationSeconds)
	end
end

function WeatherService.Init(_self: any, services: any)
	FarmService = services.FarmService
	startedAt = workspace:GetServerTimeNow()
	setupLighting()
	workspace:SetAttribute("IsNight", false)
	workspace:SetAttribute("Festival", false)
	workspace:SetAttribute("SeasonEvent", "")
	setWeather("Clear", math.random(WeatherConfig.ClearSecondsMin, WeatherConfig.ClearSecondsMax))
end

function WeatherService.Start(_self: any)
	local nextRoll = 0
	while true do
		task.wait(0.25)
		local t = workspace:GetServerTimeNow()

		local clock = clockTime(t)
		Lighting.ClockTime = clock
		local isNight = clock < 6 or clock >= 18
		if workspace:GetAttribute("IsNight") ~= isNight then
			workspace:SetAttribute("IsNight", isNight)
			Remotes.FireAllClients(
				"News",
				if isNight
					then "Night falls - growing Sprouts may turn Starlit (x10)!"
					else "The sun rises over the orchard.",
				"Info"
			)
		end

		local event = Economy.ActiveSeasonEvent(os.time())
		local eventId = if event then event.Id else ""
		if workspace:GetAttribute("SeasonEvent") ~= eventId then
			workspace:SetAttribute("SeasonEvent", eventId)
			if event then
				local seed = SeedConfig.ById[event.SeedId]
				Remotes.FireAllClients(
					"News",
					`{event.DisplayName} has begun! {event.BoostMutation} mutations are more likely, and {seed.DisplayName} seeds are in the shop.`,
					"Good"
				)
			end
		end

		local festival = WeatherConfig.FestivalForce
			or WeatherConfig.FestivalWeekdays[(os.date("!*t", math.floor(t)) :: any).wday] == true
		if workspace:GetAttribute("Festival") ~= festival then
			workspace:SetAttribute("Festival", festival)
			if festival then
				Remotes.FireAllClients(
					"News",
					`The Bloom Festival has begun - mutations are x{WeatherConfig.FestivalMutationMultiplier} as likely all weekend!`,
					"Good"
				)
			end
		end

		if t >= endsAt then
			if current == "Clear" then
				local id = pickWeather()
				setWeather(id, WeatherConfig.Types[id].DurationSeconds)
			else
				setWeather("Clear", math.random(WeatherConfig.ClearSecondsMin, WeatherConfig.ClearSecondsMax))
				Remotes.FireAllClients("News", "The weather clears.", "Info")
			end
		end

		if t >= nextRoll then
			nextRoll = t + WeatherConfig.RollIntervalSeconds
			if current ~= "Clear" then
				local def = WeatherConfig.Types[current]
				FarmService:RollMutations(def.Mutation, def.ChancePerRoll)
			end
			if isNight then
				FarmService:RollMutations("Starlit", WeatherConfig.StarlitChancePerRoll)
			end
		end
	end
end

return WeatherService
