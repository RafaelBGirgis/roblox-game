--!strict
-- The castle on the battlefield when it falls, on this player's own screen: towers, gates and walls sink and lean, and smoke
-- stands over them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GiantsConfig = require(Shared.Config.Modes.Giants)

export type Ruins = {
	Fall: (at: Vector3) -> boolean, -- the castle's middle; whether it is new
	Step: (now: number) -> (),
	Destroy: () -> (),
}
type Piece = { Part: BasePart, From: CFrame, To: CFrame, Began: number, Done: boolean }

local SINK = GiantsConfig.Show.Sink
local FALLS = { "Tower", "TowerRoof", "Gatehouse", "Wall", "Palisade", "Banner", "Keep" } -- names begin with one of these
local LOOK_EVERY = 1 -- parts come and go with streaming
local FIELD, CASTLE = "Battlefield", "Castle" -- where the core puts its stones: workspace.Battlefield.Castle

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
	local fallen: number? = nil -- since when
	local pieces: { [BasePart]: Piece } = {}
	local lookedAt = -math.huge

	local function look(now: number, began: number)
		local field = workspace:FindFirstChild(FIELD)
		local castle = field and field:FindFirstChild(CASTLE)
		for _, part in if castle then castle:GetDescendants() else {} do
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
		lookedAt = now
	end

	local function smoke(at: Vector3)
		local part = Instance.new("Part")
		part.Name = "Smoke"
		part.Size = Vector3.new(60, 2, 60)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.CFrame = CFrame.new(at + Vector3.new(0, 6, 0))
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
		Fall = function(at: Vector3): boolean
			if fallen then
				return false
			end
			fallen = os.clock()
			lookedAt = -math.huge
			smoke(at)
			return true
		end,
		Step = function(_now: number)
			local now = os.clock()
			if fallen and now - lookedAt > LOOK_EVERY then
				look(now, fallen)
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
			fallen = nil
		end,
	}
end

return Ruins
