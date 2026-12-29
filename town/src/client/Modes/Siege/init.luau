--!strict
-- The golem siege (WAR.md) on the client: keys, camera and the words at the top. Field draws, Panel is the small screen.
--
-- A sieger on the ground walks as always. On the body the same stick or keys climb: it goes to the place that lies that way on
-- the screen. A player who is the colossus moves a ring over the ground with them, and his fist comes down there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CONFIG = require(Shared.Config.Modes.Siege)
local Colossus = require(Shared.Colossus)
local SiegeSim = require(Shared.Sim.War.SiegeSim)
local SiegeWay = require(Shared.Sim.War.SiegeWay)
local WAYS = require(Shared.Config.Modes.SiegeRoutes)

local Client = script.Parent.Parent
local Theme = require(Client:WaitForChild("Ui").Theme)
local CameraController = require(Client:WaitForChild("Controllers").CameraController) :: any
local SoundController = require(Client.Controllers.SoundController) :: any
local Field = require(script.Field)
local Panel = require(script.Panel)
local Surface = require(script.Surface)

type Kit = any -- ModeController's
type Mine = {
	Field: Field.Field,
	Panel: Panel.Panel,
	Since: number,
	Keys: string, -- which keys are shown now
	Sent: string?, -- the node last asked for
	SentAt: number,
	Pushed: { [string]: number }, -- Up, Down, Left, Right: when the player last pushed that way
	Stone: string?, -- the glowing stone that up leads to
	Resting: boolean, -- up waits on a ledge until the grip is back
	Past: string?, -- the ledge that the player does not want to rest on: up was pressed again there
	View: CFrame?, -- the camera, for smoothness
	Back: Vector3?, -- from the colossus to the sieger, level
	Swing: number, -- how far the camera went round to keep the rock out of the way, in degrees
	Swung: number,
	HemmedAt: number, -- when rock last stood on every side of the camera
	Mode: "Intro" | "Climb" | "King" | "Ground" | "Fall" | nil, -- whose camera is on
	Aim: Vector3?,
	AimMoved: number,
	Faced: number,
	Order: string,
}

local SWINGS = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }
local ORDERS = { "Auto", "Climb" }
local ORDER_TEXT = { Auto = "Crew: draws", Climb = "Crew: climbs", Draw = "Crew: draws" }

local me = (Players.LocalPlayer :: Player).UserId
local runs: { [any]: Mine } = {}

local Siege = {}

local function shownOf(state: SiegeSim.Packed?, id: number): SiegeSim.Shown?
	for _, one in if state then state.Siegers else {} do
		if one.Id == id then
			return one
		end
	end
	return nil
end

-- Which way the player pushes, as on the screen: right and up
local function push(): Vector2
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local camera = workspace.CurrentCamera
	if humanoid == nil or camera == nil then
		return Vector2.zero
	end
	local move = humanoid.MoveDirection
	local look = camera.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z)
	if move.Magnitude < 0.2 or ahead.Magnitude < 0.01 then
		return Vector2.zero
	end
	return Vector2.new(move:Dot(camera.CFrame.RightVector), move:Dot(ahead.Unit))
end

-- Climbing ----------------------------------------------------------------------------------------------------------

-- To the side, where the ways part: the place that lies there on the screen
local function sideways(mine: Mine, spot: SiegeSim.Spot, right: number): (string?, number?)
	local frames, camera = mine.Field.Frames, workspace.CurrentCamera
	local node = SiegeSim.NodeAt(spot)
	if frames == nil or camera == nil or node == nil then
		return nil, nil
	end
	local best, least, bestWay = nil :: string?, 0.35, nil :: number?
	for _, next in SiegeSim.Around[node] do
		local ends = WAYS[next.Way].To == next.To
		local here = Surface.At(frames :: any, next.Way, if ends then 0 else 1, CONFIG.Scale)
		local there = Surface.At(frames :: any, next.Way, if ends then 0.45 else 0.55, CONFIG.Scale)
		local line = there - here
		local flat = Vector2.new(line:Dot(camera.CFrame.RightVector), line:Dot(camera.CFrame.UpVector))
		if flat.Magnitude > 0.5 and flat.Unit.X * right > least then
			best, least, bestWay = next.To, flat.Unit.X * right, next.Way
		end
	end
	return best, bestWay
end

