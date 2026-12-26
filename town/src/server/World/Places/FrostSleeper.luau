--!strict
-- The Snowed-in One. He leans out of the mountain, chin on his folded arm, his hand held over the hollow where people live;
-- the ridge behind him is his back. The runes on him, "Rune1" and "Rune2", are dark: client/Hamlets/Frostcrown wakes them for
-- the player whose deeds let the village grow.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(script.Parent.FrostThings)

local FrostSleeper = {}

local SCALE = 0.9
local FOOT = Vector3.new(834, 13.4, -22) -- before his chest
local FRONT = Vector3.new(-0.99, 0, 0.139)
local DULL = Color3.fromRGB(108, 104, 96)

function FrostSleeper.Build(folder: Folder)
	local him = Field.Landmark(folder, "SnowedInOne")
	local base = CFrame.lookAt(FOOT, FOOT + FRONT)
	-- x to his right hand's elbow, y up, z behind him; in the studs of the models
	local function spot(x: number, y: number, z: number): CFrame
		return base * CFrame.new(Vector3.new(x, y, z) * SCALE)
	end
	local function lay(name: string, frame: CFrame, as: string)
		FrostThings.Put(him, name, frame, SCALE, { Name = as, Shadow = true })
	end
	local function rune(name: string, frame: CFrame, as: string)
		FrostThings.Put(him, name, frame, SCALE, { Name = as, Tint = DULL })
	end
	local function solid(frame: CFrame, x: number, y: number, z: number)
		FrostThings.Solid(him, frame, Vector3.new(x, y, z) * SCALE)
	end

	-- The head is turned to the village and has sunk sideways on the arm
	local head = spot(6, 100, 2) * CFrame.Angles(0, 0.46, 0) * CFrame.Angles(-0.12, 0, 0) * CFrame.Angles(0, 0, -0.157)
	lay("SleeperHead", head, "Head")
	rune("RuneBrow", head, "Rune1")
	solid(head * CFrame.new(0, 4, 0), 80, 104, 74)

	local arm = spot(0, 0, 0)
	lay("SleeperArm", arm, "Arm")
	rune("RuneArm", arm, "Rune2")
	solid(spot(24, 21, -40) * CFrame.Angles(0, -0.21, 0), 184, 46, 42)

	lay("SleeperHand", arm, "Hand")
	solid(spot(-104, 43, -64), 66, 26, 60)
	solid(spot(-172, 16, -62), 16, 40, 66)
	solid(spot(-84, 18, -98), 20, 38, 34)

	-- One shoulder shows above the snow of the ridge; the other lies under it
	local right = spot(74, 118, 38) * CFrame.Angles(0, 0.2, 0)
	lay("SleeperShoulder", right, "Shoulder")
	solid(right, 80, 60, 70)

	-- Old blue ice hangs from the crook of his arm
	FrostThings.Put(him, "Icefall", spot(62, 2, -52), 0.62, { Shadow = true })
end

return table.freeze(FrostSleeper)
