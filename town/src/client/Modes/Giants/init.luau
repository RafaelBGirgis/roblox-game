--!strict
-- The giants wake (WAR.md), on the screen of a player who is in it: the giant, the ground that warns, walls that fall, and the
-- line that says what to do. Everything here follows from what the server sends (GiantsSim.View), so who joins late sees the same.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GiantsConfig = require(Shared.Config.Modes.Giants)
local RealmConfig = require(Shared.Config.RealmConfig)

local Client = script.Parent.Parent
local Controllers = Client:WaitForChild("Controllers")
local CameraController = require(Controllers:WaitForChild("CameraController")) :: any
local SoundController = require(Controllers:WaitForChild("SoundController")) :: any
local Puffs = require(Client:WaitForChild("Juice"):WaitForChild("Puffs"))
local Settings = require(Client:WaitForChild("Ui"):WaitForChild("Settings"))
local Blows = require(script:WaitForChild("Blows"))
local Body = require(script:WaitForChild("Body"))
local Ruins = require(script:WaitForChild("Ruins"))
local Trees = require(script:WaitForChild("Trees"))

local SHOW, COLORS = GiantsConfig.Show, GiantsConfig.Colors
local DUST = Color3.fromRGB(168, 152, 126)
local RUMBLE_EVERY = 0.9 -- seconds, before he gets up
local STATE_GRACE = 1 -- seconds in which an older state can't undo what we were told

type Show = {
	Body: Body.Body,
	Blows: Blows.Blows,
	Ruins: Ruins.Ruins,
	Trees: Trees.Trees,
	View: any,
	ToldAt: number,
	RumbleAt: number,
	Up: boolean,
	Phase: string,
	Health: { [number]: number }, -- of walls
	Winds: number?, -- Began of the blow whose groan was heard
}

local Giants = {}
local show: Show? = nil

-- 1 beside him, less further away
local function nearness(at: Vector3, reach: number): number
	local camera = workspace.CurrentCamera
	if camera == nil then
		return 0
	end
	local far = (camera.CFrame.Position - at).Magnitude / reach
	return 1 / (1 + far * far)
end

local function thud(at: Vector3, size: number, sound: string, shake: number, pitch: number?)
	local scale = if show then show.Body.Giant.Scale else 28
	local near = nearness(at, SHOW.Hear * scale)
	SoundController.Play(sound, math.max(0.1, near), pitch)
	CameraController.Shake(shake * near)
	Puffs.Burst(CFrame.new(at + Vector3.new(0, 1, 0)), size, 12 * Settings.Particles(), 0, DUST, nil)
end

local function clockOf(view: any): number
	return workspace:GetServerTimeNow() - view.Zero
end

-- "the Ember" within a sentence
local function within(name: string): string
	return (string.gsub(name, "^The ", "the "))
end

local function tellGoal(kit: any, view: any)
	local giant = GiantsConfig.Giants[view.Giant]
	local wall = view.Walls[view.Leg]
	local realm = RealmConfig.Realms[wall.Realm].Name
	local body = kit.War.Bodies[view.Body]
	local tired = if body and body.Most > 0 then 1 - body.Health / body.Most else 0
	local since = clockOf(view) - view.Since
	if view.Phase == "Wake" then
		kit.Goal(`{giant.Name} is waking. Bring your squads near him.`)
		kit.Clock(math.max(0, GiantsConfig.WakeSeconds - since))
	elseif view.Phase == "Kneel" then
		kit.Goal("He is on his knees. Send everybody at him!", tired)
		kit.Clock(math.max(0, GiantsConfig.Kneel.Seconds - since))
	else
		kit.Clock(nil)
		if view.Phase == "March" then
			kit.Goal(`Tire {within(giant.Name)} out before he is at {realm}.`, tired)
		elseif view.Phase == "Siege" then
			kit.Goal(`{giant.Name} breaks the walls of {realm}. Stop him!`, tired)
		elseif view.Phase == "Sleep" then
			kit.Goal(`{giant.Name} lies down again.`, 1)
		else
			kit.Goal("The kingdoms on his way have fallen.", tired)
		end
	end
	local marks: { any } = {}
	if body then
		table.insert(
			marks,
			{ Id = "Giant", X = body.X, Z = body.Z, Icon = "Golem", Color = COLORS.Blow, Text = giant.Name }
		)
	end
	for index, one in view.Walls do
		local place = RealmConfig.Realms[one.Realm]
		local color = if one.Fallen
			then COLORS.Rock
			elseif index == view.Leg then Color3.fromRGB(255, 206, 92)
			else Color3.fromRGB(150, 206, 140)
		table.insert(
			marks,
			{ Id = one.Realm, X = place.X, Z = place.Z, Icon = "Castle", Color = color, Text = place.Name }
		)
	end
	kit.Marks(marks)