-- Up is always on towards the nearest glowing stone and down always back, however the camera swings (Sim/War/SiegeWay). The
-- place he goes to counts until he is there or the player pushes another way
local function wayTo(mine: Mine, state: SiegeSim.Packed, one: SiegeSim.Shown, pushed: Vector2): (string?, number?)
	if one.Way == nil or one.Share == nil then
		return nil, nil
	end
	local spot: SiegeSim.Spot = { Way = one.Way, Share = one.Share }
	local pressed = if math.abs(pushed.Y) >= math.abs(pushed.X) * 0.6
		then (if pushed.Y > 0 then "Up" else "Down")
		else (if pushed.X > 0 then "Right" else "Left")
	-- A new press, not a flicker while the camera swings
	local now = os.clock()
	local fresh = now - (mine.Pushed[pressed] or -math.huge) > 0.25
	mine.Pushed[pressed] = now
	local siege: any = { Giant = state.Giant }
	if pressed == "Up" then
		local goal = mine.Stone
		if goal == nil or not SiegeSim.Open(siege, goal) then
			goal = SiegeWay.Goal(siege, spot)
		end
		local act = state.Giant.Act
		if fresh and act and act.Move == "Swat" and not act.Landed and goal and SiegeSim.NodeAt(spot) == goal then
			-- A hand comes for this stone, and the player pushes on: past it, to the next one
			goal = SiegeWay.Goal(siege, spot, goal) or goal
		end
		mine.Stone = goal
		local node = SiegeSim.NodeAt(spot)
		if node and fresh then
			mine.Past = node
		elseif node and node ~= mine.Past then
			mine.Past = nil
		end
		local comes = act ~= nil and act.Move == "Swat" and not act.Landed
		mine.Resting = goal ~= node and not comes and mine.Past == nil and SiegeWay.Rests(spot, one.Grip, mine.Resting)
		if mine.Resting then
			return nil, nil
		end
		if goal then
			return SiegeWay.Up(spot, goal)
		end
		return nil, nil
	end
	mine.Stone = nil
	if pressed == "Down" then
		return SiegeWay.Down(spot)
	end
	local way = WAYS[spot.Way]
	if SiegeSim.NodeAt(spot) == nil then
		-- On the way: he goes on where he went
		if not fresh and (one.Toward == way.From or one.Toward == way.To) then
			return one.Toward, spot.Way
		elseif not fresh and mine.Sent and (mine.Sent == way.From or mine.Sent == way.To) then
			return mine.Sent, spot.Way
		end
		return nil, nil
	end
	if not fresh and mine.Sent and mine.Sent == SiegeSim.NodeAt(spot) then
		return nil, nil -- there; sideways again takes another press
	end
	return sideways(mine, spot, if pressed == "Right" then 1 else -1)
end

local function climb(kit: Kit, mine: Mine, state: SiegeSim.Packed, one: SiegeSim.Shown)
	local pushed = push()
	mine.Resting = mine.Resting and pushed.Magnitude > 0.2
	local now = os.clock()
	local to, way = nil :: string?, nil :: number?
	if pushed.Magnitude > 0.2 then
		to, way = wayTo(mine, state, one, pushed)
	end
	if to == nil and one.Toward == nil then
		mine.Sent = nil
		return
	end
	-- Once for every change; again if the server has not taken it up
	if to ~= mine.Sent or (to ~= one.Toward and now - mine.SentAt > 0.5) then
		if now - mine.SentAt < 0.22 then
			return
		end
		mine.Sent, mine.SentAt = to, now
		mine.Field.Mine = { Toward = to, Way = way, Until = now + 0.45 }
		kit.Ask("Go", to or "")
	end
end

-- The words at the top ----------------------------------------------------------------------------------------------

