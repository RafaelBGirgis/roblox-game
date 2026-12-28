--!strict
-- A golem on the field of a war that no player leads (WAR.md): its side, squads and body in the war, the stone giant with a kingdom
-- on it that everybody sees, and its mind (Shared/Sim/War/Warlord). A mode makes one, steps it, and destroys it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Captain = require(Shared.Sim.War.Captain)
local FieldConfig = require(Shared.Config.FieldConfig)
local KingdomMaker = require(Shared.Sim.KingdomMaker)
local Land = require(Shared.World.Land)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)
local Warlord = require(Shared.Sim.War.Warlord)

local RivalBody = require(script.Parent.Parent.World.RivalBody)

export type Numbers = {
	Name: string,
	Stone: string,
	Buildings: number,
	Scale: number,
	Squads: { string },
	Health: number,
	Supplies: number,
	Extra: number,
	Mind: Warlord.Numbers,
	-- On a battlefield: how he leads there, and who marches out of him
	Captain: Captain.Numbers?,
	Troops: { [string]: number }?, -- squads by kind
	Men: { [string]: number }?, -- or men by kind
}
export type LordGolem = {
	Side: number,
	Body: WarSim.Body,
	Step: (dt: number) -> (),
	Destroy: () -> (),
}

local TOWN_ID = -300 -- its kingdom's; -10 and below are the rivals of Battle Isle
local GOLEM = WarConfig.Golem
local CHASE = 4 -- how hard the stone body follows the one in the war
local JUMP = 60 -- studs behind: it is put there
local UP = Vector3.yAxis
-- Left arm, right arm, left leg, right leg, as in RivalService
local POSES: { [string]: { number } } = {
	Stand = { 0, 0, 0, 0 },
	StrideA = { 0.55, -0.55, -0.5, 0.5 },
	StrideB = { -0.55, 0.55, 0.5, -0.5 },
	Stomp = { -0.9, -0.9, 0, 1.1 },
	Throw = { 1.42, -0.5, 0, 0 },
	Down = { 0.7, 0.7, 1.4, 1.4 },
}

local LordGolem = {}

