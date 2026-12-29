# The Deep: how it works and how it is joined

The mine under the island, planned in KINGDOM.md. It is joined with the kingdom.

- `Config/DeepConfig` the shared rules, mobs and veins; `Config/PowerConfig` strength.
- One file per area (Camp, Mossy, Amber, Glowcap, Violet, Ember): its numbers in `Config/Deep/<Area>`, its looks in
  `client/Deep/Areas/<Area>`. `Config/Deep/DeepTypes` lists what an area can be made of.
- `Sim/DeepMap` makes the ways of a level (new ones every day). `Sim/DeepSim` is all the rules, pure Luau.
- `DeepPlace` where levels are in the world, the shape of `DeepState`, and the packing of mob positions.
- `Services/DeepService` runs it. A level is shared by everybody on it; loot goes in full to each who helped.
- `Controllers/DeepController`, `client/Deep/*` (drawing), `Ui/DeepView`, `World/DeepDoor` (the stair on the meadow).

## Parties

Nobody goes down alone, and the golem does not go at all: a hero leads 2 to 12 settlers and soldiers of the town. The player
leads them, or sends them off for 15 minutes to 8 hours. Numbers: `Config/PartyConfig`.

- `Sim/Parties` (on KingdomState): who can go, how ready they are for a level, what a party sent alone brings, hero levels, who
  rests. A party is one of `KingdomState.Expeditions` with `Place` "Mine", `Level`, `Hero` and `Crew`; `Led` while its player is
  with it. A led party is not saved: whoever leaves the game has their people home.
- `Sim/DeepCrew`: how those people walk, fight and dig on a level. `DeepSim` has the blows, the hero's rune (`DeepSim.Skill`) and what
  the hero learns (`Miner.Learned`).
- Nobody dies. Who is knocked out goes home and rests (`KingdomState.Hurt`). Soldiers who are in the mine or resting don't fight on Battle Isle
  (`Parties.ArmyAtHome`). The hero who falls wakes in the camp, as before.
- `PartyGo` (level, hero, crew, seconds) sets out; 0 seconds is leading. `DeepService:Lead` turns the player into the hero with
  `BodyService:BecomeHero(player, start, errand)`; the golem sits where it stood and `BecomeGolem` gives it back.
- Client: `Controllers/PartyController` with `Ui/PartyView`, `PartyLayout`, `PartyArt` (choosing), `client/Deep/DeepParty` (the
  figures, from the set CityPeople, plain pieces until it is there). `PartyLook` has the lazy sculptures made while one chooses.

## How a fight feels

Numbers for the eye and ear only: `Config/Deep/Feel`. Nothing in it decides who wins.

- `client/Deep/DeepCamera` is the mine's own camera, on top of Roblox's, which it only asks how far the player turned it. It never
  comes closer because of a wall: `DeepCut` makes what stands between it and the hero see-through. It leans towards a fight and
  shows a guardian that wakes, rages or falls.
- `DeepCamera.Fit` steps back and looks higher until the heads of all guardians near are below the bars at the top
  (`Feel.Camera.Fit`), on phones too, and keeps the hero on the screen. `DeepView.Covered` says how much the bars cover.
- Each guardian that is awake has its own bar, two side by side. When one wakes or rages, a slim sign says so above the bars
  (`DeepView.Wake`), never below them, where its head is. While the hero is in the mine, `CameraController.SetAway(true)`
  keeps the golem's camera from learning the zoom of the mine.
- Blows come in threes, the third is the big one (`Inside/HeroPose.Strike`; event `Big`). A hit flashes, throws the creature back
  on the screen and stops both for a moment. The five runes look different: `DeepRunes`. Small flying things: `DeepBits`.
- Warnings on the ground have a dark bed and a bright edge, to be seen on any ground, and flare up just before the blow.
- A guardian below `Boss.Angry` rages once (`Mob.Furious`, event "Fury") and strikes the attack of its `Fury` first.
- The party walks in files beside the hero (`PartyConfig.Files`) and stands round a creature (`PartyConfig.Round`), so that hero
  and creature stay in sight.
- Heroes glow from level 10, more from 20, and with a piece in every slot as well they are legends (`Gear.Rank`, attributes
  `HeroRank` and `HeroKind` on the character, drawn by `DeepLegend`).

## Gear

Fifteen pieces, one of each: a weapon, an armour and a rune stone from every level (`Config/GearConfig`, `Sim/Gear`).

- The guardian leaves the weapon or the armour, the one found less often first; the secret room keeps the rune stone. Both leave
  something the first time in a day of the mine, the guardian again with a chance of `Again`. `KingdomState.Spoils` remembers it.
- `KingdomState.Gear` counts how often a piece was found. Its grade follows from that (`Grades`), so there is nothing to sort or
  throw away. `KingdomState.Worn`: who wears what. One hero at a time, and not while that hero is in the mine.
- Everything a hero gives, their own gift and what they wear, is `Gear.GiftOf`. `DeepSim.Party.Gift` carries it into a level.
- `DeepSim` only says that somebody may look (event "Spoils"). `DeepService` asks `TownService:FindGear` and tells the client
  (event "Gear"). A hero with an empty hand puts it on at once. A party sent alone finds no gear.
- `WearGear` (hero, piece) puts on or takes off. The page is the second one of `Ui/PartyView`; pictures in `Ui/GearArt`.

