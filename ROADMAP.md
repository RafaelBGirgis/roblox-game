# Roadmap

Each scheduled session picks the **first unchecked item**, implements it fully, checks it off, and logs
it in DEVLOG.md. Items should be small enough to finish in one session. Split items if needed.

## Milestone 1 — Foundation
- [x] Remotes module (shared): typed RemoteEvent/RemoteFunction creation on server, lookup on client, per-player rate limiting helper
- [ ] DataService: DataStore profiles with session lock, retries, autosave, BindToClose, default profile schema (coins, rebirths, inventory, plot layout)
- [ ] PlotService: build 8 floating islands procedurally around a hub; assign one to each player on join, free it on leave
- [ ] Leaderstats + coins HUD (client) synced from server
- [ ] Hub: procedurally built spawn hub with Seed Stall and Sell Booth placeholders

## Milestone 2 — Core loop
- [ ] Seeds + Rarity config (shared) with weights, grow times, income
- [ ] Seed Stall: rotating stock every 5 min, purchase via ProximityPrompt + UI
- [ ] Planting + growth on soil tiles, growth visuals (scaling primitive model), harvest
- [ ] Sprout models built from primitives per rarity (color, size, particles)
- [ ] Pedestals: place/remove Sprouts, passive coin income tick
- [ ] Sell Booth: sell Sprouts for coins
- [ ] Offline earnings (capped) on rejoin

## Milestone 3 — PvP & events
- [ ] Glider: deploy on island-edge jump, steerable slow descent
- [ ] Stealing: grab unshielded Sprout, carrying state, drop-on-tag, deliver to own island
- [ ] Shields: timed shield with cooldown, visual dome
- [ ] WeatherService: server-wide weather cycle with mutation rolls on growing Sprouts
- [ ] Day/night cycle and Starlit mutation

## Milestone 4 — Progression & polish
- [ ] Upgrades shop: more soil tiles, more pedestals, faster growth
- [ ] Rebirth system with multiplier
- [ ] Global leaderboard (OrderedDataStore)
- [ ] Mobile/console UI pass, settings, tutorial arrows for first 2 minutes
- [ ] Sound effects (Roblox library sound IDs only) and juice (tweens, particles)

## Milestone 5 — Launch prep
- [ ] Gamepasses & dev products via MarketplaceService (IDs in config, placeholders)
- [ ] Analytics events (AnalyticsService funnel: join → first plant → first harvest → first steal)
- [ ] Anti-exploit review of every remote
- [ ] Performance pass (part counts, streaming enabled, server tick costs)

## Backlog / ideas
- Trading between players
- Seasonal seeds
- Pets that auto-harvest
