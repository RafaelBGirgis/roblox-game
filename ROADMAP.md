# Roadmap

Each scheduled session picks the **first unchecked item**, implements it fully, checks it off, and logs
it in DEVLOG.md. Items should be small enough to finish in one session. Split items if needed.

## Known problems (independent review, 2026-12-16; parked while we try new games)
Found in the live code by the `roblox-reviewer` agent, each reproduced on simulated servers. Not fixed yet:
- [ ] A purchase whose receipt arrives before the player's save has loaded is turned away, on every join
      (`MonetizationService`: wait for the data instead).
- [ ] Rejoining the same server while the last save is still retrying loads the older save over the newer one.
- [ ] A player's final save is given up after about 14 seconds of failures although the server lives on.
- [ ] Leaving while a purchase is being saved can confirm it without storing it (`saveProfile` returns true too early).
- [ ] Leaving while the game loads wipes the offline earnings that were due.
- [ ] Sprouts on the four paid pedestals are stuck if the pass ends.
- [ ] Bounty coins can double if the server crashes before the next autosave.
- [ ] Hovering at one Wind Ring counts it again and again.
- [ ] Decorations carry about half their price through a rebirth.

## Milestone 1 — Foundation
- [x] Remotes module (shared): typed RemoteEvent/RemoteFunction creation on server, lookup on client, per-player rate limiting helper
- [x] DataService: DataStore profiles with session lock, retries, autosave, BindToClose, default profile schema (coins, rebirths, inventory, plot layout)
- [x] PlotService: build 8 floating islands procedurally around a hub; assign one to each player on join, free it on leave
- [x] Leaderstats + coins HUD (client) synced from server
- [x] Hub: procedurally built spawn hub with Seed Stall and Sell Booth placeholders

## Milestone 2 — Core loop
- [x] Seeds + Rarity config (shared) with weights, grow times, income
- [x] Seed Stall: rotating stock every 5 min, purchase via ProximityPrompt + UI
- [x] Planting + growth on soil tiles, growth visuals (scaling primitive model), harvest
- [x] Sprout models built from primitives per rarity (color, size, particles)
- [x] Pedestals: place/remove Sprouts, passive coin income tick
- [x] Sell Booth: sell Sprouts for coins
- [x] Offline earnings (capped) on rejoin

## Milestone 3 — PvP & events
- [x] Glider: deploy on island-edge jump, steerable slow descent
- [x] Stealing: grab unshielded Sprout, carrying state, drop-on-tag, deliver to own island
- [x] Shields: timed shield with cooldown, visual dome
- [x] WeatherService: server-wide weather cycle with mutation rolls on growing Sprouts
- [x] Day/night cycle and Starlit mutation

## Milestone 4 — Progression & polish
- [x] Upgrades shop: more soil tiles, more pedestals, faster growth
- [x] Rebirth system with multiplier
- [x] Global leaderboard (OrderedDataStore)
- [x] Mobile/console UI pass, settings, tutorial arrows for first 2 minutes
- [x] Sound effects (Roblox library sound IDs only) and juice (tweens, particles)

## Milestone 5 — Launch prep
- [x] Gamepasses & dev products via MarketplaceService (IDs in config, placeholders)
- [x] Analytics events (AnalyticsService funnel: join → first plant → first harvest → first steal)
- [x] Anti-exploit review of every remote
- [x] Performance pass (part counts, streaming enabled, server tick costs)

## Milestone 6 — Retention & polish
- [x] 2-player steal regression test (tests/StealTest, StudioTestService multiplayer)
- [x] World label readability: constant on-screen size labels, signs only on claimed islands
- [x] Daily reward streak (7-day loop)
- [x] Sprout Index: collection book with first-discovery coin bonuses
- [x] Orchard Sprite: coin upgrade that auto-harvests and replants

## Milestone 7 — Economy & social
- [x] Balance pass with a progression simulator (tests/balance_sim.py)
- [x] Player trading (atomic swaps, 2-player test)
- [x] Seasonal limited-time seeds

## Milestone 8 — Devices & daily loop
- [x] Device Simulator pass (phone / iPhone / iPad / Xbox): touch grids, 44px+ targets, console safe zone
- [x] Daily quests (3/day, rewards scale with rebirths, 1 reroll)
- [x] Juice: bobbing Sprouts, floating income popups

## Milestone 9 — Launch checks & events
- [x] Sound asset check (all 10 load in-game)
- [x] 8-player load test (tests/LoadTest.server.luau)
- [x] Comet Showers server event

## Milestone 10 — Depth & social
- [x] Merchant's Special (guaranteed Legendary/Mythic per visit)
- [x] Sprout companion (cosmetic pet from the Index)
- [x] Promo codes
- [x] Thief and comet trackers
- [x] Rebirth perks (Star Tokens)
- [x] Day / night music
- [x] Island likes
- [x] Bloom Festival (weekend event)
- [x] Grafting
- [x] Thornvine Snares
- [x] Sky Race time trial
- [x] Fastest Racers board
- [x] Feature tips
- [x] Seasonal events (4 per year)
- [x] UI rework (storybook theme, icon dock, 3D previews, custom prompts)
- [x] Bots for quiet servers
- [x] Unit tests for shared logic
- [x] Gust: fight and win Sprouts back
- [x] Farm automation upgrades (Courier, Porter, Cart)
- [x] Island decorating (18 pieces, build and edit modes)
- [x] Better pedestals (plinth, rarity display ring)
- [x] Bounties on thieves, collected with a Gust
- [x] Trade lockout after rebirth; balance tuning from BALANCE.md
- [x] Bigger Island upgrade (3 levels, kept through rebirths)

## Backlog / ideas
