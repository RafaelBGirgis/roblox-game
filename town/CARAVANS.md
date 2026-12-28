# Caravan war (mode `Caravans`)

One of the six modes Rafael wanted to try (WAR.md). Two companies send war wagons along the roads to the little kingdoms and back, and
rob each other's. Wagons and golems travel on the **war map**; where a golem catches a convoy, a **raid** opens on a battlefield that
looks like that stretch of road. Nothing of it is in the overworld.

These are wagons of the war's own. The town's trade caravans (TRADE.md) go on as always, and nobody can touch them.

## On the map

1. The Blue Company has its depot on the meadow, the Red Company at the gate of Sallowmere. Players are shared out between them; a company
   without a player is led by **the Tollmaster**, so one can play alone.
2. A key for each market sends three wagons there. Two convoys of a company can be on the road at once. On the way there a wagon
   carries 40 % of its gold in goods, on the way home all of it.
3. Tap a convoy of the others: your golem cuts it off. Tap one of your own: it goes along, and the wagons walk a quarter faster. Tap the
   land: it goes there.
4. A golem that catches a convoy starts a raid. Golems within `Near` bring their soldiers, whoever is further away comes with the golem alone.
   When no player is near on either side there is no fight: the raiders get one wagon after `RaidSeconds`, which is time to come and help.
5. The first company with 1,000 gold wins, or whoever has more after six minutes of the map's clock. It stands still during a raid.

## On the field

1. The road runs through the middle from north to south. The raiders begin on their side of it, the owners on the other; two squads of guards
   walk with the wagons.
2. The wagons roll until a foe is within `Hold` of one: then it stops, and all behind it. What reaches the south end is through.
3. A broken wagon leaves its gold on the road. A side that stands beside it alone for a moment has it, owners too.
4. It is over when no wagon and no gold is left, when the raiders have nobody left who fights, or after `Raid.Seconds`.
5. Lost squads are back after a while (`Muster`), one at a time.

## Files

| | |
| --- | --- |
| `Config/Modes/Caravans` | every number |
| `Sim/War/Caravans` | the map: roads, gold, golems, and the Tollmaster's mind. Pure |
| `Sim/War/CaravansRaid` | the wagons and the gold of one raid. Pure |
| `server/Modes/Caravans` | tokens and taps, the battlefield, wagons as bodies of WarSim, words, the result |
| `client/Modes/Caravans` | keys and goals; `Wagons` draws the road, wagons and sacks |
| `tests/war_caravans_test`, `_run`, `_ui` | the rules; whole wars on the real server with pretend ground; its keys on 10 screens |

To remove it: delete these and its entry in `Config/ModeConfig`.
