# Night hordes

A mode of the war (WAR.md), against the computer. It has a battlefield of its own (WAR.md, Battlefields): the meadow before
the mine, by night. You fight as your golem, and your soldiers march out of it. Creatures climb out of the mine, cross the meadow and climb the golem for its
gemstone. Walls, towers and guards of the town hold them up; squads and the golem's stomp do the rest. Five waves, about five minutes, and at dawn it is won.

All numbers are in `Config/Modes/Hordes`.

## A night

1. The golem stands across the meadow from the mine and has 14 seconds to turn. Its troops wait inside (`Troops`) and come out when they are called. **They climb the side that faces them**, so a golem can turn its best walls to them.
2. Each wave comes out of the mine; from wave 3 on burrows break open in the north and the south too. **Squads that hold a burrow shut it** for that wave.
3. Between waves people mend what broke, towers first.
4. The last wave is led by the Old Grumblehide.
5. Creatures that stand at the gemstone for 15 seconds take it: the night is lost. Castles make it take longer, more creatures shorter.

| Creature | What it does |
| --- | --- |
| Gnawling | climbs, and runs for the gemstone by the quickest way |
| Spitcap | stays out of the towers' reach and spits at towers |
| Lurkstone | climbs, and breaks the houses nearest to it |
| Grumblehide | rams the golem: a house falls, the guards stagger |

Towers shoot at creatures on the golem, and from open decks at those on the ground. Barracks and the army of the town post guards. A stomp hurts everybody near the
golem, shakes those on it and throws climbers off.

Bigger towns meet bigger hordes. Every night won makes the next one harder, until the player leaves the server.

**Nothing is lost**: the town that breaks is a copy (`TownService:BeginBattle`). Won waves pay coins and some stone, coal and ore; a whole night gems and iron too.
Up to three players defend together; the night is lost when every gemstone is gone.

## Files

| File | What |
| --- | --- |
| `shared/Config/Modes/Hordes` | numbers, and the creatures as kinds of squads |
| `shared/Sim/War/HordesNight` | waves, holes, creatures on the ground (squads and bodies of `WarSim`) |
| `shared/Sim/War/HordesTown` | everything on one golem: climbing, ways, towers, guards, gemstone, and how that is packed for clients |
| `server/Modes/Hordes` | players, copies of towns, what clients hear, rewards |
| `client/Modes/Hordes` | creatures (`Beasts`, `Aboard`), bolts and dust (`Effects`), its parts (`Pool`) |
| `tests/war_hordes_test`, `tests/war_hordes_run` | the rules and the balance; the whole mode on the real server |

## Trying it, turning it off, removing it

- In Studio, on the server: `workspace:SetAttribute("TryMode", "Hordes")`; `""` ends it. In the game: the key **War**.
- Off: `On = false` in `Config/ModeConfig`. To remove it: delete the files above, its entry there and its line in `tests/run.py`.

**State:** moved to the battlefield by its contract. `server/Modes/Hordes` and `tests/war_hordes_run` need `run.Field` of the core, which is not built yet, so that test fails until then.
