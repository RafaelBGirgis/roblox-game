#!/usr/bin/env python3
"""Run the kit's tests with the `luau` CLI: python3 kit/tests/run.py [name filter]

The CLI can't read files, so the kit's scripts are handed to the tests as a generated table of strings.
Exit code 0 when every test passed.
"""
from __future__ import annotations

import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TESTS = Path(__file__).resolve().parent
KIT = TESTS.parent
# Same tree as kit/default.project.json.
ROOTS = {
    "Shared": KIT / "src" / "shared",
    "Shared/Util": KIT.parent / "src" / "shared" / "Util",
    "Services": KIT / "src" / "server" / "Services",
}


def long_string(text: str) -> str:
    level = 1
    while f"]{'=' * level}]" in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def main() -> int:
    luau = shutil.which("luau")
    if luau is None:
        print("error: `luau` not found on PATH (brew install luau)", file=sys.stderr)
        return 2
    wanted = sys.argv[1].lower() if len(sys.argv) > 1 else ""
    tests = sorted(p for p in TESTS.glob("*_test.luau") if wanted in p.stem.lower())
    if not tests:
        print(f"error: no test file matches {wanted!r}", file=sys.stderr)
        return 2

    entries = []
    for prefix, root in ROOTS.items():
        for path in sorted(root.rglob("*.luau")):
            name = path.relative_to(root).with_suffix("").as_posix()
            entries.append(f'["{prefix}/{name}"] = {long_string(path.read_text(encoding="utf-8"))},')

    with tempfile.TemporaryDirectory(prefix="score-kit-") as folder:
        out = Path(folder).resolve()
        (out / "sources.luau").write_text("return {\n" + "\n".join(entries) + "\n}\n", encoding="utf-8")
        for path in [TESTS / "sim.luau", *tests]:
            shutil.copyfile(path, out / path.name)
        lines = [
            'local Sim = require("./sim")',
            'Sim.configure(require("./sources"))',
            "local passed, failed = 0, 0",
            "local function run(file, cases)",
            "\tfor _, case in cases do",
            "\t\tSim.reset()",
            "\t\tlocal ok, err = pcall(case[2])",
            '\t\tprint((if ok then "PASS  " else "FAIL  ") .. file .. " > " .. case[1])',
            "\t\tif ok then passed += 1 else failed += 1; print(err) end",
            "\tend",
            "end",
        ]
        lines += [f'run("{p.stem}", require("./{p.stem}")(Sim))' for p in tests]
        lines.append('print(`KIT RESULT: passed={passed} failed={failed}`)')
        (out / "entry.luau").write_text("\n".join(lines) + "\n", encoding="utf-8")
        result = subprocess.run([luau, str(out / "entry.luau")], cwd=out, capture_output=True, text=True)

    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    summary = re.search(r"^KIT RESULT: passed=\d+ failed=(\d+)$", result.stdout, re.M)
    return 0 if result.returncode == 0 and summary and summary.group(1) == "0" else 1


if __name__ == "__main__":
    sys.exit(main())
