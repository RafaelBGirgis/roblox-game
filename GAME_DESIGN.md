# Sky Orchard — Game Design

## Pitch
Every player owns a floating sky island. Plant seeds, grow living creature-fruits called **Sprouts**,
display them on pedestals to earn coins, and protect them — because other players can glide over and
snatch any Sprout that isn't shielded. Weather events roll across the server and mutate growing Sprouts
into rarer, more valuable forms.

## Why this genre
Simulation is the largest Roblox genre by current plays (~37%) and the top earner; the most-played live
games in Nov 2026 are grow/collect sims with a light PvP "steal" layer. Our twist: weather mutations +
gliding raids between islands + timed shields. All visuals are built from Parts/primitives in code, so
no external art assets are needed.

## Core loop (30 seconds to understand)
1. Buy a seed from the Seed Stall (rotating stock, restocks every 5 min).
2. Plant it on a soil tile on your island. It grows over real time.
3. Harvest → you get a Sprout (rarity + optional mutation).
4. Place Sprouts on pedestals → each earns coins/second.
5. Spend coins on better seeds, more soil, more pedestals, shields.
6. Raid: glide to another island, grab an unshielded Sprout, carry it back to your island before you're tagged.
7. Rebirth: reset coins/island for a permanent income multiplier.

## Systems
- **Plots**: up to 8 islands arranged in a ring around a central hub (Seed Stall, Sell Booth, leaderboard).
- **Rarities**: Common, Uncommon, Rare, Epic, Legendary, Mythic (weights + income in config).
- **Mutations**: Rainy (x1.5), Frostbitten (x2), Gilded (x5), Starlit (x10, night only). Applied by WeatherService.
- **Stealing**: carrying player moves at reduced speed; owner (or anyone) touching them drops the Sprout back.
  Sprouts on shielded islands can't be grabbed. Shield = timed, with cooldown.
- **Gliding**: jump off an island edge to deploy a glider; slow descent, steerable.
- **Economy**: offline earnings capped at 2 hours. All currency server-authoritative.
- **Data**: DataStoreService with session locking + retry; autosave every 60s and on leave/BindToClose.
- **Monetization (later)**: gamepasses (2x income, extra pedestal row) and dev products (seed restock, shield).
  Never sell direct power over other players.

## Non-negotiables
- Server-authoritative everything. Clients only send intent through validated RemoteEvents (with rate limits).
- Works on mobile (touch-friendly UI, large buttons) and console.
- Original name, visuals, and content. Do not copy any existing game's names, assets, or UI.
