# Dev Log

Newest entries at the top. Each session adds: date (UTC), what was built, files touched, how to test
in Studio, known issues, and what's next.

## 2026-11-27 — Launch setup (private)
- **Published** as a private experience, universe `10779279585`, place `113042514065386`, name and
  description set, genre Simulation / Tycoon, server size 8, VR off, voice chat off. Details and the
  remaining owner steps are in `LAUNCH.md`.
- **Saving verified** end to end on the published place (coins restored after rejoin, a promo code
  refused the second time). **Both leaderboards verified** from their OrderedDataStores.
- **Store live**: 2 game passes and 2 developer products created on the Creator Dashboard, on sale, with
  original icons; IDs in `MonetizationConfig.luau`. `MonetizationService:ProcessReceipt` added so
  `tests/ReceiptTest.server.luau` can feed simulated receipts (9/9).
- **Store page art**: original vector icon and 1920x1080 thumbnail in `assets/store/` (SVG sources,
  rendered with `sips`). The icon cleared moderation.
- How it was done without screen access: Studio menus through System Events; Studio's Experience
  Settings by measured clicks with a read-back after every Save; the Creator Dashboard in Safari through
  accessibility (its pages expose named fields and buttons; native file pickers take Cmd+Shift+G).
- Left for the owner: the content ratings questionnaire, switching to Public, and seeing Roblox's own
  purchase prompt once.

## 2026-11-26 — Bigger Island upgrade
- New upgrade **Bigger Island** (`UpgradeConfig` "Land", 25K / 120K / 500K): each level widens the island
  by `DecorConfig.LandStudsPerLevel` (5 studs; radius 38 -> 43 / 48 / 53) with a grass terrace, rock
  underside and marker stones (`PlotService.setLand`, rebuilt on assign / release / purchase), and adds
  `LandPiecesPerLevel` (20) to the decoration limit (60 -> 120). It is the one upgrade a rebirth keeps,
  because decorations are kept and stand on it. Two maxed neighbours stay 16 studs apart.
- `DecorConfig.CanPlace(x, z, land)`, `MaxRadiusFor`, `MaxPiecesFor`; the island model's `Land` attribute
  tells the client. `PlotService:IsOnPlot` and the shield dome use the plot's own radius.
- Soil, pedestals, the updraft pad and the spawn stay where they are. Bots don't buy it.
- Verified in Studio: three purchases 76 -> 86 / 96 / 106 studs across, a fourth refused; a piece at
  40 studs refused before and accepted after; one at 52 refused. StealTest 29/29, unit 93/93.
  Not checked: a visitor standing on the terrace when the owner leaves (it is removed; the void rescue
  should catch them), and the look of two maxed neighbours side by side.

## 2026-11-26 — Trade lockout after rebirth
- `GameConfig.TradeLockoutAfterRebirthSeconds = 600`: neither side of a trade may have been reborn in the
  last 10 minutes (`ProfileData.LastRebirthAt`, checked on invite and on accept, with a message saying
  how long is left). Stops Sprouts being parked with a friend across the reset and handed straight back.
- The hung local test server was force-closed; multiplayer tests run again.
  TradeTest 18/18 (2 new lockout checks), LikeTest 8/8, StealTest 29/29, unit 93/93.

## 2026-11-26 — Balance tuning applied
- Applied the three ranked changes from `tests/BALANCE.md` on the owner's "just do everything":
  `StarlitChancePerRoll` 0.012 -> 0.004, `IndexBonusMultiplier` 1 -> 0.25 (minimum 1 coin),
  `FestivalMutationMultiplier` 2 -> 1.5. Simulated rebirth times with all three: 25.9 / 55.4 / 85.1 min
  on the worst stack, 32.5 / 68.6 / 101.4 on an ordinary day (was 23.6 / 55.0 / 84.1). Not replayed by
  hand. To undo, restore those three values.
- Bounty collection seen in live play: Gusting a wanted bot moved 97 coins (50 -> 147) and cleared the tag.
  Note: you can't Gust during your own 90 s join shield.

## 2026-11-26 — Decorating on touch
- Checked build mode on a simulated Galaxy A16 (685x338). Two problems fixed: aiming with the screen
  centre hid the ghost behind the player's own character, and the Gust button showed through the toolbar.
- Touch now aims by tapping: a tap on the island moves the ghost there (it starts
  `DecorConfig.TouchAheadStuds` ahead of the character); in Edit, tapping a piece picks it up. Place,
  Remove and the other toolbar buttons are unchanged. `SetMenusVisible` also hides Gust.
- Verified with simulated taps (a Studio-only test hook calling the tap handler): place, tap-to-pick-up,
  move and put down. The Studio tools can't send real touch events, so `TouchTap` itself is unproven
  until tried on a device.
- Multiplayer tests blocked: a leftover local test-server window keeps `ExecuteMultiplayerTestAsync`
  reporting "a previous one is still in progress". TradeTest and LikeTest still owed.

## 2026-11-26 — Bounties
- **BountyService**: each delivered steal adds half the Sprout's sell value (min 100, max 50K) to the
  thief's bounty, shown as a red WANTED tag above them and in their own status line. It fades 10% a
  minute and lasts for the server session. Landing a Gust on a wanted gardener collects it from the
  thief's own coins (moved, never created). `StealService.Delivered` signal added. Achievement: Bounty
  Hunter (5 bounties). Tuning in `GameConfig` (`Bounty*`).
