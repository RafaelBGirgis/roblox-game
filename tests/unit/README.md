# Unit tests (run outside Roblox)

Tests for the pure logic in `src/shared` — `Economy`, `Util/Format`, `Util/Validate`, `PerkConfig.Value`
and consistency checks across the config modules. They run with the `luau` command-line interpreter
(`brew install luau`) and Python 3; no Studio needed.

## Run

From the repository root:

```sh
python3 tests/unit/run.py
```

- `python3 tests/unit/run.py economy` runs only test files whose name contains `economy`.
- `python3 tests/unit/run.py --out some/dir` keeps the generated files there (default: a temp dir that is deleted).

One `PASS` / `FAIL` / `KNOWN-FAIL` line is printed per test, then a summary line
`UNIT RESULT: total=… passed=… failed=… known_failures=…`. The exit code is 0 when nothing failed, 1 otherwise.

## How it works

The `luau` CLI cannot read files, and it gives each `require`d file a read-only global table, so Roblox
globals cannot be injected into a normally required module. So:

1. `run.py` reads every `src/shared/**/*.luau` file **at run time** and writes them into a generated
   table of source strings in a temp directory, copies `harness.luau` and the `*_test.luau` files next to
   it (the CLI's `require` only takes relative paths and cannot climb to the filesystem root), and writes an
   entry file that runs each test file. Nothing from `src/` is copied into the repository. Error messages
   from a test show the temp copy's path; the file name is the same as in `tests/unit`.
2. `harness.luau` compiles those strings with `loadstring` and runs each module in an environment that adds:
   - `script` — a fake Instance whose `.Parent` / child chain mirrors the Rojo tree
     (`src/shared` = `ReplicatedStorage.Shared`, `src/shared/Config/Foo.luau` = `Shared.Config.Foo`);
     indexing a child that has no file on disk is an error;
   - `require(instance)` — returns the real module that the fake Instance stands for (cached);
   - `Color3` — `new`, `fromRGB`, `:Lerp`, fields `R` `G` `B`;
   - `DateTime` — `fromUnixTimestamp(t)`, `fromUniversalTime(y, m, d, h, min, s)`, `.UnixTimestamp`,
     `:ToUniversalTime()` (Year/Month/Day/Hour/Minute/Second), checked against `os.date` in `harness_test.luau`.

That is all that is faked. A module that touches anything else (`game`, `Enum`, `Instance.new`, services…)
fails to load with "attempt to index nil"; add the smallest stand-in to the `env` table in
`harness.luau` (`requireFake`) if you need one. Modules are loaded only when a test asks for them.

## Add a test

Create `tests/unit/<name>_test.luau` (the `_test.luau` ending is how `run.py` finds it):

```luau
--!nonstrict
return function(t)
	local test, expect = t.test, t.expect
	local Economy = t.load("Economy") -- path under src/shared, without .luau
	local SeedConfig = t.load("Config/SeedConfig")

	test("RebirthCost triples each time", function()
		expect(Economy.RebirthCost(1)).toBe(150000)
	end)
end
```

Harness API (`t`):

| Call | Meaning |
| --- | --- |
| `t.load(path)` | the real module at `src/shared/<path>.luau` |
| `t.test(name, fn)` | one test; it fails if `fn` errors |
| `t.expect(value, label?)` | `.toBe(x)`, `.toBeNear(x, epsilon?)`, `.toEqual(table)`, `.toBeNil()`, `.toBeTruthy()` |
| `t.check(condition, message)` | plain assertion |
| `t.utc(y, m, d, h?, min?, s?)` | Unix seconds for a UTC date |
| `t.knownFailure(name, reason, fn)` | a test that fails because of a real, reported problem in `src/`; printed as `KNOWN-FAIL`, does not fail the run — but the run fails if it starts passing, so change it to `t.test` once the code is fixed |

Expected values in the tests are literals worked out from the config files. When a tuning number changes
on purpose (a seed price, a perk's `PerLevel`), the matching test fails and its literal needs updating.

## Known failures

These are kept as `t.knownFailure` so the problem stays visible until the game code is fixed:

- `economy_test` — `SproutSellPrice` at Haggler level 2 pays 1 coin less than the exact price for 17
  seed × mutation combinations (float error before `math.floor`, `src/shared/Economy.luau` line 40).
- `economy_test` — `GrowSeconds` at growth level 3 is 1 second lower than exact for MaplePuff, SunburstMelon
  and Frostfern (same kind of float error, `src/shared/Economy.luau` line 65).
- `format_test` — `Format.Number` shows 66 whole numbers between 1,000 and 99,999 one hundredth low, e.g.
  1150 → `1.14K`, 2010 → `2K` (`src/shared/Util/Format.luau` line 26).

## Not covered

- `Validate.Instance` accepting a real Instance (needs `IsA` / `IsDescendantOf(game)`); only its rejections are tested.
- Anything in `src/server` and `src/client`, and the shared modules that need the engine (`Remotes`, `SproutModel`, `Util/Signal`, `Util/RateLimiter`).
