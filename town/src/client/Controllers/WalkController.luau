--!strict
-- The golem walks by itself to a spot chosen on the map. The server finds the way (WalkService); this keeps to it, by telling
-- HeftController where to go, until it is there or the player's own hand takes over. While the player builds the golem sits:
-- then the walk waits, and goes on when it stands up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BodyConfig = require(Shared.Config.BodyConfig)
local Remotes = require(Shared.Remotes)
local WalkConfig = require(Shared.Config.WalkConfig)
local WalkRoute = require(Shared.World.WalkRoute)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local MapLayout = require(Ui.MapLayout)
local MapParts = require(Ui.MapParts)
local Screen = require(Ui.Screen)

local WalkController = { Priority = 77 }

export type Walk = {
	Name: string,
	X: number, -- the chosen spot
	Z: number,
	Track: WalkRoute.Track?, -- nil until the server has found the way
	Along: number, -- studs of it that are done
	Waits: boolean, -- the golem sits, or its player is a hero
}
type Going = Walk & {
	Ask: number,
	AskedAt: number,
	Made: number, -- studs along its ways, and the seconds they took
	Walked: number,
	Again: boolean, -- the way in hand is given up, a new one is asked for
	Near: string?, -- said on arriving, when it is not quite there
	Body: Model?,
	Last: Vector3?, -- where the golem stood last; the inside is far from there
	AwayAt: number?, -- since when its body is somewhere else
	Held: number, -- seconds of the player's hand
	Free: boolean, -- it was off the stick once since the walk began
	Best: number, -- how far along it was when it last got further
	BestAt: number,
	Hopped: boolean,
	Tries: number,
	TryAlong: number, -- studs still to go when it last asked for a new way
}

local SAID_SECONDS = 3.5

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local going: Going? = nil
local asks = 0
local steering = false
local sign: any = nil
local said: { Text: string, Until: number }? = nil

local function steer(way: Vector3?)
	if way == nil and not steering then
		return
	end
	steering = way ~= nil
	controllers.HeftController.Steer(way)
end

local function say(text: string)
	said = { Text = text, Until = os.clock() + SAID_SECONDS }
end

local function finish(text: string?)
	going = nil
	steer(nil)
	if text then
		say(text)
	end
end

local function ask(walk: Going, again: boolean)
	asks += 1
	walk.Ask, walk.AskedAt, walk.Again = asks, os.clock(), true
	Remotes.FireServer("WalkTo", asks, walk.X, walk.Z, again)
end

-- What is walked now; nil when the golem goes by hand.
function WalkController.Now(): Walk?
	return going
end

-- Seconds until it is there, at its usual pace; nil when that is not known yet.
function WalkController.Left(): number?
	local walk = going
	local track = if walk then walk.Track else nil
	local character = player.Character
	if walk == nil or track == nil or character == nil then
		return nil
	end
	local pace = WorldConfig.RunSpeed * WorldConfig.StrollShare * (Body.Scale(character) / 4) ^ BodyConfig.SpeedPower
	-- What it made so far counts more the longer it walks: slopes, turns and water take their time
	local prior = WalkConfig.PaceSeconds
	local made = (pace * WalkConfig.PaceShare * prior + walk.Made) / (prior + walk.Walked)
	return (track.Length - walk.Along) / made
end

function WalkController.Stop()
	if going then
		finish(nil)
	end
end

-- `name`: what the player is told that the golem walks to.
function WalkController.Go(name: string, x: number, z: number)
	said = nil
	local walk: Going = {
		Name = name,
		X = x,
		Z = z,
		Track = nil,
		Along = 0,
		Waits = false,
		Ask = 0,
		AskedAt = 0,
		Made = 0,
		Walked = 0,
		Again = true,
		Near = nil,
		Body = player.Character,
		Last = nil,
		AwayAt = nil,
		Held = 0,
		Free = false,
		Best = 0,
		BestAt = os.clock(),
		Hopped = false,
		Tries = 0,
		TryAlong = math.huge,
	}
	steer(nil)
	going = walk
	ask(walk, false)
end

local function onWay(number: unknown, points: unknown, text: unknown)
	local walk = going
	if walk == nil or number ~= walk.Ask then
		return -- of a walk that is over
	end
	walk.Again = false
	local list = if type(points) == "table" then points :: { number } else {}
	if #list < 4 then
		finish(if type(text) == "string" then text else "Your golem can't get there.")
		return
	end
	walk.Track = WalkRoute.Track(WalkRoute.Unpack(list))
	walk.Near = if type(text) == "string" then text else nil
	walk.Along, walk.Best, walk.BestAt, walk.Hopped = 0, 0, os.clock(), false
end

-- It doesn't get further: a hop first, then another way round, and at last it gives up.
local function unstick(walk: Going, humanoid: Humanoid, left: number)
	walk.BestAt = os.clock()
	if not walk.Hopped then
		walk.Hopped = true
		humanoid.Jump = true
		return
	end
	walk.Hopped = false
	if walk.TryAlong - left > WalkConfig.TryStuds then
		walk.Tries = 0
	end
	walk.TryAlong = left
	walk.Tries += 1
	if walk.Tries > WalkConfig.MostTries then
		finish("Your golem can't get past here.")
		return
	end
	steer(nil)
	ask(walk, true)