- Load test with decor and the new pedestals: 8 players, 12,138 parts, heartbeat avg 16.7 ms (61 fps),
  42 KB/s total send.
- StealTest 29/29 (4 new bounty checks), unit 93/93. TradeTest hung when a second Studio window opened
  the place mid-run; not rerun yet. Not seen by eye: the WANTED tag, a bot being collected from.

## 2026-11-26 — Better pedestals
- **Plinth** (`Decor.PedestalTrim`): two-step base, six flutes around the marble shaft, gold band and a
  wider capital under the display plate (11 extra parts per pedestal, none collide or block clicks).
- **Display ring** (`PedestalService` render): a neon ring under the Sprout in its rarity colour, or its
  mutation colour. Rarer = brighter; Epic and up or any mutation add a light; Legendary and up or any
  mutation add sparkles. Red while the Sprout is being stolen; a faint ring on an empty unlocked pedestal;
  hidden on locked ones (which stay ghosted).
- Verified in Studio on bot islands seeded with Common to Mythic and mutated Sprouts; StealTest 25/25.
  Not measured: the frame-rate effect of the extra parts (about 2,000 more on a 12-island server).

## 2026-11-26 — Island decorating
- **Decorate** (`DecorService`, `DecorController`, `DecorConfig`, `Shared.DecorModels`): 18 pieces built from
  Parts (rock, stepping stones, mushrooms, flower bed, fence, hay bale, signpost, lantern, bench, topiary,
  scarecrow, bird bath, banner, arch, crystal, fountain, windmill, gazebo; 150 to 60K coins each).
  Up to 60 per island, saved in `ProfileData.Decor` (island-local X/Z, rotation, scale, palette colour)
  and kept through rebirths.
- **Build mode**: the Decor dock button opens the catalogue (3D previews). Place starts a ghost that
  follows the pointer (screen centre on touch), green where it can go and red where it can't; the toolbar
  turns (R), resizes, paints (10 colours) and places it, and you keep placing until Done. **Edit** lets
  you click any placed piece to pick it up, then move, change or remove it (50% refund). The dock and
  action buttons hide while building.
- Rules (`DecorConfig.CanPlace`, shared by client and server): within 34 studs of the centre and off the
  soil garden, the pedestal rows, the spawn pad, the updraft pad and the like post. The server validates
  every value: ownership, position, rotation snapped to 15 degrees, scale clamped to the piece's range.
  Pieces don't collide, so they can't trap players or block bots.
- `UI.ModelPreview` generalises the Sprout preview for any model (`UI.Row` `Preview` prop).
- Bots start with 6 random decorations. Achievement: Landscaper (10 pieces).
- Verified in Studio: 18 pieces placed through the server; 5 invalid placements refused; update clamps and
  snaps; invalid move refused; remove refunds half; and by hand: click-to-place, pick up, Turn / Paint /
  Size, put down. StealTest 25/25, unit tests 93/93.
- Testing note: the Studio mouse tool's coordinates are GUI space (no top-bar inset).

## 2026-11-26 — Gust (fighting) and farm automation
- **Research** (web): the usual Roblox melee pattern is client-detected hits verified on the server with
  a distance check and a slightly lenient server cooldown; characters are simulated by their own client,
  so knockback is applied on the victim's client; a one-off velocity change is cancelled by the Humanoid,
  so a short sustained push (LinearVelocity) is used. Similar games break a steal with a weapon hit.
- **Gust** (`CombatService`, `CombatController`, `Shared.Util.Knockback`): a wind burst on Q / R2 / the
  Gust button, 1.4 s cooldown, 12-stud cone in front of your character. No damage: targets are pushed
  ~16 studs, winded for 1.2 s (no Gust, no stealing, glider closed) and immune for 0.8 s. The server
  decides hits from its own positions. Hitting a carrier calls `StealService:Intercept`: the owner gets the
  Sprout straight back; anyone else snatches it and becomes the carrier. Safe: the hub, players under
  their join shield, owners on their own shielded island. Bots gust thieves they are guarding against.
  Achievements: Gale Force, Guardian, Skyjacker. Tip shown when someone carries your Sprout.
- **Farm automation** (`AutomationService`, three one-time upgrades): Seed Courier 40K (buys the seed the
  Sprite needs, Rare or lower, +25%), Pedestal Porter 90K (fills free pedestals and swaps in better
  Sprouts), Market Cart 200K (sells spare plain Sprouts once every pedestal is filled; keeps mutated).
- Verified: StealTest 25/25 (7 new Gust checks), LikeTest 8/8, TradeTest 16/16, unit tests 93/93. Live in
  Studio: a hands-off farm ran itself for 100 s; a real knockback moved the player 15.9 studs; a Gust on
  a bot thief snatched its Sprout. Not exercised live: a bot gusting a player (it tagged by touch first).

