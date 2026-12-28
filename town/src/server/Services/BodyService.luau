--!strict
-- Players' bodies: spawns them as giants, moves them, sits them down, grows them, and reads what they feel.
--
-- How the size works: the character is loaded as Roblox's plain R15 body, because districts are placed in units of
-- that body and nobody sees it: it is invisible, and Shared/Golem dresses it in stone. Then Model:ScaleTo makes it a
-- giant. ScaleTo also rewrites WalkSpeed, JumpHeight and HipHeight, so those are always set again after it.
--
-- Moving a body from here: its physics belong to the player's own machine, so a velocity written on the server is
-- simply overwritten. What does reach the owner are positions, Anchored, and new instances. So Teleport holds the
-- body anchored for a moment, and Push puts a short-lived LinearVelocity into it, which the owner's physics obeys.
--
-- Sensors are measured from the body's physics here, never reported by the client.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BodyConfig = require(ReplicatedStorage.Shared.Config.BodyConfig)
local DeedRules = require(ReplicatedStorage.Shared.DeedRules)
local Golem = require(ReplicatedStorage.Shared.Golem)
local HamletRules = require(ReplicatedStorage.Shared.HamletRules)
local GolemConfig = require(ReplicatedStorage.Shared.Config.GolemConfig)
local GolemCliffs = require(ReplicatedStorage.Shared.GolemCliffs)
local GolemMass = require(ReplicatedStorage.Shared.GolemMass)
local HeroLook = require(ReplicatedStorage.Shared.HeroLook)
local InsideConfig = require(ReplicatedStorage.Shared.Config.InsideConfig)
local IslandConfig = require(ReplicatedStorage.Shared.Config.IslandConfig)
local Meshes = require(ReplicatedStorage.Shared.Meshes)
local Cliffs = require(ReplicatedStorage.Shared.Cliffs)
local Mass = require(ReplicatedStorage.Shared.Mass)
local PowerConfig = require(ReplicatedStorage.Shared.Config.PowerConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Seat = require(ReplicatedStorage.Shared.Seat)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TravelConfig = require(ReplicatedStorage.Shared.Config.TravelConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local WakingSpots = require(ReplicatedStorage.Shared.WakingSpots)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local Sleeper = require(script.Parent.Parent.World.Sleeper)

local GIANTS = "Giants" -- collision group: giants walk through each other, so nobody can shove a town over
local BASE_SCALE = 4 -- WorldConfig's speeds are for this size
local PUSH_FORCE = 1e9
local TORSO = Vector3.new(2, 1.6, 1)

type Body = {
	Player: Player,
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Hip: number, -- HipHeight at scale 1
	Scale: number,
	Worn: HeroLook.Worn?, -- what the body was before it became a hero's
	-- movement
	Steady: number, -- seconds of steady walking
	Run: number, -- 0 walking .. 1 running
	Sitting: boolean,
	SitBefore: number?, -- a wish to sit that waits for the ground until this time
	Growing: boolean,
	SitTween: Tween?,
	Share: number, -- of the usual speed, see SetSpeedShare
	Hold: number, -- counts teleports, so that only the last one lets go
	Drive: LinearVelocity?, -- the push going on now
	-- senses
	Last: Vector3,
	Speed: number, -- smoothed, along the ground
	Apex: number, -- where the current fall began
	FallPeak: number,
	Impact: number, -- hardest landing since the last Sample
	Felt: number, -- the same since the last Feel, for the deeds
	Still: number,
	QuietUntil: number,
}

-- A player who walks inside the golem as its hero (HERO.md): the body is the hero's, and the golem sits in the world
-- without it. See BecomeHero.
type Hero = {
	StandIn: Model, -- the golem that waits, with the town on it
	Scale: number, -- its size
	Ground: number, -- the height it sits on
	Seat: CFrame, -- of its root
	Back: CFrame, -- the ground the golem stands on again, and the way it looks
	At: Vector3, -- where its senses are read
	Errand: Errand?,
}
-- What is different about a hero who is not walking inside the golem, but leads a party in the mine
export type Errand = {
	Kind: string, -- which hero, a key of InsideConfig.Heroes; need not be the one of their golem
	Size: number, -- of the body, times a player's
	Speed: number, -- studs per second
}

local BodyService = { Priority = 20 }

local services: { [string]: any } = {}
local bodies: { [Player]: Body } = {}
local tiers: { [Player]: number } = {}
local loading: { [Player]: boolean } = {}
local fighting: { [Player]: boolean } = {}
local skins: { [Player]: number } = {} -- level of Thick Skin
local masses: { [Player]: Mass.Levels } = {} -- the rock packed onto each golem
local cliffs: { [Player]: Cliffs.Settled } = {} -- and what stands on its ledges
local weights: { [Player]: number } = {} -- share of its speed that a golem keeps under its packed rock
local heldScales: { [Player]: number } = {} -- a size that counts instead of the town's, see HoldScale
local golems: { [Player]: string } = {} -- the stone each player is made of
local runeSpeed: { [Player]: number } = {} -- share of speed that runes add, see SetRunes
local runeMarks: { [Player]: string } = {}
local foundNext: { [Player]: string } = {} -- a place the next Sample reports, see Found
local heroes: { [Player]: Hero } = {}
local comeBack: { [Player]: CFrame } = {} -- where the next body stands: its golem sat there when the hero's body was lost

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
groundParams.RespectCanCollide = true

local function tierScale(player: Player): number
	local held = heldScales[player]
	if held then
		return held
	end
	local tier = math.clamp(tiers[player] or 1, 1, #TownConfig.Tiers)
	return TownConfig.Tiers[tier].Scale
end

local function sizeFactor(scale: number): number
	return (scale / BASE_SCALE) ^ BodyConfig.SpeedPower
end

-- Outside fights
local function runSpeed(scale: number): number
	return WorldConfig.RunSpeed * WorldConfig.StrollShare * sizeFactor(scale)
end

local function standHeight(body: Body): number
	-- A hero stands on legs of its own (HeroLook)
	local hip = if body.Worn then body.Humanoid.HipHeight else body.Hip * body.Scale
	return hip + body.Root.Size.Y / 2
end

local function applySpeed(body: Body)
	local hero = heroes[body.Player]
	if hero then
		local usual = if hero.Errand then hero.Errand.Speed else InsideConfig.Hero.WalkSpeed
		local pace = usual * body.Share
		if math.abs(body.Humanoid.WalkSpeed - pace) > 0.25 then
			body.Humanoid.WalkSpeed = pace
		end
		return
	end
	local speed = (WorldConfig.WalkSpeed + (WorldConfig.RunSpeed - WorldConfig.WalkSpeed) * body.Run)
		* sizeFactor(body.Scale)
		* body.Share
		* (weights[body.Player] or 1)
		* (if fighting[body.Player] then 1 else WorldConfig.StrollShare * (1 + (runeSpeed[body.Player] or 0)))
	if math.abs(body.Humanoid.WalkSpeed - speed) > 0.25 then
		body.Humanoid.WalkSpeed = speed
	end
end

local function applyScale(body: Body, scale: number)
	body.Scale = scale
	body.Character:ScaleTo(scale)
	Golem.Settle(body.Character)
	body.Humanoid.HipHeight = body.Hip * scale
	body.Humanoid.UseJumpPower = false
	body.Humanoid.JumpHeight = if heroes[body.Player]
		then InsideConfig.Hero.JumpHeight
		else WorldConfig.JumpHeight * sizeFactor(scale)
	applySpeed(body)
	body.Character:SetAttribute("BodyScale", scale)
end

-- Health of a body with the player's skin; a change keeps the share that is left.
local function applyHealth(body: Body)
	local most = BodyConfig.BaseHealth * (1 + PowerConfig.Skin.PerLevel * (skins[body.Player] or 0))
	local humanoid = body.Humanoid
	if humanoid.MaxHealth ~= most and humanoid.Health > 0 then
		local share = humanoid.Health / humanoid.MaxHealth
		humanoid.MaxHealth = most
		humanoid.Health = most * share
	end
	body.Character:SetAttribute("BaseHealth", most)
end

-- Only the land itself: trees and houses under an arm don't change how a golem sits
local slopeParams = RaycastParams.new()
slopeParams.FilterType = Enum.RaycastFilterType.Include
slopeParams.FilterDescendantsInstances = { workspace.Terrain }
slopeParams.IgnoreWater = true

local function groundUnder(position: Vector3, reach: number): number?
	-- Giants are not ground, except Old Moss, who doesn't mind
	local giants: { Instance } = {}
	for _, host in CollectionService:GetTagged("TownHost") do
		if host:GetAttribute("TownId") ~= WorldConfig.OldMoss.TownId then
			table.insert(giants, host)
		end
	end
	for _, body in bodies do
		table.insert(giants, body.Character) -- also before it has its tag
	end
	groundParams.FilterDescendantsInstances = giants
	local hit = workspace:Raycast(position, Vector3.new(0, -reach, 0), groundParams)
	return if hit then hit.Position.Y else nil
end

-- The body was put somewhere: forget the fall it seems to have made.
local function forgetMotion(body: Body)
	body.Last = body.Root.Position
	body.Apex = body.Last.Y
	body.FallPeak = 0
	body.Speed = 0
	body.QuietUntil = os.clock() + BodyConfig.TeleportQuiet
end

local function flatLook(frame: CFrame): Vector3
	local look = Vector3.new(frame.LookVector.X, 0, frame.LookVector.Z)
	return if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
end

local function uprightAt(body: Body, position: Vector3): CFrame
	return CFrame.lookAt(position, position + flatLook(body.Root.CFrame))
end

local function endPush(body: Body)
	local drive = body.Drive
	body.Drive = nil
	if drive then
		drive:Destroy()
	end
end

-- Stands the body on the ground at `frame`, or under it if `frame` is up to a body's height above ground.
local function place(body: Body, frame: CFrame)
	local spot, stand = frame.Position, standHeight(body)
	local ground = groundUnder(spot + Vector3.new(0, body.Scale, 0), body.Scale + stand * 2) or spot.Y
	local position = Vector3.new(spot.X, ground + stand + 0.3, spot.Z)
	endPush(body)
	body.Root.AssemblyLinearVelocity = Vector3.zero
	body.Root.AssemblyAngularVelocity = Vector3.zero
	body.Character:PivotTo(CFrame.lookAt(position, position + flatLook(frame)))
	forgetMotion(body)
end

-- Held still for a moment, the owner's machine forgets how the body was moving. Physics goes back to the owner by
-- itself when the anchor is lifted.
local function placeAndHold(body: Body, frame: CFrame)
	body.Root.Anchored = true
	place(body, frame)
	body.Hold += 1
	local hold = body.Hold
	task.delay(BodyConfig.TeleportHold, function()
		if bodies[body.Player] == body and body.Hold == hold and not body.Sitting then
			body.Root.Anchored = false
			forgetMotion(body)
		end
	end)
end

local function meadowSpot(player: Player): CFrame
	local spot = WorldConfig.SpawnPosition
	-- Side by side when several arrive at once
	local angle = (player.UserId % 8) * math.pi / 4
	local others: { WakingSpots.Standing } = {}
	for other, body in bodies do
		if other ~= player then
			-- The golem of a hero waits where it sat down
			local hero = heroes[other]
			local place = if hero then hero.Seat.Position else body.Root.Position
			table.insert(others, { X = place.X, Z = place.Z, Scale = if hero then hero.Scale else body.Scale })
		end
	end
	local x, z = WakingSpots.Pick(spot.X + math.cos(angle) * 9, spot.Z + math.sin(angle) * 9, tierScale(player), others)
	local at = Vector3.new(x, 0, z)
	-- Facing the mountain and Old Moss
	local moss = WorldConfig.OldMoss.Position
	return CFrame.lookAt(at, Vector3.new(moss.X, 0, moss.Z))
end

-- Where a new or lost body belongs: a fighter's place is on Battle Isle, not the meadow.
local function homeSpot(player: Player): CFrame
	local back = comeBack[player]
	if back and not fighting[player] then
		return back
	end
	if fighting[player] then
		return services.WorldService:IsleSpawn(math.random(1, IslandConfig.Isle.Spawns))
	end
	return meadowSpot(player)
end

-- Loading ------------------------------------------------------------------------------------------------

-- The plain body, whoever plays: only the golem is seen, and its joints must be where Shared/Golem expects them.
local function describe(): HumanoidDescription
	local look = Instance.new("HumanoidDescription")
	look.HeightScale = 1
	look.WidthScale = 1
	look.DepthScale = 1
	look.HeadScale = 1
	look.BodyTypeScale = 0
	look.ProportionScale = 0
	return look
end

local function isOff(size: Vector3, standard: Vector3, tolerance: number): boolean
	local ratio = size / standard
	return math.max(math.abs(ratio.X - 1), math.abs(ratio.Y - 1), math.abs(ratio.Z - 1)) > tolerance
end

-- Some avatar bundles have a torso or head so unlike the standard one that no town could stand on it.
local function standardParts(character: Model, look: HumanoidDescription): boolean
	local changed = false
	local torso, head = character:FindFirstChild("UpperTorso"), character:FindFirstChild("Head")
	if torso and torso:IsA("BasePart") and isOff(torso.Size, TORSO, BodyConfig.TorsoTolerance) then
		look.Torso, look.LeftArm, look.RightArm, look.LeftLeg, look.RightLeg = 0, 0, 0, 0, 0
		changed = true
	end
	if head and head:IsA("BasePart") and isOff(head.Size, Vector3.one * 1.2, BodyConfig.HeadTolerance) then
		look.Head = 0
		changed = true
	end
	return changed
end

local function joinGiants(character: Model)
	local function add(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = GIANTS
		end
	end
	character.DescendantAdded:Connect(add)
	for _, item in character:GetDescendants() do
		add(item)
	end
end

-- The avatar disappears, also what of it loads late; only the stone is seen.
local function hideAvatar(character: Model)
	local function hide(item: Instance)
		local shell = character:FindFirstChild(Golem.Folder)
		if shell and item:IsDescendantOf(shell) then
			return
		end
		local kit = character:FindFirstChild(HeroLook.Folder)
		if kit and item:IsDescendantOf(kit) then
			return -- what a hero wears is seen
		end
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.Transparency = 1
		elseif item:IsA("Accoutrement") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			-- Not at once: the engine is still busy adding it
			task.defer(item.Destroy, item)
		end
	end
	character.DescendantAdded:Connect(hide)
	for _, item in character:GetDescendants() do
		hide(item)
	end
end

local refreshHero: (body: Body) -> ()

-- The rock that a player packed on, and the villages in it, on whichever model wears the player's stone
local function wearRock(model: Model, scale: number, player: Player)
	local levels = masses[player] or {}
	GolemMass.Show(model, scale, levels)
	GolemCliffs.Show(model, scale, levels, cliffs[player] or {})
end

local function dress(body: Body)
	if heroes[body.Player] then
		refreshHero(body) -- the stone is on the golem that waits outside
		return
	end
	Golem.Dress(body.Character, body.Scale, golems[body.Player] or GolemConfig.Default, body.Player.UserId)
	wearRock(body.Character, body.Scale, body.Player)
end

-- Clients turn the doors of the chest to this many degrees.
local function moveDoors(body: Body)
	local shell = body.Character:FindFirstChild(Golem.Folder)
	local open = if fighting[body.Player]
		then GolemConfig.DoorShut
		elseif body.Sitting then GolemConfig.DoorOpen
		elseif shell and shell:GetAttribute(Golem.Sculpted) then GolemConfig.DoorAjarSculpted
		else GolemConfig.DoorAjar
	body.Character:SetAttribute("ChestDoor", open)
end

local spawnBody: (player: Player) -> ()

local endHero: (player: Player) -> ()

local function dropBody(player: Player)
	local body = bodies[player]
	bodies[player] = nil
	endHero(player) -- a hero's body that is lost: the next one is the golem again
	if body then
		endPush(body)
		if body.SitTween then
			body.SitTween:Cancel()
		end
	end
end

local function prepare(player: Player, character: Model, look: HumanoidDescription)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (humanoid and humanoid:IsA("Humanoid") and root and root:IsA("BasePart")) then
		warn(`[BodyService] {player.Name}'s body did not load`)
		return
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn("[BodyService] this game needs Avatar Type = R15 in Game Settings")
	end
	root.Anchored = true
	character.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- clients draw towns on golems far away
	hideAvatar(character)
	local deadline = os.clock() + BodyConfig.AppearanceSeconds
	while not player:HasAppearanceLoaded() and os.clock() < deadline and character.Parent do
		task.wait(0.1)
	end
	if standardParts(character, look) then
		local ok, problem = pcall(function()
			humanoid:ApplyDescriptionAsync(look)
		end)
		if not ok then
			warn(`[BodyService] standard body for {player.Name}: {problem}`)
		end
	end
	if character.Parent == nil or player.Parent ~= Players or player.Character ~= character then
		return
	end

	humanoid.AutomaticScalingEnabled = false -- or it would set HipHeight back
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 520
	-- Tripping would shake a town for no reason. The client owns the states, see BodyController.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local body: Body = {
		Player = player,
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Hip = humanoid.HipHeight,
		Scale = 1,
		Worn = nil,
		Steady = 0,
		Run = 0,
		Sitting = false,
		SitBefore = nil,
		Growing = false,
		SitTween = nil,
		Share = 1,
		Hold = 0,
		Drive = nil,
		Last = root.Position,
		Speed = 0,
		Apex = root.Position.Y,
		FallPeak = 0,
		Impact = 0,
		Felt = 0,
		Still = 0,
		QuietUntil = 0,
	}
	bodies[player] = body
	joinGiants(character)
	Golem.Hunch(character, true)
	applyScale(body, tierScale(player))
	applyHealth(body)
	dress(body)
	moveDoors(body)
	place(body, homeSpot(player))
	comeBack[player] = nil
	character:SetAttribute("TownId", player.UserId)
	character:SetAttribute("Sitting", false)
	character:SetAttribute("Fighting", fighting[player] == true)
	character:SetAttribute("Runes", runeMarks[player] or "")
	CollectionService:AddTag(character, "TownHost")
	root.Anchored = false

	humanoid.Died:Once(function()
		task.wait(BodyConfig.RespawnSeconds)
		if player.Character == character then
			spawnBody(player)
		end
	end)
end

function spawnBody(player: Player)
	if loading[player] or player.Parent ~= Players then
		return
	end
	loading[player] = true
	local ok, problem = pcall(function()
		local look = describe()
		if player.Parent ~= Players then
			return
		end
		dropBody(player)
		player:LoadCharacterWithHumanoidDescriptionAsync(look)
		local character = player.Character
		if character then
			prepare(player, character, look)
		end
	end)
	loading[player] = nil
	if not ok then
		warn(`[BodyService] spawning {player.Name}: {problem}`)
	end
	if bodies[player] == nil and player.Parent == Players then
		task.delay(BodyConfig.RespawnSeconds, spawnBody, player)
	end
end

local becomeGolem: (player: Player) -> boolean

-- Whoever moves a golem or takes it into a fight gets the golem: a player who is inside as a hero comes out first.
local function wake(player: Player)
	if heroes[player] == nil then
		return
	end
	local inside: any = services.InsideService
	if inside then
		inside:Leave(player)
	end
	if heroes[player] then
		becomeGolem(player)
	end
end

local function onErrand(player: Player): boolean
	local hero = heroes[player]
	return hero ~= nil and hero.Errand ~= nil
end

-- Sitting --------------------------------------------------------------------------------------------------

-- Height of the land at a place near `body`, for Shared/Seat
local function landAround(body: Body): Seat.Ground
	local top, reach =
		body.Root.Position.Y + BodyConfig.HeightUnits * body.Scale, 2 * BodyConfig.HeightUnits * body.Scale
	return function(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -reach, 0), slopeParams)
		return if hit then hit.Position.Y else nil
	end
end

local function moveSeat(body: Body, seconds: number)
	local ground = groundUnder(body.Root.Position, standHeight(body) * 2)
	if ground == nil then
		return
	end
	local at = body.Root.Position
	local levels: { [string]: number } = masses[body.Player] or {}
	local level = Vector3.new(at.X, ground + BodyConfig.SitUnits * body.Scale, at.Z)
	local before = flatLook(body.Root.CFrame)
	local look, raise = Seat.Settle(
		landAround(body),
		level,
		before,
		body.Scale,
		Seat.Low(levels.LeftArm or 0),
		Seat.Low(levels.RightArm or 0)
	)
	local seat = level + Vector3.new(0, raise, 0)
	local goal = CFrame.lookAt(seat, seat + look)
	if body.SitTween then
		body.SitTween:Cancel()
		body.SitTween = nil
	end
	if seconds <= 0 then
		body.Root.CFrame = goal
	else
		local turning = (1 - before:Dot(look)) / 2 * BodyConfig.SitTurnSeconds -- half a turn takes this much longer
		local info = TweenInfo.new(seconds + turning, Enum.EasingStyle.Quad)
		local tween = TweenService:Create(body.Root, info, { CFrame = goal })
		body.SitTween = tween
		tween:Play()
	end
end

-- True once the body sits; false while there is no ground close below.
local function trySit(body: Body): boolean
	local ground = groundUnder(body.Root.Position, standHeight(body) * 1.25)
	if ground == nil or math.abs(body.Root.AssemblyLinearVelocity.Y) > WorldConfig.SoftLanding then
		return false
	end
	body.SitBefore = nil
	body.Sitting = true
	body.Steady, body.Run = 0, 0
	applySpeed(body)
	body.Root.AssemblyLinearVelocity = Vector3.zero
	body.Root.Anchored = true
	body.Humanoid.Sit = true
	body.Character:SetAttribute("Sitting", true)
	moveDoors(body)
	moveSeat(body, BodyConfig.SitTweenSeconds)
	return true
end

local function standUp(body: Body)
	body.SitBefore = nil
	if not body.Sitting then
		return
	end
	body.Sitting = false
	if body.SitTween then
		body.SitTween:Cancel()
		body.SitTween = nil
	end
	-- Feet back on the ground before physics takes over, or the legs would start inside it
	local at = body.Root.Position
	local ground = groundUnder(at, standHeight(body) * 2) or at.Y - BodyConfig.SitUnits * body.Scale
	body.Root.CFrame = uprightAt(body, Vector3.new(at.X, ground + standHeight(body) + 0.3, at.Z))
	body.Humanoid.Sit = false
	body.Character:SetAttribute("Sitting", false)
	moveDoors(body)
	body.Root.Anchored = false
	body.Root.AssemblyLinearVelocity = Vector3.zero
	forgetMotion(body)
end

function BodyService:SetSitting(player: Player, sitting: boolean)
	local body = bodies[player]
	if body == nil or heroes[player] then
		return -- a hero's golem sits already, and the hero does not
	end
	if not sitting then
		standUp(body)
	elseif fighting[player] then
		return
	elseif not body.Sitting and not trySit(body) then
		body.SitBefore = os.clock() + BodyConfig.SitWaitSeconds
	end
end

-- Moving ---------------------------------------------------------------------------------------------------

-- Puts a body somewhere, standing, whatever its size. `frame` is the ground to stand on (or up to a body's height
-- above it) and the way to look. Ends a push or a sit. `asHero`: a hero in the mine is moved and stays the hero.
function BodyService:Teleport(player: Player, frame: CFrame, asHero: boolean?)
	if not (asHero and onErrand(player)) then
		wake(player)
	end
	local body = bodies[player]
	if body == nil or frame.Position ~= frame.Position then
		return
	end
	standUp(body)
	placeAndHold(body, frame)
end

-- Knocks a body away, in studs per second whatever its size. The push drives the body for BodyConfig.PushSeconds and
-- leaves it with its speed; upwards only if the velocity goes up, so that a level push still drops off an edge.
-- Pushes that overlap add up. A body that is just being teleported stays where it is put.
function BodyService:Push(player: Player, velocity: Vector3)
	local body = bodies[player]
	local hero = heroes[player]
	if body == nil or velocity ~= velocity or (hero and hero.Errand == nil) then
		return
	end
	standUp(body)
	if body.Root.Anchored then
		return
	end
	local total = velocity + (if body.Drive then body.Drive.VectorVelocity else Vector3.zero)
	if total.Magnitude < 1 then
		endPush(body)
		return
	end
	total = total.Unit * math.min(total.Magnitude, BodyConfig.MaxPush)
	endPush(body)

	local point = body.Root:FindFirstChild("PushPoint")
	if point == nil or not point:IsA("Attachment") then
		local made = Instance.new("Attachment")
		made.Name = "PushPoint"
		made.Parent = body.Root
		point = made
	end
	local drive = Instance.new("LinearVelocity")
	drive.Name = "Push"
	drive.Attachment0 = point :: Attachment
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	drive.VectorVelocity = total
	drive.ForceLimitsEnabled = true
	drive.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	-- Far more than legs can resist. Finite, because infinity times a zero axis is no number.
	drive.MaxAxesForce = Vector3.new(PUSH_FORCE, if total.Y > 1 then PUSH_FORCE else 0, PUSH_FORCE)
	drive.Parent = body.Root
	body.Drive = drive
	body.QuietUntil = math.max(body.QuietUntil, os.clock() + BodyConfig.TeleportQuiet)
	task.delay(BodyConfig.PushSeconds, function()
		if body.Drive == drive then
			endPush(body)
		end
	end)
end

-- 1 is the usual speed. Holds through walking, running and growing, until changed or until the fight ends.
function BodyService:SetSpeedShare(player: Player, share: number)
	local body = bodies[player]
	if body and share == share then
		body.Share = math.clamp(share, 0, 3)
		applySpeed(body)
	end
end

-- The way the body faces, level, length 1.
function BodyService:Look(player: Player): Vector3
	local body = bodies[player]
	return if body then flatLook(body.Root.CFrame) else Vector3.new(0, 0, -1)
end

-- During a fight nobody sits, and neither landings nor pushes shake the town. A fighter who loses the body, or falls
-- out of the world, comes back on Battle Isle instead of the meadow. Does not move the body: Teleport does. `asHero`:
-- as for Teleport.
function BodyService:SetFighting(player: Player, isFighting: boolean, asHero: boolean?)
	if isFighting and not (asHero and onErrand(player)) then
		wake(player)
	end
	fighting[player] = if isFighting and player.Parent == Players then true else nil
	local body = bodies[player]
	if body == nil then
		return
	end
	body.Character:SetAttribute("Fighting", fighting[player] == true) -- its owner's feet are quicker then (HeftController)
	if isFighting then
		standUp(body)
		body.SitBefore = nil
	else
		endPush(body)
		body.Share = 1
		applySpeed(body)
	end
	moveDoors(body)
	applySpeed(body) -- runes count only outside fights
	body.Impact = 0
	body.Felt = 0
	body.FallPeak = 0
	body.QuietUntil = math.max(body.QuietUntil, os.clock() + BodyConfig.TeleportQuiet)
end

-- The stone ------------------------------------------------------------------------------------------------

-- What the player's golem is made of, a key of GolemConfig.Kinds; kept for every body to come. May be called before
-- there is a body. Who may choose what is decided by the caller.
function BodyService:SetGolem(player: Player, kind: string)
	if GolemConfig.Kinds[kind] == nil or golems[player] == kind or player.Parent ~= Players then
		return
	end
	golems[player] = kind
	local body = bodies[player]
	if body then
		dress(body)
		moveDoors(body)
	end
end

-- Growing --------------------------------------------------------------------------------------------------

local function grow(body: Body)
	if body.Growing then
		return -- the running loop reads the newest tier
	end
	body.Growing = true
	local pause = BodyConfig.GrowSeconds / BodyConfig.GrowSteps
	local start = body.Scale
	while bodies[body.Player] == body do
		local goal = tierScale(body.Player)
		local left = goal - body.Scale
		if math.abs(left) < 1e-3 then
			break
		end
		-- Even steps. While walking, the Humanoid lifts the root by itself as HipHeight grows; a seated body is
		-- anchored and has to be lifted.
		local step = math.max(0.02, math.abs(goal - start) / BodyConfig.GrowSteps)
		applyScale(body, body.Scale + math.clamp(left, -step, step))
		if body.Sitting then
			moveSeat(body, 0)
		end
		task.wait(pause)
	end
	body.Growing = false
end

function BodyService:SetTier(player: Player, tier: number)
	local changed = tiers[player] ~= tier
	tiers[player] = tier
	local body = bodies[player]
	if body and heroes[player] then
		if changed then
			refreshHero(body) -- the golem that waits outside grows; the hero does not
		end
	elseif body then
		task.spawn(grow, body)
	end
end

-- Until it is let go (nil), the body has this size whatever the town's: everybody is equal in the Deep. Grows or shrinks
-- over BodyConfig.GrowSeconds, or `atOnce` for a body that is about to be teleported.
function BodyService:HoldScale(player: Player, scale: number?, atOnce: boolean?)
	if player.Parent ~= Players or (scale and not (scale >= 0.5 and scale <= 20)) then
		return
	end
	heldScales[player] = scale
	local body = bodies[player]
	if body and atOnce then
		if body.Scale ~= tierScale(player) then
			applyScale(body, tierScale(player))
		end
	elseif body then
		task.spawn(grow, body)
	end
end

-- The player's levels by key of PowerConfig. The body takes its base health from them (Humanoid.MaxHealth, and the
-- attribute "BaseHealth"); on Battle Isle courage counts instead, see BattleSim.
function BodyService:SetPower(player: Player, power: { [string]: number })
	if player.Parent ~= Players then
		return
	end
	skins[player] = power.Skin or 0
	local body = bodies[player]
	if body then
		applyHealth(body)
	end
end

-- Puts the rock a player packed on (KingdomState.Mass) onto the golem, whoever wears its stone now
local function showMass(player: Player)
	local body, hero = bodies[player], heroes[player]
	if hero then
		wearRock(hero.StandIn, hero.Scale, player)
	elseif body then
		wearRock(body.Character, body.Scale, player)
	end
end

-- The rock packed onto the player's golem (KingdomState.Mass) and its cliff villages (Cliffs): they show, and the rock weighs
-- the golem down.
function BodyService:SetMass(player: Player, levels: Mass.Levels, settled: Cliffs.Settled)
	if player.Parent ~= Players then
		return
	end
	masses[player] = table.clone(levels)
	cliffs[player] = settled
	weights[player] = Mass.Speed(levels)
	local body = bodies[player]
	if body then
		applySpeed(body)
		if body.Sitting then
			moveSeat(body, BodyConfig.SitTweenSeconds)
		end
	end
	showMass(player)
end

-- Senses ---------------------------------------------------------------------------------------------------

local function submersion(body: Body): number
	local at = body.Root.Position
	local surface: number? = services.WorldService:WaterSurfaceAt(at)
	if surface == nil then
		return 0
	end
	local below = if body.Sitting then BodyConfig.SitUnits * body.Scale else standHeight(body)
	local feet = at.Y - below
	return math.clamp((surface - feet) / math.min(BodyConfig.HeightUnits * body.Scale, BodyConfig.DeepWater), 0, 1)
end

-- A landing counts only if the body really dropped about as far as that speed needs.
local function land(body: Body, now: number)
	local peak, dropped = body.FallPeak, body.Apex - body.Root.Position.Y
	body.FallPeak = 0
	if
		fighting[body.Player]
		or now < body.QuietUntil
		or dropped < peak ^ 2 / (2 * workspace.Gravity) * BodyConfig.FallTrust
	then
		return
	end
	-- Bigger bodies jump higher, so their own jump must feel the same to the town
	local ease = math.sqrt(sizeFactor(body.Scale))
	local soft, hard = WorldConfig.SoftLanding * ease, WorldConfig.HardLanding * ease
	local impact = math.clamp((peak - soft) / (hard - soft), 0, 1)
	if submersion(body) > 0.15 then
		impact *= BodyConfig.SplashShare
	end
	body.Impact = math.max(body.Impact, impact)
	body.Felt = math.max(body.Felt, impact)
end

local function feel(body: Body, dt: number, now: number)
	local at = body.Root.Position
	if at ~= at or at.Y < BodyConfig.LostBelow then
		placeAndHold(body, homeSpot(body.Player))
		return
	end
	local moved = at - body.Last
	body.Last = at
	if moved.Magnitude / dt > BodyConfig.TeleportSpeed then
		forgetMotion(body)
		return
	end

	local flat = Vector3.new(moved.X, 0, moved.Z).Magnitude / dt
	body.Speed += (flat - body.Speed) * math.min(1, dt / BodyConfig.SpeedWindow)

	local rise = body.Root.AssemblyLinearVelocity.Y
	if -rise > body.FallPeak then
		if body.FallPeak <= 0 then
			body.Apex = math.max(at.Y - moved.Y, at.Y)
		end
		body.FallPeak = -rise
	elseif body.FallPeak > 0 and -rise < body.FallPeak * 0.4 then
		land(body, now)
	end

	local settled = body.Sitting or body.Growing or math.abs(rise) < WorldConfig.StillSpeed * 2
	body.Still = if body.Speed < WorldConfig.StillSpeed and settled then body.Still + dt else 0
end

-- Walking turns into running by itself, so phones need no extra button.
local function pace(body: Body, dt: number)
	local steady = body.Speed > math.max(WorldConfig.StillSpeed, body.Humanoid.WalkSpeed * BodyConfig.RunKeepShare)
	body.Steady = if steady then body.Steady + dt else 0
	if body.Steady >= BodyConfig.RunAfterSeconds then
		body.Run = math.min(1, body.Run + dt / BodyConfig.RunRampSeconds)
	elseif not steady then
		body.Run = 0
	end
	applySpeed(body)
end

local function update(dt: number)
	local now = os.clock()
	for _, body in bodies do
		if body.Root.Parent == nil then
			-- Destroyed under us, for example by falling past the end of the world
			if body.Player.Character == body.Character or body.Player.Character == nil then
				task.defer(spawnBody, body.Player)
			end
			continue
		end
		if heroes[body.Player] then
			-- The golem rests while its player walks inside; what the hero does there shakes nothing
			body.Still += dt
			body.Speed, body.Impact, body.Felt, body.FallPeak = 0, 0, 0, 0
			body.Last = body.Root.Position
			continue
		end
		feel(body, dt, now)
		if body.Sitting then
			continue
		end
		pace(body, dt)
		local before = body.SitBefore
		if before and not trySit(body) and now > before then
			body.SitBefore = nil
			Remotes.FireClient("Notify", body.Player, "Find solid ground to sit on.", "Bad")
		end
	end
end

-- What the body feels now. Forgets the held impact.
function BodyService:Sample(player: Player): Types.Sensors
	local world = services.WorldService
	local body = bodies[player]
	local found = foundNext[player]
	foundNext[player] = nil
	if body == nil then
		return {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 0,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 0,
			Night = world:IsNight(),
			Gathering = nil,
			Friend = false,
			At = found,
		}
	end
	local hero = heroes[player]
	local at = if hero then hero.At else body.Root.Position
	local impact = body.Impact
	body.Impact = 0
	local town = services.TownService
	local state = if town then town:GetState(player.UserId) else nil
	return {
		Speed = if hero then 0 else math.clamp(body.Speed / runSpeed(body.Scale), 0, 1),
		Impact = if hero then 0 else impact,
		Rain = world:RainAt(at),
		Sun = world:SunAt(at),
		Cold = world:ColdAt(at),
		Submerged = if hero then 0 else submersion(body),
		StillSeconds = body.Still,
		Night = world:IsNight(),
		Gathering = world:GatheringAt(at),
		Wind = world:WindAt(at),
		Friend = services.BridgeService:IsOpen(player.UserId),
		At = found or world:DiscoveryAt(at),
		GatherShare = HamletRules.GatherShare(if state then state.Helped else nil, world:RegionAt(at)),
	}
end

-- For the deeds: what the body does now, as Shared/DeedRules wants it. Has its own memory of landings, so that asking
-- here takes nothing from Sample. nil without a body.
function BodyService:Feel(player: Player): DeedRules.Sample?
	local body = bodies[player]
	if body == nil or body.Root.Parent == nil or heroes[player] then
		return nil
	end
	local world = services.WorldService
	local at = body.Root.Position
	local impact = body.Felt
	body.Felt = 0
	return {
		X = at.X,
		Z = at.Z,
		Speed = math.clamp(body.Speed / runSpeed(body.Scale), 0, 1),
		Impact = impact,
		Still = body.Still,
		Sitting = body.Sitting,
		Rain = world:RainAt(at),
		Night = world:IsNight(),
		Run = body.Run,
	}
end

-- The next Sample says the body stands at this place of DiscoveryConfig, once: how a deed gives what is kept as a
-- found place, through the simulation's own way of finding.
function BodyService:Found(player: Player, id: string)
	if player.Parent == Players then
		foundNext[player] = id
	end
end

-- The runes a player has: `marks` are their ids, comma separated, for the clients to draw; `speed` is the share they
-- add to walking and running, outside fights.
function BodyService:SetRunes(player: Player, marks: string, speed: number)
	if player.Parent ~= Players or speed ~= speed then
		return
	end
	runeMarks[player] = marks
	runeSpeed[player] = math.clamp(speed, 0, 0.25)
	local body = bodies[player]
	if body then
		body.Character:SetAttribute("Runes", marks)
		applySpeed(body)
	end
	local hero = heroes[player]
	if hero then
		hero.StandIn:SetAttribute("Runes", marks)
	end
end

function BodyService:BodyPosition(host: Model): Vector3?
	local torso = host:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else nil
end

-- The player's body once it is ready to carry a town, and for how long it has been still. A fighter never counts as
-- still, so that no bridge opens in the middle of a fight.
function BodyService:GetHost(player: Player): (Model?, number)
	local body = bodies[player]
	if body == nil then
		return nil, 0
	end
	local hero = heroes[player]
	if hero then
		return hero.StandIn, body.Still -- the golem that waits outside carries the town
	end
	return body.Character, if fighting[player] then 0 else body.Still
end

-- The hero ---------------------------------------------------------------------------------------------------
-- HERO.md. The player's own body is the hero: the stone comes off, the body is held at ordinary size and wears the kit
-- of its golem kind. The golem stays in the world as a seated stand-in (World/Sleeper) that carries the tag, the town's
-- id and everything else clients and services know a golem by, so GetHost, the bridges and the weather go on with it.

local function seatOf(ground: Vector3, look: Vector3, scale: number): CFrame
	local at = ground + Vector3.new(0, BodyConfig.SitUnits * scale, 0)
	return CFrame.lookAt(at, at + look)
end

local function standIn(player: Player, seat: CFrame, scale: number): Model
	local kind = golems[player] or GolemConfig.Default
	local model = Sleeper.Build(seat, scale, kind, player.UserId, player.DisplayName)
	wearRock(model, scale, player)
	model:SetAttribute("TownId", player.UserId)
	model:SetAttribute("Runes", runeMarks[player] or "")
	CollectionService:AddTag(model, "TownHost")
	model.Parent = workspace
	return model
end

-- The body as a hero is seen: the figure from Blender, or what stands in for it until the meshes are there
local function showHero(body: Body)
	local hero = heroes[body.Player]
	local errand = if hero then hero.Errand else nil
	local kind = if errand then errand.Kind else golems[body.Player] or GolemConfig.Default
	local worn = body.Worn or HeroLook.Begin(body.Character, body.Humanoid, if errand then errand.Size else 1)
	body.Worn = worn
	local stood = standHeight(body)
	HeroLook.Wear(worn, kind)
	if body.Root.Anchored then
		-- Held where it is: the feet stay there when the legs are others. A free body finds the ground by itself.
		body.Root.CFrame += Vector3.new(0, standHeight(body) - stood, 0)
	end
	body.Character:SetAttribute("Hero", kind)
end

-- And as the body inside a golem is: not at all
local function hideHero(body: Body)
	local character = body.Character
	if body.Worn then
		HeroLook.End(body.Worn)
		body.Worn = nil
	end
	character:SetAttribute("Hero", nil)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.Transparency = 1
		end
	end
end

-- The stone or the size of a golem changed while its player is inside
function refreshHero(body: Body)
	local player = body.Player
	local hero = heroes[player]
	if hero == nil then
		return
	end
	local held = heldScales[player]
	heldScales[player] = nil
	local scale = tierScale(player)
	heldScales[player] = held
	local look = hero.Seat.LookVector
	local ground = Vector3.new(hero.Seat.Position.X, hero.Ground, hero.Seat.Position.Z)
	local before = hero.StandIn
	hero.Scale = scale
	hero.Seat = seatOf(ground, look, scale)
	hero.StandIn = standIn(player, hero.Seat, scale)
	before:Destroy()
	local torso = hero.StandIn:FindFirstChild("UpperTorso")
	hero.At = if torso and torso:IsA("BasePart") then torso.Position else hero.Seat.Position
	showHero(body)
end

function endHero(player: Player)
	local hero = heroes[player]
	if hero == nil then
		return
	end
	heroes[player] = nil
	heldScales[player] = nil
	hero.StandIn:Destroy()
	if player.Parent == Players then
		comeBack[player] = hero.Back
	end
end

function BodyService:IsHero(player: Player): boolean
	return heroes[player] ~= nil
end

-- Where a hero's body is now, nil without one
function BodyService:HeroPosition(player: Player): Vector3?
	local body = bodies[player]
	return if body and heroes[player] and body.Root.Parent then body.Root.Position else nil
end

-- Puts a hero somewhere on its stage: `frame` is the ground to stand on and the way to look. The server has no ground
-- there (each player's machine builds its own), so the body is held still until HoldHero lets it go.
function BodyService:PlaceHero(player: Player, frame: CFrame)
	local body = bodies[player]
	if body == nil or heroes[player] == nil or frame.Position ~= frame.Position then
		return
	end
	body.Root.Anchored = true
	body.Hold += 1 -- no earlier teleport lets go of it now
	endPush(body)
	local at = frame.Position + Vector3.new(0, standHeight(body) + 0.3, 0)
	body.Root.AssemblyLinearVelocity = Vector3.zero
	body.Root.AssemblyAngularVelocity = Vector3.zero
	body.Character:PivotTo(CFrame.lookAt(at, at + flatLook(frame)))
	forgetMotion(body)
end

function BodyService:HoldHero(player: Player, held: boolean)
	local body = bodies[player]
	if body and heroes[player] then
		body.Hold += 1
		body.Root.Anchored = held
	end
end

-- The player becomes the hero of their golem and stands at `start` (see PlaceHero), held. The golem sits down where it
-- stands and waits. False, and why, when that can't be now. With an `errand` it may be another hero, of another size.
function BodyService:BecomeHero(player: Player, start: CFrame, errand: Errand?): (boolean, string?)
	local body = bodies[player]
	if heroes[player] then
		return false, nil
	elseif body == nil or body.Root.Parent == nil or body.Humanoid.Health <= 0 or player.Parent ~= Players then
		return false, "Your golem is not ready yet."
	elseif fighting[player] then
		return false, "Finish your fight first."
	end
	local at = body.Root.Position
	local ground = groundUnder(at, standHeight(body) * 1.25)
	local falling = not body.Sitting and math.abs(body.Root.AssemblyLinearVelocity.Y) > WorldConfig.SoftLanding
	if ground == nil or falling then
		return false, "Find solid ground to sit on."
	end
	standUp(body)
	body.SitBefore = nil
	endPush(body)
	local scale = body.Scale
	local look = flatLook(body.Root.CFrame)
	local foot = Vector3.new(at.X, ground, at.Z)
	local seat = seatOf(foot, look, scale)
	local model = standIn(player, seat, scale)
	local torso = model:FindFirstChild("UpperTorso")
	heroes[player] = {
		StandIn = model,
		Scale = scale,
		Ground = ground,
		Seat = seat,
		Back = CFrame.lookAt(foot, foot + look),
		At = if torso and torso:IsA("BasePart") then torso.Position else seat.Position,
		Errand = errand,
	}
	-- The body is no golem now: nobody draws a town on it
	local character = body.Character
	CollectionService:RemoveTag(character, "TownHost")
	character:SetAttribute("TownId", nil)
	Golem.Undress(character)
	Golem.Hunch(character, false)
	body.Share = 1
	BodyService:HoldScale(player, if errand then errand.Size else InsideConfig.Hero.Scale, true) -- before the teleport, at once
	applySpeed(body)
	showHero(body)
	BodyService:PlaceHero(player, start)
	return true, nil
end

-- The player is the golem again, standing where it sat. True when there was a hero to end. A body that is dead or gone
-- stays as it is: the next one wakes there as the golem (dropBody).
function becomeGolem(player: Player): boolean
	local hero = heroes[player]
	if hero == nil then
		return false
	end
	local body = bodies[player]
	if body == nil or body.Root.Parent == nil or body.Humanoid.Health <= 0 then
		return true
	end
	heroes[player] = nil
	local character = body.Character
	hideHero(body)
	Golem.Hunch(character, true)
	body.Root.Anchored = true
	BodyService:HoldScale(player, nil, true) -- before the teleport, at once
	body.Share = 1
	applySpeed(body)
	dress(body)
	character:SetAttribute("TownId", player.UserId)
	character:SetAttribute("Sitting", false)
	CollectionService:AddTag(character, "TownHost")
	hero.StandIn:Destroy()
	moveDoors(body)
	-- Held until the island is there again on the player's own machine, which owns the body: it was far away, and the
	-- golem would fall through land that has not arrived. A teleport that follows (a fight) takes over.
	body.Root.Anchored = true
	place(body, hero.Back)
	body.Hold += 1
	local hold = body.Hold
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(hero.Back.Position, TravelConfig.StreamSeconds)
		end)
		if bodies[player] == body and body.Hold == hold and not body.Sitting and not heroes[player] then
			body.Root.Anchored = false
			forgetMotion(body)
		end
	end)
	return true
end

function BodyService:BecomeGolem(player: Player): boolean
	return becomeGolem(player)
end

function BodyService:Init(loaded: { [string]: any })
	services = loaded
	Players.CharacterAutoLoads = false
	PhysicsService:RegisterCollisionGroup(GIANTS)
	PhysicsService:CollisionGroupSetCollidable(GIANTS, GIANTS, false)
end

function BodyService:Start()
	Remotes.OnServerEvent("Sit", function(player: Player, sitting: unknown)
		local deep: any = services.DeepService
		if not Validate.Boolean(sitting) then
			return
		elseif sitting and deep and deep:IsDeep(player) then
			Remotes.FireClient("Notify", player, "No sitting down here! Something might sit on you.", "Bad")
			return
		end
		BodyService:SetSitting(player, sitting :: boolean)
	end)
	-- The sculpted stone is ready a little after the server's start, or after the first one asked for it
	for kind in GolemConfig.Sculpted do
		Golem.WhenSculpted(kind, function()
			for player, body in bodies do
				if (golems[player] or GolemConfig.Default) == kind then
					dress(body)
					moveDoors(body)
				end
			end
		end)
		for _, rock in { GolemMass, GolemCliffs } :: { any } do
			rock.When(kind, function()
				for player in bodies do
					if (golems[player] or GolemConfig.Default) == kind then
						showMass(player)
					end
				end
			end)
		end
	end
	-- The hero's figure as well: whoever is inside or in the mine by then changes on the spot
	Meshes.When(HeroLook.Set, function()
		for _, body in bodies do
			if heroes[body.Player] then
				showHero(body)
			end
		end
	end)
	Players.PlayerAdded:Connect(spawnBody)
	Players.PlayerRemoving:Connect(function(player: Player)
		dropBody(player)
		tiers[player] = nil
		fighting[player] = nil
		golems[player] = nil
		runeSpeed[player] = nil
		runeMarks[player] = nil
		foundNext[player] = nil
		skins[player] = nil
		masses[player] = nil
		cliffs[player] = nil
		weights[player] = nil
		heldScales[player] = nil
		comeBack[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(spawnBody, player)
	end

	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= 1 / BodyConfig.SampleRate then
			update(waited)
			waited = 0
		end
	end)
end

return BodyService
