#!/usr/bin/env python3
"""Run the tests in town/tests with the `luau` CLI.

    python3 tests/run.py            # everything
    python3 tests/run.py bot        # only test files whose name contains "bot"

Uses the generator and harness of ../tests/unit (see there), pointed at town/src/shared, with Sky Orchard's
Shared/Util mounted as in default.project.json and stand-ins for Vector3, Vector2 and Enum added to the harness. The server's
services are added to the generated sources as Server/<name>, for server_sim.luau, and the client's modules that need no
Roblox as Client/<name>. bot.luau is the simulated player that
several test files share.
"""
from __future__ import annotations

import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True
TESTS = Path(__file__).resolve().parent
REPO = TESTS.parent.parent
UNIT = REPO / "tests" / "unit"

HARNESS_ANCHOR = "\t\tColor3 = Color3,\n"
HARNESS_EXTRA = (
    "\t\tVector3 = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end },\n"
    "\t\tEnum = setmetatable({}, { __index = function(_, enum)\n"
    "\t\t\treturn setmetatable({}, { __index = function(_, item) return enum .. \".\" .. item end })\n"
    "\t\tend }),\n"
    "\t\tgame = { GetService = function()\n"
    "\t\t\treturn { WaitForChild = function() return shared end }\n"
    "\t\tend },\n"
    "\t\tVector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end },\n"
)


def main() -> int:
    wanted = sys.argv[1].lower() if len(sys.argv) > 1 else ""
    path = os.environ.get("PATH", "") + os.pathsep + str(Path.home() / "tools" / "luau")
    luau = shutil.which("luau", path=path)
    if luau is None:
        print("error: `luau` not found", file=sys.stderr)
        return 2
    tests = sorted(p for p in TESTS.glob("*_test.luau") if wanted in p.stem.lower())
    if not tests:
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
        out.mkdir()
        for helper in ("server_sim.luau", "bot.luau"):
            shutil.copyfile(TESTS / helper, out / helper)
        unit.SHARED = shared
        entry = unit.generate(out, tests)

        harness = out / "harness.luau"
        text = harness.read_text(encoding="utf-8")
        if text.count(HARNESS_ANCHOR) != 1:
            print("error: tests/unit/harness.luau changed; update HARNESS_ANCHOR in town/tests/run.py", file=sys.stderr)
            return 1
        harness.write_text(text.replace(HARNESS_ANCHOR, HARNESS_ANCHOR + HARNESS_EXTRA), encoding="utf-8")

        result = subprocess.run([luau, str(entry)], cwd=out, capture_output=True, text=True)

    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    if result.returncode != 0 or "UNIT RESULT:" not in result.stdout:
        print("error: the luau run crashed (see above)", file=sys.stderr)
        return 1
    return 0 if " failed=0 " in result.stdout else 1


if __name__ == "__main__":
    sys.exit(main())