## 2026-11-26 — Bots, independent review, unit tests, balance report
- **Bots** (`BotService`, `src/server/Util/BotPlayer.luau`, `BotConfig`): computer-controlled gardeners
  fill quiet servers. While at least one real player is online they top the server up to
  `TargetPopulation` (4, at most 3 bots), keep 2 islands free for joiners, and leave as players arrive.
  - A bot is a stand-in player object with an in-memory profile (`DataService:AddBot`, never saved) and a
    real character built from parts (gardener with a straw hat, "Bot <name>" tag). It goes through the same
    service calls as a player: `FarmService:Plant/Harvest`, `PedestalService:Place`,
    `StealService:TryStart`.
  - It farms, upgrades and sells; chases and tags a thief carrying its Sprout; and every few minutes
    glides to another island to steal one, flying home slowly so the owner can tag it. Islands with fewer
    than 2 placed Sprouts and shielded islands are never raided; one island is raided at most every 6 min.
  - Guards for the stand-in: `Remotes.FireClient`, `FunnelService`, `StateService`, leaderboard store
    writes and join shields skip non-Instance players. Bots show on a server's local boards only.
  - Verified in Studio: 3 bots join a solo server and farm; stealing from a bot gets you tagged; a bot raid
    shows the visitor alert, the steal alert and the tracker arrow; tagging it returns the Sprout; letting
    it go delivers. StealTest 18/18, LikeTest 8/8, TradeTest 16/16 with bots in the server.
- **Independent review** (agent): no duplication or coin exploits. Fixed: Soil upgrade sold past the cap
  with Green Start; Green Start not unlocking its tile until a refresh; snares burnable on an empty
  pedestal; Haggler x3 selling plain Sprouts above seed price (now +8%/level); root not zeroing
  JumpPower; paid restock resetting the Merchant's Special limit.
- **Unit tests** (agent): `python3 tests/unit/run.py` runs 93 tests of the pure shared logic (Economy,
  Format, Validate, PerkConfig, config consistency) under the `luau` CLI against the real source files.
  They found three floating-point floor bugs (sell price, grow seconds, number formatting) - fixed.
- **Balance** (agent): `tests/balance_sim.py` now models mutations, events, daily sources, one-time
  rewards, perks and grafting; findings and recommended tuning are in `tests/BALANCE.md` (not applied).
- Test harness: a ProximityPrompt can only be held while it is on screen. The test clients now point
  their camera at the prompt first; without that, the steal test failed whenever island order changed.

## 2026-11-26 — UI rework, part 3: previews, prompts, guide
- **3D Sprout previews**: rows for seeds and Sprouts (shop, bag, sell, plant, place, Index, trade) show the
  real model in a `ViewportFrame` on a pale rarity tile (`UI.Row` `Sprout` prop, `UI.SproutPreview`).
  One template per seed + mutation is cached and cloned. Undiscovered Index entries show a silhouette.
- **Custom prompts** (`PromptUiController`): every ProximityPrompt is `Style = Custom` and drawn as a
  cream card in the HUD layer, kept over its part each frame: key cap (key, gamepad button or tap hint),
  action + object text, a fill while held, and it is clickable / tappable. Several prompts on one part
  stack (Place Sprout + Set Snare). Verified with a real E press and a mouse click.
- **How to play**: a 12-row guide to every system, opened from Settings.
- Coin card bounces on a lump gain (not on income ticks; off with Reduce Motion). Toast outlines now fade
  with the toast.
- Checked the trade panel visually with the two-player test's UI mode. StealTest 18/18, LikeTest 8/8,
  TradeTest 16/16 after these changes.
- Gotchas: `AlwaysOnTop` BillboardGuis don't show in Studio captures (use the HUD layer);
  a ViewportFrame needs its own Camera and ignores particles/lights.

## 2026-11-26 — UI rework, part 2
- **Top banner stack**: status, carry warning, race timer, glide hint and tutorial hint now live in one
  column under the coin card (`HudController:GetTopStack()`, LayoutOrder 1-5), so they can't overlap. The
  glide hint and race timer used to collide during a race. All five are restyled to the new theme.
- **Progress bars** on quest and locked-achievement rows (`UI.Row` `Progress` prop).
- **Panel fitting**: the panel stays below the coin card on any screen tall enough (desktop, console,
  tablet); phones use the full height.
- Checked every panel on desktop, plus iPad Pro and Xbox with the layout checker (0 issues each; console
  HUD is inset 5% for TV overscan). StealTest 18/18, LikeTest 8/8.

## 2026-11-26 — UI rework ("storybook" theme)
- **Theme** (`src/client/UI.luau`): cream cards with dark ink text and outlines instead of dark navy
  panels. New tokens: `Ink`, `Line`, `Heading` (section titles on cream), `OnColor` (text on coloured
  buttons), `Purple`, `Pink`. `Theme.Text` is now dark - use `OnColor` on coloured backgrounds.
- **Buttons**: chunky blocks with a darker bottom lip (a `UIGradient`, so it follows colour changes),
  outlined white text, and a press bounce. New `UI.IconButton` (emoji + caption + optional badge).
  Icons are emoji, so there are still no image assets.
- **HUD**: coin card and status pill at the top; the menu is an icon dock at the bottom centre on
  desktop/console and a 4-wide icon grid on touch (ends at y=128 on a Galaxy A16, was 186); Daily has a
  red badge when something is claimable; the Bloom Shield button shows a charge bar; Home / Hub are icon
  buttons. Toasts sit just above the dock.
