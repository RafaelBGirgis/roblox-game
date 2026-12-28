--!strict
-- The giant who walks in his sleep, as this player sees him: a Colossus that follows the body the war core moves, and does what
-- GiantsSim.View says. While he is up, the place where he lies is empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossus = require(Shared.Colossus)
local GiantsConfig = require(Shared.Config.Modes.Giants)
local GolemConfig = require(Shared.Config.GolemConfig)
local Land = require(Shared.World.Land)
local Rig = require(script.Parent.Parent.Parent:WaitForChild("Colossus"):WaitForChild("Rig"))

export type Body = {
	Giant: GiantsConfig.Giant,
	Ground: Vector3, -- under his middle
	Up: boolean, -- he is drawn, and his bed is empty
	Step: (view: any, at: Vector3?, now: number, dt: number) -> string?, -- "Left" or "Right": this foot comes down now
	Fade: (mine: Vector3?) -> (), -- see-through while he stands between the camera and this golem
	Foot: (side: string) -> Vector3,
	Destroy: () -> (),
}

local SHOW = GiantsConfig.Show
local V = Vector3.new

local Body = {}

-- His pieces in the overworld
local function bedOf(giant: GiantsConfig.Giant): { Instance }
	local island = workspace:FindFirstChild("Island")
	local region = island and island:FindFirstChild(giant.Region)
	local landmark = region and region:FindFirstChild(giant.Landmark, true)
	if landmark == nil then
		return {}
	elseif giant.Only == nil then
		return { landmark }
	end
	-- Others lie beside him: the nearest of each piece
	local found: { Instance } = {}
	for _, name in giant.Only :: { string } do
		local best: BasePart?, least = nil, math.huge
		for _, part in landmark:GetDescendants() do
			if part:IsA("BasePart") and part.Name == name then
				local far = (part.Position - V(giant.Wake[1], part.Position.Y, giant.Wake[2])).Magnitude
				if far < least then
					best, least = part, far
				end
			end
		end
		if best then
			table.insert(found, best)
		end
	end
	return found
end

