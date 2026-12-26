--!strict
-- What the player who does one of the Red Steps' deeds sees change, on this screen only. The server built the parts
-- (server/World/Deeds/RedSteps) as they are before the deed; here they are found by name, and may be missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Models = require(ReplicatedStorage.Shared.Models)

type Show = (folder: Folder, step: number, share: number, done: boolean) -> ()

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

local Carries = {}

-- A block of coal for a golem 5 studs tall, as wide as its chest.
function Carries.RedStepsCoal(): Model
	local model = Instance.new("Model")
	model.Name = "RedStepsCoal"
	local lump = Models.Place(model, "WorldNature", "Boulder", CFrame.new(0, -1.2, 0), 0.15, {
		Tint = Color3.fromRGB(92, 84, 96),
	})
	lump.Anchored = false
	lump.Massless = true
	model.PrimaryPart = lump
	return model
end

-- Fire from the Ember's feet, in a small stone bowl.
function Carries.RedStepsFire(): Model
	local model = Instance.new("Model")
	model.Name = "RedStepsFire"
	local bowl = Models.Place(model, "WorldRedSteps", "FireBowl", CFrame.new(0, -0.5, 0), 0.12)
	local flame = Models.Place(model, "WorldRedSteps", "Flame_glow", CFrame.new(0, 0.35, 0), 0.13, { Name = "Flame" })
	for _, part in { bowl, flame } do
		part.Anchored = false
		part.Massless = true
	end
	model.PrimaryPart = bowl
	return model
end

local Shows: { [string]: Show } = {}

-- A smoke hole is open once its step is over: the slab is gone, its pieces lie about, and smoke stands over it. The slab
-- that is stamped on sinks a little with every landing.
function Shows.RedStepsVents(folder: Folder, step: number, share: number, done: boolean)
	for index = 1, 3 do
		local open = done or step > index
		local now = step == index and not done
		see(folder, `Slab{index}`, if open then 0 else 1)
		local slab = find(folder, `Slab{index}`)
		if slab then
			local sunk = if now then math.floor(share * 4) / 4 * 1.6 else 0
			glide(slab, Vector3.new(0, -sunk, 0), `sunk {sunk}`, SOFT)
		end
		for piece = 1, 3 do
			see(folder, `Shard{index}_{piece}`, if open then 1 else 0)
			local smoke = find(folder, `Smoke{index}_{piece}`)
			if smoke then
				smoke.Transparency = if open then 0.35 + piece * 0.14 elseif now then 1 - share * 0.3 else 1
				put(smoke, Vector3.new(0, math.sin(os.clock() * 1.4 + piece) * 1.2, 0))
			end
		end
	end
end

-- The block leaves the cliff with the golem and lies before the smelter while the bellows work; then the fire stands
-- out of the stack, and it smokes.
function Shows.RedStepsKiln(folder: Folder, step: number, share: number, done: boolean)
	see(folder, "Lump", if done or step >= 2 then 0 else 1)
	see(folder, "SmelterLump", if step == 3 then 1 else 0)
	see(folder, "Fire", if done then 1 elseif step == 3 then 0.2 + share * 0.8 else 0)
	for puff = 1, 3 do
		see(
			folder,
			`Smoke{puff}`,
			if done then 0.7 - puff * 0.14 elseif step == 3 and share > puff / 4 then 0.45 else 0
		)
	end
	-- The golem's weight on the bellows: the lid sinks and comes back, the bag with it
	local top, bag = find(folder, "BellowsTop"), find(folder, "BellowsBag")
	local sink = if step == 3 and not done then 1.6 + 1.6 * math.sin(os.clock() * 4) else 0
	local key = `sink {math.floor(sink * 4)}`
	if top then
		glide(top, Vector3.new(0, -sink, 0), key, SOFT)
	end
	if bag then
		local base = baseOf(bag)
		local size = sizes[bag]
		if sent[bag] ~= key then
			sent[bag] = key
			TweenService:Create(bag, SOFT, {
				Size = Vector3.new(size.X, size.Y - sink, size.Z),
				CFrame = base + Vector3.new(0, -sink / 2, 0),
			}):Play()
		end
	end
end

-- Each bowl burns once the golem has come by with the fire; the highest catches while it stands there.
function Shows.RedStepsClimb(folder: Folder, step: number, share: number, done: boolean)
	for bowl = 1, 3 do
		local burns = if done or step > bowl + 1 then 1 elseif bowl == 3 and step == 4 then share else 0
		see(folder, `Flame{bowl}`, math.floor(burns * 5) / 5)
	end
end

-- The golem's shadow grows as it holds still, and the brickmakers come out one after the other to turn the bricks.
function Shows.RedStepsShade(folder: Folder, step: number, share: number, done: boolean)
	local much = if done then 1 elseif step == 1 then share else 0
	see(folder, "Shadow", math.floor(much * 10) / 10 * 0.4)
	for worker = 1, 4 do
		local walked = math.clamp(much * 5 - (worker - 1), 0, 1)
		local who = folder:FindFirstChild(`Worker{worker}`)
		local go = if who then who:GetAttribute("Go") else nil
		if who and typeof(go) == "Vector3" then
			for _, part in who:GetChildren() do
				if part:IsA("BasePart") then
					glide(part, go * walked, `walk {math.floor(walked * 20)}`, SOFT)
				end
			end
		end
	end
end

return { Carries = Carries, Shows = Shows }
