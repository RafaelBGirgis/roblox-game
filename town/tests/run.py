#!/usr/bin/env python3
"""Run the tests in town/tests, side by side: the *_test.luau files with the `luau` CLI, the runs with `lune`.

    python3 tests/run.py            # everything, about a minute on four cores
    python3 tests/run.py bot        # only tests whose name contains "bot"
    TOWN_CAVERNS=1 python3 tests/run.py cavern   # everything that matches with GridConfig.Caverns on (CAVERNS.md)

Caverns: a *_test.luau file with a line "-- CAVERNS: on" among its first ten runs with the switch on, one with
"-- CAVERNS: both" runs twice, the second time as "<name> (caverns)", and one with "-- CAVERNS: off", about the caves of
before, never with it. The switch is the line `local CAVERNS = true` in Config/GridConfig; in the copies of the sources the
tests are made of it reads `true` for those runs, `false` for the others. Runs with lune look
at TOWN_CAVERNS themselves (tests/roblox_loader.luau).

Without lune (https://lune-org.github.io, in PATH or ~/tools/lune) battle_run, battle_play, city_levels, grid_fit, ui_run, ui_play and walkable are left out, and it says so.

Uses the generator and harness of ../tests/unit (see there), pointed at town/src/shared, with Sky Orchard's
Shared/Util mounted as in default.project.json and stand-ins for Vector3, Vector2 and Enum added to the harness. The server's
services are added to the generated sources as Server/<name>, for server_sim.luau, and the client's modules that need no
Roblox as Client/<name>. bot.luau is the simulated player that
several test files share.
"""
from __future__ import annotations

import importlib.util
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.dont_write_bytecode = True
TESTS = Path(__file__).resolve().parent
REPO = TESTS.parent.parent
UNIT = REPO / "tests" / "unit"

# Runs with lune; the fights are cut into parts that don't need each other.
LUNE_RUNS = [
    ("war_run", ""),
    ("war_caravans_run", ""),
    ("war_hordes_run", ""),
    ("war_hordes_screen", ""),
    ("war_siege_run", ""),
    ("war_siege_ui", ""),
    ("war_giants_run", ""),
    ("war_giants_field", ""),
    ("war_storm", ""),
    ("war_ui", ""),
    ("war_caravans_ui", ""),
    ("war_modes", ""),
    ("trade_ui", ""),
    ("trade_run", ""),
    ("walkable", ""),
    ("grid_fit", ""),
    ("city_levels", ""),
    ("city_meshes", ""),
    ("city_street", ""),
    ("link_walk", ""),
    ("map_ui", ""),
    ("walk_run", ""),
    ("arrival_run", ""),
    ("dress_run", ""),
    ("stair_run", ""),
    ("walk_ways", "small"),
    ("walk_ways", "big"),
    ("life_run", ""),
    ("moments_run", ""),
    ("hamlets_run", ""),
    ("deeds_run", ""),
    ("detail_run", ""),
    ("share_run", ""),
    ("mass_body", ""),
    ("seat_run", ""),
    ("cliff_body", ""),
    ("phone_limits", ""),
    ("ui_carve", ""),
    ("road_gap", ""),
    ("ui_floors", ""),
    ("ui_orbit", ""),
    ("ui_orbit", "mountain"),
    ("ui_orbit", "cavern"),
    ("camera_glide", ""),
    ("cavern_parts", ""),
    ("stage_run", ""),
    ("storey_run", ""),
    ("inside_play", ""),
    ("inside_play", "above"),
    ("hero_run", ""),
    ("cavern_rock", ""),
    ("ui_run", ""),
    ("ui_play", ""),
    ("expedition_ui", ""),
    ("party_ui", ""),
    ("deep_run", ""),
    ("deep_layout", ""),
    ("boarding_run", ""),
    ("battle_play", ""),
    ("battle_run", "50"),
    ("battle_run", "12"),
    ("battle_run", "eight"),
    ("battle_run", "5"),
]

SLOW = ["walkable", "battle_run 50", "battle_sim_test", "battle_run eight", "battle_run 12", "battle_run 5"]

CAVERNS_OFF, CAVERNS_ON = "local CAVERNS = false\n", "local CAVERNS = true\n"
CAVERNS_MARK = re.compile(r"^-- CAVERNS: (on|both|off)\s*$", re.M)