- **Panels**: coloured header band with an icon per panel, white row cards with glossy colour tiles, a
  pop-in animation (skipped with Reduce Motion), and the dock outlines the open panel. On desktop the panel
  stays between the coin card and the dock so coins are visible while shopping.
- Checked: desktop and Galaxy A16 (0 off-screen or small-target issues), TradeTest 16/16, no client errors.
- Gotcha: "✕" isn't in FredokaOne (renders blank) - plain "X" is used for close.

## 2026-11-26 — Visitor alerts, quests for new activities, review fixes
- **Visitor alerts** (`VisitorService`): an owner who is away is told when someone lands on their island
  (60 s cooldown per visitor, only started by an alert that was actually sent). LikeTest 8/8.
- **Quests**: Finish the Sky Race (x1, x3), graft a Sprout, glide through 10 Wind Rings.
- **Sky Race**: rising-pitch chime per ring; a finished run faster than course length / 80 studs/s is not
  recorded (a steady 88 studs/s run is cancelled); the per-ring cap is now a loose 110 for teleports only.
- **Review fixes**: rebirth clears armed snares (they would sit on re-locked pedestals and use up the cap);
  leaderboards only write values that changed.
- **Settings**: Invite friends button. HUD status rotates one item at a time on small screens.
- Test note: a movement test loop built on `task.wait(0.05)` runs ~30% slow - drive speed tests from
  elapsed time on Heartbeat.

## 2026-11-26 — Race board, hardening, tips, seasonal events
- **Fastest Racers board** under the Sky Race sign. `LeaderboardService` now runs any number of boards
  (ascending or descending, OrderedDataStore per board, local fallback, "no entries yet" placeholder);
  race times are stored as whole centiseconds.
- **Hardening**: the race checks average horizontal speed between checkpoints (`RaceMaxSpeed` 90; the
  fastest legit glide is ~76, updrafts are vertical) - a teleport run is cancelled. Snares can only be
  armed on unlocked pedestals, and PedestalService hides the prompt elsewhere. StealTest 18/18.
- **Tips** for grafting, snares, the Sky Race, likes, the festival and unspent Star Tokens.
- **Seasonal events** (`SeasonConfig`): Harvest Winds (Nov, Rainy x1.5, falling leaves), Frostfall
  (Dec 1-Jan 7, Frostbitten x1.5, snow), Blossom Breeze (spring, Gilded x1.5, petals) and Sunburst Summer
  (Starlit x1.5, sun motes). Each follows its featured seasonal seed's window; the server publishes
  `workspace.SeasonEvent`, announces it, and boosts the mutation; the HUD shows it; `SeasonController`
  draws the particles (fewer with Reduce Motion).

## 2026-11-26 — Thornvine Snares, Sky Race
- **Thornvine Snares**: owners hold R on a pedestal ("Set Snare (2.5K)") to arm a one-shot trap (max 4,
  saved in `ProfileData.Snares`). The next steal attempt there fails, the thief is rooted for 2.5 s, and the
  owner is told. Only the owner's client draws the thorns (`SnareController`). StealTest now 18/18.
- **Sky Race**: a gold 14-ring course arcing 270 degrees around the hub, starting from a post at 195 degrees
  (clear of other E prompts). `RaceService` checks ring passes from the server-side position (no client
  checkpoint remote, minimum time per ring), saves best times, pays 750 coins for the first finish each UTC
  day, and tracks the "Sky Racer" achievement. HUD timer + highlighted next ring (`RaceController`).
- Course tuning came from a server-side glide simulation using the real glider numbers (34 studs/s, x1.8
  ring boost, 6 studs/s sink, limited turn rate): drop per ring 2.2, ring 1 angled toward the start post,
  first two rings 2 studs wider. The simulated pilot finishes in ~6 s of gliding.
- Gotchas: client-side anchoring/moving a character doesn't reach the server (drive test movement from the
  server); with several E prompts in range Roblox shows only one, so keep new E prompts clear of others.

## 2026-11-26 — Island likes, Bloom Festival, grafting
- **Island likes**: a heart post on every island (beside the spawn path, `LIKE_POST`). Visitors like an island
  once per UTC day; the owner gets `LikeRewardCoins` for the first `LikeRewardsPerDay` likes, the sign shows
  "♥ n", and "Well Liked" (25) unlocks the *Island Star* title. `tests/LikeTest.server.luau` 6/6 (uses the
  new generic `HoldPrompt` action in `tests/TestClient.client.luau`).
- **Bloom Festival**: weekends (UTC, `WeatherConfig.FestivalWeekdays`) double every mutation roll; HUD status
  line, start announcement, and client-only hub bunting + falling petals (`FestivalController`).
  `FestivalForce = true` turns it on for testing.
- **Grafting**: Bag rows with 3+ plain Sprouts of a seed get a *Graft* button; 3 become 1 Sprout with a
  random mutation (Rainy 70 / Frostbitten 22 / Gilded 7 / Starlit 1, expected ~1.9x of one, below the 3x
  sell value). Tracks the "Grafter" achievement and fills Index variants.
- Balance sim now buys Rich Start with each Star Token; rebirths #2/#3 land ~2-4 min sooner. No retune.
- Dropped: island-visit teleports (would skip the glide that makes raids interesting) and a second offline
  income service (PedestalService already pays offline earnings).
