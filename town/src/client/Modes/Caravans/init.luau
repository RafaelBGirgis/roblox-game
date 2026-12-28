--!strict
-- The caravan war on this machine (CARAVANS.md, WAR.md): on the war map the keys that send convoys and who has how much gold, on the
-- field of a raid its road, wagons and sacks. Everything else of the war is the core's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local Meshes = require(Shared.Meshes)
local RealmConfig = require(Shared.Config.RealmConfig)

local Panel = require(script.Panel)
local Wagons = require(script.Wagons)
local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

type Kit = any -- ModeController's

local COLORS: { Color3 } = { Color3.fromRGB(58, 122, 206), Color3.fromRGB(204, 66, 54) } -- as Blue and Red of WarConfig.Look

local CaravansMode = {}

local drawer: any = nil
local drawn: any = nil -- the field it draws on
local panel: any = nil
local quality: any = nil -- the connection that hears of the picture quality
local heardClock, heardAt = 0, 0

local function myTeam(kit: Kit): number?
	local me = (Players.LocalPlayer :: Player).UserId
	for _, band in kit.Info.Bands or {} do
		if band.Id == me then
			return band.Team
		end
	end
	return nil
end

local function clockNow(): number
	return heardClock + (os.clock() - heardAt)
end

local function redraw()
	if drawer then
		drawer.Redraw()
	end
end

local function clearField()
	if drawer then
		drawer.Destroy()
	end
	drawer, drawn = nil, nil
end

local function showKeys(kit: Kit, team: any)
	local wait = team.ReadyAt - clockNow()
	local why = if team.Out >= CaravansConfig.Convoys
		then "Both convoys are out"
		elseif wait > 0 then `Loading, {math.ceil(wait)} s`
		else nil
	local offers: { Panel.Offer } = {}
	for _, offer in team.Offers do
		table.insert(offers, {
			Realm = offer.Realm,
			Name = RealmConfig.Realms[offer.Realm].Name,
			Gold = offer.Gold,
			Seconds = offer.Seconds,
		})
	end
	local free = kit.Free()
	local width, height, low = Panel.Size(#offers, free.H)
	panel.Place({ X = free.X, Y = free.Y + math.max(0, free.H - height) / 2, W = width, H = height })
	panel.Set(offers, "Send wagons for gold", why, low)
end

local function showMap(kit: Kit, mine: number)
	local own, others = kit.Info.Teams[mine], kit.Info.Teams[3 - mine]
	showKeys(kit, own)
	kit.Goal(
		`First to {CaravansConfig.Goal} gold: your side {own.Gold}, the others {others.Gold}`,
		own.Gold / CaravansConfig.Goal
	)
	kit.Clock(math.max(0, CaravansConfig.Length - clockNow()))
end

local function showRaid(kit: Kit, mine: number, raid: any)
	panel.Set({}, "", nil, true)
	if drawn ~= kit.Field then
		clearField()
		drawer, drawn = Wagons.new(kit.Folder, kit.Field, kit.BodyAt, COLORS[raid.Owner]), kit.Field
	end
	drawer.Update(raid.Wagons, raid.Sacks)
	local left = #raid.Wagons
	local wagons = if left == 1 then "1 wagon" else `{left} wagons`
	if raid.Raider == mine then
		kit.Goal(
			if raid.Sacks[1]
				then `Stand by the gold on the road, alone. Robbed so far: {raid.Taken}`
				elseif raid.Held then `Stopped. Break the {wagons}!`
				else `Get to the {wagons} and stop {if left == 1 then "it" else "them"}`,
			nil
		)
	else
		kit.Goal(
			if raid.Sacks[1]
				then "Your gold lies on the road. Stand by it, alone, to save it"
				elseif raid.Held then `Drive the raiders away from your {wagons}!`
				else `Keep the raiders off your {wagons}`,
			nil
		)
	end
	kit.Clock(raid.Left)
end

function CaravansMode.Start(kit: Kit)
	panel = Panel.new(kit.Root, function(realm: string)
		kit.Ask("Send", realm)
	end)
	quality = Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			redraw()
		end
	end)
	Meshes.When("WorldTrade", redraw)
end

function CaravansMode.Update(kit: Kit)
	local mine = myTeam(kit)
	if mine == nil or kit.Info.Teams == nil then
		return
	end
	if kit.Info.Clock ~= heardClock then
		heardClock, heardAt = kit.Info.Clock, os.clock()
	end
	local raid = kit.Info.Raid
	if kit.Field and raid then
		showRaid(kit, mine, raid)
	elseif kit.Field == nil then
		clearField()
		showMap(kit, mine)
	end
end

function CaravansMode.Step(_kit: Kit, _dt: number)
	if drawer then
		drawer.Step()
	end
end

function CaravansMode.Stop(_kit: Kit)
	if quality then
		quality:Disconnect()
	end
	if panel then
		panel.Destroy()
	end
	clearField()
	panel, quality = nil, nil
end

return CaravansMode