end

local function step(dt: number)
	local walk = going
	if walk == nil then
		return
	end
	local now = os.clock()
	local store = controllers.TownStore
	local character = player.Character
	local hero = store.IsHero()
	if store.IsFighting() then
		finish(nil)
		return
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	walk.Waits = hero or (character ~= nil and character:GetAttribute("Sitting") == true)
	if walk.Waits then
		steer(nil)
		walk.AwayAt, walk.BestAt, walk.Held, walk.Free = nil, now, 0, false
		return
	end
	if character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 or character ~= walk.Body then
		finish(nil)
		return
	end
	local at = root.Position
	local last = walk.Last
	if last and (at - last).Magnitude > WalkConfig.JumpAway then
		-- On its way into the golem or out again, which is a moment before or after the game says so; or it travelled
		local since = walk.AwayAt or now
		walk.AwayAt, walk.BestAt = since, now
		steer(nil)
		if now - since > WalkConfig.AwaySeconds then
			finish(nil)
		end
		return
	end
	walk.Last, walk.AwayAt = at, nil

	-- The player's hand goes before everything. One that was on the stick before the walk began must let go of it first.
	if controllers.HeftController.IsHeld() then
		walk.Held += if walk.Free then dt else 0
		walk.BestAt = now
		if walk.Held > WalkConfig.TakeOverSeconds then
			finish(nil)
		end
		return
	end
	walk.Held, walk.Free = 0, true

	if walk.Again then
		if now - walk.AskedAt > WalkConfig.AnswerSeconds then
			finish("Your golem can't find the way.")
		end
		return
	end
	local track = walk.Track
	if track == nil then
		return
	end
	local scale = Body.Scale(character)
	local along, off = WalkRoute.Along(track, at.X, at.Z, walk.Along, WalkConfig.OffWay * 1.5)
	if off > WalkConfig.OffWay then
		walk.BestAt = now
		steer(nil)
		ask(walk, false)
		return
	end
	walk.Made += math.max(0, along - walk.Along)
	walk.Walked += dt
	walk.Along = along
	local goal = track.Points[#track.Points]
	local flat = Vector3.new(goal[1] - at.X, 0, goal[2] - at.Z)
	local stop = math.max(6, WalkConfig.StopUnits * scale)
	if flat.Magnitude <= stop or along >= track.Length - 0.5 then
		finish(walk.Near or `Here we are: {walk.Name}.`)
		return
	end
	if along > walk.Best + WalkConfig.StuckStuds then
		walk.Best, walk.BestAt, walk.Hopped = along, now, false
	elseif now - walk.BestAt > WalkConfig.StuckSeconds then
		unstick(walk, humanoid, track.Length - along)
		return
	end
	local x, z = WalkRoute.At(track, along + WalkConfig.Ahead + WalkConfig.AheadUnits * scale)
	local way = Vector3.new(x - at.X, 0, z - at.Z)
	if way.Magnitude > 0.1 then
		steer(way.Unit)
	end
end

-- Whole minutes, or less than one as seconds
local function clock(seconds: number): string
	local whole = math.max(1, math.ceil(seconds))
	return if whole < 60 then `{whole} s` else `{math.round(whole / 60)} min`
end

function WalkController.LeftText(): string
	local left = WalkController.Left()
	return if left then `{clock(left)} left` else "Finding the way"
end

local function show()
	local walk = going
	local map: any, build: any, hud: any =
		controllers.MapController, controllers.BuildController, controllers.HudController
	local store = controllers.TownStore
	local busy = store.Mine() == nil
		or store.IsFighting()
		or (map ~= nil and (map.IsOpen() or map.IsSaying()))
		or (build ~= nil and build.IsOpen())
		or (hud ~= nil and hud.IsSheetOpen())
	local words = said
	if words and os.clock() > words.Until then
		said, words = nil, nil
	end
	if walk and not busy then
		sign.Show(`Walking to {walk.Name}`, WalkController.LeftText(), true)
	elseif words and not busy then
		sign.Show(words.Text, "", false)
	else
		sign.Hide()
	end
end

function WalkController:Init(loaded: { [string]: any })
	controllers = loaded
	local mount = Screen.Mount("TownWalk", 4, function(width: number, height: number, input: Screen.Input)
		sign.Apply(MapLayout.Walk(width, height, input == "Touch"))
	end)
	local new = MapParts.Walk(mount.Root, WalkController.Stop)
	new.Hide()
	sign = new
end

function WalkController:Start()
	Remotes.OnClientEvent("WalkWay", onWay)
	RunService.Heartbeat:Connect(step)
	while true do
		task.wait(WalkConfig.HudSeconds)
		show()
	end
end

return WalkController