- Bugs caught in play-test: island prompts need the `Active` attribute or PromptController keeps them
  disabled; the hub model's pivot isn't usable on the client (use `HubSpawn`).

## 2026-11-26 — Merchant's Special, companions, codes, trackers, perks, night music
- **Merchant's Special**: each Sky Merchant visit features one in-season Legendary (85%) or Mythic (15%)
  seed, 1 per player, pinned to the top of the shop and announced (`MerchantSpecialWeights`).
- **Sprout companion**: tap *Pet* in the Index to have your best discovered variant of a seed follow you
  (AlignPosition, network-owned by the player; server only accepts discovered Index keys).
- **Promo codes**: Store has a code box; codes live server-only in `src/server/Config/CodeConfig.luau`
  (coins/seeds, optional expiry), once per player, `RedeemCode` limited to 3 per 20 s.
- **Trackers**: screen-edge arrows to whoever is carrying your Sprout (`Character.CarryingFrom`) and to the
  active comet, with distance.
- **Rebirth perks**: +1 Star Token per rebirth; 6 permanent perks in the Rebirth panel (Rich Start, Green
  Start, Haggler, Bloom Battery, Tailwind, Lucky Sky — `PerkConfig`). Effects go through
  `PerkConfig.Value(data.Perks, id)`; shared `Economy` helpers take optional perks so client and server agree.
  Max Tailwind + Wind Ring carry glide is ~49 studs/s, under the 60 `MaxCarrySpeed` check.
- **Music**: separate night track, 3 s crossfade when `IsNight` flips.
- Tests: Galaxy A16 layout 0 issues; TradeTest 16/16; StealTest 14/14 (new tracker check); 8-player
  LoadTest with companions + themes at ~61 fps server, ~3.9 KB/s per player.
- Bug caught in play-test: `string.gsub` replacement containing `%` errors — use a function replacement.
- Next: more seasonal content, island visitors / likes, weekly events.

## 2026-11-26 — Differentiation pass (vs Grow a Garden / Steal a Brainrot)
Research showed the loop overlaps the two biggest Roblox games, with a few details matching exactly.
- Mutations renamed: Frozen -> **Frostbitten**, Golden -> **Gilded** (ids too; nothing published yet).
- Restocks are now the **Sky Merchant**: an airship flies in and docks above the Seed Stall every 6 min
  (`RestockSeconds` 360, `MerchantDockSeconds`), instead of a plain 5-minute timer.
- Shields are now the **Bloom Shield**: a 0-100 charge that fills over time (+0.3/s) and from harvesting
  (+6), can be raised at 25%+, drains while up (full = 90 s), toggles off to save charge. Free join dome
  kept. Instant Shield product refills to 100. Replaces the fixed 60 s lock + cooldown.
- **Wind Rings**: 24 glowing hoops on the glide routes (hub -> each island, island -> neighbour). Gliding
  through one gives x1.8 speed for 3 s and lift. **Jump while gliding to drop** (space / mobile jump /
  gamepad A), with an on-screen hint; needed because boosted glides overshot islands.
- Verified: ring boost 58.8 studs/s vs 34 normal; Space-drop lands on the target island; shield raise /
  drain / lower; airship docks; steal test 13/13; no console errors.

## 2026-11-26 — Setting / scenery pass
- New client-only `SceneryController` (built locally on each client: no server cost, nothing replicated):
  a fluffy sea of clouds below the world, 11 distant islands with trees (most with waterfalls and mist
  pouring into the clouds), 4 far-off floating rock spires with snow caps, 3 circling bird flocks with
  flapping wings, drifting pollen by day / fireflies at night, warm sunrise-sunset and cool night colour
  tint, and a rainbow for a minute after a Sky Shower clears. ~650 local parts.
- Checked in Studio by day (clock temporarily pinned in the Studio copy only) and at night; no errors.

## 2026-11-25 — Art pass
Everything is still built from Parts (no mesh/model asset ids), checked with in-Studio screenshots.
- **Sprouts** (`SproutModel`): every Sprout now has a real face (white eyes, pupils, shine, smile, blush), a
  lighter belly patch and stubby feet. Shapes redone: moss-tufted capsule (Tall), tapered bead spikes
  (Spiky, glowing for Epic+), sunflower petal ring (Star), striped melon with curly vine, tinted glass gem
  cluster with a glowing core (Crystal). Mythic Sprouts get a halo; Rainy ones carry a little rain cloud,
  Frozen ones grow icicles.
- **Islands** (`Util/Decor`): grass top with a darker lip, dirt band, owner-colour trim ring; craggy
  underside of seeded boulders (capped so they never poke through the grass) with hanging vines;
  drifting rock chunks and cloud puffs below; wooden garden-bed frame around the soil; stepping-stone path;
  stone spawn pad; flowers placed only outside play areas; rounder trees with fruit; pedestals get a stone
  step and gold trim (fade with the pedestal when locked).
- **Hub:** rocky underside, trees with flower beds, four lanterns that brighten at night, softer updraft
  pads with stone rings, smaller station titles, invisible spawn block.
