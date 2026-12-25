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
- Nobody dies. Who is knocked out goes home and rests (`KingdomState.Hurt`). The hero who falls wakes in the camp, as before.
- `PartyGo` (level, hero, crew, seconds) sets out; 0 seconds is leading. `DeepService:Lead` turns the player into the hero with
  `BodyService:BecomeHero(player, start, errand)`; the golem sits where it stood and `BecomeGolem` gives it back.
- Client: `Controllers/PartyController` with `Ui/PartyView`, `PartyLayout`, `PartyArt` (choosing), `client/Deep/DeepParty` (the
  figures, from the set CityPeople, plain pieces until it is there). `PartyLook` has the lazy sculptures made while one chooses.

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
  `python3 tests/run.py rooms`: the special rooms.
- `lune run tests/preview/deep.luau <folder>`, then `tests/preview/deep.mjs`: part counts and pictures.