HARNESS_ANCHOR = "\t\tColor3 = Color3,\n"
HARNESS_EXTRA = (
    # With the arithmetic that Config/GolemShape does while it loads
    "\t\tVector3 = (function()\n"
    "\t\t\tlocal meta = {}\n"
    "\t\t\tlocal function new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, meta) end\n"
    "\t\t\tlocal function each(a) return if type(a) == 'number' then new(a, a, a) else a end\n"
    "\t\t\tmeta.__add = function(a, b) return new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end\n"
    "\t\t\tmeta.__sub = function(a, b) return new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end\n"
    "\t\t\tmeta.__unm = function(a) return new(-a.X, -a.Y, -a.Z) end\n"
    "\t\t\tmeta.__mul = function(a, b) a, b = each(a), each(b) return new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end\n"
    "\t\t\tmeta.__div = function(a, b) a, b = each(a), each(b) return new(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end\n"
    "\t\t\treturn { new = new, zero = new(0, 0, 0), one = new(1, 1, 1) }\n"
    "\t\tend)(),\n"
    "\t\tEnum = setmetatable({}, { __index = function(_, enum)\n"
    "\t\t\treturn setmetatable({}, { __index = function(_, item) return enum .. \".\" .. item end })\n"
    "\t\tend }),\n"
    "\t\tgame = { GetService = function()\n"
    "\t\t\treturn { WaitForChild = function() return shared end }\n"
    "\t\tend },\n"
    "\t\tCFrame = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end },\n"
    "\t\tVector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end },\n"
)