- **Lighting/FX:** sun rays + gentle colour grade; leafy particle burst on plant / harvest / place.
- Readability: growing-plant labels are smaller and only show within 32 studs (they overlapped).
- Cost: world ~3.2k parts (245 per island). Load test with every island maxed: ~8.7k parts, server
  heartbeat avg 16.7 ms / max 18.6 ms (steady 60 fps), ~4.7 KB/s per player.

## 2026-11-25 — Code review fixes
Ran a code review over the whole branch (first review of this code; lint/type tools still not installed).
Fixed all 9 findings:
- **Shutdown saves** (important): BindToClose returned before PlayerRemoving's in-flight release saves
  finished. It now waits until every profile has left `profiles` (removed only after its release save).
- **Stale session lock** (important): an autosave still retrying after the player left could re-write the
  lock after the release save, blocking their next join for 3 min. Non-release saves now abort once the
  profile is released (checked before each retry and inside the UpdateAsync transform).
- **Sell exploit** (important): sell price included the rebirth / Double Income multiplier, so buy-plant-sell
  was profitable after one rebirth. Sell price is now seed price x 0.8 x mutation only. Sim pacing unchanged.
- **Seed Stall limit reset on rejoin** (important): purchases are keyed by UserId until the next restock.
- **Shield reset on rejoin** (important): shield timers are keyed by UserId; the free join shield is only
  given on the first join to a server.
- **Cross-profile transfers** (important): trades and delivered steals now save both profiles immediately and
  together (`DataService:SaveTogether`, with retries) instead of at separate autosaves. Two DataStore keys
  can't be written atomically, so a crash between the two writes is still theoretically possible but the
  window is now the save latency rather than up to 60 s.
- Trade countdown no longer restarts on a repeated accept; trade invites have a 3 s cooldown (prompts aren't
  rate limited); remaining hard-coded numbers moved to GameConfig.
- Re-verified: trade test 16/16, steal test 13/13, solo smoke test (sell = 8 for Puffbud, buy, no errors),
  balance sim unchanged. The smoke test caught a missing GameConfig require introduced by the config move.

## 2026-11-25 — Sound check, 8-player load test, Comet Showers (Milestone 9)
- **Sounds:** all 10 SoundConfig IDs fetch and load in a live client (Click is a very short 0.03 s tick).
- **Load test** (`tests/LoadTest.server.luau`, `ExecuteMultiplayerTestAsync(8, "LoadTest")`): 8 real clients,
  every island maxed (12 planted tiles, 12 mixed/mutated Sprouts, 40-item bags, Sprite), rain forcing
  mutation re-renders. Server heartbeat avg 16.7 ms / p95 17.4 / max 17.8 (steady 60 fps), outbound
  ~1.4 KB/s per player, ~3.3k parts. No optimisation needed. (Memory figure is the whole Studio process.)
- **Comet Showers** (`CometService`): every 6-10 min (only when no comet is waiting) a comet falls onto a
  random island or the hub with a server-wide warning and a "COMET!" marker; first player to hold Grab
  (2 s) wins a seed rolled Rare 60 / Epic 30 / Legendary 9 / Mythic 1 (in-season only). Fizzles after 60 s.
  Tested: fall, grab, seed granted + announced, next comet waits for the previous one.
- Note: `AlwaysOnTop` billboards didn't show in Studio screen captures, so the marker uses a normal one.

## 2026-11-25 — Device pass, daily quests, juice (Milestone 8)
- **Devices** (Studio Device Simulator + a temporary on-device verifier that flags off-screen elements and
  tap targets < 44 px): Galaxy A16 had 9 tiny buttons and menus under the thumbstick/jump button → touch
  devices now get 3x2 / 2x2 grids in the top corners, a 0.62 UIScale floor, taller rows/buttons, panels
  sized to the screen and corner menus hidden while a panel is open → 0 issues. iPhone 17 Pro 0 issues,
  iPad Pro 13 clean, Xbox One menus moved 5% in from the edges (`GuiService:IsTenFootInterface()`).
- **Daily quests** (`QuestService`, `QuestConfig`): 3 per UTC day from a pool of 10 (plant, harvest, sell,
  place, earn coins, grow a mutation), seeded per player+day, rewards (and coin goals) scale with rebirths,
  one reroll/day for unfinished quests. Shown in the Daily panel; the Daily button pulses when anything is
  claimable. `DataService.Earned` signal feeds "Earn" quests.
- **Juice** (`JuiceController`, client only): Sprouts on pedestals bob/sway (within 120 studs, 30 Hz), and
  "+coins" numbers float up from your occupied pedestals every 3 s.
- Bug caught: an earlier edit had mangled `ClaimDaily =` in RemoteConfig so the quest remotes weren't
  declared; the Remotes module refused to bind them and the playtest surfaced it immediately.
- Tested: quest progress from real remotes, claim pays once, reroll once/day, Daily panel opened via a real
  mouse click, popups visible, steal test 13/13, no console errors.

