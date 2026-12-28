--!strict
-- War of the Seven Kingdoms (WAR.md): two teams, seven kingdoms. Hold four of them for a while, or take the gemstone of a golem that
-- is down. Players are shared out between the teams, and the warlord fills the place that is left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Modes.Kingdoms)
local Land = require(Shared.World.Land)
local Realms = require(Shared.Sim.War.Realms)
local WarSim = require(Shared.Sim.WarSim)

local LordGolem = require(script.Parent.Parent.War.LordGolem)

local Kingdoms = {}

type Match = {
	Teams: { [Player]: number },
	Lord: LordGolem.LordGolem?,
	LordTeam: number?,
	Ahead: number?, -- the team that holds enough
	Since: number,
}
local match: Match

local function count(team: number): number
	local many = 0
	for _, one in match.Teams do
		if one == team then
			many += 1
		end
	end
	return many
end

local function dropLord()
	local lord = match.Lord
	if lord then
		lord.Destroy()
		match.Lord, match.LordTeam = nil, nil
	end
end

-- The warlord stands with the team that has fewer players
local function fill(run: any)
	local one, two = count(1), count(2)
	local team = if one > two then 2 elseif two > one then 1 else nil
	if team ~= match.LordTeam then
		dropLord()
		if team then
			match.Lord = LordGolem.New(run, team, Config.Starts[team] :: any, Config.Lord :: any)
			match.LordTeam = team
		end
	end
end

function Kingdoms.Start(run: any)
	match = { Teams = {}, Lord = nil, LordTeam = nil, Ahead = nil, Since = 0 }
	Realms.Lay(run.War)
end

function Kingdoms.Join(run: any, player: Player)
	local team = if count(1) <= count(2) then 1 else 2
	local start = Config.Starts[team]
	local seat = count(team) * Config.Apart
	local x, z = start.X + seat, start.Z
	local at = Vector3.new(x, Land.TravelAt(x, z), z)
	run.Services.BodyService:Teleport(player, CFrame.lookAt(at, Vector3.new(start.LookX, at.Y, start.LookZ)))
	match.Teams[player] = team
	local lord = match.Lord
	run.AddPlayer(player, team)
	if lord and match.LordTeam == team then
		-- A player takes over from the warlord: his kingdoms and squads as well
		WarSim.HandOver(run.War, lord.Side, player.UserId)
		run.Say(`{player.DisplayName} takes over from the warlord!`, "Info")
	end
	fill(run)
end

function Kingdoms.Leave(run: any, player: Player)
	match.Teams[player] = nil
	if next(match.Teams) then
		fill(run)
	end
end

local function finish(run: any, team: number?, how: string)
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	local titles: { [Player]: string } = {}
	for player, own in match.Teams do
		won[player] = own == team
		titles[player] = if own == team then "Victory!" elseif team then "Defeat" else "A draw"
		coins[player] = (if own == team then Config.Coins.Won else Config.Coins.Lost)
			+ Realms.Held(run.War, own) * Config.Coins.PerKingdom
	end
	run.Finish({ Won = won, Title = "The war is over", Titles = titles, Text = how, Coins = coins })
end

local function nameOf(run: any, team: number): string
	local names: { string } = {}
	for id, side in run.War.Sides do
		if side.Team == team and id ~= 0 then
			table.insert(names, side.Name)
		end
	end
	return table.concat(names, " and ")
end

function Kingdoms.Step(run: any, dt: number, _: { WarSim.Event })
	local lord = match.Lord
	if lord then
		lord.Step(dt)
	end
	local war: WarSim.War = run.War
	local lost, taker = Realms.Gems(war)
	if lost and taker then
		local by = war.Sides[taker]
		finish(run, by.Team, `{by.Name} took the gemstone of {lost.Name}.`)
		return
	end
	local ahead: number? = nil
	for team = 1, 2 do
		if Realms.Held(war, team) >= Config.Win then
			ahead = team
		end
	end
	if ahead ~= match.Ahead then
		match.Ahead, match.Since = ahead, run.Clock
	end
	local left = Config.Seconds - run.Clock
	run.Info.Held = { Realms.Held(war, 1), Realms.Held(war, 2) }
	run.Info.Ahead = ahead or 0
	run.Info.WinIn = if ahead then math.ceil(Config.WinHold - (run.Clock - match.Since)) else 0
	run.Info.Left = math.ceil(left)
	if ahead and run.Clock - match.Since >= Config.WinHold then
		finish(run, ahead, `{nameOf(run, ahead)} held {Config.Win} kingdoms.`)
	elseif left <= 0 then
		local one, two = Realms.Held(war, 1), Realms.Held(war, 2)
		local best = if one > two then 1 elseif two > one then 2 else nil
		finish(
			run,
			best,
			if best
				then `Time is up. {nameOf(run, best)} held {math.max(one, two)} kingdoms, the others {math.min(one, two)}.`
				else `Time is up, and both sides hold {one}.`
		)
	end
end

function Kingdoms.Stop(_: any)
	dropLord()
end

return Kingdoms