local function plain(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = color
	part.Material = material
	part.CastShadow = false
	return part
end

-- What shows whose sleep it is: a few stones of light on chest and arms, and what lay on him
local function wear(rig: Rig.Rig, giant: GiantsConfig.Giant)
	local look = giant.Power.Look
	local scale = rig.Scale
	local glow = if look == "Fire" then GiantsConfig.Colors.Fire else GolemConfig.Kinds[giant.Kind].Glow
	for _, row in
		{ { "UpperTorso", 0, 0.62 }, { "LeftUpperArm", -0.1, 0.42 }, { "RightUpperArm", 0.1, 0.42 } } :: { { any } }
	do
		local mark = plain("Rune", V(0.16, 0.34, 0.1) * scale, glow, Enum.Material.Neon)
		rig.Wear(row[1], mark, CFrame.new(row[2], 0.1, -row[3]) * CFrame.Angles(0, 0, math.rad(45)))
	end
	local cover: Color3? = if look == "Snow"
		then Color3.fromRGB(236, 244, 250)
		elseif look == "Root" or look == "Wind" then Color3.fromRGB(104, 128, 66)
		elseif look == "Water" then Color3.fromRGB(72, 104, 84)
		else nil
	if cover then
		for _, row in
			{ { "UpperTorso", -0.85, 0.72, 1 }, { "UpperTorso", 0.85, 0.72, 1.1 }, { "Head", 0, 0.5, 0.8 } } :: { { any } }
		do
			local cap = plain("Cap", V(1, 0.34, 0.95) * row[4] * scale, cover, Enum.Material.Grass)
			cap.Material = if look == "Snow" then Enum.Material.Snow else Enum.Material.Grass
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = cap
			rig.Wear(row[1], cap, CFrame.new(row[2], row[3], 0))
		end
	end
	local falls = Instance.new("ParticleEmitter")
	falls.Name = "Falls"
	falls.Texture = "rbxasset://textures/particles/smoke_main.dds"
	falls.Color = ColorSequence.new(
		if look == "Rock" or look == "Wind" then Color3.fromRGB(176, 164, 142) else GiantsConfig.Colors[look]
	)
	falls.Transparency = NumberSequence.new(0.7, 1)
	falls.Size = NumberSequence.new(0.12 * scale, 0.4 * scale)
	falls.Lifetime = NumberRange.new(1.6, 2.6)
	falls.Speed = NumberRange.new(0, 0.1 * scale)
	falls.Acceleration = V(0, if look == "Fire" then 0.12 * scale else -0.4 * scale, 0)
	falls.LightEmission = if look == "Fire" then 0.7 else 0
	falls.Rate = 7
	falls.Parent = rig.Parts.UpperTorso
end

function Body.new(parent: Instance, id: string): Body
	local giant = GiantsConfig.Giants[id]
	local scale = giant.Scale
	local bed: { { Thing: Instance, Parent: Instance? } } = {}
	local rig: Rig.Rig? = nil
	local place: Vector3? = nil
	local turn: number? = nil
	local walked, pace, kneel, sit, nod = 0, 0, 0, 1, 0
	local frames: Colossus.Frames? = nil
	local body: Body
	local ghost = 0 -- 0 solid .. 1 as clear as he gets
	local ghostShown = 0

	-- Whether he is in the way from the camera to there
	local function isBefore(eye: Vector3, mine: Vector3): boolean
		local way = V(mine.X - eye.X, 0, mine.Z - eye.Z)
		local far = way.Magnitude
		if far < 1 then
			return false
		end
		local him = V(body.Ground.X - eye.X, 0, body.Ground.Z - eye.Z)
		local along = him:Dot(way) / far
		local aside = (him - way / far * along).Magnitude
		return along > -scale and along < far - scale * 0.3 and aside < SHOW.Ghost.Units * scale
	end

	local function height(x: number, z: number): number
		return (Land.TravelAt(x, z))
	end

	body = {
		Giant = giant,
		Ground = V(giant.Wake[1], height(giant.Wake[1], giant.Wake[2]), giant.Wake[2]),
		Up = false,
		Step = function(view: any, at: Vector3?, now: number, dt: number): string?
			local since = now - view.Since
			local goal = at or place or V(giant.Wake[1], 0, giant.Wake[2])
			local before = place or goal
			local moved = V(goal.X - before.X, 0, goal.Z - before.Z).Magnitude / scale
			place = goal
			local share = 1 - math.exp(-SHOW.Follow * dt)

			-- He goes by what he has walked, so his feet don't slide
			local was = walked
			if moved < 1 then
				walked += moved
			end
			local wantsPace = if dt > 0 and moved / dt > 0.12 then 1 else 0
			pace += (wantsPace - pace) * (1 - math.exp(-3 * dt))
			local facing = turn or view.Turn
			facing += ((view.Turn - facing + math.pi) % (2 * math.pi) - math.pi) * share
			turn = facing

			local lids, frown = SHOW.Lids.Walk, 6
			local kneels, sits = 0, 0
			if view.Phase == "Wake" then
				local rise = math.clamp((since - GiantsConfig.RiseAfter) / Colossus.Seconds.Rise, 0, 1)
				sits = 1 - rise
				lids = 1 - rise * (1 - lids)
			elseif view.Phase == "Kneel" then
				kneels, lids = 1, SHOW.Lids.Kneel
			elseif view.Phase == "Sleep" or view.Phase == "Gone" then
				sits = math.clamp(since / Colossus.Seconds.Sit, 0, 1)
				lids += (1 - lids) * sits
				frown = 0
			end
			sit = sits
			local change = dt / Colossus.Seconds.Kneel
			kneel += math.clamp(kneels - kneel, -change, change)
			nod += ((if view.Phase == "Kneel" then 0.25 else 0.12) - nod) * share

			if view.Phase == "Wake" and since < GiantsConfig.RiseAfter then
				return nil -- still what everybody knows as a hill
			end
			local shown = rig
			if shown == nil then
				local fresh = Rig.new(parent, giant.Kind, scale, giant.Order * 13)
				wear(fresh, giant)
				rig, shown = fresh, fresh
				for _, thing in bedOf(giant) do
					table.insert(bed, { Thing = thing, Parent = thing.Parent })
					thing.Parent = nil
				end
				body.Up = true
			end
			local drawn = shown :: Rig.Rig

			-- On the mean of the ground round him: hills must not make him jump
			local sin, cos = math.sin(facing), math.cos(facing)
			local out = scale * 0.6
			local y = (
				height(goal.X, goal.Z) * 2
				+ height(goal.X + out, goal.Z)
				+ height(goal.X - out, goal.Z)
				+ height(goal.X, goal.Z + out)
				+ height(goal.X, goal.Z - out)
			) / 6
			local old = body.Ground.Y
			y = if math.abs(y - old) > 40 then y else old + (y - old) * share
			local ground = V(goal.X, y, goal.Z)
			body.Ground = ground

			local act: Colossus.Act?, seconds = nil, 0
			local doing = view.Act
			if doing and now >= doing.Began then
				local aim: Vector3? = nil
				if doing.X then
					local dx, dz = doing.X - goal.X, doing.Z - goal.Z
					aim = V(
						(dx * cos - dz * sin) / scale,
						(height(doing.X, doing.Z) - y) / scale,
						(dx * sin + dz * cos) / scale
					)
				end
				local made: Colossus.Act = { Move = doing.Move, Side = doing.Side, At = aim }
				seconds = now - doing.Began
				if seconds < Colossus.Length(made) then
					act = made
				end
			end
			local posture = Colossus.Posture(
				{ Walked = walked, Pace = pace, Time = now, Nod = nod, Kneel = kneel, Sit = sit },
				act,
				seconds
			)
			local new = Colossus.Frames(posture, function(x: number, z: number): number
				local wx, wz = goal.X + (x * cos + z * sin) * scale, goal.Z + (-x * sin + z * cos) * scale
				return math.clamp((height(wx, wz) - y) / scale, -0.5, 0.5)
			end)
			local placed = Colossus.Place(new, CFrame.new(ground) * CFrame.Angles(0, facing, 0), scale)
			frames = placed
			drawn.Set(placed)
			drawn.Eyes(math.round(lids * 20) / 20, frown)

			local half = Colossus.Stride / 2
			if pace > 0.4 and math.floor(walked / half) ~= math.floor(was / half) then
				return if math.floor(walked / half) % 2 == 0 then "Left" else "Right"
			end
			return nil
		end,
		Fade = function(mine: Vector3?)
			local camera, shown = workspace.CurrentCamera, rig
			if camera == nil or shown == nil then
				return
			end
			local wants = if mine and isBefore(camera.CFrame.Position, mine) then 1 else 0
			ghost += math.clamp(wants - ghost, -0.08, 0.08)
			local step = math.round(ghost * 5) / 5 -- in a few steps: each one touches all his stones
			if step == ghostShown then
				return
			end
			ghostShown = step
			for _, part in shown.Model:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = step * SHOW.Ghost.Clear
				end
			end
		end,
		Foot = function(side: string): Vector3
			local foot = if frames then frames[`{side}Foot`] else nil
			local at = if foot then foot.Position else body.Ground
			return V(at.X, height(at.X, at.Z), at.Z)
		end,
		Destroy = function()
			for _, piece in bed do
				if piece.Parent then
					pcall(function()
						piece.Thing.Parent = piece.Parent
					end)
				end
			end
			table.clear(bed)
			if rig then
				rig.Destroy()
				rig = nil
			end
		end,
	}
	return body
end

return Body