## 2026-11-25 — Balance pass, trading, seasonal seeds (Milestone 7)
- **Balance:** `tests/balance_sim.py` reads the Luau configs and simulates a sensible player (buys best
  affordable seed, fills pedestals, sells the rest, takes quick-payback upgrades, rebirths ASAP; 20 runs).
  Old pacing was far too fast (Epic 11 min, first rebirth 21 min). Changes: seed incomes lowered so pedestal
  payback runs ~20 s (Puffbud) to ~4.6 min (Comet Core); Sprouts sell for 80% of seed price × mutation ×
  multiplier (`SellPriceFraction`) instead of 30 s of income, so flipping plain seeds loses coins and
  mutations are worth cashing. New medians: Epic ~26 min, first rebirth ~45 min, Legendary ~80 min,
  Mythic ~2.5-3 h. `Format.Number` keeps a decimal for small fractions; HUD floors coins.
- **Trading** (`TradeService`, `TradeController`): hold T / the "Trade" prompt on a player → invite popup →
  both offer up to 6 Sprouts → both accept → 3 s countdown → server re-validates and swaps in one step,
  then saves both profiles. Any offer change resets accepts; leaving, walking >60 studs apart, carrying a
  stolen Sprout or rebirthing cancels. Received Sprouts count for the Index.
- **Seasonal seeds:** Maple Puff (Nov), Frostberry (Dec 1-Jan 7), Blossomling (Mar 20-Apr 30), Sunburst Melon
  (Jun 21-Aug 31). Only stocked in season (then always), marked ★ LIMITED with days left; harvested ones
  keep working forever. `Economy.SeedInSeason` / `SeasonEndsAt` (UTC, handles New Year wrap).
- **Tests:** `tests/TradeTest.server.luau` + generic `tests/TestClient.client.luau` — 16/16 (swap, countdown
  change, foreign item, vanished item → no partial transfer, distance cancel, both clients show the panel
  with no client errors). Steal test still 13/13. Season maths checked for in/out of window and wrap.
- Known: multi-client Studio test sessions are occasionally flaky (a client sometimes fails to join);
  the harness ends with "FAIL setup" instead of hanging. Just rerun.
- Next: publish + DataStore test, real pass/product Ids, consider ConfigService for live tuning/seasons.

## 2026-11-25 — Steal test, label pass, Milestone 6
- **Stealing verified with 2 players.** `tests/StealTest.server.luau` + `tests/StealTest.client.luau` drive a real
  2-client session via `StudioTestService:ExecuteMultiplayerTestAsync(2, "StealTest")`: steal, slowed carry,
  delivery, tag-to-drop, teleport exploit, shield block. 13/13 pass. (Studio test players have negative UserIds.)
- **Bug fixed:** the carrier speed check ran every 0.5s but delivery every 0.1s, so teleporting onto your own
  island delivered the Sprout. Now checked every tick against distance since the last checkpoint
  (`MaxCarrySpeed`, `CarrySpeedSlack`).
- **Labels:** plant/pedestal/hub labels use pixel sizes so they no longer fill the screen up close; island
  signs stay world-scaled and only show on claimed islands.
- **Daily rewards** (`DailyService`, `RewardConfig.DailyRewards`): 7-day loop, streak resets on a missed UTC
  day, coins scale with rebirths. HUD "Daily" button pulses when claimable; Daily panel.
- **Sprout Index** (`IndexService`): every seed × variant (Normal/Rainy/Frozen/Golden/Starlit) pays a one-time
  bonus (seed price × mutation multiplier) the first time you own it, from harvests or steals; existing Sprouts
  are back-filled without a bonus. Index panel + HUD button.
- **Orchard Sprite** (`Sprite` upgrade, 2,000 coins): a glowing helper on your island that harvests one ripe
  plant every 4s and replants the same seed if you have one.
- Profile schema: `Daily`, `Index`, `Upgrades.Sprite` (old profiles are reconciled).
- Tested in Studio: daily claim + double-claim refusal, Index discovery bonus, Sprite harvest/replant loop,
  visuals, no console errors.
- Next: publish + DataStore test, real pass/product Ids, balance pass, trading/seasonal seeds from backlog.

## 2026-11-23 — Milestones 1–5 (whole roadmap)
Built every roadmap item in one session and play-tested it in Studio through the Studio MCP.

**Server** (`src/server/Services/`, one ModuleScript per system, `Init(services)` then `Start()`):
- `DataService`: session-locked profiles (`UpdateAsync` lock with timestamp, retries, kick if still locked),
  autosave 60s, save + release on leave and in `BindToClose`, `OnRelease` hooks so runtime state is written
  back before the final save. Falls back to in-memory profiles when the place is unpublished.
- `StateService`: leaderstats (Coins, Rebirths), `Coins`/`IncomePerSecond` player attributes, batched
  `PlayerState` snapshots built from per-service providers; settings + tutorial remotes.
- `WorldService`: procedural hub (spawn, Seed Stall, Sell Booth, Upgrade Bench, Rebirth Shrine, leaderboard
  board, 8 updraft pads). `PlotService`: 8 islands in a ring (12 soil tiles, 16 pedestals, shield dome,
  updraft pad, owner sign), assignment on load / release on leave, void rescue, Home/Hub teleports.