-- `start`: where it begins, and goes back to when it is tired. On a battlefield nil will do: the start of its team
function LordGolem.New(run: any, team: number, place: { X: number, Z: number }?, numbers: Numbers): LordGolem
	local war: WarSim.War = run.War
	local field = war.Field
	local start: { X: number, Z: number } = place or (assert(field, "where does it begin?").Starts[team] :: any)
	local side = WarSim.WildId(war)
	WarSim.AddSide(war, side, { Name = numbers.Name, Team = team, Color = "Red", Supplies = numbers.Supplies })
	local body = assert(
		WarSim.AddBody(war, {
			Side = side,
			Kind = "Golem",
			Name = numbers.Name,
			X = start.X,
			Z = start.Z,
			Radius = GOLEM.Radius,
			Health = numbers.Health,
			Tag = TOWN_ID,
		}),
		"no room for a warlord"
	)
	if field then
		if numbers.Men then
			WarSim.SetMen(war, side, numbers.Men)
		else
			WarSim.SetTroops(war, side, numbers.Troops or WarConfig.Troops)
		end
	end
	for index, kind in (if field then {} else numbers.Squads) :: { string } do
		local turn = index / #numbers.Squads * math.pi * 2
		local out = WarConfig.Start.Out
		WarSim.AddSquad(war, side, kind, start.X + math.cos(turn) * out, start.Z + math.sin(turn) * out)
	end
	local captain = if field and numbers.Captain then Captain.New(war, side, body.Id, numbers.Captain) else nil
	local mind: any = captain or Warlord.New(side, body.Id, start.X, start.Z, numbers.Mind)
	local pace = if captain then captain.Numbers.Speed else numbers.Mind.Speed

	-- What one sees
	local dice = Random.new()
	local state = KingdomMaker.Rival(TOWN_ID, numbers.Name, numbers.Buildings, function(): number
		return dice:NextNumber()
	end)
	local scale = if field then field.Spec.Golem or FieldConfig.Golem else numbers.Scale
	local rival = RivalBody.Build(numbers.Name, TOWN_ID, scale, 7, numbers.Stone)
	rival.Root.CanCollide = false -- it goes where the war says it goes
	local stand = RivalBody.RootHeight * scale
	local function at(low: number): Vector3
		local ground = if field then field.HeightAt(body.X, body.Z) else (Land.TravelAt(body.X, body.Z))
		return Vector3.new(body.X, ground + stand - low, body.Z)
	end
	rival.Model:PivotTo(CFrame.new(at(0)))
	run.Services.StateService:Show(state)
	CollectionService:AddTag(rival.Model, "TownHost") -- last: from here on clients put the town on it

	local ready: { [string]: number } = {}
	local blowUntil, blow, upAt = 0, "Stand", nil :: number?
	local yaw, stride, posed = if field then math.atan2(start.X - field.X, start.Z - field.Z) else 0, 0, "Stand"
	local limbs: any = rival.Limbs
	local motors: { Motor6D } = { limbs.LeftArm, limbs.RightArm, limbs.LeftLeg, limbs.RightLeg }
	local function pose(name: string)
		if posed ~= name then
			posed = name
			for index, motor in motors do
				motor.DesiredAngle = POSES[name][index]
			end
		end
	end

	local lord = { Side = side, Body = body }

	function lord.Step(dt: number)
		if body.Down and run.Rise then
			local up = upAt or war.Clock + GOLEM.DownSeconds
			upAt = up
			if war.Clock >= up then
				upAt = nil
				WarSim.RaiseBody(war, body.Id, body.Most * GOLEM.UpShare)
			end
		end
		WarSim.Give(war, side, numbers.Extra * dt / 60)
		local wanted = if captain then Captain.Step(war, captain, ready) else Warlord.Step(war, mind, ready)
		if wanted and run.Services.ModeService:Strike(body.Id, wanted.Move, wanted.X, wanted.Z, ready) then
			blow, blowUntil = wanted.Move, war.Clock + 1.6
			if wanted.Move == "Throw" then
				yaw = math.atan2(body.X - wanted.X, body.Z - wanted.Z)
			end
		end

		local striking = war.Clock < blowUntil
		local walking = false
		if not body.Down and not striking then
			local toX, toZ = mind.GoX, mind.GoZ
			if field then
				local way = field.Find(body.X, body.Z, toX, toZ)[1]
				toX, toZ = way[1], way[2]
			end
			local dx, dz = toX - body.X, toZ - body.Z
			local far = math.sqrt(dx * dx + dz * dz)
			if far > 6 then
				local go = math.min(1, pace * dt / far)
				WarSim.MoveBody(war, body.Id, body.X + dx * go, body.Z + dz * go)
				yaw = math.atan2(-dx, -dz)
				walking = true
			end
		end

		local root = rival.Root
		if root.Parent == nil then
			return
		end
		local goal = at(if body.Down then 1.2 * scale else 0)
		local off = goal - root.Position
		if off.Magnitude > JUMP then
			rival.Model:PivotTo(CFrame.new(goal) * CFrame.Angles(0, yaw, 0))
			root.AssemblyLinearVelocity = Vector3.zero
		else
			root.AssemblyLinearVelocity = off * CHASE
		end
		rival.Turn.CFrame = CFrame.fromAxisAngle(UP, yaw)
		if body.Down then
			pose("Down")
		elseif striking then
			pose(blow)
		elseif walking then
			stride += dt * pace / scale
			pose(if stride % 5 < 2.5 then "StrideA" else "StrideB")
		else
			pose("Stand")
		end
	end

	function lord.Destroy()
		if rival.Model.Parent then
			rival.Model:Destroy()
		end
		run.Services.StateService:Hide(TOWN_ID)
		WarSim.RemoveSide(war, side)
	end
	return lord
end

return table.freeze(LordGolem)
