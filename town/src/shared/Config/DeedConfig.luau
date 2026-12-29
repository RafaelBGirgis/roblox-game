--!strict
-- Every deed of every region, by id, and the numbers of the framework. The lists are in Config/Deeds/<Region>; a region
-- whose list is not written yet is simply left out.
local Types = require(script.Parent.Deeds.Types)

export type Deed = Types.Deed
export type Step = Types.Step

local REGIONS = { "Home", "Fen", "Frostcrown", "Downs", "Rest", "Elderwood", "RedSteps", "Shallows" }

-- The module of a region if there is one. FindFirstChild in the game; where instances are stand-ins (the tests), asking
-- for a missing child is an error, which says the same.
local function listOf(region: string): { Types.Deed }?
	local ok, list = pcall(function(): any
		local folder: any = script.Parent.Deeds
		local found, module = pcall(function(): any
			return folder:FindFirstChild(region)
		end)
		if not found then
			module = folder[region]
		end
		return if module then require(module) else nil
	end)
	return if ok and type(list) == "table" then list else nil
end

local deeds: { [string]: Types.Deed } = {}
local regionOf: { [string]: string } = {}
local list: { Types.Deed } = {}
for _, region in REGIONS do
	for _, deed in listOf(region) or {} do
		if type(deed) == "table" and type(deed.Id) == "string" and deeds[deed.Id] == nil and #deed.Steps > 0 then
			deeds[deed.Id] = deed
			regionOf[deed.Id] = region
			table.insert(list, deed)
		end
	end
end
table.sort(list, function(a: Types.Deed, b: Types.Deed): boolean
	if regionOf[a.Id] ~= regionOf[b.Id] then
		return regionOf[a.Id] < regionOf[b.Id]
	end
	return if a.Order ~= b.Order then a.Order < b.Order else a.Id < b.Id
end)

return table.freeze({
	Deeds = deeds,
	List = list, -- always in the same order
	RegionOf = regionOf,
	Regions = REGIONS,

	Tick = 0.2, -- seconds between two looks at a player
	Leash = 220, -- studs beyond a step's circle (and the way to it from the step before) at which the deed is dropped
	Within = 240, -- seconds for a step that names none
	CooldownFloor = 600, -- no deed comes back sooner, whatever its Again says
	RetrySeconds = 20, -- after a deed was dropped
	SendEvery = 0.2, -- at most five messages a second for each player
	ShareStep = 0.02, -- a change of the bar smaller than this is not sent

	StillSeconds = 0.4, -- standing still this long counts as standing
	StompImpact = 0.12, -- a landing at least this hard counts as a stomp (Sensors.Impact)
	RunSpeed = 0.55, -- share of running flat out that counts as running
	RainLeast = 0.25,

	-- The least a deed must keep to (tests/deed_test)
	RadiusLeast = 25,
	AgainLeast = 600,
	StartsApart = 90,
	StartFromPlaces = 60,
})