- `FarmService` (plant/grow/harvest + mutation rolls), `PedestalService` (place/pick up, income tick,
  capped offline earnings, steal hooks), `SeedShopService` (server-wide restock every 5 min, per-player
  stock), `SellService`, `ShieldService` (timed shield + cooldown + free join shield), `StealService`
  (carry, tag-to-drop, deliver home, drop on death/void/leave, carry speed check), `GliderService`
  (wing visuals), `WeatherService` (lighting, day/night, Rain/Snow/Gold weather → Rainy/Frozen/Golden,
  Starlit at night), `UpgradeService`, `RebirthService`, `LeaderboardService` (OrderedDataStore,
  in-server fallback), `MonetizationService` (passes, ProcessReceipt with purchase-id dedupe + SaveNow),
  `FunnelService` (onboarding funnel Joined → First Plant → First Harvest → First Steal, economy events).
- `src/server/Util/Build.luau`: part/disc/prompt/billboard/tree/underside builders.

**Shared**: configs for seeds (12), rarities, mutations, upgrades, weather, monetization (Ids 0 =
placeholder), sounds (Creator Store library IDs); `Economy` (all formulas), `SproutModel` (primitive
creature-fruits per shape, rarity glow/sparkles, mutation looks), `Types`, `Util/Signal`, `Util/Format`.

**Client** (`src/client/Controllers/`): `StateController`, `HudController` (coins, weather/night banner,
carry warning, menu + Shield/Home/Hub, toasts, UIScale, gamepad X/Y), `PanelController` (Seed Stall, Sell,
Bag, Plant/Place pickers, Upgrades, Rebirth with confirm, Store, Settings; gamepad selection + B to close),
`PromptController` (per-client prompt visibility by Audience), `GliderController` (updrafts, auto-deploy,
steering, anti-gravity lift), `WeatherController` (rain/snow/gold particles + tint), `SoundController`,
`TutorialController` (2-minute guide beam + hints). `src/client/UI.luau` is the shared UI toolkit.

**Performance / safety**: StreamingEnabled on (project file); whole world is ~650 parts; every client remote
is rate limited and validated (types, ranges, ownership, distance, coins); carriers are speed-checked.

**Tested in Studio (solo playtest):** plot assignment + spawn, plant → grow → harvest → place → income,
Seed Stall purchase + panel, Sell Booth, upgrades unlocking tiles/pedestals, shield dome, rebirth
(reset + x1.5 + leaderstats), forced weather turning a plant Rainy, updraft launch + glider deploy/flight,
Home teleport, prompt visibility per owner, analytics events firing, no console errors.

**How to test**: open `SkyOrchard.rbxl` (or `rojo build`), Play. Stealing and tagging need two players:
Test → Clients and Servers → 2 players. To see weather quickly, lower `ClearSecondsMin/Max` in WeatherConfig.

**Known issues / not verified**
- Stealing/tagging/delivery were reviewed but not play-tested (needs a 2-player local server).
- DataStore saving, session locking and the OrderedDataStore leaderboard only run in a published place
  (Studio unpublished uses in-memory profiles). Enable Studio API access after publishing to test.
- Game pass / product Ids are 0 placeholders; the store shows "Soon" until they are filled in.
- Sound IDs come from public Creator Store uploads; check they still play after publishing.
- No StyLua/Selene/luau-lsp run this session (tools not installed); everything was verified at runtime only.

**Next**: 2-player steal test, publish + DataStore test, real game pass/product Ids, balance pass on prices.

## 2026-11-22 — Remotes module
- Built the shared networking layer. Every remote is declared in `src/shared/Config/RemoteConfig.luau`
  (kind, direction, rate limit). On the server, requiring `Shared.Remotes` creates `ReplicatedStorage.Remotes`
  with one RemoteEvent/RemoteFunction per declaration; clients look them up from that folder.
- `Remotes` API: server `OnServerEvent` / `OnServerInvoke` (rate limited per player, excess calls dropped,
  invoke errors caught so they don't leak to the client), `FireClient` / `FireAllClients`; client `FireServer` /
  `InvokeServer` / `OnClientEvent`. Using an undeclared remote or the wrong direction errors immediately.
- `Util/RateLimiter.luau`: per-player token bucket, auto-cleared on PlayerRemoving.
- `Util/Validate.luau`: checks for client args (Number rejects NaN/inf, Integer, String length, Boolean,
  Instance, Key-in-table).
- Server bootstrap now requires `Remotes` before loading services, so the folder always exists.
- Only remote declared so far: `Notify` (server → client message string).
- Files: `src/shared/Remotes.luau`, `src/shared/Config/RemoteConfig.luau`, `src/shared/Util/RateLimiter.luau`,
  `src/shared/Util/Validate.luau`, `src/server/init.server.luau`.
- Checks: StyLua formatted; Selene 0 errors / 0 warnings; `luau-lsp analyze` with Roblox definitions + Rojo
  sourcemap shows no type errors.
- Test in Studio: Play, confirm `ReplicatedStorage.Remotes.Notify` exists. In the server command bar:
  `require(game.ReplicatedStorage.Shared.Remotes).FireAllClients("Notify", "hello")` should run without error.
- Known issues: none. Nothing listens to `Notify` on the client yet (HUD item will).
- Next: DataService.

## 2026-11-22 — Project scaffold
- Created Rojo project (`default.project.json`), server/client bootstrap loaders, `GameConfig`.
- Wrote GAME_DESIGN.md and ROADMAP.md.
- Next: Milestone 1, first item (Remotes module).
