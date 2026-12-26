--!strict
-- What shows of the caverns on a golem's body (CAVERNS.md, "Bigger on the inside"): the caverns themselves are drawn only on
-- the hero's stage, so behind the chest's doors lies a shallow dark hollow with an arch and warm light in it, shut on
-- all sides. It fills the room the chest's cave has with the caverns off (GridConfig.Caves), in body units around that
-- cave's Center. The arms, legs and the skull stay shut (CityRenderer.DoorGoal).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolemConfig = require(Shared.Config.GolemConfig)
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)

local Kit = require(script.Parent.Parent.Town.Kit)

type GridId = GridConfig.GridId

local ChestMouth = {
	Id = "Chest" :: GridId, -- the only cavern whose mouth stands open on a body
}

local STYLE = LandStyle.ChestMouth
local BLACK = Color3.new(0, 0, 0)
local GLOW = "glow"

-- From the centre of the chest's part to the space it is drawn in
function ChestMouth.Origin(): CFrame
	return CFrame.new((GridConfig.Caves[ChestMouth.Id] or GridConfig.Grids[ChestMouth.Id]).Center)
end

-- own: something of the host's own fills the hollow (attribute "OwnChest", Old Moss's cave), only the dark stays behind it
function ChestMouth.Draw(b: Kit.Sketch, golem: string?, own: boolean?)
	local cave = GridConfig.Caves[ChestMouth.Id]
	local kind = GolemConfig.Kinds[golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local wide, high = cave.Columns * GridConfig.Cell, cave.Rows * GridConfig.Cell
	local front, back, thick = STYLE.Front, STYLE.Back, STYLE.Thick
	local deep, middle = back - front, (front + back) / 2
	local dark = kind.Stone:Lerp(BLACK, STYLE.Dark)
	local stone = kind.Stone:Lerp(BLACK, STYLE.Shade)
	local plain: Kit.Options = { Level = 1, Material = kind.Material }
	local at = Kit.At
	b.Key = "back"
	b:Block(wide, high, thick, at(0, high / 2, back - thick / 2), dark, plain)
	if own then
		return
	end
	b.Key = "shell"
	b:Block(wide, thick, deep, at(0, thick / 2, middle), stone, plain)
	b:Block(wide, thick, deep, at(0, high - thick / 2, middle), dark, plain)
	for _, side in { -1, 1 } do
		b:Block(thick, high, deep, at(side * (wide - thick) / 2, high / 2, middle), dark, plain)
	end
	-- An arch deeper in, and the light that falls out of it
	local arch = STYLE.Arch
	local post = (wide - arch.Wide) / 2
	b.Key = "arch"
	for _, side in { -1, 1 } do
		b:Block(post, high, arch.Deep, at(side * (arch.Wide + post) / 2, high / 2, arch.At), stone, plain)
		b:Block(
			arch.Wide * 0.3,
			arch.Wide * 0.3,
			arch.Deep * 0.9,
			at(side * arch.Wide * 0.42, arch.High, arch.At, 0, 0, 45),
			stone,
			plain
		)
	end
	b:Block(arch.Wide, high - arch.High, arch.Deep, at(0, (high + arch.High) / 2, arch.At), stone, plain)
	b.Key = GLOW
	b:Block(
		arch.Wide,
		arch.High - thick,
		0.02,
		at(0, (arch.High + thick) / 2, back - thick - 0.01),
		kind.Glow:Lerp(STYLE.Warm, STYLE.WarmShare):Lerp(BLACK, STYLE.GlowShade),
		{ Level = 1, Tag = "Lit" }
	)
	b.Key = "path"
	b:Block(arch.Wide * 0.6, 0.02, deep - thick, at(0, thick + 0.01, middle - thick / 2), STYLE.Path, plain)
end

-- The one real light, on the glow itself; it grows with the body
function ChestMouth.Light(handle: Kit.Handle, scale: number)
	for _, item in handle.Items do
		if item.Spec.Key == GLOW .. ".1" then
			local light = item.Part:FindFirstChildOfClass("PointLight")
			if light == nil then
				local fresh = Instance.new("PointLight")
				fresh.Shadows = false
				fresh.Color = STYLE.Warm
				fresh.Brightness = STYLE.Brightness
				fresh.Parent = item.Part
				light = fresh
			end
			if light then
				light.Range = STYLE.Range * scale
			end
		end
	end
end

return table.freeze(ChestMouth)
