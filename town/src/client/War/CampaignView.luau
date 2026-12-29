--!strict
-- The wars over the seven kingdoms on this machine (WAR.md): on the war map who marches with the player and what to do next, on a
-- battlefield whether the gate, the golem or the last soldiers come first. For client/Modes/Kingdoms and client/Modes/Warlord.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Kit = require(Client:WaitForChild("Ui").Kit)
local Layout = require(Client.Ui.Layout)
local Theme = require(Client.Ui.Theme)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RealmConfig = require(Shared.Config.RealmConfig)
local WarConfig = require(Shared.Config.WarConfig)

local HIGH = 112 -- pixels
-- What a fight there would be like, under its sign
local ODDS: { [string]: { Text: string, Color: Color3 } } = {
	Good = { Text = "good odds", Color = Theme.Good },
	Risky = { Text = "risky", Color = Theme.Accent },
	Slim = { Text = "too strong", Color = Theme.Bad },
}

local CampaignView = {}

-- "3 Spears, 2 Archers", in the order of the kinds
local function listOf(troops: { [string]: number }): string
	local kinds: { string } = {}
	for kind in troops do
		if WarConfig.Kinds[kind] then
			table.insert(kinds, kind)
		end
	end
	table.sort(kinds, function(a: string, b: string): boolean
		return WarConfig.Kinds[a].Order < WarConfig.Kinds[b].Order
	end)
	local words: { string } = {}
	for _, kind in kinds do
		table.insert(words, `{troops[kind]} {WarConfig.Kinds[kind].Name}`)
	end
	return if #words > 0 then table.concat(words, ", ") else "Nobody is left"
end

-- What to do first; and later, when no enemy can be beaten with the soldiers that are left
local function hintOf(me: any): string?
	if me.New then
		return "Tap a kingdom to march there. Grey ones are free."
	end
	local many = 0
	for _, squads in me.Troops do
		many += squads
	end
	for _, odds in me.Odds or {} do
		if odds == "Good" then
			return nil
		end
	end
	if many >= me.Most or next(me.Odds or {}) == nil then
		return nil
	end
	return if me.Home
		then "Few soldiers are left. Wait here, they come twice as fast."
		else "Few soldiers are left. Gather more in a kingdom of yours."
end

local function panelOf(root: GuiObject)
	local panel = {}
	local box = Kit.Panel({ Name = "Army", Visible = false, Parent = root })
	local head = Kit.Label({
		Name = "Head",
		Heading = true,
		TextSize = 15,
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 20),
		Parent = box,
	})
	local who = Kit.Label({
		Name = "Who",
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(10, 28),
		Size = UDim2.new(1, -20, 1, -50),
		Parent = box,
	})
	local more = Kit.Label({
		Name = "Next",
		TextSize = 12,
		Position = UDim2.new(0, 10, 1, -22),
		Size = UDim2.new(1, -20, 0, 18),
		Parent = box,
	})

	function panel.Set(army: any?, free: { X: number, Y: number, W: number, H: number })
		box.Visible = army ~= nil
		if army == nil then
			return
		end
		local count = 0
		for _, many in army.Troops do
			count += many
		end
		Layout.Place(box, { X = free.X, Y = free.Y, W = free.W, H = math.min(free.H, HIGH) })
		head.Text = `Your army, {count} of {army.Most}`
		who.Text = listOf(army.Troops)
		more.Text = if army.Held > 0
			then `Rests for {army.Held} s`
			elseif count >= army.Most then "All are here"
			else `Next squad in {army.Next} s`
	end

	function panel.Destroy()
		box:Destroy()
	end
	return panel
end

-- Soldiers wait inside this player's golem, and none are on the field
local function isIdle(kit: any): boolean
	for _, squad in kit.War.Squads do
		if squad.Side == kit.Me then
			return false
		end
	end
	local own = kit.War.Sides[kit.Me]
	for _, men in if own and own.Troops then own.Troops else {} do
		if men > 0 then
			return true
		end
	end
	return false
end