end

local function take(kit: any, view: any)
	local now = show
	if type(view) ~= "table" or view.Giant == nil then
		return
	end
	if now == nil then
		local made: Show = {
			Body = Body.new(kit.Folder, view.Giant),
			Blows = Blows.new(),
			Ruins = Ruins.new(kit.Folder),
			Trees = Trees.new(GiantsConfig.Giants[view.Giant]),
			View = view,
			ToldAt = 0,
			RumbleAt = 0,
			Up = false,
			Phase = "",
			Health = {},
			Winds = nil,
		}
		made.Blows.OnLand = function(at: Vector3, radius: number, look: string)
			local hard = look ~= "Wind" and look ~= "Water"
			thud(at, radius * 0.5, if hard then "BattleStomp" else "BattleWindUp", if look == "Blow" then 0.8 else 0.35)
		end
		show, now = made, made
	end
	local state = now :: Show
	state.View = view
	state.Blows.Show(view.Spots)
	for _, wall in view.Walls do
		local place = RealmConfig.Realms[wall.Realm]
		local at = Vector3.new(place.X, state.Body.Ground.Y, place.Z)
		if wall.Fallen and state.Ruins.Fall(wall.Realm) then
			thud(at, 70, "Quake", 0.8)
		end
		local body = kit.War.Bodies[wall.Body]
		if body then
			local before = state.Health[wall.Body]
			if before and body.Health < before - 1 and not wall.Fallen then
				thud(at, 40, "BattleThud", 0.2)
			end
			state.Health[wall.Body] = body.Health
		end
	end
	if view.Phase ~= state.Phase then
		state.Phase = view.Phase
		if view.Phase == "Kneel" or view.Phase == "Sleep" then
			thud(state.Body.Ground, state.Body.Giant.Scale * 1.4, "Quake", 0.7)
		end
		if view.Phase == "Sleep" then
			SoundController.Play("BigCheer")
		end
	end
	tellGoal(kit, view)
end

function Giants.Start(kit: any)
	take(kit, kit.Info)
	SoundController.Play("DeepWakes")
	CameraController.SetFight(SHOW.View)
end

function Giants.Update(kit: any)
	local state = show
	-- What was told at once is newer than a state that was on its way already
	if state and kit.Info and os.clock() - state.ToldAt < STATE_GRACE and kit.Info.Since < state.View.Since then
		return
	end
	take(kit, kit.Info)
end

function Giants.Told(kit: any, payload: any)
	take(kit, payload)
	if show then
		show.ToldAt = os.clock()
	end
end

function Giants.Step(kit: any, dt: number)
	local state = show
	if state == nil then
		return
	end
	local view, scale = state.View, state.Body.Giant.Scale
	local now = clockOf(view)
	local at: CFrame? = kit.BodyAt(view.Body)
	local foot = state.Body.Step(view, if at then at.Position else nil, now, dt)
	local mine: Vector3? = nil
	for id, body in kit.War.Bodies do
		if body.Kind == "Golem" and body.Side == kit.Me then
			local frame = kit.BodyAt(id)
			mine = if frame then frame.Position else nil
		end
	end
	state.Body.Fade(mine)
	local ground = state.Body.Ground
	state.Trees.Step(dt, Vector3.new(ground.X, ground.Y + scale * 2, ground.Z), mine)
	if foot then
		thud(state.Body.Foot(foot), scale * 0.7, "BattleStomp", 0.45, 0.8)
	end
	if state.Body.Up and not state.Up then
		state.Up = true
		thud(state.Body.Ground, scale * 2.6, "DeepWakes", 1)
		Puffs.Burst(CFrame.new(state.Body.Ground), scale * 4, 34 * Settings.Particles(), 0, DUST, nil)
	elseif not state.Up and os.clock() - state.RumbleAt > RUMBLE_EVERY then
		state.RumbleAt = os.clock()
		thud(state.Body.Ground, scale * 1.8, "Quake", 0.3)
	end
	local act = view.Act
	if act and now >= act.Began and act.Began ~= state.Winds then
		state.Winds = act.Began
		SoundController.Play("BattleWindUp", math.max(0.1, nearness(state.Body.Ground, SHOW.Hear * scale)), 0.7)
	end
	state.Blows.Step(now)
	state.Ruins.Step(now)
end

function Giants.Stop(_kit: any)
	local state = show
	show = nil
	CameraController.SetFight(nil)
	if state then
		state.Blows.Destroy()
		state.Ruins.Destroy()
		state.Trees.Destroy()
		state.Body.Destroy()
	end
end

return Giants