def main() -> int:
    wanted = sys.argv[1].lower() if len(sys.argv) > 1 else ""
    tools = Path.home() / "tools"
    path = os.pathsep.join([os.environ.get("PATH", ""), str(tools / "luau"), str(tools / "lune")])
    luau, lune = shutil.which("luau", path=path), shutil.which("lune", path=path)
    if luau is None:
        print("error: `luau` not found", file=sys.stderr)
        return 2
    tests = sorted(p for p in TESTS.glob("*_test.luau") if wanted in p.stem.lower())
    runs = [run for run in LUNE_RUNS if wanted in run[0]]
    if not tests and not runs:
        print(f"error: no test file matches {wanted!r}", file=sys.stderr)
        return 2

    spec = importlib.util.spec_from_file_location("unit_run", UNIT / "run.py")
    unit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(unit)

    with tempfile.TemporaryDirectory(prefix="town-tests-") as temp:
        root = Path(temp).resolve()
        shared, out = root / "shared", root / "out"
        shutil.copytree(TESTS.parent / "src" / "shared", shared)
        shutil.copytree(REPO / "src" / "shared" / "Util", shared / "Util", dirs_exist_ok=True)
        shutil.copytree(TESTS.parent / "src" / "server" / "Services", shared / "Server")
        (shared / "Client").mkdir()
        for module in ("CavePaths.luau", "CaveWalk.luau"):
            shutil.copyfile(TESTS.parent / "src" / "client" / "Town" / module, shared / "Client" / module)
        shutil.copyfile(TESTS.parent / "src" / "client" / "Ui" / "ViewMath.luau", shared / "Client" / "ViewMath.luau")
        shutil.copyfile(TESTS.parent / "src" / "client" / "Ui" / "CityLand.luau", shared / "Client" / "CityLand.luau")
        shutil.copyfile(TESTS.parent / "src" / "client" / "Juice" / "FootSense.luau", shared / "Client" / "FootSense.luau")
        shutil.copyfile(TESTS.parent / "src" / "client" / "Juice" / "HeftRules.luau", shared / "Client" / "HeftRules.luau")
        # The same sources with the caverns switched on
        caverns = root / "caverns"
        shutil.copytree(shared, caverns)
        switch = caverns / "Config" / "GridConfig.luau"
        text = switch.read_text(encoding="utf-8")
        if text.count(CAVERNS_OFF) + text.count(CAVERNS_ON) != 1:
            print("error: Config/GridConfig.luau has no line `local CAVERNS = true`; see tests/run.py", file=sys.stderr)
            return 1
        switch.write_text(text.replace(CAVERNS_OFF, CAVERNS_ON), encoding="utf-8")
        (shared / "Config" / "GridConfig.luau").write_text(text.replace(CAVERNS_ON, CAVERNS_OFF), encoding="utf-8")
        everywhere = os.environ.get("TOWN_CAVERNS", "") not in ("", "0")
        variants: list[tuple[str, Path, Path]] = []
        for test in tests:
            mark = CAVERNS_MARK.search("\n".join(test.read_text(encoding="utf-8").splitlines()[:10]))
            wanted_on = mark.group(1) if mark else ""
            if wanted_on == "on" or (everywhere and wanted_on != "off"):
                variants.append((test.stem, test, caverns))
            else:
                variants.append((test.stem, test, shared))
                if wanted_on == "both":
                    variants.append((f"{test.stem} (caverns)", test, caverns))
        jobs: list[tuple[str, list[str], Path]] = []
        for name, test, sources in variants:
            unit.SHARED = sources
            folder = out / name.replace(" (caverns)", "_caverns")
            folder.mkdir(parents=True)
            for helper in ("server_sim.luau", "bot.luau", "kingdom_bot.luau", "deep_bot.luau"):
                shutil.copyfile(TESTS / helper, folder / helper)
            entry = unit.generate(folder, [test])
            harness = folder / "harness.luau"
            text = harness.read_text(encoding="utf-8")
            if text.count(HARNESS_ANCHOR) != 1:
                print("error: tests/unit/harness.luau changed; update HARNESS_ANCHOR in tests/run.py", file=sys.stderr)
                return 1
            harness.write_text(text.replace(HARNESS_ANCHOR, HARNESS_ANCHOR + HARNESS_EXTRA), encoding="utf-8")
            jobs.append((name, [luau, str(entry)], folder))
        lune_jobs = []
        if lune:
            for name, part in runs:
                command = [lune, "run", f"tests/{name}.luau"] + ([part] if part else [])
                lune_jobs.append((f"{name} {part}".strip(), command, TESTS.parent))

        seconds: dict[str, float] = {}

        def run(job: tuple[str, list[str], Path]) -> subprocess.CompletedProcess:
            begun = time.monotonic()
            try:
                result = subprocess.run(job[1], cwd=job[2], capture_output=True, text=True, timeout=400)
            except subprocess.TimeoutExpired as late:  # a run that breaks may never end by itself
                said = late.stdout.decode() if isinstance(late.stdout, bytes) else late.stdout or ""
                result = subprocess.CompletedProcess(job[1], 1, f"{said}\nstopped after {late.timeout:.0f} s\n", "")
            seconds[job[0]] = time.monotonic() - begun
            return result

        with ThreadPoolExecutor(max(2, os.cpu_count() or 2)) as pool:
            # The longest first, so that no core waits for one at the end
            order = sorted(jobs + lune_jobs, key=lambda job: SLOW.index(job[0]) if job[0] in SLOW else len(SLOW))
            waiting = {job[0]: pool.submit(run, job) for job in order}
            results = [(job, waiting[job[0]].result()) for job in jobs + lune_jobs]

    passed = failed = 0
    broken: list[str] = []
    for (name, command, _), result in results:
        sys.stdout.write(result.stdout)
        sys.stderr.write(result.stderr)
        summary = re.search(r"^UNIT RESULT: total=\d+ passed=(\d+) failed=(\d+)", result.stdout, re.M)
        if command[0] == lune:
            print(f"{'PASS' if result.returncode == 0 else 'FAIL'}  {name}")
            if result.returncode != 0:
                broken.append(name)
        elif result.returncode != 0 or summary is None:
            print(f"error: the luau run of {name} crashed (see above)", file=sys.stderr)
            broken.append(name)
        else:
            passed += int(summary.group(1))
            failed += int(summary.group(2))
    if runs and not lune:
        print("SKIPPED without lune: " + ", ".join(sorted({name for name, _ in runs})))
    print("\nSeconds: " + ", ".join(f"{name} {seconds[name]:.0f}" for name in sorted(seconds, key=seconds.get, reverse=True)))
    print(f"ALL TESTS: passed={passed} failed={failed}, runs broken: {', '.join(broken) or 'none'}")
    return 0 if failed == 0 and not broken else 1


if __name__ == "__main__":
    sys.exit(main())
