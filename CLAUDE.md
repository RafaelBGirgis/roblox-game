# Sky Orchard — agent instructions

Roblox game written in Luau, synced with Rojo. Roblox Studio is available through the Studio MCP
(`Roblox_Studio` tools): sync the scripts into the open place, play-test, read the console and take
screenshots to verify changes. When Studio isn't available, code must be correct by construction.

## Before changing anything
- Load the `roblox-guides` skill and read every guide that matches the task (menus: `roblox-ui`, saving: `roblox-data`,
  remotes: `roblox-networking`, effects: `roblox-game-feel`...). Say which ones you used. Prefer them over memory for
  Roblox APIs, limits and policies.

## Checking (`C` = `~/.claude/skills/roblox-luau-checks/scripts`)
- `python3 $C/check.py` must pass before every commit: format, lint, types, Roblox rules, build, unit and simulated-server
  tests, about a second. Hooks run it after edits and before finishing. There is no list of accepted findings; keep it so.
- Changed saving, purchases or anything clients send: add or update a test in `tests/sim`.
- Changed anything that runs in the world: `python3 $C/enginetest.py . boot` (30 s). Changed stealing, trading, pedestals,
  likes or purchases: `python3 $C/enginetest.py` (4 min). Neither needs Studio open.
- Before publishing: the `roblox-reviewer` agent for money, items and saves, and the `roblox-playtester` agent for what a
  newcomer sees.
- Play-tests in Studio on the published place use separate `_Studio` data stores. Never point them at the live ones.

## Layout
- `src/server/Services/*.luau` → ServerScriptService.Server.Services (ModuleScripts with `Init(services)` / `Start()`).
  Init runs in `Priority` order (lower first, default 100) — declare one if your Init needs another service's Init.
- `src/client/Controllers/*.luau` → StarterPlayerScripts.Client.Controllers (same pattern)
- `src/shared/` → ReplicatedStorage.Shared (config, types, remotes, utilities)

## Rules
- `--!strict` at the top of every file; use type annotations.
- Server-authoritative: never trust client values. Validate every remote arg (type, range, ownership) and rate limit.
- All tuning numbers in `src/shared/Config/`.
- Build world geometry procedurally from Parts — no asset IDs except Roblox library sounds.
- Use modern APIs: `task.*` not `wait/spawn/delay`; `GetAttribute/SetAttribute`; `Players.PlayerAdded` plus handling already-present players.
- Original content only — don't copy names, art, or UI from existing Roblox games.

## Networking
- Declare every remote in `src/shared/Config/RemoteConfig.luau`; client-sendable remotes need `MaxCalls` + `WindowSeconds`.
- Use `Shared.Remotes` (never create RemoteEvents by hand). Validate args with `Shared.Util.Validate`.
