--!strict
-- The caravan war on this machine (CARAVANS.md, WAR.md): its wagons and sacks, the keys that send convoys, signs on the war map,
-- and who has how much gold. Everything else of the war is the core's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Caravans = require(Shared.Sim.War.Caravans)
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local Meshes = require(Shared.Meshes)
local RealmConfig = require(Shared.Config.RealmConfig)

local Panel = require(script.Panel)
local Wagons = require(script.Wagons)
local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

type Kit = any -- ModeController's

local GOLD = Color3.fromRGB(246, 184, 62)
local PICK_EVERY = 0.5 -- seconds between two looks at which wagons are near
local MARGIN = 10

local CaravansMode = {}

local drawer: any = nil
local panel: any = nil
local quality: any = nil -- the connection that hears of the picture quality
local sincePick = 0
local heardClock, heardAt = 0, 0

local function me(): number
	return (Players.LocalPlayer :: Player).UserId
end

local function mySide(kit: Kit): any
	for _, side in kit.Info.Sides or {} do
		if side.Id == me() then
			return side
		end
	end
	return nil
end

local function clockNow(): number
	return heardClock + (os.clock() - heardAt)
end

local function showKeys(kit: Kit)
	local side = mySide(kit)
	if side == nil then
		panel.Set({}, "", nil)
		return
	end
	local out = 0
	for _, convoy in kit.Info.Convoys do
		out += if convoy.Side == side.Id then 1 else 0
	end
	local wait = side.ReadyAt - clockNow()
	local why = if out >= CaravansConfig.Convoys
		then "Both convoys on the road"
		elseif wait > 0 then `Loading, {math.ceil(wait)} s`
		else nil
	local offers: { Panel.Offer } = {}
	for _, offer in side.Offers do
		table.insert(offers, {
			Realm = offer.Realm,
			Name = RealmConfig.Realms[offer.Realm].Name,
			Gold = offer.Gold,
			Seconds = offer.Seconds,
		})
	end
	local width, height = Panel.Size(#offers)
	local free: Vector2 = kit.Root.AbsoluteSize
	panel.Place({ X = MARGIN, Y = math.max(MARGIN, (free.Y - height) * 0.4), W = width, H = height })
	panel.Set(offers, "Send wagons for gold", why)
end

local function showGoal(kit: Kit)
	local sides = table.clone(kit.Info.Sides or {})
	table.sort(sides, function(a: any, b: any): boolean
		return a.Gold > b.Gold
	end)
	local words: { string } = {}
	local mine = 0
	for _, side in sides do
		local isMine = side.Id == me()
		mine = if isMine then side.Gold else mine
		table.insert(words, `{if isMine then "You" else side.Name} {side.Gold}`)
	end
	kit.Goal(`First to {CaravansConfig.Goal} gold: {table.concat(words, ", ")}`, mine / CaravansConfig.Goal)
	kit.Clock(math.max(0, CaravansConfig.Length - clockNow()))
end

local function showMarks(kit: Kit)
	local marks = {}
	for _, convoy in kit.Info.Convoys or {} do
		local first = convoy.Wagons[1]
		local at: CFrame? = if first and first.Body then kit.BodyAt(first.Body) else nil
		if at then
			table.insert(marks, {
				Id = `Convoy{convoy.Id}`,
				X = at.X,
				Z = at.Z,
				Icon = "Caravan",
				Color = kit.ColorOf(convoy.Side),
				Text = `{convoy.Gold}`,
			})
		end
	end
	for _, sack in kit.Info.Sacks or {} do
		table.insert(
			marks,
			{ Id = `Sack{sack.Id}`, X = sack.X, Z = sack.Z, Icon = "Coins", Color = GOLD, Text = `{sack.Gold}` }
		)
	end
	kit.Marks(marks)
end

function CaravansMode.Start(kit: Kit)
	drawer = Wagons.new(kit.Folder, kit.BodyAt, kit.ColorOf)
	panel = Panel.new(kit.Root, function(realm: string)
		kit.Ask("Send", realm)
	end)
	quality = Settings.Changed:Connect(function(name: string)
		if name == "Level" and drawer then
			drawer.Redraw()
		end
	end)
	Meshes.When("WorldTrade", function()
		if drawer then
			drawer.Redraw()
		end
	end)
end

function CaravansMode.Update(kit: Kit)
	if kit.Info.Sides == nil then
		return
	end
	if kit.Info.Clock ~= heardClock then
		heardClock, heardAt = kit.Info.Clock, os.clock()
	end
	drawer.Update(kit.Info.Sides, kit.Info.Convoys, kit.Info.Sacks)
	showKeys(kit)
	showGoal(kit)
	showMarks(kit)
end

function CaravansMode.Step(_kit: Kit, dt: number)
	sincePick += dt
	if sincePick >= PICK_EVERY then
		sincePick = 0
		drawer.Pick()
	end
	drawer.Step(dt)
end

function CaravansMode.Stop(_kit: Kit)
	if quality then
		quality:Disconnect()
	end
	if panel then
		panel.Destroy()
	end
	drawer, panel, quality = nil, nil, nil
	Caravans.Forget()
end

return CaravansMode