local function battle(kit: any, info: any, me: any)
	local fight: any = info.Fight
	local isAttacking = fight.Attacker == me.Team
	local own = if isAttacking then 1 else 2
	local foes = fight.Men[3 - own]
	local count = `{fight.Men[own]} against {foes}`
	local gate: any, lord: any, mine: any = nil, nil, nil
	for _, body in kit.War.Bodies do
		local side = kit.War.Sides[body.Side]
		if body.Kind == "Gate" then
			gate = body
		elseif body.Side == kit.Me then
			mine = body
		elseif body.Kind == "Golem" and side and side.Team ~= own then
			lord = if lord == nil or lord.Down then body else lord
		end
	end
	kit.Clock(fight.Left)
	local place: string = if fight.Realm then RealmConfig.Realms[fight.Realm].Name else "The field"
	if fight.Won then
		if fight.Won == own then
			kit.Goal(if fight.Realm and not isAttacking then `{place} has held!` else `{place} is yours!`)
		else
			kit.Goal("The battle is lost. Your army falls back.")
		end
	elseif mine and mine.Down then
		kit.Goal(`Your golem has fallen. Win with the soldiers you have! {count}.`)
	elseif isIdle(kit) then
		kit.Goal(`Nobody of yours is outside. Press Call! {count}.`)
	elseif gate and not gate.Down then
		if isAttacking then
			kit.Goal(`Break the gate: send your squads, throw rocks. {count}.`, 1 - gate.Health / gate.Most)
		else
			kit.Goal(`Hold the gate! Throw rocks over the wall. {count}.`, gate.Health / gate.Most)
		end
	elseif lord and not lord.Down then
		kit.Goal(`Bring {lord.Name or "their golem"} down. {count}.`, 1 - lord.Health / lord.Most)
	else
		kit.Goal(`Beat the last of them! {count}.`)
	end
end

-- `goal`: what to do on the war map, when nothing is more urgent: a line, and how far it is
function CampaignView.New(goal: (info: any, team: number) -> (string, number?)): any
	local mode = {}
	local panel: any = nil

	function mode.Start(kit: any)
		panel = panelOf(kit.Root)
	end

	function mode.Update(kit: any)
		local info: any = kit.Info
		local me: any = if info.Armies then info.Armies[tostring(kit.Me)] else nil
		if me == nil or panel == nil then
			return
		end
		if kit.Field then
			panel.Set(nil, kit.Free())
			if info.Fight then
				battle(kit, info, me)
			end
			return
		end
		panel.Set(me, kit.Free())
		kit.Hint(hintOf(me))
		local notes: { [string]: { Text: string, Color: Color3 } } = {}
		for id, odds in me.Odds or {} do
			notes[id] = ODDS[odds]
		end
		kit.Notes(notes)
		kit.Clock(info.Left)
		if info.Ahead == me.Team then
			kit.Goal(`You hold {info.Held[me.Team]} kingdoms. Keep them for {info.WinIn} s!`)
		elseif info.Ahead ~= 0 then
			kit.Goal(`They hold {info.Held[3 - me.Team]} kingdoms. Take one within {info.WinIn} s!`)
		else
			kit.Goal(goal(info, me.Team))
		end
	end

	function mode.Events(kit: any, events: { any })
		for _, event in events do
			if event.Kind == "BodyDown" then
				local body = kit.War.Bodies[event.Body]
				if body and body.Kind == "Gate" then
					local own = kit.War.Sides[kit.Me]
					local gate = kit.War.Sides[body.Side]
					if own and gate and own.Team == gate.Team then
						kit.Say("The gate is broken! Hold it, or press Charge to drive them out.", "Bad")
					else
						kit.Say("The gate is broken! Press Charge to go in.", "Good")
					end
				elseif body and body.Kind == "Golem" and body.Side < 0 then
					kit.Say(`{body.Name or "Their golem"} has fallen! Nobody comes out of him any more.`, "Good")
				end
			end
		end
	end

	function mode.Stop(_kit: any)
		if panel then
			panel.Destroy()
			panel = nil
		end
	end
	return mode
end

return table.freeze(CampaignView)
