--!strict
-- What the player who does one of the Red Steps' deeds sees change, on this screen only. The server built the parts
-- (server/World/Deeds/RedSteps) as they are before the deed; here they are found by name, and may be missing.
local TweenService = game:GetService("TweenService")

type Show = (folder: Folder, step: number, share: number, done: boolean) -> ()

local SLOW = TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SOFT = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

-- Where each part stood when it was first seen here, and what it was last sent to, so that nothing is tweened twice.
local bases: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local sizes: { [BasePart]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local sent: { [BasePart]: string } = setmetatable({}, { __mode = "k" }) :: any

local function find(folder: Folder, name: string): BasePart?
	local found = folder:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function baseOf(part: BasePart): CFrame
	local known: CFrame? = bases[part]
	if known then
		return known
	end
	bases[part] = part.CFrame
	sizes[part] = part.Size
	return part.CFrame
end

-- Seen or not, softly.
local function see(folder: Folder, name: string, seen: number)
	local part = find(folder, name)
	if part and math.abs(part.Transparency - (1 - seen)) > 0.01 then
		local key = `see {seen}`
		if sent[part] ~= key then
			sent[part] = key
			TweenService:Create(part, SOFT, { Transparency = 1 - seen }):Play()
		end
	end
end

-- Moved from where the server put it, softly; `key` says which pose this is.
local function glide(part: BasePart, offset: Vector3, key: string, info: TweenInfo)
	local base = baseOf(part)
	if sent[part] ~= key then
		sent[part] = key
		TweenService:Create(part, info, { CFrame = base + offset }):Play()
	end
end

local function put(part: BasePart, offset: Vector3)
	part.CFrame = baseOf(part) + offset
	sent[part] = ""
end

local function ball(radius: number, color: Color3): Part
	local made = Instance.new("Part")
	made.Shape = Enum.PartType.Ball
	made.Size = Vector3.one * radius * 2
	made.Color = color
	made.Material = Enum.Material.Slate
	made.Anchored = false
	made.Massless = true
	made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return made
end

local Carries = {}

-- Gerald: a boulder of coal for a golem 5 studs tall, as wide as its chest.
function Carries.RedStepsCoal(): Model
	local model = Instance.new("Model")
	model.Name = "RedStepsCoal"
	local core = ball(1.25, Color3.fromRGB(58, 54, 64))
	core.Parent = model
	model.PrimaryPart = core
	local lumps = {
		{ 0.75, 0.2, 0.3, 0.7, 92 },
		{ -0.7, 0.45, -0.2, 0.75, 74 },
		{ 0.1, -0.5, -0.75, 0.65, 92 },
		{ -0.2, 0.85, 0.45, 0.55, 74 },
	}
	for _, lump in lumps do
		local shade = lump[5]
		local piece = ball(lump[4], Color3.fromRGB(shade, shade - 4, shade + 12))
		piece.CFrame = core.CFrame * CFrame.new(lump[1], lump[2], lump[3])
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1 = core, piece
		joint.Parent = piece
		piece.Parent = model
	end
	return model
end

local Shows: { [string]: Show } = {}

-- A vent is shut once its step is over: the lid lies on it, the steam is gone. The one to stomp now puffs harder
-- with every landing. When all three are shut the washing hangs straight at last.
function Shows.RedStepsVents(folder: Folder, step: number, share: number, done: boolean)
	for index = 1, 3 do
		local shut = done or (step > index)
		see(folder, `LidOpen{index}`, if shut then 0 else 1)
		see(folder, `LidShut{index}`, if shut then 1 else 0)
		see(folder, `LidKnob{index}`, if shut then 1 else 0)
		for puff = 1, 3 do
			local steam = find(folder, `Steam{index}_{puff}`)
			if steam then
				local now = step == index and not done
				-- The last gasps: thinner and lower as the stomps land
				local thin = if now then share else 0
				local bob = if now then math.sin(os.clock() * 5 + puff) * 1.5 - thin * puff * 5 else 0
				steam.Transparency = if shut then 1 else math.min(1, 0.25 + puff * 0.08 + thin * 0.5)
				put(steam, Vector3.new(0, bob, 0))
			end
		end
	end
	for cloth = 1, 2 do
		see(folder, `WashBlown{cloth}`, if done then 0 else 1)
		see(folder, `WashHang{cloth}`, if done then 1 else 0)
	end
end

-- The lump leaves the heap with the golem and lies before the kiln's door while the bellows work; then it is in the
-- fire, and the kiln glows and smokes.
function Shows.RedStepsKiln(folder: Folder, step: number, share: number, done: boolean)
	see(folder, "Lump", if done or step >= 2 then 0 else 1)
	see(folder, "KilnLump", if step == 3 then 1 else 0)
	local fire = if done then 1 elseif step == 3 then 0.25 + share * 0.75 else 0
	see(folder, "Fire", fire)
	see(folder, "Glow", if done then 0.8 else 0)
	for puff = 1, 3 do
		see(
			folder,
			`Smoke{puff}`,
			if done then 0.85 - puff * 0.12 elseif step == 3 and share > puff / 4 then 0.5 else 0
		)
	end
	-- The golem's weight on the bellows: the lid sinks and comes back, the bag with it
	local top, bag = find(folder, "BellowsTop"), find(folder, "BellowsBag")
	local sink = if step == 3 and not done then 1.6 + 1.6 * math.sin(os.clock() * 4) else 0
	if top then
		glide(top, Vector3.new(0, -sink, 0), `sink {math.floor(sink * 4)}`, SOFT)
	end
	if bag then
		local base = baseOf(bag)
		local size = sizes[bag]
		local key = `sink {math.floor(sink * 4)}`
		if sent[bag] ~= key then
			sent[bag] = key
			-- An upright cylinder: its height is the X of its size
			TweenService:Create(bag, SOFT, {
				Size = Vector3.new(size.X - sink, size.Y, size.Z),
				CFrame = base + Vector3.new(0, -sink / 2, 0),
			}):Play()
		end
	end
end

-- Every flag goes up its pole when the golem came by in time; the gong rings bright when it is stomped.
function Shows.RedStepsClimb(folder: Folder, step: number, _share: number, done: boolean)
	for flag = 1, 3 do
		local cloth = find(folder, `Flag{flag}`)
		if cloth then
			local up = done or step > flag + 1
			local rise = cloth:GetAttribute("Rise")
			local high = if up and type(rise) == "number" then rise else 0
			glide(cloth, Vector3.new(0, high, 0), if up then "up" else "down", SLOW)
		end
	end
	see(folder, "GongRing", if done then 1 else 0)
	local heart = find(folder, "GongHeart")
	if heart then
		glide(heart, Vector3.new(0, if done then -0.9 else 0, 0), if done then "rung" else "still", SLOW)
	end
end

-- The golem's shadow grows as it holds still; the rakers come out one after the other and rake the pile into rows.
function Shows.RedStepsShade(folder: Folder, step: number, share: number, done: boolean)
	local much = if done then 1 elseif step == 1 then share else 0
	see(folder, "Shadow", much * 0.45)
	for row = 1, 4 do
		-- Each raker has a quarter of the time to walk out, and their row shows when they are there
		local walked = math.clamp(much * 5 - (row - 1), 0, 1)
		for _, name in { `Raker{row}`, `RakerHead{row}` } do
			local raker = find(folder, name)
			local go = if raker then raker:GetAttribute("Go") else nil
			if raker and typeof(go) == "Vector3" then
				local hop = math.abs(math.sin(walked * math.pi * 4)) * 0.6
				glide(raker, go * walked + Vector3.new(0, hop, 0), `walk {math.floor(walked * 20)}`, SOFT)
			end
		end
		see(folder, `Row{row}`, if walked >= 1 then 1 else 0)
	end
	for lump = 1, 3 do
		see(folder, `Pile{lump}`, if much * 4 >= lump + 1 then 0 else 1)
	end
end

return { Carries = Carries, Shows = Shows }
