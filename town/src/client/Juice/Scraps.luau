--!strict
-- Confetti and coins that fly up from the lower corners of the screen. They live in front of the camera and move with it,
-- so they are seen wherever the player looks and however big the golem is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CONFIG = require(ReplicatedStorage:WaitForChild("Shared").Config.JuiceConfig).Confetti

local PartPool = require(script.Parent.Parent.Battle.PartPool)

type Scrap = {
	Part: BasePart,
	At: Vector3, -- in the camera's space
	Speed: Vector3,
	Turn: CFrame,
	Spin: Vector3,
	Size: Vector3,
	Fall: number,
	Age: number,
	Life: number,
}

local Scraps = {}

local scraps: { Scrap } = {}
local random = Random.new()

local function between(range: { number }): number
	return random:NextNumber(range[1], range[2])
end

function Scraps.Throw(count: number, gold: boolean)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local depth = CONFIG.Depth
	local high = math.tan(math.rad(camera.FieldOfView) / 2) * depth
	local view = camera.ViewportSize
	local wide = high * view.X / math.max(1, view.Y)
	for index = 1, count do
		if #scraps >= CONFIG.Most then
			return
		end
		local width = between(CONFIG.Size) * high
		local size = if gold
			then Vector3.new(width * 0.2, width * 1.3, width * 1.3)
			else Vector3.new(width, width * 0.1, width * 0.65)
		local color = if gold then CONFIG.Gold else CONFIG.Colors[(index - 1) % #CONFIG.Colors + 1]
		local part = PartPool.Take(if gold then "Cylinder" else "Block", size, color, 0, CONFIG.PoolMost)
		if part == nil then
			return
		end
		local side = if index % 2 == 0 then 1 else -1
		-- As fast as the screen is high, so that a tall phone is filled as well
		local speed = between(CONFIG.Speed) * high
		local lean = random:NextNumber(0.05, 0.75)
		table.insert(scraps, {
			Part = part,
			At = Vector3.new(side * wide * 0.96, -high * 0.95, -depth * random:NextNumber(0.9, 1.1)),
			Speed = Vector3.new(-side * math.sin(lean) * speed, math.cos(lean) * speed, 0),
			Turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
			Spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9)),
			Size = size,
			Fall = CONFIG.Fall * high,
			Age = 0,
			Life = between(CONFIG.Seconds),
		})
	end
end

function Scraps.Step(dt: number)
	local camera = workspace.CurrentCamera
	if #scraps == 0 or camera == nil then
		return
	end
	dt = math.min(dt, 0.1)
	local eye = camera.CFrame
	for index = #scraps, 1, -1 do
		local scrap = scraps[index]
		scrap.Age += dt
		local left = 1 - scrap.Age / scrap.Life
		if left <= 0 then
			PartPool.Give(scrap.Part)
			scraps[index] = scraps[#scraps]
			scraps[#scraps] = nil
			continue
		end
		scrap.Speed = scrap.Speed * math.exp(-CONFIG.Drag * dt) - Vector3.yAxis * scrap.Fall * dt
		scrap.At += scrap.Speed * dt
		scrap.Turn *= CFrame.Angles(scrap.Spin.X * dt, scrap.Spin.Y * dt, scrap.Spin.Z * dt)
		if left < 0.25 then
			scrap.Part.Size = scrap.Size * math.max(0.05, left / 0.25)
		end
		PartPool.Move(scrap.Part, eye * (scrap.Turn + scrap.At))
	end
	PartPool.Flush()
end

function Scraps.Count(): number
	return #scraps
end

return table.freeze(Scraps)
