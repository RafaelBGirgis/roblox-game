--!strict
-- Walls of a kingdom that fall, on this player's own screen: towers, gates and walls sink and lean, and smoke stands over them.
-- At the end everything is where it was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GiantsConfig = require(Shared.Config.Modes.Giants)
local Land = require(Shared.World.Land)
local RealmConfig = require(Shared.Config.RealmConfig)

export type Ruins = {
	Fall: (realm: string) -> boolean, -- whether it is new
	Step: (now: number) -> (),
	Destroy: () -> (),
}
type Piece = { Part: BasePart, From: CFrame, To: CFrame, Began: number, Done: boolean }

local SINK = GiantsConfig.Show.Sink
local FALLS = { "Tower", "TowerRoof", "Gatehouse", "Wall", "Palisade", "Banner", "Keep" } -- names begin with one of these
local LOOK_EVERY = 1 -- parts come and go with streaming

local Ruins = {}

local function doesFall(name: string): boolean
	for _, start in FALLS do
		if string.sub(name, 1, #start) == start then
			return true
		end
	end
	return false
end

function Ruins.new(parent: Instance): Ruins
	local fallen: { [string]: number } = {} -- since when; -1: not yet begun
	local pieces: { [BasePart]: Piece } = {}
	local lookedAt = -math.huge

	local function look(now: number)
		local island = workspace:FindFirstChild("Island")
		local realms = island and island:FindFirstChild("Realms")
		if realms == nil then
			return
		end
		for id, began in fallen do
			local folder = realms:FindFirstChild(id)
			for _, part in if folder then folder:GetChildren() else {} do
				if not part:IsA("BasePart") or pieces[part] or not doesFall(part.Name) then
					continue
				end
				local from = part.CFrame
				-- By its own place, so that it falls the same way for everybody
				local dice = Random.new(math.floor(from.X * 7 + from.Z * 13))
				local down = part.Size.Y * SINK.Share * dice:NextNumber(0.8, 1.2)
				local tilt = math.rad(SINK.Tilt)
				pieces[part] = {
					Part = part,
					From = from,
					To = CFrame.new(from.Position - Vector3.new(0, down, 0))
						* CFrame.Angles(dice:NextNumber(-tilt, tilt), 0, dice:NextNumber(-tilt, tilt))
						* from.Rotation,
					Began = began + dice:NextNumber(0, 0.7),
					Done = false,
				}
			end
		end
		lookedAt = now
	end

	local function smoke(id: string)
		local realm = RealmConfig.Realms[id]
		local part = Instance.new("Part")
		part.Name = "Smoke"
		part.Size = Vector3.new(60, 2, 60)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.CFrame = CFrame.new(realm.X, Land.TravelAt(realm.X, realm.Z) + 6, realm.Z)
		local plume = Instance.new("ParticleEmitter")
		plume.Texture = "rbxasset://textures/particles/smoke_main.dds"
		plume.Color = ColorSequence.new(Color3.fromRGB(132, 122, 108))
		plume.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		plume.Size = NumberSequence.new(14, 38)
		plume.Lifetime = NumberRange.new(5, 8)
		plume.Speed = NumberRange.new(8, 14)
		plume.Rate = 5
		plume.Parent = part
		part.Parent = parent
	end

	return {
		Fall = function(realm: string): boolean
			if fallen[realm] then
				return false
			end
			fallen[realm] = os.clock()
			lookedAt = -math.huge
			smoke(realm)
			return true
		end,
		Step = function(_now: number)
			local now = os.clock()
			if next(fallen) and now - lookedAt > LOOK_EVERY then
				look(now)
			end
			for part, piece in pieces do
				if piece.Done then
					continue
				end
				local share = math.clamp((now - piece.Began) / SINK.Seconds, 0, 1)
				part.CFrame = piece.From:Lerp(piece.To, share * share)
				piece.Done = share >= 1
			end
		end,
		Destroy = function()
			for part, piece in pieces do
				part.CFrame = piece.From
			end
			table.clear(pieces)
			table.clear(fallen)
		end,
	}
end

return Ruins
