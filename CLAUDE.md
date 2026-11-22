# Sky Orchard — agent instructions

Roblox game written in Luau, synced with Rojo. There is no Studio in the dev environment, so code
must be correct by construction.

## Layout
- `src/server/Services/*.luau` → ServerScriptService.Server.Services (ModuleScripts with `Init(services)` / `Start()`)
- `src/client/Controllers/*.luau` → StarterPlayerScripts.Client.Controllers (same pattern)
- `src/shared/` → ReplicatedStorage.Shared (config, types, remotes, utilities)

## Rules
- `--!strict` at the top of every file; use type annotations.
- Server-authoritative: never trust client values. Validate every remote arg (type, range, ownership) and rate limit.
- All tuning numbers in `src/shared/Config/`.
- Build world geometry procedurally from Parts — no asset IDs except Roblox library sounds.
- Use modern APIs: `task.*` not `wait/spawn/delay`; `GetAttribute/SetAttribute`; `Players.PlayerAdded` plus handling already-present players.
- Original content only — don't copy names, art, or UI from existing Roblox games.
- Format with StyLua and lint with Selene when available; fix all lint errors before committing.