## Special rooms

Every level has two of three, others each day (`Config/Deep/Rooms`), each in the middle of a hall and facing the lift:

- Guarded coffer: breaking its seal calls two waves of guards, more of them for a larger party. It opens when all are beaten.
  Left alone, the guards go and it closes again (`DeepSim`, `Fights`).
- Trapped coffer: six plates around it strike one after the other, all the way round, until it is open.
- Old rune stone: everybody near strikes 30% harder for three minutes (effect "Bless"). It wakes again after seven.
- A coffer holds goods, and the first one of the day on a level a weapon or an armour (`Gear.Find`, source "Room").

They are sites like all others: `DeepConfig` adds them to every level's `Sites`, and `RunePlate` to its `Hazards`; `DeepMap` places
them before anything else. How they look: `client/Deep/Areas/Rooms`, sculpted in `art/deep/rooms.py`.

## Endless depths

Below level 5 lie floors without an end, for a hero who leads a party. `DeepConfig.Levels[n]` makes floor n when somebody asks
for it; `#DeepConfig.Levels` stays 5, so saved bits and lists keep their places. All numbers: `Config/Deep/Endless`.

- `Config/Deep/Floors` mixes a floor from its number alone, the same on server and client: an area, a colour over it, a shape of
  its ways, a twist (thick dark, a falling roof, creatures of every area...) and a goal. Neighbours never share a goal.
- The goal opens the shaft (`DeepSim.IsGoalDone`): beat so many creatures, dig so many veins, break the rune seals, hold a coffer
  against waves, or beat the guardian. `State.Goal` tells the clients. Might does not open a shaft here.
- Every fifth floor (10, 15, 20...) is a landmark: two guardians. Whoever goes below one may start behind it from then on
  (`Sim/Endless.MayStart`) and gets a lasting mark, 3% health and force in the mine (`Gear.GiftOf`).
- Creatures get 11% tougher and hit 7% harder with every floor. Loot grows by 6% a floor, up to three times as much.
- The record is `Totals.Depth`, the deepest floor reached. Nobody can be sent there alone: `Parties` refuses it.
- `DeepService` lays the ground of a floor when somebody comes, and makes the floor new ten seconds after the last one left.
  The ground goes a minute after anybody was close.
- The first five floors show all five goals. Hunts send the next creatures sooner while none is near (`Eager`).
- A creature of any area can stand on a floor, so ask `DeepAreas.PoseOf(kind)`, never the area of the level.
- Level 5 has a shaft too. Only its own guardian opens it.

## What a level is made of

- Mobs with habits: Shield, Splits, Bursts, Steals, Mends, Burrows. One guardian (`Boss`) waits in the arena.
- Hazards strike at a golem or at fixed places. `Attack.Stay` leaves a pool; pools that overlap hurt like one.
- Sites are landmarks to strike (Loot, Stun, Heal, Lamp, Calm, Burst, Wake) or only to look at. A site with `All` does more
  once every one of its kind has been struck. Mobs do not enter a lamp's light; one caught in it walks out.
- The Nook is a secret room behind a wall that breaks.
- The shaft down is barred until the guardian of the level has fallen once (its find tells) or the golem has enough might, Thick Skin
  and Heavy Fists together (`DeepConfig.GateMight`, `DeepSim.IsGateOpen`). `Totals.Deepest` from before still counts.
- Three finds per level, saved as bits in `Totals.Finds` and shown on the camp's shelf. All three of a level give its
  `Reward`, a lasting bonus that counts only in the Deep.

## How it is joined

- Goods, strength and counts are TownService's: `Deposit`, `GetPower`, `BuyPower`, `CountDeep` (saved in `Totals`: Mined,
  MobsBeaten, Deepest) and `GetDeepest`. BuyPower is only answered in the camp, where the anvil is.
- While `DeepService:IsDeep(player)` the town feels no sun, rain, cold or water, and the golem sits and waits. Building, sitting
  and Battle Isle are refused with a message, and going down is refused while fighting or sitting.
- `ProfileService.BeforeClose` brings the golem home and banks the bag before the last save.
- `TownStore.IsFighting` is also true below, so the island's screens hide.
- One price for a power's next step: `Shared/PowerPrice`, used by `DeepSim.PowerCost` and `KingdomSim.PowerCost`.
- The goals FirstDeep, FirstHaul, FirstPower and SecondLevel (KingdomRequestConfig) lead a player down.

## Trying and testing

- `python3 tests/deep_play.py YouAreTheTown-deep.rbxl` builds a place to play it in.
- `python3 tests/run.py deep`: the rules, and simulated players on every level with what they bring home a minute.
- `lune run tests/deep_run.luau`: a whole visit with the real service, controller and drawing.
- `lune run tests/deep_layout.luau`: the screens at eight sizes. `lune run tests/party_ui.luau`: the sheet for a party at ten.
- `python3 tests/run.py party`: who can go, and what comes of it. `python3 tests/run.py gear`: the heroes' gear.
  `python3 tests/run.py rooms`: the special rooms. `python3 tests/run.py endless`: the floors below level 5, and how deep
  simulated heroes get.
- `lune run tests/preview/deep.luau <folder>`, then `tests/preview/deep.mjs`: part counts and pictures.
  `FLOORS=6,7,10` in front draws those floors only.