local function goal(kit: Kit, mine: Mine, state: SiegeSim.Packed, one: SiegeSim.Shown?)
	local stones = state.Giant.Stones
	local left, whole, count = 0, 0, 0
	for id, stone in CONFIG.Stones do
		left += stones[id]
		whole += stone.Health
		count += if stones[id] <= 0 then 1 else 0
	end
	local act = state.Giant.Act
	local text
	if state.Over == "Won" then
		text = "It falls!"
	elseif state.Over then
		text = "It walks away."
	elseif one == nil then
		text = "Shake them off and strike with your fists"
	elseif act and act.Move == "Shake" and one.State == "Climb" then
		text = "It shakes itself. Hold tight!"
	elseif
		act
		and act.Move == "Swat"
		and act.Spot
		and not act.Landed
		and one.Way
		and one.Share
		and SiegeSim.Between(act.Spot, { Way = one.Way, Share = one.Share }) < CONFIG.SwatReach
	then
		text = "Its hand comes for you. Climb away!"
	elseif one.State == "Climb" then
		local node = if one.Way and one.Share then SiegeSim.NodeAt({ Way = one.Way, Share = one.Share }) else nil
		local place = if node then CONFIG.Nodes[node] else nil
		if place and place.Stone and stones[place.Stone] > 0 and (count >= CONFIG.Stones[place.Stone].After) then
			text = "Hammer the glowing stone!"
		elseif mine.Resting then
			text = "Resting. You climb on when your grip is back"
		elseif place and place.Ledge and one.Grip < CONFIG.Breath.Below then
			text = "Rest here until your grip is back"
		elseif one.Grip < 30 then
			text = "Your grip is going. Rest on a ledge."
		elseif count >= 4 then
			text = "Climb to the crown on its head"
		else
			text = "Hold W or push up: on to a glowing stone"
		end
	elseif one.State == "Ground" then
		local knelt = state.Giant.Knelt ~= nil
		local near = SiegeSim.CanGrab({ Giant = state.Giant, Clock = state.Clock } :: any, one :: any) ~= nil
		text = if state.Stuck
			then "Its fist is stuck. Climb up the arm!"
			elseif count >= 4 then "The crown is open. Get up there!"
			elseif knelt and near then "It kneels. Press Climb!"
			elseif knelt then "It kneels. Run up close and climb!"
			else "Climb a leg, or shout to draw its fists"
	else
		text = "Get up again..."
	end
	kit.Goal(text, 1 - left / whole)
	kit.Clock(math.max(0, CONFIG.Seconds - state.Clock))
end

-- Keys ----------------------------------------------------------------------------------------------------------------

