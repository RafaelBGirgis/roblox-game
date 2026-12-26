--!strict
-- The shapes of everything in Config/DeepConfig and in the areas beside this file. Lengths are studs, for golems of
-- scale 4; everybody has that size down there. What the words do is in Sim/DeepSim.
export type VeinKind = {
	Name: string,
	Toughness: number, -- a new golem's pick takes 10 off with every blow
	Loot: { [string]: number }, -- everyone who helped gets all of it
	Pick: number, -- level of the Sharp Pick it takes
	Color: Color3, -- of what glitters in it
	Neon: boolean?,
	Size: number,
}

-- A blow that is announced before it lands. All damage in the Deep comes from these.
export type Attack = {
	Look: string, -- how it is drawn: one of the eight of `Like`, or a name that the area draws itself (Areas/*.Looks)
	-- What it does, when Look is a name of the area's own:
	-- Lunge and Charge run along a line, Spit lands on the golem, Slam around the mob, Ring runs outwards, Rocks fall
	-- around the golem, Line strikes along a line without moving the mob.
	Like: ("Lunge" | "Spit" | "Slam" | "Charge" | "Ring" | "Rocks" | "Line")?,
	Damage: number,
	Warning: number, -- seconds between the mark on the ground and the blow
	Rest: number, -- seconds the mob is open afterwards
	Range: number, -- how close it wants to be
	Radius: number, -- of the circle, or half the width of the line
	Length: number?, -- of the line
	Speed: number?, -- of a ring running outwards
	Count: number?, -- of rocks
	Fan: { Count: number, Degrees: number }?, -- several at once, this far apart; for lines, and for Spit around the mob
	Stay: { Seconds: number, Every: number, Share: number }?, -- the ground goes on hurting: a share of the damage
	Push: number, -- below 0 it pulls
	Foes: number?, -- damage to mobs who stand in it, before Level.Tough; for hazards and sites
}

-- A guardian that is hard pressed rears up, and from then on has one more attack, which it shows first.
export type Fury = { Text: string, Attack: Attack }

export type MobKind = {
	Name: string,
	Text: string, -- how to beat it
	Health: number,
	Speed: number,
	Radius: number,
	Height: number,
	Loot: { [string]: number }, -- below 1 is a chance
	Attacks: { Attack },
	Keep: number?, -- likes to stay this far away
	Pack: { number }, -- how many come at once
	Firm: boolean?, -- blows don't stop its attacks
	Hides: boolean?, -- waits among the veins (Level.Hidden)
	Boss: boolean?,
	Fury: Fury?, -- a guardian's, once, when Boss.Angry of its health is left
	Find: number?, -- which of the level's finds it leaves behind
	Color: Color3,
	Glow: Color3,
	-- Habits. All of them are optional and can be combined.
	Shield: number?, -- share of the damage that gets through from the front, unless it rests or is stunned
	Splits: { Kind: string, Count: number }?, -- into these when beaten
	Bursts: Attack?, -- where it is beaten
	Steals: { Share: number, Seconds: number }?, -- of the bag with a blow; then it runs, and is gone after so long
	Mends: { Radius: number, Share: number }?, -- of their health a second, for other mobs near it
	Burrows: number?, -- goes below the ground, where nothing hits it, while further from the golem than this
}

-- What a site does when it is used up.
export type Effect = {
	Kind: "None" | "Loot" | "Stun" | "Heal" | "Lamp" | "Calm" | "Burst" | "Wake" | "Fight" | "Bless",
	Loot: { [string]: number }?, -- Loot, Fight: for everybody who helped
	Gear: boolean?, -- Loot, Fight: they may look for the heroes' gear as well
	Waves: number?, -- Fight: so many times guards come, and all must be beaten before it opens
	Guards: { number }?, -- Fight: of them in a wave, and more for each of a hero's people
	Radius: number?, -- Stun, Heal, Lamp, Calm, Bless
	Seconds: number?, -- Stun, Lamp: no mob comes in and nothing hurts there
	Share: number?, -- Heal: of the health; Bless: how much harder they strike, for Seconds
	Steps: number?, -- Calm: of danger that are forgotten
	Attack: Attack?, -- Burst: use Foes to hurt mobs
	Kinds: { string }?, -- Wake: these come out of the ground around it
}

-- Something that stands in a level besides the veins. With Toughness it is used by striking it.
export type Site = {
	Name: string,
	Text: string, -- shown when it has been used
	-- Middle of a hall; against a wall; around the guardian; the secret room; the hall of a special room (Deep/Rooms)
	Where: "Hall" | "Wall" | "Arena" | "Nook" | "Room",
	Count: number,
	Size: number, -- how wide it is, for reaching it
	Toughness: number?, -- nil: only to look at
	Pick: number?, -- level of the Sharp Pick it takes
	Back: number?, -- seconds until it can be used again; nil: not while the level lasts
	Does: Effect,
	Find: number?, -- which of the level's finds it gives, to everybody who helped
	-- When all of them have been used, within so many seconds; then all of them come back after Back
	All: { Within: number, Text: string, Does: Effect, Find: number? }?,
}

-- Danger that belongs to the place, not to a mob.
export type Hazard = {
	Name: string,
	Notice: string?, -- told to the golem it is about
	Where: "Golem" | "Place", -- around a golem now and then, or at fixed places with their own rhythm
	Count: number, -- of places
	Every: { number }, -- seconds between two of them, from and to
	Attack: Attack,
}

-- One of three things to find on every level, kept for ever and shown in the camp.
export type Find = { Name: string, Text: string }

-- What floats in the air.
export type Air = {
	Color: Color3,
	Size: number,
	Rate: number, -- a second, on High
	Rise: number, -- studs per second; below 0 it falls
	Glow: number, -- LightEmission 0..1
}

-- What has to be done on a floor of the endless depths before its shaft opens: beat creatures, break veins, break the
-- seals, beat the guards of the coffer, or beat every guardian
export type GoalKind = "Hunt" | "Dig" | "Seals" | "Waves" | "Guardian"

export type Level = {
	Key: string, -- the name of its files in Config/Deep and client/Deep/Areas
	Name: string,
	Text: string,
	Rooms: number, -- the arena included
	Veins: { [string]: number }, -- how many of each
	Mobs: { { Kind: string, Share: number, From: number } }, -- From: danger at which they begin to come
	Hidden: number, -- lurkers among the veins
	Lurker: string?, -- the kind that hides; Lurkstone if nil
	Fierce: number, -- multiplies damage
	Tough: number, -- multiplies health
	Rock: Color3,
	Floor: Color3,
	Wall: Enum.Material?, -- SmoothPlastic if nil
	Ground: Enum.Material?, -- Slate if nil
	Glow: Color3,
	Fog: Color3,
	Ambient: Color3,
	Sight: number, -- where the dark swallows everything
	Boss: string?,
	ArenaRadius: number?, -- cells, with Boss
	Calls: string?, -- what an angry boss calls
	Hazards: { Hazard },
	Sites: { [string]: Site },
	Nook: { Toughness: number, Text: string }?, -- a secret room behind a cracked wall
	Finds: { Find }, -- three
	Reward: { Name: string, Text: string, Stat: string, Share: number }, -- for all three: more of a DeepSim.Stats
	Air: Air?,
	-- Only on floors of the endless depths (Deep/Floors)
	Area: number?, -- the level whose looks and gear it borrows
	Sets: { number }?, -- all levels whose creatures live here
	Shape: { Small: number, Large: number, Way: number, Loops: number }?, -- of its halls and ways, in cells
	Goal: { Kind: GoalKind, Need: number }?,
	Guardians: { string }?, -- all of them; Boss is the first
	BossHealth: number?, -- of each, instead of their own
	Loot: number?, -- times what is found
	Crowd: number?, -- times the creatures that come at once
	Haste: number?, -- times as fast danger rises
	Eager: number?, -- times as fast the next creatures come while none is near
}

export type Area = {
	Level: Level,
	Mobs: { [string]: MobKind },
	Veins: { [string]: VeinKind },
	Sounds: { [string]: any }?, -- SoundConfig.SoundDef, joined into SoundConfig; begin their names with the Key
}

return nil
