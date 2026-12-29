--!strict
-- Things with a beginning and an end in the mode Hordes: bolts of the towers, spit, dust, and creatures that are gone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Pool = require(script.Parent.Pool)
local Settings = require(Client.Ui.Settings)
local Hordes = require(ReplicatedStorage:WaitForChild("Shared").Config.Modes.Hordes)

type Effect = { Part: BasePart, Age: number, Seconds: number, Draw: (part: BasePart, share: number) -> () }

local Effects = {}

local list: { Effect } = {}

local function start(
	shape: Pool.Shape,
	size: Vector3,
	color: Color3,
	neon: boolean,
	seconds: number,
	draw: (part: BasePart, share: number) -> ()
)
	if #list >= Hordes.Look.Effects[Settings.Level()] then
		return
	end
	local part = Pool.Take(shape, size, color, neon)
	if part then
		table.insert(list, { Part = part, Age = 0, Seconds = seconds, Draw = draw })
	end
end

function Effects.Count(): number
	return #list
end

-- Flies from here to there, in an arc `high` studs over the straight line.
function Effects.Fly(from: Vector3, to: Vector3, color: Color3, size: Vector3, seconds: number, high: number)
	start("Block", size, color, true, seconds, function(part: BasePart, share: number)
		local function at(when: number): Vector3
			return from:Lerp(to, when) + Vector3.new(0, math.sin(when * math.pi) * high, 0)
		end
		local here, ahead = at(share), at(math.min(1.05, share + 0.05))
		if (ahead - here).Magnitude > 1e-3 then
			Pool.Move(part, CFrame.lookAt(here, ahead))
		end
	end)
end

-- A cloud that swells and thins out
function Effects.Puff(at: Vector3, size: number, color: Color3, seconds: number)
	start("Ellipsoid", Vector3.one * size * 0.4, color, false, seconds, function(part: BasePart, share: number)
		part.Size = Vector3.new(1, 0.7, 1) * size * (0.4 + 0.6 * math.sqrt(share))
		part.Transparency = 0.25 + 0.75 * share
		Pool.Move(part, CFrame.new(at + Vector3.new(0, size * 0.4 * share, 0)))
	end)
end

function Effects.Step(dt: number)
	for index = #list, 1, -1 do
		local effect = list[index]
		effect.Age += dt
		if effect.Age >= effect.Seconds then
			Pool.Give(effect.Part)
			table.remove(list, index)
		else
			effect.Draw(effect.Part, effect.Age / effect.Seconds)
		end
	end
end

function Effects.Stop()
	for _, effect in list do
		Pool.Give(effect.Part)
	end
	table.clear(list)
end

return Effects