local function setKeys(kit: Kit, mine: Mine, state: SiegeSim.Packed, one: SiegeSim.Shown?)
	local list: { any } = {}
	local early = state.Clock < CONFIG.ChangeWithin
	if state.Over then
		list = {}
	elseif one == nil then
		list = {
			{ Id = "Slam", Text = "Fist", Icon = "Hand", Color = Theme.Persimmon },
			{ Id = "Stomp", Text = "Stomp", Icon = "OldBoot", Color = Theme.Honey },
			{ Id = "Shake", Text = "Shake", Icon = "Golem", Color = Theme.Berry },
			if early
				then { Id = "Sieger", Text = "Be a climber", Icon = "Undo", Color = Theme.Stone }
				else { Id = "Swat", Text = "Swat", Icon = "Hand", Color = Theme.Plum },
		}
	elseif one.State == "Climb" then
		list = {
			{
				Id = "Hammer",
				Text = if one.Hammering then "Stop" else "Hammer",
				Icon = "Hammer",
				Color = if one.Hammering then Theme.Leaf else Theme.Persimmon,
			},
			{
				Id = "Hold",
				Text = if one.Held then "Let loose" else "Hold tight",
				Icon = "Hand",
				Color = if one.Held then Theme.Leaf else Theme.Sky,
			},
			{ Id = "LetGo", Text = "Jump down", Icon = "Stairs", Color = Theme.Stone },
		}
	else
		local near = SiegeSim.CanGrab({ Giant = state.Giant, Clock = state.Clock } :: any, one :: any) ~= nil
		local ready = state.Clock - one.Shouted >= CONFIG.ShoutEvery
		list = {
			{ Id = "Grab", Text = "Climb", Icon = "Up", Color = if near then Theme.Persimmon else Theme.Idle },
			{ Id = "Shout", Text = "Shout", Icon = "Music", Color = if ready then Theme.Honey else Theme.Idle },
			{ Id = "Order", Text = (ORDER_TEXT :: any)[state.Order], Icon = "People", Color = Theme.Sky },
		}
		if early then
			table.insert(list, { Id = "King", Text = "Be the giant", Icon = "Golem", Color = Theme.Plum })
		end
	end
	local key = ""
	for _, item in list do
		key ..= `{item.Id}/{item.Text}/{item.Color}|`
	end
	if key == mine.Keys then
		return
	end
	mine.Keys = key
	kit.Keys(list, function(id: string)
		local now = mine.Field.State
		local self = shownOf(now, me)
		if id == "Hammer" then
			kit.Ask("Hammer", if self and self.Hammering then 0 else 1)
		elseif id == "Hold" then
			kit.Ask("Hold", if self and self.Held then 0 else 1)
		elseif id == "Order" then
			local at = table.find(ORDERS, if now then now.Order else "Auto") or 1
			kit.Ask("Order", ORDERS[at % #ORDERS + 1])
		elseif id == "King" or id == "Sieger" then
			kit.Ask("Be", id)
		elseif id == "Slam" or id == "Stomp" then
			local aim = mine.Aim
			if aim then
				kit.Ask(id, aim.X, aim.Z)
			end
		elseif id == "Swat" then
			-- Whoever its hands get to, the highest first
			local best: SiegeSim.Shown? = nil
			local high = -1
			for _, other in if now then now.Siegers else {} do
				if other.State == "Climb" and other.Way and other.Share and now then
					local spot = { Way = other.Way, Share = other.Share }
					local height = SiegeSim.Height(spot)
					if height > high and SiegeSim.SwatHand({ Giant = now.Giant } :: any, spot) then
						best, high = other, height
					end
				end
			end
			if best then
				kit.Ask("Swat", best.Id)
			end
		else
			kit.Ask(id)
		end
	end, true)
end

-- Cameras -------------------------------------------------------------------------------------------------------------

local function smooth(mine: Mine, goalFrame: CFrame, dt: number, speed: number): CFrame
	local view = mine.View
	local new = if view then view:Lerp(goalFrame, 1 - math.exp(-dt * speed)) else goalFrame
	mine.View = new
	return new
end

local function introCamera(mine: Mine, dt: number): CFrame?
	local frames = mine.Field.Frames
	local camera = workspace.CurrentCamera
	if frames == nil or camera == nil then
		return nil
	end
	local age = math.clamp((os.clock() - mine.Since) / CONFIG.Camera.Intro, 0, 1)
	local x, z = SiegeSim.Camp(0)
	-- Beside the camp and above it, so that no golem there stands before the picture
	local from = Vector3.new(x + 120, frames.LeftFoot.Position.Y + 75, z - 20)
	local feet, head = frames.LowerTorso.Position, frames.Head.Position
	local at = feet:Lerp(head, age * age * (3 - 2 * age))
	return smooth(mine, CFrame.lookAt(from, at), dt, 6)
end

-- Where the camera goes from `at`: `far` away on the side `back`, or round to the nearest side from which the rock doesn't hide it
local function around(mine: Mine, at: Vector3, back: Vector3, far: number, up: number): Vector3
	local function offset(degrees: number): Vector3
		return CFrame.Angles(0, math.rad(degrees), 0) * back * far + Vector3.new(0, up, 0)
	end
	local function free(degrees: number): number
		local way = offset(degrees)
		return mine.Field.Clear(at, way.Unit, way.Magnitude + 12)
	end
	local whole = offset(0).Magnitude + 12
	local now = os.clock()
	-- Not back and forth: a side that is clear is kept for a while
	if free(mine.Swing) < whole or (mine.Swing ~= 0 and now - mine.Swung > 1.5) then
		local best, most = mine.Swing, -1
		for _, degrees in SWINGS do
			local seen = free(degrees)
			if seen > most + 1 then
				best, most = degrees, seen
			end
			if seen >= whole then
				break
			end
		end
		mine.Swing, mine.Swung = best, now
	end
	local way = offset(mine.Swing)
	-- No side is clear: closer
	local close = math.clamp(free(mine.Swing) - 12, 30, way.Magnitude)
	return at + way.Unit * close
end

local function climbCamera(mine: Mine, dt: number): CFrame?
	local frame, frames = mine.Field.FrameOf(me), mine.Field.Frames
	if frame == nil or frames == nil then
		return mine.View
	end
	-- From behind the climber, a little above, and towards the outside so that the next holds are seen
	local back = -frame.LookVector
	local flat = Vector3.new(back.X, 0, back.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else -frames.UpperTorso.LookVector
	local far = CONFIG.Camera.Climb
	local from = around(mine, frame.Position, flat, far, far * 0.32)
	return smooth(mine, CFrame.lookAt(from, frame.Position + Vector3.new(0, 8, 0)), dt, 8)
end

-- Behind the sieger, the whole colossus before them. Straight under it there is no such side: then as it was last.
local function groundCamera(mine: Mine, dt: number): CFrame?
	local character = (Players.LocalPlayer :: Player).Character
	local root = if character then character.PrimaryPart else nil
	local frames = mine.Field.Frames
	if root == nil or frames == nil then
		return mine.View
	end
	local at, chest = root.Position, frames.UpperTorso.Position
	local away = Vector3.new(at.X - chest.X, 0, at.Z - chest.Z)
	local back = mine.Back
	if away.Magnitude > 55 or back == nil then
		local wanted = if away.Magnitude > 1 then away.Unit else Vector3.zAxis
		back = if back then back:Lerp(wanted, 1 - math.exp(-dt * 2.5)) else wanted
		back = if (back :: Vector3).Magnitude > 0.05 then (back :: Vector3).Unit else wanted
		mine.Back = back
	end
	local setup = CONFIG.Camera
	local from = around(mine, at, back :: Vector3, setup.Ground, setup.GroundUp)
	local now = os.clock()
	if (from - at).Magnitude < setup.GroundLeast then
		mine.HemmedAt = now
	end
	if now - mine.HemmedAt < 1.2 then
		-- Rock on every side, as between its knees: from outside, where all of it is in view
		local middle = Vector3.new(chest.X, at.Y, chest.Z)
		from = middle + (back :: Vector3) * setup.OutsideAway + Vector3.new(0, setup.OutsideUp, 0)
		return smooth(mine, CFrame.lookAt(from, middle:Lerp(at, 0.5) + Vector3.new(0, 45, 0)), dt, 4)
	end
	-- Low enough to see the ground before one's feet, high enough for its fists
	local far = math.clamp(away.Magnitude / 200, 0, 1)
	local ahead = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	local look = at + Vector3.new(0, 24 + 26 * far, 0) + (if ahead.Magnitude > 1 then ahead.Unit * 40 else Vector3.zero)
	return smooth(mine, CFrame.lookAt(from, look), dt, 7)
end

local function kingCamera(mine: Mine, dt: number): CFrame?
	local frames = mine.Field.Frames
	if frames == nil then
		return nil
	end
	local look = frames.LowerTorso.LookVector
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	local middle = Vector3.new(frames.LowerTorso.Position.X, frames.LeftFoot.Position.Y, frames.LowerTorso.Position.Z)
	local from = middle - flat * CONFIG.Camera.KingBack + Vector3.new(0, CONFIG.Camera.KingUp, 0)
	return smooth(mine, CFrame.lookAt(from, middle + flat * 45 + Vector3.new(0, 60, 0)), dt, 3)
end

-- From the side, far enough to see all of it come down
local function fallCamera(mine: Mine, dt: number): CFrame?
	local state = mine.Field.State
	if state == nil then
		return mine.View
	end
	local turn, setup = state.Giant.Turn, CONFIG.Camera
	local ahead = Vector3.new(-math.sin(turn), 0, -math.cos(turn))
	local side = Vector3.new(-ahead.Z, 0, ahead.X)
	local feet = Vector3.new(state.Giant.X, 0, state.Giant.Z) + ahead * 50
	local from = feet + side * setup.FallAway + Vector3.new(0, setup.FallUp, 0)
	return smooth(mine, CFrame.lookAt(from, feet + Vector3.new(0, 70, 0)), dt, 4)
end

local function setCamera(kit: Kit, mine: Mine, one: SiegeSim.Shown?)
	local mode: any = nil
	if os.clock() - mine.Since < CONFIG.Camera.Intro then
		mode = "Intro"
	elseif mine.Field.State and mine.Field.State.Over == "Won" then
		mode = "Fall"
	elseif one == nil then
		mode = "King"
	elseif one.State == "Climb" then
		mode = "Climb"
	else
		local x, z = one.X - CONFIG.Home.X, one.Z - CONFIG.Home.Z
		mode = if math.sqrt(x * x + z * z) < CONFIG.Camera.GroundWithin then "Ground" else nil
	end
	if mode == mine.Mode then
		return
	end
	mine.Mode, mine.View, mine.Swing = mode, nil, 0
	if mode == nil then
		kit.Camera(nil)
	else
		local camera = workspace.CurrentCamera
		mine.View = if mode ~= "Intro" and camera then camera.CFrame else nil
		local fn = if mode == "Intro"
			then introCamera
			elseif mode == "Fall" then fallCamera
			elseif mode == "Climb" then climbCamera
			elseif mode == "Ground" then groundCamera
			else kingCamera
		kit.Camera(function(dt: number): CFrame?
			return fn(mine, dt)
		end)
	end
end

-- The colossus' ring: pushed with the stick, or on the nearest sieger when left alone
local function aim(kit: Kit, mine: Mine, state: SiegeSim.Packed, dt: number)
	local giant = state.Giant
	local pushed, now = push(), os.clock()
	local at = mine.Aim or Vector3.new(giant.X - math.sin(giant.Turn) * 80, 0, giant.Z - math.cos(giant.Turn) * 80)
	local camera = workspace.CurrentCamera
	if pushed.Magnitude > 0.2 and camera then
		local look = camera.CFrame.LookVector
		local ahead = Vector3.new(look.X, 0, look.Z).Unit
		at += (camera.CFrame.RightVector * pushed.X + ahead * pushed.Y) * CONFIG.AimSpeed * dt
		mine.AimMoved = now
	elseif now - mine.AimMoved > 1.5 then
		local best, least = nil :: Vector3?, 260
		for _, one in state.Siegers do
			local spot = Vector3.new(one.X, 0, one.Z)
			local away = (spot - Vector3.new(giant.X, 0, giant.Z)).Magnitude
			if one.State == "Ground" and away < least then
				best, least = spot, away
			end
		end
		at = if best then at:Lerp(best, math.min(1, dt * 3)) else at
	end
	local out = at - Vector3.new(giant.X, 0, giant.Z)
	local most = CONFIG.Scale * Colossus.ReachMost + CONFIG.Leash
	if out.Magnitude > most then
		at = Vector3.new(giant.X, 0, giant.Z) + out.Unit * most
	end
	mine.Aim, mine.Field.Aim = at, at
	if now - mine.Faced > 0.6 and giant.Act == nil then
		mine.Faced = now
		kit.Ask("Face", at.X, at.Z)
	end
end

-- The mode --------------------------------------------------------------------------------------------------------------

function Siege.Start(kit: Kit)
	local field = Field.new(kit.Field.HeightAt, kit.Folder, function(sound: string, loud: number?)
		SoundController.Play(sound, loud)
	end, function(strength: number)
		CameraController.Shake(strength)
	end)
	runs[kit] = {
		Field = field,
		Panel = Panel.new(kit.Root),
		Since = os.clock(),
		Keys = "",
		SentAt = 0,
		Pushed = {},
		Resting = false,
		AimMoved = 0,
		Swing = 0,
		Swung = 0,
		HemmedAt = -math.huge,
		Faced = 0,
		Order = "Auto",
	}
end

function Siege.Update(kit: Kit)
	local mine = runs[kit]
	local held: { [string]: boolean } = {}
	local war = kit.War
	for id, place in if war then war.Places else {} do
		held[id] = place.Owner ~= 0
	end
	mine.Field.Ropes(held)
	local free = kit.Free()
	mine.Panel.Place(free.X, free.Y, free.W, free.H)
end

function Siege.Told(kit: Kit, payload: any)
	local mine = runs[kit]
	if mine == nil or type(payload) ~= "table" or payload.State == nil then
		return
	end
	local state: SiegeSim.Packed = payload.State
	mine.Field.Read(state)
	mine.Field.Events(payload.Events)
	local one = shownOf(state, me)
	mine.Panel.Show(state, one)
	goal(kit, mine, state, one)
	setKeys(kit, mine, state, one)
end

function Siege.Step(kit: Kit, dt: number)
	local mine = runs[kit]
	local state = mine.Field.State
	if state == nil then
		return
	end
	mine.Field.Step(dt)
	local one = shownOf(state, me)
	setCamera(kit, mine, one)
	if one and one.State == "Climb" and state.Over == nil then
		climb(kit, mine, state, one)
	else
		-- After a fall it begins again with the nearest stone
		mine.Stone, mine.Resting, mine.Past = nil, false, nil
	end
	if state.Over == nil and one == nil then
		aim(kit, mine, state, dt)
	end
	if one then
		mine.Aim, mine.Field.Aim = nil, nil
	end
end

function Siege.Stop(kit: Kit)
	local mine = runs[kit]
	runs[kit] = nil
	if mine then
		kit.Camera(nil)
		kit.Keys({}, function() end)
		mine.Panel.Destroy()
		mine.Field.Destroy()
	end
end

return Siege
